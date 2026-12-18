"""F055 Completion Account to Vendor Client renderer.

Consumes validated assembly content.
Does not calculate amounts or evaluate conditions.
"""

import argparse
import sys
from copy import deepcopy
from hashlib import sha256
from pathlib import Path

sys.dont_write_bytecode = True

from docx import Document
from docx.shared import Twips
from docx.opc.constants import RELATIONSHIP_TYPE as RT

from f055_rendering_helpers import (
    require,
    load_json,
    render_paragraph,
    resolved_blocks,
    render_table,
)


def configure_styles(doc, profile, legacy_path=None):
    require(
        profile["style_profile"] == "legacy-f055-v1",
        "Invalid F055 style profile"
    )

    if legacy_path is None:
        legacy_path = Path(
            r"C:\\Projects\\jusriai-legal-skills"
        ) / (
            "legacy/document-families/"
            "f055-vendor-completion-account/docx/f055.docx"
        )

    legacy_path = Path(legacy_path)

    if not legacy_path.is_file():
        raise FileNotFoundError(legacy_path)

    before = sha256(legacy_path.read_bytes()).hexdigest()

    legacy = Document(str(legacy_path))

    source_styles = legacy.styles.element
    target_styles = doc.styles.element

    # Preserve the complete legacy styles XML root.
    # Namespace declarations are not ordinary XML attributes.
    source_part = legacy.part.part_related_by(RT.STYLES)
    target_part = doc.part.part_related_by(RT.STYLES)
    target_part._element = deepcopy(source_part.element)
    target_styles = target_part.element

    # Reject undeclared markup-compatibility prefixes.
    require(
        target_styles.nsmap == source_part.element.nsmap,
        "Legacy styles namespace preservation failed"
    )
    mc_namespace = (
        "http://schemas.openxmlformats.org/"
        "markup-compatibility/2006"
    )
    ignorable = target_styles.get(
        "{" + mc_namespace + "}Ignorable", ""
    ).split()
    missing_prefixes = [
        prefix for prefix in ignorable
        if prefix not in target_styles.nsmap
    ]
    require(
        not missing_prefixes,
        "Undeclared styles namespace prefixes: "
        + repr(missing_prefixes)
    )

    source_theme = legacy.part.part_related_by(RT.THEME)
    target_theme = doc.part.part_related_by(RT.THEME)

    target_theme._blob = source_theme.blob

    for style_id in (
        "Normal", "Title", "Header", "Heading2", "Footer"
    ):
        matches = [
            style for style in doc.styles
            if style.style_id == style_id
        ]

        require(
            len(matches) == 1,
            "Missing or duplicate legacy style: " + style_id
        )

    after = sha256(legacy_path.read_bytes()).hexdigest()

    require(
        before == after,
        "Legacy document unexpectedly changed"
    )


def validate_table_contract(node, profile):
    settings = profile["table"]

    require(
        len(node["rows"]) == 20,
        "F055 requires 20 physical rows"
    )

    expected = {
        (item["row"], item["column"], item["edge"])
        for item in settings["visible_cell_borders"]
    }

    require(
        expected == {
            (12, 3, "bottom"),
            (13, 2, "right"),
            (14, 3, "top"),
            (19, 3, "bottom"),
            (20, 1, "right"),
        },
        "Invalid F055 border profile"
    )

    actual = set()

    for row_index, row in enumerate(node["rows"], 1):
        column = 1

        for cell in row["cells"]:
            borders = cell["borders"]

            require(
                set(borders) == {
                    "top", "bottom", "left", "right"
                },
                "Incomplete cell border definition"
            )

            for edge, value in borders.items():
                if value == "nil":
                    continue

                require(
                    isinstance(value, dict),
                    "Invalid visible border"
                )

                require(
                    value.get("style") == "single"
                    and value.get("size") == 4
                    and value.get("space") == 0
                    and value.get("color") == "auto",
                    "Invalid visible border formatting"
                )

                actual.add((row_index, column, edge))

            column += cell.get("grid_span", 1)

        require(column == 4, "Invalid row grid coverage")

    require(actual == expected, "F055 border mismatch")


