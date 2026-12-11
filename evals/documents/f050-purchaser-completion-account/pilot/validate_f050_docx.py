"""Independent structural and content checks for F050 DOCX."""

import argparse
import json
from pathlib import Path

from docx import Document
from docx.oxml.ns import qn
from docx.text.paragraph import Paragraph
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT
from zipfile import ZipFile


class Checks:
    def __init__(self):
        self.passed = 0
        self.failed = 0

    def check(self, label, actual, expected):
        if actual == expected:
            self.passed += 1
        else:
            self.failed += 1
            print(f"[FAIL] {label}")
            print(f"  Expected: {expected!r}")
            print(f"  Actual:   {actual!r}")


def load_json(path):
    return Path(path).read_text(encoding="utf-8-sig")


def expand(blocks):
    for block in blocks:
        if block["kind"] == "resolved_conditional":
            if block["outcome"] == "included":
                yield from expand(block["blocks"])
            elif block["outcome"] == "omitted":
                if block.get("blocks"):
                    raise ValueError("Nonempty omitted conditional")
            else:
                raise ValueError("Unknown conditional outcome")
        else:
            yield block


def paragraph_text(node):
    return "".join(run["text"] for run in node["runs"])


def expected_paragraphs(blocks):
    result = []

    for block in expand(blocks):
        if block["kind"] == "paragraph":
            result.append(block)
        elif block["kind"] == "spacer":
            result.extend(
                {"kind": "paragraph", "runs": []}
                for _ in range(block["count"])
            )
        else:
            raise ValueError(
                f"Unexpected paragraph block: {block['kind']}"
            )

    return result


def check_paragraph(checks, label, paragraph, expected):
    checks.check(
        label + " text",
        paragraph.text,
        paragraph_text(expected)
    )

    checks.check(
        label + " style",
        paragraph.style.name,
        expected.get("style", "Normal")
    )

    if expected.get("alignment") == "right":
        checks.check(
            label + " right alignment",
            paragraph.alignment,
            WD_ALIGN_PARAGRAPH.RIGHT
        )

    expected_tabs = expected.get("tab_stops", [])
    actual_tabs = list(paragraph.paragraph_format.tab_stops)

    checks.check(
        label + " tab count",
        len(actual_tabs),
        len(expected_tabs)
    )

    for index, (actual, target) in enumerate(
        zip(actual_tabs, expected_tabs)
    ):
        checks.check(
            f"{label} tab {index} position",
            actual.position.twips,
            target["position"]
        )
        checks.check(
            f"{label} tab {index} alignment",
            actual.alignment,
            WD_TAB_ALIGNMENT.DECIMAL
        )

    actual_bold = "".join(
        run.text for run in paragraph.runs
        if run.bold is True
    )

    expected_bold = "".join(
        run["text"] for run in expected["runs"]
        if run.get("bold") is True
    )

    checks.check(
        label + " explicit bold text",
        actual_bold,
        expected_bold
    )


def check_borders(checks, label, parent, tag, expected):
    borders = parent.find(qn("w:" + tag))

    checks.check(label + " borders present", borders is not None, True)

    if borders is None:
        return

    for edge, target in expected.items():
        element = borders.find(qn("w:" + edge))

        checks.check(
            label + " " + edge + " present",
            element is not None,
            True
        )

        if element is None:
            continue

        if isinstance(target, str):
            target = {"style": target}

        for source, attribute in (
            ("style", "val"),
            ("size", "sz"),
            ("color", "color"),
            ("space", "space"),
        ):
            if source in target:
                checks.check(
                    f"{label} {edge} {attribute}",
                    element.get(qn("w:" + attribute)),
                    str(target[source])
                )


