#!/usr/bin/env python3
"""
F010 renderer adapter: renderer-contract JSON -> DOCX (python-docx + targeted OOXML).

Input : renderer-contract JSON emitted by Emit-RendererContract (build-f010-pilot.ps1).
Base  : the ORIGINAL template legacy/document-families/f010-option-to-purchase/docx/f010.docx.
        It is read only. Its package (styles, theme, settings, footer part, A4 section and
        margins) is kept; its body is replaced by the contract content. No wording comes from
        the template: the contract is the sole source of text.

Fail-fast rules (renderer-contract.md section 5): unknown node kinds, unevaluated predicates,
missing required styles, unknown numbering instances, partially specified cell borders and
inconsistent column geometry all raise an error instead of degrading the output.

Known, explicit choices (see the pilot report):
  * Text runs carry Arial 10 pt direct formatting. The source template's effective run
    formatting is Arial, sz=20 for every text paragraph (survey of f010.docx runs). The renderer
    contract does not carry font properties.
  * Numbering tab positions are taken from builder-contract.md section 6 (709 / 927 / 1444),
    because the renderer contract omits them.
  * Open-space manual blanks carry no authored width in the contract. The execution day and
    month widths come from f010-block-manifest.json (authored_space_count). Other open blanks
    use the widths in OPEN_SPACE_WIDTHS below, which is a layout choice, not legal wording.

Usage:
  python render_f010_docx.py --contract X.renderer-contract.json --template T.docx --out OUT.docx
"""

import argparse
import json
import os
import re
import sys
from xml.sax.saxutils import escape, quoteattr

from docx import Document
from docx.oxml import parse_xml
from docx.oxml.ns import nsdecls, qn

W_NS = nsdecls("w")

# Tab positions of list levels. Source: builder-contract.md section 6 (legacy numId 30 / 32).
NUMBER_TAB = {
    ("F010-NDEF-MAIN", 0): 709,
    ("F010-NDEF-MAIN", 1): 927,
    ("F010-NDEF-GST", 0): 1444,
}

# Open-space blank widths (characters). Execution day/month come from the block manifest.
# Acceptance day/month reuse the execution widths; year and identity widths are layout choices.
OPEN_SPACE_WIDTHS = {
    "manual execution day": 15,        # manifest F010-X-01 execution_day authored_space_count
    "manual execution month": 17,      # manifest F010-X-01 execution_month authored_space_count
    "manual acceptance day": 15,       # layout choice, matches execution day
    "manual acceptance month": 17,     # layout choice, matches execution month
    "manual acceptance year": 12,      # layout choice (no authored width in source)
    "identity value remains manual": 14,  # layout choice (no authored width in source)
}

FONT_RFONTS = '<w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial"/>'
FONT_SIZE = '<w:sz w:val="20"/><w:szCs w:val="20"/>'
FONT_XML = FONT_RFONTS + FONT_SIZE
ALIGN = {"left": "left", "right": "right", "center": "center", "justify": "both"}
NUM_FMT = {"decimal": "decimal", "lower_letter": "lowerLetter", "upper_letter": "upperLetter",
           "lower_roman": "lowerRoman", "bullet": "bullet"}


class RenderError(Exception):
    pass


def t(x):
    return escape(str(x))


def border_xml(tag, b, allow_space=True):
    if b == "nil":
        return f'<w:{tag} w:val="nil"/>'
    if not isinstance(b, dict):
        raise RenderError(f"border must be 'nil' or an object, got {b!r}")
    style = b.get("style", "single")
    size = int(b.get("size", 4))
    color = b.get("color", "auto")
    space = f' w:space="{int(b["space"])}"' if allow_space and "space" in b else ""
    return f'<w:{tag} w:val="{t(style)}" w:sz="{size}"{space} w:color="{t(color)}"/>'


