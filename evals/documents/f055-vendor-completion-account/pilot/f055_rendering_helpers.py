"""Reusable rendering helpers for F055.

Extracted from the existing F050 renderer.
Document-specific orchestration is implemented separately.
No financial calculation or condition evaluation.
"""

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
