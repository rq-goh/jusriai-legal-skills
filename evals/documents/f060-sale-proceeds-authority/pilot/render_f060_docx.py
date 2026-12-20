"""F060 deterministic assembly-to-DOCX renderer.

Consumes resolved assembly only.
Does not extract facts, calculate values or read canonical matter.
"""

import argparse
import json
from pathlib import Path

from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Pt, Twips, RGBColor


BLOCK_ORDER = """
H-01 H-02 Z-01 L-01 Z-02 L-03 L-04 Z-03 L-06
Z-04 L-08 Z-05 S-01 S-02 Z-06 B-01 Z-07 B-02
Z-08 P-01 Z-09 P-02 Z-10 P-03 Z-11 B-03 Z-12
B-04 Z-13 P-04 Z-14 B-05 Z-15 P-05 Z-16 B-06
Z-17 X-01
""".split()

BLOCK_ORDER = ["F060-" + item for item in BLOCK_ORDER]

PAYMENT_BLANKS = {
    "F060-P-01": ("Name of Bank: ", 57),
    "F060-P-02": ("Name of Account Holder: ", 48),
    "F060-P-03": ("Bank Account No: ", 54),
    "F060-P-04": ("Name on Cheque: ", 53),
    "F060-P-05": ("Name of Person Collecting Cheque: ", 40),
}

FOOTER_TEXT = (
    "F060 \u2013 Letter of Authority to Vendors Solicitors "
    "(regarding payment of sale proceeds)"
)

BANNER_IDS = {"F060-H-01", "F060-H-02"}

ALIGNMENTS = {
    "left": WD_ALIGN_PARAGRAPH.LEFT,
    "center": WD_ALIGN_PARAGRAPH.CENTER,
    "right": WD_ALIGN_PARAGRAPH.RIGHT,
    "justify": WD_ALIGN_PARAGRAPH.JUSTIFY,
}

ALLOWED_FIELDS = {
    "vendors.names_joined",
    "vendors.entries",
    "vendors.entries[0].address",
    "vendors.entries[].name",
    "solicitors.vendor.firm",
    "solicitors.vendor.address",
    "solicitors.vendor.contact_name",
    "property.address",
    "completion.scheduled_date",
}


def require(condition, message):
    if not condition:
        raise ValueError("F060_RENDER_ERROR: " + message)


def read_json(path):
    return json.loads(
        Path(path).read_text(encoding="utf-8-sig")
    )


def block_id(node):
    return node["trace"]["spec_block_id"]


def validate_trace_tree(node):
    if isinstance(node, list):
        for item in node:
            validate_trace_tree(item)

    elif isinstance(node, dict):
        if "trace" in node:
            trace = node["trace"]

            require(
                trace["document_id"] == "F060",
                "Non-F060 document trace"
            )

            require(
                set(trace["canonical_fields"]) <= ALLOWED_FIELDS,
                "Unexpected canonical field"
            )

            require(
                set(trace["calculation_ids"]) <= {"CALC-024"},
                "Unexpected calculation provenance"
            )

        for value in node.values():
            validate_trace_tree(value)


def validate_blank(node):
    bid = block_id(node)

    allowed_keys = {
        "kind", "trace", "order", "label",
        "blank_style", "length",
        "prohibited_to_populate",
        "prohibited_sources", "reason"
    }

    require(
        set(node) <= allowed_keys,
        "Unexpected manual blank property: " + bid
    )

    require(
        not node["trace"]["canonical_fields"],
        "Manual blank has canonical field binding: " + bid
    )

    if bid == "F060-L-01":
        require(node["label"] == "Date: ", "Invalid date label")
        require(
            node["blank_style"] == "open_space",
            "Invalid date blank style"
        )
        require(
            node["prohibited_to_populate"] is False,
            "Invalid date blank flag"
        )
        require("length" not in node, "Unexpected date blank length")
        return

    require(bid in PAYMENT_BLANKS, "Unknown manual blank")

    label, length = PAYMENT_BLANKS[bid]

    require(node["label"] == label, "Payment label changed")
    require(node["length"] == length, "Payment blank length changed")
    require(
        node["blank_style"] == "underscore_run",
        "Invalid payment blank style"
    )
    require(
        node["prohibited_to_populate"] is True,
        "Payment protection missing"
    )


def paragraph_text(node):
    return "".join(run["text"] for run in node["runs"])


