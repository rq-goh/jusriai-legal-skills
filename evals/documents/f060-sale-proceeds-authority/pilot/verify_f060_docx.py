"""Independent content verifier for F060 sale proceeds authority.

Consumes an already validated assembly and its rendered DOCX.
Does not import or execute the F060 renderer.
Does not establish legal approval or rendered pagination.
"""

import argparse
import hashlib
import json
import sys
import zipfile
from pathlib import Path

from docx import Document


def require(condition, message):
    if not condition:
        raise ValueError(message)


def flatten(block):
    kind = block["kind"]

    if kind == "paragraph":
        return ["".join(run["text"] for run in block["runs"])]

    if kind == "spacer":
        count = block["count"]
        require(
            isinstance(count, int) and count >= 0,
            "Invalid spacer count",
        )
        return [""] * count

    if kind == "manual_blank":
        style = block["blank_style"]
        label = block["label"]

        if style == "open_space":
            return [label]

        if style == "underscore_run":
            length = block["length"]
            require(
                isinstance(length, int) and length > 0,
                "Invalid manual blank length",
            )
            return [label + "_" * length]

        raise ValueError("Unsupported manual blank style")

    if kind == "resolved_repeat":
        return [
            text
            for iteration in block["iterations"]
            for child in iteration["blocks"]
            for text in flatten(child)
        ]

    if kind == "signature_block":
        require(
            block["signing_space_lines"] == 3,
            "Incorrect signature space count",
        )
        return [""] * 3 + [
            text
            for child in block["blocks"]
            for text in flatten(child)
        ]

    raise ValueError("Unsupported block kind: " + str(kind))


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify(assembly_path, docx_path):
    assembly = json.loads(
        assembly_path.read_text(encoding="utf-8-sig")
    )

    checks = []

    def check(condition, name):
        require(condition, name)
        checks.append(name)
        print("PASS:", name)

    sections = assembly["sections"]

    check(len(sections) == 1, "One assembly section")

    section = sections[0]
    blocks = section["blocks"]

    check(len(blocks) == 38, "38 top-level body blocks")

    expected_body = [
        text
        for block in blocks
        for text in flatten(block)
    ]

    expected_footer = [
        text
        for block in section["footer"]["blocks"]
        for text in flatten(block)
    ]

    with zipfile.ZipFile(docx_path) as archive:
        names = archive.namelist()

        check(
            archive.testzip() is None,
            "DOCX archive integrity",
        )

        check(
            not any(
                name.startswith("word/header")
                for name in names
            ),
            "No header parts",
        )

        check(
            not any(
                "vbaproject" in name.lower()
                for name in names
            ),
            "No embedded VBA project",
        )

    doc = Document(docx_path)
    actual_body = [p.text for p in doc.paragraphs]

    check(
        actual_body == expected_body,
        "Exact assembled body text",
    )

    check(len(doc.sections) == 1, "One Word section")
    check(len(doc.tables) == 0, "No body tables")

    actual_section = doc.sections[0]

    check(
        [p.text for p in actual_section.footer.paragraphs]
        == expected_footer,
        "Exact assembled footer",
    )

    check(
        len(actual_section.footer.tables) == 0,
        "No footer tables",
    )

    check(
        actual_section.page_width.twips == 11909
        and actual_section.page_height.twips == 16834,
        "Accepted A4 dimensions",
    )

    check(
        actual_section.top_margin.twips == 1440
        and actual_section.bottom_margin.twips == 1440
        and actual_section.left_margin.twips == 1728
        and actual_section.right_margin.twips == 1728,
        "Accepted page margins",
    )

    blanks = [
        block for block in blocks
        if block["kind"] == "manual_blank"
    ]

    check(len(blanks) == 6, "Six manual blanks")

    date_blanks = [
        block for block in blanks
        if block["blank_style"] == "open_space"
    ]

    check(
        len(date_blanks) == 1
        and date_blanks[0]["label"].strip() == "Date:"
        and actual_body.count(date_blanks[0]["label"]) == 1,
        "Letter date remains blank",
    )

    protected = {
        "Name of Bank:": 57,
        "Name of Account Holder:": 48,
        "Bank Account No:": 54,
        "Name on Cheque:": 53,
        "Name of Person Collecting Cheque:": 40,
    }

    for label, length in protected.items():
        matches = [
            block for block in blanks
            if block["label"].strip() == label
        ]

        check(
            len(matches) == 1
            and matches[0]["blank_style"] == "underscore_run"
            and matches[0]["length"] == length
            and actual_body.count(
                matches[0]["label"] + "_" * length
            ) == 1,
            "Protected blank: " + label,
        )

    check(
        actual_body.count("OR") == 1,
        "Both payment routes retained",
    )

    repeat = blocks[-1]

    check(
        repeat["kind"] == "resolved_repeat",
        "Final signature repeat",
    )

    signers = []

    for iteration in repeat["iterations"]:
        children = iteration["blocks"]

        require(
            len(children) == 1
            and children[0]["kind"] == "signature_block",
            "Unexpected signature structure",
        )

        signature = flatten(children[0])

        require(
            len(signature) == 4
            and signature[:3] == ["", "", ""]
            and bool(signature[3].strip()),
            "Invalid signature block",
        )

        signers.append(signature[3])

    check(bool(signers), "At least one signer")

    expected_signatures = [
        text
        for signer in signers
        for text in ["", "", "", signer]
    ]

    check(
        actual_body[-len(expected_signatures):]
        == expected_signatures,
        "Signature order and signing spaces",
    )

    check(
        len(actual_body) == 39 + 4 * len(signers),
        "Expected body paragraph count",
    )

    check(
        actual_body.count("") == 19 + 3 * len(signers),
        "Expected empty paragraph count",
    )

    return {
        "document": "F060",
        "ok": True,
        "assembly_sha256": sha256(assembly_path),
        "docx_sha256": sha256(docx_path),
        "checks_passed": len(checks),
        "checks": checks,
        "body_paragraphs": len(actual_body),
        "empty_paragraphs": actual_body.count(""),
        "vendor_count": len(signers),
        "signers": signers,
        "pagination_verified": False,
        "legal_approval": False,
    }


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("--assembly", required=True, type=Path)
    parser.add_argument("--docx", required=True, type=Path)
    parser.add_argument("--report", required=True, type=Path)

    args = parser.parse_args()

    try:
        if args.report.exists():
            raise FileExistsError("Report already exists")

        result = verify(args.assembly, args.docx)

        with args.report.open("x", encoding="utf-8") as output:
            json.dump(result, output, indent=2, ensure_ascii=False)

        print("INDEPENDENT_F060_DOCX_VERIFICATION_PASS")
        return 0

    except Exception as exc:
        print(
            "INDEPENDENT_F060_DOCX_VERIFICATION_FAILED:",
            str(exc),
            file=sys.stderr,
        )
        return 1


if __name__ == "__main__":
    sys.exit(main())