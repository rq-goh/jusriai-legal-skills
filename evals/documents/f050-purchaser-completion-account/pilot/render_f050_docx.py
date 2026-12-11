"""F050 purchaser completion account - draft DOCX renderer."""

import argparse
import json
from pathlib import Path

from docx import Document
from docx.shared import Pt, Twips
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT
from docx.enum.style import WD_STYLE_TYPE
from docx.oxml import OxmlElement
from docx.oxml.ns import qn


def require(condition, message):
    if not condition:
        raise ValueError(message)


def load_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))


def apply_borders(parent, tag, borders):
    element = OxmlElement("w:" + tag)

    for edge, value in borders.items():
        require(
            edge in ("top", "bottom", "left", "right",
                     "insideH", "insideV"),
            f"Unsupported border edge: {edge}"
        )

        child = OxmlElement("w:" + edge)

        if isinstance(value, str):
            child.set(qn("w:val"), value)
        else:
            for source, target in (
                ("style", "val"),
                ("size", "sz"),
                ("color", "color"),
                ("space", "space"),
            ):
                if source in value:
                    child.set(qn("w:" + target), str(value[source]))

        element.append(child)

    parent.append(element)


def configure_styles(doc, profile):
    from copy import deepcopy
    from hashlib import sha256
    from docx.opc.constants import RELATIONSHIP_TYPE as RT

    root = Path(__file__).resolve().parents[4]

    legacy_path = (
        root / "legacy" / "document-families"
        / "f050-purchaser-completion-account"
        / "docx" / "f050.docx"
    )

    if not legacy_path.is_file():
        raise FileNotFoundError(legacy_path)

    before = sha256(legacy_path.read_bytes()).hexdigest()
    legacy = Document(str(legacy_path))

    source_styles = legacy.styles.element
    target_styles = doc.styles.element

    target_styles.clear()

    for key, value in source_styles.attrib.items():
        target_styles.set(key, value)

    for child in source_styles:
        target_styles.append(deepcopy(child))

    source_theme = legacy.part.part_related_by(RT.THEME)
    target_theme = doc.part.part_related_by(RT.THEME)

    target_theme._blob = source_theme.blob

    for style_id in (
        "Normal", "Title", "Header",
        "Heading2", "Heading3", "Heading4", "Footer"
    ):
        matches = [
            style for style in doc.styles
            if style.style_id == style_id
        ]

        if len(matches) != 1:
            raise ValueError(
                "Missing or duplicate legacy style: " + style_id
            )

    after = sha256(legacy_path.read_bytes()).hexdigest()

    if before != after:
        raise ValueError("Legacy document unexpectedly changed")



def render_paragraph(paragraph, node):
    require(node["kind"] == "paragraph", "Expected paragraph")

    paragraph.style = node.get("style", "Normal")

    alignment = node.get("alignment")

    if alignment is not None:
        alignments = {
            "left": WD_ALIGN_PARAGRAPH.LEFT,
            "center": WD_ALIGN_PARAGRAPH.CENTER,
            "right": WD_ALIGN_PARAGRAPH.RIGHT,
            "justify": WD_ALIGN_PARAGRAPH.JUSTIFY,
        }
        require(alignment in alignments, "Unsupported alignment")
        paragraph.alignment = alignments[alignment]

    for tab in node.get("tab_stops", []):
        require(
            tab["alignment"] == "decimal",
            "Unsupported tab alignment"
        )
        require(
            tab.get("leader", "none") == "none",
            "Unsupported tab leader"
        )
        paragraph.paragraph_format.tab_stops.add_tab_stop(
            Twips(tab["position"]),
            WD_TAB_ALIGNMENT.DECIMAL
        )

    for item in node["runs"]:
        require(item["kind"] == "run", "Unsupported run kind")
        require(isinstance(item["text"], str), "Invalid run text")

        run = paragraph.add_run(item["text"])

        for key in ("bold", "italic", "underline"):
            if key in item:
                setattr(run, key, item[key])

    # Legacy F050 direct formatting for ordinary text.
    # Preserve assembly-controlled emphasis and alignment.
    if paragraph.style.style_id == "Normal":
        for run in paragraph.runs:
            run.font.name = "Arial"
            run.font.size = Pt(10)



def resolved_blocks(blocks):
    for node in blocks:
        if node["kind"] == "resolved_conditional":
            outcome = node["outcome"]

            if outcome == "included":
                yield from resolved_blocks(node["blocks"])
            elif outcome == "omitted":
                require(
                    not node.get("blocks"),
                    "Omitted conditional contains content"
                )
            else:
                raise ValueError(
                    f"Unsupported conditional outcome: {outcome}"
                )
        else:
            yield node