def render(assembly, profile, legacy_path=None):
    require(
        assembly["kind"] == "document",
        "Invalid document"
    )

    require(
        assembly["document_key"]
        == profile["document_key"]
        == "completion-account-vendor",
        "Wrong document family"
    )

    require(
        assembly["base_styles"]
        == profile["style_profile"]
        == "legacy-f055-v1",
        "Wrong style profile"
    )

    require(
        len(assembly["sections"]) == 1,
        "Expected one section"
    )

    require(
        profile["header"]["present"] is False,
        "F055 must not have a header"
    )

    require(
        profile["rendering"]["recalculate_amounts"] is False
        and profile["rendering"]["reevaluate_conditions"] is False,
        "Business logic prohibited in renderer"
    )

    source = assembly["sections"][0]

    require(
        "header" not in source,
        "F055 assembly must not contain a header"
    )

    blocks = list(resolved_blocks(source["blocks"]))

    require(
        [block["kind"] for block in blocks] == [
            "paragraph",
            "paragraph",
            "paragraph",
            "spacer",
            "table",
            "spacer",
            "paragraph",
        ],
        "Unexpected F055 body structure"
    )

    validate_table_contract(blocks[4], profile)

    doc = Document()

    configure_styles(doc, profile, legacy_path)

    section = doc.sections[0]
    page = profile["page"]

    for source_key, target_key, profile_key in (
        ("page_width", "page_width", "width_twips"),
        ("page_height", "page_height", "height_twips"),
        ("margin_top", "top_margin", "margin_top_twips"),
        ("margin_bottom", "bottom_margin", "margin_bottom_twips"),
        ("margin_left", "left_margin", "margin_left_twips"),
        ("margin_right", "right_margin", "margin_right_twips"),
    ):
        require(
            source[source_key] == page[profile_key],
            "Page geometry mismatch: " + source_key
        )

        setattr(
            section,
            target_key,
            Twips(source[source_key])
        )

    section.header_distance = Twips(
        page["header_distance_twips"]
    )

    section.footer_distance = Twips(
        page["footer_distance_twips"]
    )

    footer_blocks = source["footer"]["blocks"]

    require(
        len(footer_blocks) == 1,
        "Unexpected footer structure"
    )

    render_paragraph(
        section.footer.paragraphs[0],
        footer_blocks[0]
    )

    require(
        section.footer.paragraphs[0].text
        == profile["footer"]["text"],
        "Footer text mismatch"
    )

    for block in blocks:
        kind = block["kind"]

        if kind == "paragraph":
            render_paragraph(doc.add_paragraph(), block)

        elif kind == "spacer":
            require(
                block["count"] == 1,
                "Unexpected spacer count"
            )

            doc.add_paragraph()

        elif kind == "table":
            render_table(doc, block, profile)

        else:
            raise ValueError(
                "Unsupported body block: " + kind
            )

    require(
        len(doc.tables) == profile["table"]["count"] == 1,
        "Unexpected table count"
    )

    require(
        len(doc.tables[0].rows) == 20,
        "Rendered physical row count mismatch"
    )

    require(
        len(doc.paragraphs) == 6,
        "Unexpected body paragraph count"
    )

    require(
        not any(
            rel.reltype == RT.HEADER
            for rel in doc.part.rels.values()
        ),
        "Unexpected header relationship"
    )

    doc.core_properties.title = assembly["title"]

    return doc


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("assembly")
    parser.add_argument("output")

    parser.add_argument(
        "--profile",
        default=str(
            Path(__file__).with_name(
                "layout-profile.f055.json"
            )
        )
    )

    parser.add_argument(
        "--legacy",
        default=None,
        help="Optional explicit F055 legacy style source"
    )

    args = parser.parse_args()

    output = Path(args.output)

    require(
        output.suffix.lower() == ".docx",
        "Output must be DOCX"
    )

    require(
        not output.exists(),
        "Output already exists"
    )

    document = render(
        load_json(args.assembly),
        load_json(args.profile),
        args.legacy
    )

    output.parent.mkdir(parents=True, exist_ok=True)

    with output.open("xb") as stream:
        document.save(stream)

    print("[PASS] DOCX generated:", output)


if __name__ == "__main__":
    main()