def validate_assembly(data):
    require(data["kind"] == "document", "Invalid document root")
    require(
        data["document_key"] == "sale-proceeds-authority",
        "Wrong document key"
    )
    require(
        data["base_styles"] == "legacy-f060-v1",
        "Wrong style profile"
    )
    require(
        data["spec_version"] == "1.0.0",
        "Unsupported specification version"
    )
    require(len(data["sections"]) == 1, "Expected one section")

    validate_trace_tree(data)

    section = data["sections"][0]

    require("header" not in section, "Header is prohibited")

    expected_dimensions = {
        "page_width": 11909,
        "page_height": 16834,
        "margin_top": 1440,
        "margin_bottom": 1440,
        "margin_left": 1728,
        "margin_right": 1728,
    }

    for key, value in expected_dimensions.items():
        require(section[key] == value, "Invalid section " + key)

    blocks = section["blocks"]

    require(
        [block_id(b) for b in blocks] == BLOCK_ORDER,
        "Top-level block order mismatch"
    )

    for index, block in enumerate(blocks):
        require(block["order"] == index, "Invalid block order")

        bid = block_id(block)
        kind = block["kind"]

        if bid.startswith("F060-Z-"):
            require(kind == "spacer", "Invalid spacer kind")
            expected = 2 if bid in {
                "F060-Z-01", "F060-Z-16"
            } else 1
            require(block["count"] == expected, "Invalid spacer count")

        elif bid in PAYMENT_BLANKS or bid == "F060-L-01":
            require(kind == "manual_blank", "Invalid blank kind")
            validate_blank(block)

        elif bid == "F060-X-01":
            require(kind == "resolved_repeat", "Invalid repeat")
            require(
                block["collection_source"] == "vendors.entries",
                "Invalid repeat collection"
            )
            require(bool(block["iterations"]), "Empty signature repeat")

            for i, iteration in enumerate(block["iterations"]):
                require(iteration["index"] == i, "Signer order mismatch")
                require(len(iteration["blocks"]) == 1, "Invalid iteration")

                sig = iteration["blocks"][0]

                require(sig["kind"] == "signature_block", "Invalid signature")
                require(sig["signer_index"] == i, "Invalid signer index")
                require(sig["signer_role"] == "vendor", "Invalid signer role")
                require(sig["form"] == "paragraphs", "Invalid signature form")
                require(sig["signing_space_lines"] == 3, "Invalid signing space")
                require(sig["signature_rule"] is False, "Signature rule prohibited")
                require(len(sig["blocks"]) == 1, "Unexpected signature content")
                require(
                    sig["blocks"][0]["kind"] == "paragraph",
                    "Invalid signer paragraph"
                )

        else:
            require(kind == "paragraph", "Invalid paragraph kind")

    footer = section["footer"]

    require(len(footer["blocks"]) == 1, "Invalid footer count")
    require(
        paragraph_text(footer["blocks"][0]) == FOOTER_TEXT,
        "Footer wording mismatch"
    )

    or_block = blocks[25]

    require(paragraph_text(or_block) == "OR", "OR separator missing")
    require(or_block["style"] == "Heading2", "Invalid OR style")

    return section


def set_font(font, name, size):
    font.name = name
    font.size = Pt(size)


def configure_styles(doc, profile):
    normal = doc.styles["Normal"]
    config = profile["normal"]

    set_font(normal.font, config["font"], config["size_pt"])

    pf = normal.paragraph_format
    pf.space_before = Pt(config["space_before_pt"])
    pf.space_after = Pt(config["space_after_pt"])
    pf.line_spacing = config["line_spacing"]

    heading = doc.styles["Heading 2"]
    config = profile["heading2"]

    set_font(heading.font, config["font"], config["size_pt"])
    heading.font.bold = config["bold"]
    heading.font.italic = False
    heading.font.color.rgb = RGBColor(0, 0, 0)

    pf = heading.paragraph_format
    pf.alignment = ALIGNMENTS[config["alignment"]]
    pf.space_before = Pt(0)
    pf.space_after = Pt(0)
    pf.line_spacing = 1.0
    pf.keep_with_next = False

    footer = doc.styles["Footer"]
    config = profile["footer"]

    set_font(footer.font, config["font"], config["size_pt"])
    footer.font.color.rgb = RGBColor.from_string(config["color"])
    footer.paragraph_format.space_before = Pt(0)
    footer.paragraph_format.space_after = Pt(0)


def configure_section(section, source, profile):
    section.page_width = Twips(source["page_width"])
    section.page_height = Twips(source["page_height"])
    section.top_margin = Twips(source["margin_top"])
    section.bottom_margin = Twips(source["margin_bottom"])
    section.left_margin = Twips(source["margin_left"])
    section.right_margin = Twips(source["margin_right"])

    page = profile["page"]

    section.header_distance = Twips(page["header_distance_twips"])
    section.footer_distance = Twips(page["footer_distance_twips"])