class Renderer:
    def __init__(self, contract, doc, profile=None):
        self.c = contract
        self.doc = doc
        self.profile = profile or {}
        self.occ = {}
        self._last_blank_after = 0
        self.style_ids = {s.style_id for s in doc.styles}
        self.num_ids = {}
        self.blank_log = []
        self.counts = {"paragraph": 0, "table": 0, "signature_block": 0, "page_break": 0,
                       "spacer": 0, "inline_manual_blank": 0, "run": 0}

    # ---- numbering -------------------------------------------------------------
    def install_numbering(self):
        numbering = self.doc.part.numbering_part.element
        abs_ids = [int(x.get(qn("w:abstractNumId"))) for x in numbering.findall(qn("w:abstractNum"))]
        num_ids = [int(x.get(qn("w:numId"))) for x in numbering.findall(qn("w:num"))]
        next_abs = max(abs_ids + [0]) + 1
        next_num = max(num_ids + [0]) + 1
        def_to_abs = {}
        first_num = numbering.find(qn("w:num"))
        for d in self.c.get("numbering_definitions", []):
            did = d["definition_id"]
            levels = []
            for lv in d["levels"]:
                lvl = lv["level"]
                key = (did, lvl)
                if key not in NUMBER_TAB:
                    raise RenderError(f"no tab position declared for numbering level {key}")
                if lv["format"] not in NUM_FMT:
                    raise RenderError(f"unsupported numbering format {lv['format']}")
                levels.append(
                    f'<w:lvl w:ilvl="{lvl}"><w:start w:val="{lv["start_at"]}"/>'
                    f'<w:numFmt w:val="{NUM_FMT[lv["format"]]}"/>'
                    f'<w:lvlText w:val={quoteattr(lv["text_pattern"])}/>'
                    f'<w:lvlJc w:val="{ALIGN[lv["alignment"]]}"/>'
                    f'<w:pPr><w:tabs><w:tab w:val="num" w:pos="{NUMBER_TAB[key]}"/></w:tabs>'
                    f'<w:ind w:left="{lv["indent"]}" w:hanging="{lv["hanging_indent"]}"/></w:pPr>'
                    f'<w:rPr>{FONT_XML}</w:rPr></w:lvl>'
                )
            multi = "multilevel" if len(levels) > 1 else "singleLevel"
            xml = (f'<w:abstractNum {W_NS} w:abstractNumId="{next_abs}">'
                   f'<w:multiLevelType w:val="{multi}"/>' + "".join(levels) + "</w:abstractNum>")
            el = parse_xml(xml)
            if first_num is not None:
                first_num.addprevious(el)
            else:
                numbering.append(el)
            def_to_abs[did] = next_abs
            next_abs += 1
        for inst in self.c.get("numbering_instances", []):
            iid = inst["instance_id"]
            if inst["definition_id"] not in def_to_abs:
                raise RenderError(f"instance {iid} names undeclared definition {inst['definition_id']}")
            overrides = "".join(
                f'<w:lvlOverride w:ilvl="{o["level"]}"><w:startOverride w:val="{o["start_at"]}"/></w:lvlOverride>'
                for o in inst.get("level_overrides", []))
            xml = (f'<w:num {W_NS} w:numId="{next_num}"><w:abstractNumId w:val="{def_to_abs[inst["definition_id"]]}"/>'
                   + overrides + "</w:num>")
            numbering.append(parse_xml(xml))
            self.num_ids[iid] = next_num
            next_num += 1

    # ---- runs and paragraphs ---------------------------------------------------
    def run_xml(self, r):
        self.counts["run"] += 1
        # CT_RPr child order: rFonts, b, i, sz, szCs, u (schema order matters to Word).
        props = FONT_RFONTS
        if r.get("bold"):
            props += "<w:b/>"
        if r.get("italic"):
            props += "<w:i/>"
        props += FONT_SIZE
        if r.get("underline"):
            props += '<w:u w:val="single"/>'
        pre = ""
        if r.get("break_before") == "page":
            pre += '<w:br w:type="page"/>'
        elif r.get("break_before") == "line":
            pre += "<w:br/>"
        if r.get("tab_before"):
            pre += "<w:tab/>"
        body = []
        for i, piece in enumerate(str(r["text"]).split("\n")):
            if i:
                body.append("<w:br/>")
            for j, sub in enumerate(piece.split("\t")):
                if j:
                    body.append("<w:tab/>")
                if sub:
                    body.append(f'<w:t xml:space="preserve">{t(sub)}</w:t>')
        return f'<w:r {W_NS}><w:rPr>{props}</w:rPr>{pre}{"".join(body)}</w:r>'

    def blank_xml(self, b, block_id, reason):
        self.counts["inline_manual_blank"] += 1
        if b.get("prohibited_to_populate") is not True:
            raise RenderError(f"manual blank in {block_id} is not marked prohibited_to_populate")
        style = b["blank_style"]
        if style == "underscore_run":
            if "length" not in b:
                raise RenderError(f"underscore blank in {block_id} has no authored length")
            text = "_" * int(b["length"])
        elif style == "open_space":
            width = OPEN_SPACE_WIDTHS.get(reason or "")
            if width is None:
                raise RenderError(f"open-space blank in {block_id} has unknown reason {reason!r}")
            self.blank_log.append({"block": block_id, "reason": reason, "width": width})
            text = " " * width
        elif style == "none":
            return ""
        else:
            raise RenderError(f"unknown blank_style {style}")
        return f'<w:r {W_NS}><w:rPr>{FONT_XML}</w:rPr><w:t xml:space="preserve">{t(text)}</w:t></w:r>'

    def overlay_for(self, p):
        """Layout overlay for a contract paragraph: block-level entry, then occurrence entry 'ID#n'."""
        bid = p.get("id")
        if not bid:
            return {}
        n = self.occ.get(bid, 0)
        self.occ[bid] = n + 1
        paras = self.profile.get("paragraphs", {})
        ov = dict(paras.get(bid, {}))
        ov.update(paras.get(f"{bid}#{n}", {}))
        return ov

    def split_emphasis(self, text):
        """Return [(segment, bold, underline)] from profile phrases and regexes. Wording is unchanged."""
        spans = []
        for phrase in self.profile.get("bold_underline_phrases", []):
            for m in re.finditer(re.escape(phrase), text):
                spans.append((m.start(), m.end(), True, True))
        for phrase in self.profile.get("bold_phrases", []):
            for m in re.finditer(re.escape(phrase), text):
                spans.append((m.start(), m.end(), True, False))
        for rx in self.profile.get("bold_regex", []):
            for m in re.finditer(rx, text):
                spans.append((m.start(), m.end(), True, False))
        spans.sort(key=lambda x: (x[0], -(x[1] - x[0])))
        chosen = []
        pos = 0
        for a, b, bo, un in spans:
            if a >= pos:
                chosen.append((a, b, bo, un))
                pos = b
        out = []
        cur = 0
        for a, b, bo, un in chosen:
            if a > cur:
                out.append((text[cur:a], False, False))
            out.append((text[a:b], bo, un))
            cur = b
        if cur < len(text):
            out.append((text[cur:], False, False))
        return [seg for seg in out if seg[0]]

    MERGE_KEYS = ("bold", "italic", "underline", "source", "preserve_verbatim")

    def merge_runs(self, runs):
        """Join adjacent plain runs with identical formatting so emphasis can match across split runs.
        Text is concatenated verbatim; runs with breaks or tabs are never merged."""
        out = []
        for item in runs:
            if (item.get("kind") == "run" and out and out[-1].get("kind") == "run"
                    and not item.get("break_before") and not item.get("tab_before")
                    and not out[-1].get("break_before") and not out[-1].get("tab_before")
                    and all(out[-1].get(k) == item.get(k) for k in self.MERGE_KEYS)):
                out[-1] = dict(out[-1], text=out[-1]["text"] + item["text"])
            else:
                out.append(dict(item))
        return out

    def paragraph_xml(self, p):
        self.counts["paragraph"] += 1
        ov = self.overlay_for(p)
        self._last_blank_after = int(ov.get("blank_after", 0))
        ppr = []
        style = ov.get("style") or p.get("style") or "Normal"
        if style not in self.style_ids:
            raise RenderError(f"required style '{style}' is missing from the base styles")
        ppr.append(f'<w:pStyle w:val="{style}"/>')
        if p.get("keep_with_next"):
            ppr.append("<w:keepNext/>")
        if p.get("keep_together"):
            ppr.append("<w:keepLines/>")
        if ov.get("page_break_before"):
            ppr.append("<w:pageBreakBefore/>")
        numbering = ov.get("numbering") or p.get("numbering")
        if numbering:
            inst = numbering["instance_id"] if "instance_id" in numbering else numbering["instance"]
            level = int(numbering["level"])
            if inst not in self.num_ids:
                raise RenderError(f"numbering_ref names undeclared instance {inst}")
            ppr.append(f'<w:numPr><w:ilvl w:val="{level}"/><w:numId w:val="{self.num_ids[inst]}"/></w:numPr>')
        if "borders" in p:
            bd = p["borders"]
            inner = "".join(border_xml(e, bd[e]) for e in ("top", "left", "bottom", "right") if e in bd)
            if inner:
                ppr.append(f"<w:pBdr>{inner}</w:pBdr>")
        if p.get("tab_stops"):
            tabs = "".join(
                f'<w:tab w:val="{ts["alignment"]}" w:leader="{ts.get("leader", "none")}" w:pos="{int(ts["position"])}"/>'
                for ts in p["tab_stops"])
            ppr.append(f"<w:tabs>{tabs}</w:tabs>")
        sp = ""
        if "space_before" in p:
            sp += f' w:before="{int(p["space_before"])}"'
        if "space_after" in p:
            sp += f' w:after="{int(p["space_after"])}"'
        if "line" in ov:
            sp += f' w:line="{int(ov["line"])}" w:lineRule="auto"'
        if sp:
            ppr.append(f"<w:spacing{sp}/>")
        ind = ""
        if "indent_left" in p:
            ind += f' w:left="{int(p["indent_left"])}"'
        if "indent_right" in p:
            ind += f' w:right="{int(p["indent_right"])}"'
        if "indent_left" in ov:
            ind += f' w:left="{int(ov["indent_left"])}"'
        if "indent_hanging" in ov:
            ind += f' w:hanging="{int(ov["indent_hanging"])}"'
        fl = p.get("indent_first_line")
        if fl is not None:
            fl = int(fl)
            ind += f' w:firstLine="{fl}"' if fl >= 0 else f' w:hanging="{-fl}"'
        if ind:
            ppr.append(f"<w:ind{ind}/>")
        jc = p.get("alignment")
        if jc is None and style not in self.profile.get("no_default_alignment_styles", []):
            jc = self.profile.get("default_alignment")
        if jc:
            ppr.append(f'<w:jc w:val="{ALIGN[jc]}"/>')
        ppr.append(f"<w:rPr>{FONT_XML}</w:rPr>")
        block_bold = bool(ov.get("bold"))
        block_ul = bool(ov.get("underline"))
        runs = []
        for item in self.merge_runs(p.get("runs", [])):
            k = item.get("kind")
            if k == "run":
                for seg, bo, un in self.split_emphasis(str(item["text"])):
                    rr = dict(item)
                    rr["text"] = seg
                    rr["bold"] = bool(item.get("bold")) or bo or block_bold
                    rr["underline"] = bool(item.get("underline")) or un or block_ul
                    runs.append(self.run_xml(rr))
            elif k == "inline_manual_blank":
                runs.append(self.blank_xml(item, p.get("id", "?"), item.get("reason")))
            else:
                raise RenderError(f"unknown inline node kind {k!r} in paragraph {p.get('id')}")
        return f'<w:p {W_NS}><w:pPr>{"".join(ppr)}</w:pPr>{"".join(runs)}</w:p>'

    def empty_paragraph(self):
        return f'<w:p {W_NS}><w:pPr><w:rPr>{FONT_XML}</w:rPr></w:pPr></w:p>'

    # ---- tables ----------------------------------------------------------------
    def table_xml(self, tb):
        self.counts["table"] += 1
        widths = [int(w) for w in tb["column_widths"]]
        if tb.get("layout") != "fixed":
            raise RenderError(f"table {tb.get('id')} is not fixed layout")
        db = tb.get("default_borders")
        inner = ""
        if db:
            for e in ("top", "left", "bottom", "right", "insideH", "insideV"):
                if e in db:
                    inner += border_xml(e, db[e])
        tblpr = (f'<w:tblPr><w:tblW w:w="{sum(widths)}" w:type="dxa"/>'
                 + (f"<w:tblBorders>{inner}</w:tblBorders>" if inner else "")
                 + '<w:tblLayout w:type="fixed"/></w:tblPr>')
        grid = "".join(f'<w:gridCol w:w="{w}"/>' for w in widths)
        rows = []
        for row in tb["rows"]:
            span_total = 0
            cells = []
            for cell in row["cells"]:
                span = int(cell.get("grid_span", 1))
                span_total += int(cell["width"]) if span else 0
                cells.append(self.cell_xml(cell))
            if span_total != sum(widths):
                raise RenderError(f"row {row.get('id')} cell widths {span_total} != grid {sum(widths)}")
            trpr = ""
            min_h = self.profile.get("tables", {}).get(tb.get("id"), {}).get("min_row_height")
            if "height" in row:
                trpr += f'<w:trHeight w:val="{int(row["height"])}"/>'
            elif min_h:
                trpr += f'<w:trHeight w:val="{int(min_h)}"/>'
            if row.get("is_header"):
                trpr += "<w:tblHeader/>"
            trpr = f"<w:trPr>{trpr}</w:trPr>" if trpr else ""
            rows.append(f"<w:tr>{trpr}{''.join(cells)}</w:tr>")
        return f'<w:tbl {W_NS}>{tblpr}<w:tblGrid>{grid}</w:tblGrid>{"".join(rows)}</w:tbl>'

    def cell_xml(self, cell):
        tcpr = [f'<w:tcW w:w="{int(cell["width"])}" w:type="dxa"/>']
        span = int(cell.get("grid_span", 1))
        if span > 1:
            tcpr.append(f'<w:gridSpan w:val="{span}"/>')
        vm = cell.get("vertical_merge")
        if vm == "start":
            tcpr.append('<w:vMerge w:val="restart"/>')
        elif vm == "continue":
            tcpr.append("<w:vMerge/>")
        b = cell.get("borders")
        if b is not None:
            edges = []
            for e, tag in (("top", "top"), ("left", "left"), ("bottom", "bottom"), ("right", "right")):
                if e not in b:
                    raise RenderError(f"cell border edge '{e}' is not stated explicitly")
                edges.append(border_xml(tag, b[e], allow_space=False))
            tcpr.append("<w:tcBorders>" + "".join(edges) + "</w:tcBorders>")
        if "vertical_alignment" in cell:
            tcpr.append(f'<w:vAlign w:val="{cell["vertical_alignment"]}"/>')
        content = self.blocks_xml(cell.get("blocks", []))
        if not content or not content[-1].startswith("<w:p "):
            content.append(self.empty_paragraph())
        return f"<w:tc><w:tcPr>{''.join(tcpr)}</w:tcPr>{''.join(content)}</w:tc>"

    # ---- blocks ----------------------------------------------------------------
    def spacer_xml(self, count, blocks, i):
        pattern = self.profile.get("acceptance_lead_pattern")
        nxt = blocks[i + 1] if i + 1 < len(blocks) else None
        nxt_id = nxt.get("id") if nxt and nxt.get("kind") == "paragraph" else None
        if pattern and nxt_id == "F010-A-01":
            if len(pattern) != count:
                raise RenderError(f"acceptance lead pattern has {len(pattern)} entries for {count} spacers")
            xml = []
            for kind in pattern:
                if kind == "blank":
                    xml.append(self.empty_paragraph())
                elif kind == "rule":
                    xml.append(f'<w:p {W_NS}><w:pPr><w:pBdr><w:bottom w:val="single" w:sz="12" w:space="1" w:color="auto"/></w:pBdr>'
                               f'<w:jc w:val="both"/><w:rPr>{FONT_XML}</w:rPr></w:pPr></w:p>')
                elif kind == "pagebreak":
                    xml.append(f'<w:p {W_NS}><w:pPr><w:jc w:val="both"/><w:rPr>{FONT_XML}</w:rPr></w:pPr>'
                               f'<w:r><w:br w:type="page"/></w:r></w:p>')
                else:
                    raise RenderError(f"unknown acceptance lead entry {kind}")
            return xml
        return [self.empty_paragraph() for _ in range(count)]

    def blocks_xml(self, blocks):
        out = []
        for i, b in enumerate(blocks):
            k = b.get("kind")
            if k == "paragraph":
                out.append(self.paragraph_xml(b))
                out.extend(self.empty_paragraph() for _ in range(self._last_blank_after))
            elif k == "table":
                out.append(self.table_xml(b))
            elif k == "signature_block":
                self.counts["signature_block"] += 1
                if int(b.get("signing_space_lines", 0)) != 0:
                    raise RenderError("signing_space_lines is not handled by this adapter; refusing to guess placement")
                inner = self.blocks_xml(b.get("blocks", []))
                if b.get("keep_together"):
                    inner = self.keep_together(b.get("blocks", []), inner)
                out.extend(inner)
            elif k == "page_break":
                self.counts["page_break"] += 1
                out.append(f'<w:p {W_NS}><w:r><w:br w:type="page"/></w:r></w:p>')
            elif k == "spacer":
                self.counts["spacer"] += 1
                out.extend(self.spacer_xml(int(b["count"]), blocks, i))
            elif k == "resolved_conditional":
                if b.get("outcome") == "included":
                    out.extend(self.blocks_xml(b.get("blocks", [])))
                elif b.get("outcome") != "omitted":
                    raise RenderError(f"unresolved conditional {b.get('condition_source')}")
            elif k == "resolved_repeat":
                for it in b.get("iterations", []):
                    out.extend(self.blocks_xml(it.get("blocks", [])))
            else:
                raise RenderError(f"unknown block kind {k!r}")
        return out

    def keep_together(self, blocks, xml_list):
        # Renderer quality choice (renderer-contract 3.21): keep the signature block on one page.
        # Applied to paragraphs only; table rows are left as laid out by the table.
        # keepLines/keepNext are inserted after pStyle to keep the pPr child order schema-valid.
        paras = [i for i, x in enumerate(xml_list) if x.startswith("<w:p ")]
        for n, i in enumerate(paras):
            add = "<w:keepLines/>" + ("<w:keepNext/>" if n < len(paras) - 1 else "")
            xml_list[i] = _insert_after_ppr_head(xml_list[i], add)
        return xml_list