def validate(golden, path, profile):
    checks = Checks()

    with ZipFile(path) as archive:
        checks.check("ZIP integrity", archive.testzip(), None)

    doc = Document(path)
    source = golden["sections"][0]

    checks.check("Section count", len(doc.sections), 1)
    checks.check("Table count", len(doc.tables), 1)

    section = doc.sections[0]

    for source_key, attribute in (
        ("page_width", "page_width"),
        ("page_height", "page_height"),
        ("margin_top", "top_margin"),
        ("margin_bottom", "bottom_margin"),
        ("margin_left", "left_margin"),
        ("margin_right", "right_margin"),
    ):
        checks.check(
            source_key,
            getattr(section, attribute).twips,
            source[source_key]
        )

    checks.check(
        "Header distance",
        section.header_distance.twips,
        profile["page"]["header_distance_twips"]
    )

    checks.check(
        "Footer distance",
        section.footer_distance.twips,
        profile["page"]["footer_distance_twips"]
    )

    checks.check(
        "Empty header",
        "".join(p.text for p in section.header.paragraphs),
        ""
    )

    checks.check("Header tables", len(section.header.tables), 0)

    checks.check(
        "Footer text",
        "\n".join(p.text for p in section.footer.paragraphs),
        profile["footer"]["text"]
    )

    checks.check("Footer tables", len(section.footer.tables), 0)

    blocks = list(expand(source["blocks"]))

    expected_sequence = []

    for block in blocks:
        if block["kind"] == "spacer":
            expected_sequence.extend(["p"] * block["count"])
        elif block["kind"] == "paragraph":
            expected_sequence.append("p")
        elif block["kind"] == "table":
            expected_sequence.append("tbl")
        else:
            raise ValueError("Unexpected body block")

    actual_sequence = [
        child.tag.split("}")[-1]
        for child in doc.element.body
        if child.tag != qn("w:sectPr")
    ]

    checks.check(
        "Body block sequence",
        actual_sequence,
        expected_sequence
    )

    expected_body = expected_paragraphs([
        block for block in blocks
        if block["kind"] != "table"
    ])

    checks.check(
        "Body paragraph count",
        len(doc.paragraphs),
        len(expected_body)
    )

    for index, (actual, expected) in enumerate(
        zip(doc.paragraphs, expected_body)
    ):
        check_paragraph(
            checks, f"Body paragraph {index + 1}",
            actual, expected
        )

    if len(doc.tables) != 1:
        return checks

    table = doc.tables[0]

    expected_table = next(
        block for block in blocks
        if block["kind"] == "table"
    )

    checks.check("Fixed table layout", table.autofit, False)

    checks.check(
        "Column widths",
        [col.width.twips for col in table.columns],
        expected_table["column_widths"]
    )

    checks.check(
        "Physical row count",
        len(table.rows),
        len(expected_table["rows"])
    )

    check_borders(
        checks, "Table", table._tbl.tblPr,
        "tblBorders", expected_table["default_borders"]
    )

    for ri, (row, expected_row) in enumerate(
        zip(table.rows, expected_table["rows"]), 1
    ):
        physical_cells = row._tr.tc_lst

        checks.check(
            f"Row {ri} physical cell count",
            len(physical_cells),
            len(expected_row["cells"])
        )

        for ci, (cell, target) in enumerate(
            zip(physical_cells, expected_row["cells"]), 1
        ):
            label = f"Row {ri}, cell {ci}"
            properties = cell.tcPr

            checks.check(
                label + " grid span",
                cell.grid_span,
                target.get("grid_span", 1)
            )

            width = properties.find(qn("w:tcW"))

            checks.check(
                label + " width",
                int(width.get(qn("w:w"))),
                target["width"]
            )

            checks.check(
                label + " width unit",
                width.get(qn("w:type")),
                "dxa"
            )

            check_borders(
                checks, label, properties,
                "tcBorders", target["borders"]
            )

            expected = expected_paragraphs(target["blocks"])

            if not expected:
                expected = [{"kind": "paragraph", "runs": []}]

            actual = [
                Paragraph(element, table)
                for element in cell.p_lst
            ]

            checks.check(
                label + " paragraph count",
                len(actual),
                len(expected)
            )

            for pi, (paragraph, node) in enumerate(
                zip(actual, expected), 1
            ):
                check_paragraph(
                    checks,
                    f"{label}, paragraph {pi}",
                    paragraph,
                    node
                )

    return checks


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("goldens")
    parser.add_argument("outputs")
    parser.add_argument("profile")
    args = parser.parse_args()

    profile = json.loads(load_json(args.profile))

    fixtures = sorted(
        Path(args.goldens).glob("*.golden.json")
    )

    if len(fixtures) != 5:
        raise ValueError("Expected five fixtures")

    total_passed = 0
    total_failed = 0
    documents_passed = 0

    for fixture in fixtures:
        name = fixture.name.removesuffix(".golden.json")
        path = Path(args.outputs) / (name + ".docx")

        print(f"\n--- {name} ---")

        checks = validate(
            json.loads(load_json(fixture)),
            path,
            profile
        )

        total_passed += checks.passed
        total_failed += checks.failed

        if checks.failed == 0:
            documents_passed += 1
            print("[PASS] Document validation")

        print(
            f"Checks: {checks.passed + checks.failed}, "
            f"Passed: {checks.passed}, "
            f"Failed: {checks.failed}"
        )

    print("\n===== VALIDATION SUMMARY =====")
    print(f"Documents passed: {documents_passed}/5")
    print(f"Total checks: {total_passed + total_failed}")
    print(f"Passed: {total_passed}")
    print(f"Failed: {total_failed}")

    if total_failed:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