def apply_borders(paragraph, borders):
    properties = paragraph._p.get_or_add_pPr()
    border_node = OxmlElement("w:pBdr")

    for edge in ("top", "left", "bottom", "right", "between"):
        if edge not in borders:
            continue

        spec = borders[edge]
        item = OxmlElement("w:" + edge)

        for key, value in {
            "val": spec["style"],
            "sz": spec["size"],
            "space": spec["space"],
            "color": spec["color"],
        }.items():
            item.set(qn("w:" + key), str(value))

        border_node.append(item)

    properties.append(border_node)


def add_empty_paragraph(container, profile):
    paragraph = container.add_paragraph(style="Normal")
    run = paragraph.add_run("")
    body = profile["body"]
    set_font(run.font, body["font"], body["size_pt"])

    return paragraph


def render_paragraph(container, node, profile, existing=None):
    require(node["kind"] == "paragraph", "Expected paragraph")

    style = node.get("style", "Normal")

    styles = {
        "Normal": "Normal",
        "Heading2": "Heading 2",
        "Footer": "Footer",
    }

    require(style in styles, "Unsupported paragraph style")

    paragraph = existing

    if paragraph is None:
        paragraph = container.add_paragraph(style=styles[style])
    else:
        paragraph.style = styles[style]

    if "alignment" in node:
        require(node["alignment"] in ALIGNMENTS, "Unsupported alignment")
        paragraph.alignment = ALIGNMENTS[node["alignment"]]

    if "borders" in node:
        apply_borders(paragraph, node["borders"])

    bid = block_id(node)

    if bid in BANNER_IDS:
        font = profile["banner"]
    elif style == "Footer":
        font = profile["footer"]
    elif style == "Heading2":
        font = profile["heading2"]
    else:
        font = profile["body"]

    for index, source_run in enumerate(node["runs"]):
        require(source_run["kind"] == "run", "Unsupported run kind")
        require(source_run["order"] == index, "Invalid run order")
        require(isinstance(source_run["text"], str), "Invalid run text")

        run = paragraph.add_run(source_run["text"])
        set_font(run.font, font["font"], font["size_pt"])

        if "bold" in source_run:
            run.bold = source_run["bold"]

    return paragraph


def render_block(container, node, profile):
    kind = node["kind"]

    if kind == "paragraph":
        render_paragraph(container, node, profile)

    elif kind == "spacer":
        for _ in range(node["count"]):
            add_empty_paragraph(container, profile)

    elif kind == "manual_blank":
        validate_blank(node)

        text = node["label"]

        if node["blank_style"] == "underscore_run":
            text += "_" * node["length"]

        paragraph = container.add_paragraph(style="Normal")
        run = paragraph.add_run(text)

        body = profile["body"]
        set_font(run.font, body["font"], body["size_pt"])

    elif kind == "resolved_repeat":
        for iteration in node["iterations"]:
            for child in iteration["blocks"]:
                render_block(container, child, profile)

    elif kind == "signature_block":
        require(node["signature_rule"] is False, "Signature rule prohibited")

        for _ in range(node["signing_space_lines"]):
            paragraph = add_empty_paragraph(container, profile)
            paragraph.paragraph_format.keep_with_next = True

        for child in node["blocks"]:
            render_block(container, child, profile)

    else:
        raise ValueError("Unsupported F060 node: " + kind)


def render(assembly_path, output_path, profile_path):
    data = read_json(assembly_path)
    profile = read_json(profile_path)

    require(profile["document_id"] == "F060", "Wrong layout profile")
    require(profile["base_styles"] == data["base_styles"], "Style mismatch")

    source_section = validate_assembly(data)

    output = Path(output_path)

    require(output.suffix.lower() == ".docx", "Output must be DOCX")
    require(not output.exists(), "Output already exists")

    doc = Document()

    configure_styles(doc, profile)
    configure_section(doc.sections[0], source_section, profile)

    doc.core_properties.title = data["title"]
    doc.core_properties.author = ""
    doc.core_properties.subject = ""
    doc.core_properties.comments = ""
    doc.core_properties.keywords = ""
    doc.core_properties.last_modified_by = ""

    for block in source_section["blocks"]:
        render_block(doc, block, profile)

    footer = doc.sections[0].footer

    render_paragraph(
        footer,
        source_section["footer"]["blocks"][0],
        profile,
        existing=footer.paragraphs[0]
    )

    output.parent.mkdir(parents=True, exist_ok=True)

    with output.open("xb") as stream:
        doc.save(stream)

    print("F060 DOCX GENERATED:", output.resolve())


def main():
    parser = argparse.ArgumentParser()

    parser.add_argument("--assembly", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument(
        "--profile",
        default=str(
            Path(__file__).with_name("layout-profile.f060.json")
        )
    )

    args = parser.parse_args()

    render(args.assembly, args.output, args.profile)


if __name__ == "__main__":
    main()