_PSTYLE_RE = re.compile(r'<w:pStyle w:val="[^"]*"/>')


def _insert_after_ppr_head(x, add):
    # Never duplicate a keep element already present on the paragraph.
    add = "".join(e for e in re.findall(r"<w:[a-zA-Z]+/>", add) if e not in x)
    if not add:
        return x
    m = _PSTYLE_RE.search(x)
    if m:
        return x[:m.end()] + add + x[m.end():]
    return x.replace("<w:pPr>", "<w:pPr>" + add, 1)


def build(contract_path, template_path, out_path, profile_path=None):
    profile = {}
    if profile_path:
        with open(profile_path, encoding="utf-8-sig") as f:
            profile = json.load(f)
    with open(contract_path, encoding="utf-8-sig") as f:
        contract = json.load(f)
    if contract.get("kind") != "document":
        raise RenderError("renderer input is not a document node")
    if contract.get("document_key") != "option-to-purchase":
        raise RenderError("this adapter renders only document_key option-to-purchase")
    if len(contract.get("sections", [])) != 1:
        raise RenderError("F010 requires exactly one section")
    sec = contract["sections"][0]
    if "header" in sec:
        raise RenderError("F010 declares no header part; the contract carries one")

    doc = Document(template_path)
    for req in contract["required_styles"]:
        if req not in {s.style_id for s in doc.styles}:
            raise RenderError(f"required style '{req}' missing from base template")

    rdr = Renderer(contract, doc, profile)
    rdr.install_numbering()

    body = doc.element.body
    sect = body.find(qn("w:sectPr"))
    for child in list(body):
        if child is not sect:
            body.remove(child)
    xml_blocks = rdr.blocks_xml(sec["blocks"])
    for x in xml_blocks:
        sect.addprevious(parse_xml(x))

    # Page setup from the contract must equal what the template section already provides.
    pg = sect.find(qn("w:pgSz"))
    if int(pg.get(qn("w:w"))) != sec["page_width"] or int(pg.get(qn("w:h"))) != sec["page_height"]:
        raise RenderError("template page size does not match contract")
    pm = sect.find(qn("w:pgMar"))
    for key, attr in (("margin_top", "top"), ("margin_bottom", "bottom"), ("margin_left", "left"), ("margin_right", "right")):
        if int(pm.get(qn(f"w:{attr}"))) != sec[key]:
            raise RenderError(f"template {attr} margin does not match contract {key}")

    doc.core_properties.title = contract.get("title", "")
    doc.save(out_path)
    return rdr


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--contract", required=True)
    ap.add_argument("--template", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--profile", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "f010-layout-profile.json"),
                    help="layout profile (default: f010-layout-profile.json next to this script)")
    ap.add_argument("--log", help="optional JSON file for render counts and open-space widths")
    a = ap.parse_args()
    try:
        rdr = build(a.contract, a.template, a.out, a.profile)
    except RenderError as e:
        print("RENDER_ABORTED:", e, file=sys.stderr)
        return 2
    if a.log:
        with open(a.log, "w", encoding="utf-8") as f:
            json.dump({"counts": rdr.counts, "open_space_blanks": rdr.blank_log}, f, indent=2, ensure_ascii=False)
    print("RENDER_OK", a.out, rdr.counts)
    return 0


if __name__ == "__main__":
    sys.exit(main())