def render_cell(cell, node):
    cell.width = Twips(node["width"])

    apply_borders(
        cell._tc.get_or_add_tcPr(),
        "tcBorders",
        node["borders"]
    )

    blocks = list(resolved_blocks(node["blocks"]))

    for index, block in enumerate(blocks):
        require(
            block["kind"] == "paragraph",
            "Unsupported cell block"
        )

        paragraph = (
            cell.paragraphs[0]
            if index == 0
            else cell.add_paragraph()
        )

        render_paragraph(paragraph, block)


def render_table(doc, node, profile):
    settings = profile["table"]
    widths = node["column_widths"]

    require(
        widths == settings["column_widths_twips"],
        "Unexpected column widths"
    )
    require(
        len(node["rows"]) == settings["physical_rows"],
        "Unexpected row count"
    )
    require(node["layout"] == "fixed", "Unexpected table layout")

    table = doc.add_table(
        rows=len(node["rows"]),
        cols=len(widths)
    )

    table.autofit = False

    for column, width in zip(table.columns, widths):
        column.width = Twips(width)

    apply_borders(
        table._tbl.tblPr,
        "tblBorders",
        node["default_borders"]
    )

    for row_index, row_node in enumerate(node["rows"]):
        require(row_node["kind"] == "row", "Invalid row")

        expected_spans = (
            [2, 1]
            if row_index + 1 in settings["merged_label_rows"]
            else [1, 1, 1]
        )

        spans = [
            cell.get("grid_span", 1)
            for cell in row_node["cells"]
        ]

        require(spans == expected_spans, "Invalid row geometry")

        column_index = 0

        for cell_node in row_node["cells"]:
            require(cell_node["kind"] == "cell", "Invalid cell")

            span = cell_node.get("grid_span", 1)

            require(
                cell_node["width"] ==
                sum(widths[column_index:column_index + span]),
                "Invalid cell width"
            )

            cell = table.cell(row_index, column_index)

            if span > 1:
                cell = cell.merge(
                    table.cell(row_index, column_index + span - 1)
                )

            render_cell(cell, cell_node)
            column_index += span

    return table


def render(assembly, profile):
    require(assembly["kind"] == "document", "Invalid document")
    require(
        assembly["document_key"] == profile["document_key"],
        "Wrong document family"
    )
    require(
        assembly["base_styles"] == profile["style_profile"],
        "Wrong style profile"
    )
    require(len(assembly["sections"]) == 1, "Expected one section")

    doc = Document()
    configure_styles(doc, profile)

    source = assembly["sections"][0]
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
            f"Page geometry mismatch: {source_key}"
        )
        setattr(section, target_key, Twips(source[source_key]))

    section.header_distance = Twips(page["header_distance_twips"])
    section.footer_distance = Twips(page["footer_distance_twips"])

    require(
        source["header"]["is_empty"]
        and not source["header"]["blocks"],
        "F050 header must be empty"
    )

    footer_blocks = source["footer"]["blocks"]

    require(len(footer_blocks) == 1, "Unexpected footer structure")

    render_paragraph(section.footer.paragraphs[0], footer_blocks[0])

    require(
        section.footer.paragraphs[0].text == profile["footer"]["text"],
        "Footer text mismatch"
    )

    for block in resolved_blocks(source["blocks"]):
        kind = block["kind"]

        if kind == "paragraph":
            render_paragraph(doc.add_paragraph(), block)

        elif kind == "spacer":
            for _ in range(block["count"]):
                doc.add_paragraph()

        elif kind == "table":
            render_table(doc, block, profile)

        else:
            raise ValueError(f"Unsupported body block: {kind}")

    require(
        len(doc.tables) == profile["table"]["count"],
        "Unexpected table count"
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
            Path(__file__).with_name("layout-profile.f050.json")
        )
    )

    args = parser.parse_args()
    output = Path(args.output)

    require(
        output.suffix.lower() == ".docx",
        "Output must be DOCX"
    )
    require(not output.exists(), "Output already exists")

    document = render(
        load_json(args.assembly),
        load_json(args.profile)
    )

    output.parent.mkdir(parents=True, exist_ok=True)

    with output.open("xb") as stream:
        document.save(stream)

    print(f"[PASS] DOCX generated: {output}")


if __name__ == "__main__":
    main()
