#!/usr/bin/env python3
"""
F011 draft DOCX renderer (Step 28). Renders one Step 27 assembly JSON to a Word document.

Input  : F011 assembly JSON (Step 27 proposed schema, assembly-model.f011-step27.proposed.json).
         Validated against that schema before anything is rendered; invalid input aborts.
Base   : the ORIGINAL legacy/document-families/f011-option-under-development/docx/f011.docx.
         Opened read-only. Its package (styles, theme, settings, A4 section, margins, footer part)
         is kept. The body and header are replaced. Wording comes only from the assembly.
Layout : direct formatting the assembly does not carry comes from layout-profile.f011.json,
         measured from the original DOCX. It never contains wording.

Fail-fast rules (aborts, writes no DOCX):
  * schema violation of the assembly;
  * any unresolved HotDocs token or control word in printed text (« » END IF ELSE IF REPEAT ...);
  * any U+FFFD replacement character in printed text (encoding damage);
  * any trace identifier (F011-...) in printed text;
  * a manual blank not marked prohibited_to_populate;
  * an unknown node kind, numbering reference, or style;
  * template page geometry that does not match the assembly section;
  * signing_space_lines other than 0 (placement is not specified).

Not done here: no calculation, no condition evaluation, no repeat expansion, no manual blank filling,
no legal wording change. Wording defects in the assembly are reported by validate_f011_docx.py, not repaired.

Usage:
  python render_f011_docx.py --assembly X.assembly.json --out OUT.docx [--report OUT.render.json]
                             [--template ...] [--profile ...] [--no-draft-label]
"""

import argparse
import copy
import datetime
import hashlib
import json
import os
import re
import sys
from xml.sax.saxutils import escape, quoteattr

from docx import Document
from docx.oxml import parse_xml
from docx.oxml.ns import nsdecls, qn
from jsonschema import Draft202012Validator, FormatChecker
from lxml import etree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
SCHEMA_PATH = os.path.join(HERE, "..", "compatibility", "assembly-model.f011-step27.proposed.json")
TEMPLATE_PATH = os.path.join(REPO, "legacy", "document-families", "f011-option-under-development", "docx", "f011.docx")
PROFILE_PATH = os.path.join(HERE, "layout-profile.f011.json")

W_NS = nsdecls("w")
DOCUMENT_KEY = "option-under-development"
DRAFT_PRINT_FORBIDDEN = [
    (re.compile(r"[«»]"), "HotDocs guillemet token"),
    (re.compile(r"\bEND IF\b|\bELSE IF\b|\bEND REPEAT\b|\bREPEAT [A-Z]|\bANSWERED\("), "HotDocs control word"),
    (re.compile("�"), "U+FFFD replacement character"),
    (re.compile(r"F011-[A-Z]"), "trace identifier"),
    (re.compile(r"spec_block|canonical_fields|calculation_ids"), "trace metadata key"),
]
NUM_FMT = {"decimal": "decimal", "lower_letter": "lowerLetter", "upper_letter": "upperLetter",
           "lower_roman": "lowerRoman", "bullet": "bullet"}
ALIGN = {"left": "left", "right": "right", "center": "center", "justify": "both"}
TAB_ALIGN = {"left": "left", "right": "right", "center": "center", "decimal": "decimal", "bar": "bar"}
LEADER = {"none": "none", "dot": "dot", "hyphen": "hyphen", "underscore": "underscore"}


class RenderError(Exception):
    pass


def _font_xml(profile):
    f = profile["run_font"]
    hp = int(f["half_points"])
    return (f'<w:rFonts w:ascii="{f["ascii"]}" w:hAnsi="{f["ascii"]}" w:cs="{f["ascii"]}"/>'
            f'<w:sz w:val="{hp}"/><w:szCs w:val="{hp}"/>')


def _t(x):
    return escape(str(x))


def _border_xml(tag, b):
    if b == "nil":
        return f'<w:{tag} w:val="nil"/>'
    if not isinstance(b, dict):
        raise RenderError(f"border must be 'nil' or an object, got {b!r}")
    style = b.get("style", "single")
    size = int(b.get("size", 4))
    color = b.get("color", "auto")
    return f'<w:{tag} w:val="{_t(style)}" w:sz="{size}" w:space="0" w:color="{_t(color)}"/>'


# ---- pagination helpers (Step 30) -------------------------------------------------
# Used only for signature blocks marked keep_together. They change pagination properties
# (keepNext, keepLines, cantSplit) and never text, widths, grids or heights.

def _pos_after(parent, local_names):
    """Index just after the last child whose local name is in local_names (schema order); 0 if none."""
    pos = 0
    wanted = {qn(f"w:{n}") for n in local_names}
    for i, child in enumerate(parent):
        if child.tag in wanted:
            pos = i + 1
    return pos


def keep_paragraph_el(p, next_too, lines=True):
    """Add keepNext (if next_too) and keepLines to a w:p element, in CT_PPr schema order."""
    ppr = p.find(qn("w:pPr"))
    if ppr is None:
        ppr = parse_xml(f"<w:pPr {W_NS}/>")
        p.insert(0, ppr)
    if next_too and ppr.find(qn("w:keepNext")) is None:
        ppr.insert(_pos_after(ppr, ["pStyle"]), parse_xml(f"<w:keepNext {W_NS}/>"))
    if lines and ppr.find(qn("w:keepLines")) is None:
        ppr.insert(_pos_after(ppr, ["pStyle", "keepNext"]), parse_xml(f"<w:keepLines {W_NS}/>"))


def keep_paragraph_xml(xml, next_too):
    p = parse_xml(xml)
    keep_paragraph_el(p, next_too=next_too, lines=True)
    return etree.tostring(p, encoding="unicode")


def keep_table_together_xml(tbl_xml, block_next):
    """Keep a fixed table on one page: no row may split; every row but the last keeps with the next
    row (paragraph keepNext). The last row keeps with the next element only if block_next is True."""
    tbl = parse_xml(tbl_xml)
    rows = tbl.findall(qn("w:tr"))
    for i, tr in enumerate(rows):
        trpr = tr.find(qn("w:trPr"))
        if trpr is None:
            trpr = parse_xml(f"<w:trPr {W_NS}/>")
            tr.insert(_pos_after(tr, ["tblPrEx"]), trpr)
        if trpr.find(qn("w:cantSplit")) is None:
            trpr.append(parse_xml(f"<w:cantSplit {W_NS}/>"))
        nxt = (i < len(rows) - 1) or block_next
        for p in tr.iter(qn("w:p")):
            keep_paragraph_el(p, next_too=nxt, lines=True)
    return etree.tostring(tbl, encoding="unicode")


class Renderer:
    def __init__(self, assembly, doc, profile, draft_label):
        self.a = assembly
        self.doc = doc
        self.profile = profile
        self.draft_label = draft_label
        self.font = _font_xml(profile)
        self.style_ids = {s.style_id for s in doc.styles}
        self.num_ids = {}
        self.blank_log = []
        self.printed = []
        self.counts = {"paragraph": 0, "numbered_paragraph": 0, "table": 0, "signature_block": 0,
                       "inline_manual_blank": 0, "field": 0, "run": 0, "blank_separator": 0,
                       "layout_override": 0, "page_break": 0, "spacer": 0,
                       "keep_together_blocks": 0, "keep_together_lead_in": 0}
        self.overrides_applied = []

    # ---- numbering --------------------------------------------------------------
    def install_numbering(self):
        numbering = self.doc.part.numbering_part.element
        abs_ids = [int(x.get(qn("w:abstractNumId"))) for x in numbering.findall(qn("w:abstractNum"))]
        num_ids = [int(x.get(qn("w:numId"))) for x in numbering.findall(qn("w:num"))]
        next_abs = max(abs_ids + [0]) + 1
        next_num = max(num_ids + [0]) + 1
        tabs = self.profile["numbering_tab_positions_twips"]
        def_to_abs = {}
        first_num = numbering.find(qn("w:num"))
        for d in self.a["numbering_definitions"]:
            did = d["definition_id"]
            levels = []
            for lv in d["levels"]:
                lvl = int(lv["level"])
                tab = tabs.get(did, {}).get(str(lvl))
                if tab is None:
                    raise RenderError(f"no tab position in layout profile for {did} level {lvl}")
                if lv["format"] not in NUM_FMT:
                    raise RenderError(f"unsupported numbering format {lv['format']}")
                levels.append(
                    f'<w:lvl w:ilvl="{lvl}"><w:start w:val="{int(lv["start_at"])}"/>'
                    f'<w:numFmt w:val="{NUM_FMT[lv["format"]]}"/>'
                    f'<w:lvlText w:val={quoteattr(lv["text_pattern"])}/>'
                    f'<w:lvlJc w:val="{ALIGN[lv["alignment"]]}"/>'
                    f'<w:pPr><w:tabs><w:tab w:val="num" w:pos="{int(tab)}"/></w:tabs>'
                    f'<w:ind w:left="{int(lv["indent"])}" w:hanging="{int(lv["hanging_indent"])}"/></w:pPr>'
                    f'<w:rPr>{self.font}</w:rPr></w:lvl>')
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
        for inst in self.a["numbering_instances"]:
            iid = inst["instance_id"]
            if inst["definition_id"] not in def_to_abs:
                raise RenderError(f"instance {iid} names undeclared definition {inst['definition_id']}")
            if inst.get("level_overrides"):
                raise RenderError(f"instance {iid} has level overrides; none are specified for F011")
            xml = (f'<w:num {W_NS} w:numId="{next_num}">'
                   f'<w:abstractNumId w:val="{def_to_abs[inst["definition_id"]]}"/></w:num>')
            numbering.append(parse_xml(xml))
            self.num_ids[iid] = next_num
            next_num += 1

    # ---- runs --------------------------------------------------------------------
    def _check_printed(self, text):
        for rx, label in DRAFT_PRINT_FORBIDDEN:
            if rx.search(text):
                raise RenderError(f"printed text contains {label}: {text[:80]!r}")
        self.printed.append(text)

    def run_xml(self, r, rpr_extra=""):
        self.counts["run"] += 1
        text = str(r["text"])
        self._check_printed(text)
        # CT_RPr child order: rFonts, b, i, sz, szCs, u.
        f = self.profile["run_font"]
        hp = int(f["half_points"])
        props = (f'<w:rFonts w:ascii="{f["ascii"]}" w:hAnsi="{f["ascii"]}" w:cs="{f["ascii"]}"/>'
                 + ("<w:b/>" if r.get("bold") else "")
                 + ("<w:i/>" if r.get("italic") else "")
                 + f'<w:sz w:val="{hp}"/><w:szCs w:val="{hp}"/>'
                 + ('<w:u w:val="single"/>' if r.get("underline") else "")
                 + rpr_extra)
        pre = ""
        if r.get("break_before") == "page":
            pre += '<w:br w:type="page"/>'
        elif r.get("break_before") == "line":
            pre += "<w:br/>"
        if r.get("tab_before"):
            pre += "<w:tab/>"
        body = []
        for i, piece in enumerate(text.split("\n")):
            if i:
                body.append("<w:br/>")
            for j, sub in enumerate(piece.split("\t")):
                if j:
                    body.append("<w:tab/>")
                if sub:
                    body.append(f'<w:t xml:space="preserve">{_t(sub)}</w:t>')
        return f'<w:r {W_NS}><w:rPr>{props}</w:rPr>{pre}{"".join(body)}</w:r>'

    def field_xml(self, f):
        if f.get("field_type") != "PAGE" or f.get("instruction") != "PAGE":
            raise RenderError(f"unsupported field {f.get('field_type')}/{f.get('instruction')}")
        self.counts["field"] += 1
        cached = self.profile["header"]["page_field_cached_result"]
        # CT_RPr order: rFonts, ..., noProof, ..., sz, szCs.
        f = self.profile["run_font"]
        hp = int(f["half_points"])
        rpr = (f'<w:rPr><w:rFonts w:ascii="{f["ascii"]}" w:hAnsi="{f["ascii"]}" w:cs="{f["ascii"]}"/>'
               f'<w:noProof/><w:sz w:val="{hp}"/><w:szCs w:val="{hp}"/></w:rPr>')
        return (f'<w:r {W_NS}><w:fldChar w:fldCharType="begin"/></w:r>'
                f'<w:r {W_NS}><w:instrText xml:space="preserve"> PAGE </w:instrText></w:r>'
                f'<w:r {W_NS}><w:fldChar w:fldCharType="separate"/></w:r>'
                f'<w:r {W_NS}>{rpr}<w:t>{cached}</w:t></w:r>'
                f'<w:r {W_NS}><w:fldChar w:fldCharType="end"/></w:r>')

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
            width = self.profile["open_space_widths_spaces"].get(reason or "")
            if width is None:
                raise RenderError(f"open-space blank in {block_id} has no layout width for {reason!r}")
            self.blank_log.append({"block": block_id, "reason": reason, "spaces": width})
            text = " " * int(width)
        elif style == "none":
            return ""
        else:
            raise RenderError(f"unknown blank_style {style}")
        return f'<w:r {W_NS}><w:rPr>{self.font}</w:rPr><w:t xml:space="preserve">{_t(text)}</w:t></w:r>'

    # ---- paragraphs --------------------------------------------------------------
    def _apply_overrides(self, p):
        text = "".join(r.get("text", "") for r in p.get("runs", []) if r.get("kind") == "run")
        p = copy.deepcopy(p)
        p["_tab_after_literal"] = False
        for rule in self.profile.get("paragraph_overrides", []):
            prefix = rule["match"].get("text_prefix")
            if prefix is not None and not text.startswith(prefix):
                continue
            p.update(rule.get("set", {}))
            if rule.get("tab_after_literal"):
                p["_tab_after_literal"] = True
            self.counts["layout_override"] += 1
            self.overrides_applied.append({"block": p.get("trace", {}).get("spec_block_id"),
                                           "prefix": prefix})
        if p["_tab_after_literal"]:
            # Restore the source tab between a literal "(a)"/"(b)" and its text. Layout only.
            for r in p.get("runs", []):
                if r.get("kind") == "run" and re.match(r"^\([a-z]\)(?=\S)", r["text"]):
                    r["text"] = re.sub(r"^(\([a-z]\))(?=\S)", r"\1\t", r["text"], count=1)
                    break
        return p

    def paragraph_xml(self, p, in_cell=False, numbered=None):
        p = self._apply_overrides(p)
        style = p.get("style") or "Normal"
        if style not in self.style_ids:
            raise RenderError(f"required style '{style}' is missing from the base styles")
        ppr = [f'<w:pStyle w:val="{style}"/>']
        if p.get("keep_with_next"):
            ppr.append("<w:keepNext/>")
        if p.get("keep_together"):
            ppr.append("<w:keepLines/>")
        if numbered is not None:
            inst, level = numbered["instance_id"], int(numbered["level"])
            if inst not in self.num_ids:
                raise RenderError(f"numbered paragraph names undeclared instance {inst}")
            ppr.append(f'<w:numPr><w:ilvl w:val="{level}"/><w:numId w:val="{self.num_ids[inst]}"/></w:numPr>')
        if p.get("borders"):
            bd = p["borders"]
            inner = "".join(_border_xml(e, bd[e]) for e in ("top", "left", "bottom", "right") if e in bd)
            if inner and any(bd[e] != "nil" for e in bd):
                ppr.append(f"<w:pBdr>{inner}</w:pBdr>")
        if p.get("tab_stops"):
            tabs = "".join(
                f'<w:tab w:val="{TAB_ALIGN[ts["alignment"]]}" w:leader="{LEADER[ts["leader"]]}" w:pos="{int(ts["position"])}"/>'
                for ts in p["tab_stops"])
            ppr.append(f"<w:tabs>{tabs}</w:tabs>")
        sp = ""
        if "space_before" in p:
            sp += f' w:before="{int(p["space_before"])}"'
        if "space_after" in p:
            sp += f' w:after="{int(p["space_after"])}"'
        if sp:
            ppr.append(f"<w:spacing{sp}/>")
        ind = ""
        if "indent_left" in p:
            ind += f' w:left="{int(p["indent_left"])}"'
        if "indent_right" in p:
            ind += f' w:right="{int(p["indent_right"])}"'
        fl = p.get("indent_first_line")
        if fl is not None:
            fl = int(fl)
            ind += f' w:firstLine="{fl}"' if fl >= 0 else f' w:hanging="{-fl}"'
        if ind:
            ppr.append(f"<w:ind{ind}/>")
        if p.get("alignment"):
            ppr.append(f'<w:jc w:val="{ALIGN[p["alignment"]]}"/>')
        ppr.append(f"<w:rPr>{self.font}</w:rPr>")
        runs = []
        for item in p.get("runs", []):
            k = item.get("kind")
            if k == "run":
                runs.append(self.run_xml(item))
            elif k == "field":
                runs.append(self.field_xml(item))
            elif k == "inline_manual_blank":
                runs.append(self.blank_xml(item, p.get("trace", {}).get("spec_block_id", "?"), item.get("reason")))
            else:
                raise RenderError(f"unknown inline node kind {k!r}")
        self.counts["paragraph"] += 1
        return f'<w:p {W_NS}><w:pPr>{"".join(ppr)}</w:pPr>{"".join(runs)}</w:p>'

    def empty_paragraph(self):
        return f'<w:p {W_NS}><w:pPr><w:rPr>{self.font}</w:rPr></w:pPr></w:p>'

    # ---- tables ------------------------------------------------------------------
    def table_xml(self, tb):
        self.counts["table"] += 1
        if tb.get("layout") != "fixed":
            raise RenderError("table is not fixed layout")
        widths = [int(w) for w in tb["column_widths"]]
        db = tb.get("default_borders")
        if db:
            inner = "".join(_border_xml(e, db[e]) for e in ("top", "left", "bottom", "right", "insideH", "insideV") if e in db)
        else:
            inner = "".join(f'<w:{e} w:val="nil"/>' for e in ("top", "left", "bottom", "right", "insideH", "insideV"))
        tblpr = (f'<w:tblPr><w:tblW w:w="{sum(widths)}" w:type="dxa"/>'
                 f"<w:tblBorders>{inner}</w:tblBorders>"
                 '<w:tblLayout w:type="fixed"/></w:tblPr>')
        grid = "".join(f'<w:gridCol w:w="{w}"/>' for w in widths)
        rows = []
        for row in tb["rows"]:
            total = 0
            cells = []
            for cell in row["cells"]:
                span = int(cell.get("grid_span", 1))
                total += int(cell["width"])
                cells.append(self.cell_xml(cell))
            if total != sum(widths):
                raise RenderError(f"row cell widths {total} do not equal grid {sum(widths)}")
            trpr = ""
            if "height" in row:
                trpr += f'<w:trHeight w:val="{int(row["height"])}"/>'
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
        b = cell.get("borders")
        if b is not None:
            edges = "".join(_border_xml(e, b[e]) for e in ("top", "left", "bottom", "right") if e in b)
            tcpr.append(f"<w:tcBorders>{edges}</w:tcBorders>")
        if "vertical_alignment" in cell:
            tcpr.append(f'<w:vAlign w:val="{cell["vertical_alignment"]}"/>')
        content = self.blocks_xml(cell.get("blocks", []), in_cell=True)
        if not content or not content[-1].startswith("<w:p "):
            content.append(self.empty_paragraph())
        return f"<w:tc><w:tcPr>{''.join(tcpr)}</w:tcPr>{''.join(content)}</w:tc>"

    # ---- blocks ------------------------------------------------------------------
    def blocks_xml(self, blocks, in_cell=False, out=None):
        # Nested containers (repeats, conditionals, signature blocks) append into the same list, so
        # that a lead-in paragraph before a signature block is seen as the previous element.
        if out is None:
            out = []
        for b in blocks:
            k = b.get("kind")
            if k == "paragraph":
                out.append(self.paragraph_xml(b, in_cell=in_cell))
            elif k == "numbered_paragraph":
                self.counts["numbered_paragraph"] += 1
                num = {"instance_id": b["numbering_instance_id"], "level": b["numbering_level"]}
                out.append(self.paragraph_xml(b, in_cell=in_cell, numbered=num))
                bl = self.profile.get("blank_paragraph_after_numbered", {})
                if bl.get("enabled") and not in_cell:
                    self.counts["blank_separator"] += 1
                    out.append(self.empty_paragraph())
            elif k == "table":
                out.append(self.table_xml(b))
            elif k == "signature_block":
                self.counts["signature_block"] += 1
                if int(b.get("signing_space_lines", 0)) != 0:
                    raise RenderError("signing_space_lines other than 0 is not specified; refusing to guess placement")
                start = len(out)
                self.blocks_xml(b.get("blocks", []), in_cell=in_cell, out=out)
                if b.get("keep_together"):
                    out[start:] = self.keep_together(out[start:])
                    self.counts["keep_together_blocks"] += 1
                    # Keep the lead-in line (for example "IN WITNESS" or "Dated this") with the block.
                    if not in_cell and start > 0 and out[start - 1].startswith("<w:p "):
                        out[start - 1] = keep_paragraph_xml(out[start - 1], next_too=True)
                        self.counts["keep_together_lead_in"] += 1
            elif k == "page_break":
                self.counts["page_break"] += 1
                out.append(f'<w:p {W_NS}><w:r><w:br w:type="page"/></w:r></w:p>')
            elif k == "spacer":
                self.counts["spacer"] += 1
                out.extend(self.empty_paragraph() for _ in range(int(b["count"])))
            elif k == "resolved_conditional":
                if b.get("outcome") == "included":
                    self.blocks_xml(b.get("blocks", []), in_cell=in_cell, out=out)
                elif b.get("outcome") != "omitted":
                    raise RenderError(f"unresolved conditional outcome {b.get('outcome')!r}")
            elif k == "resolved_repeat":
                for it in b.get("iterations", []):
                    self.blocks_xml(it.get("blocks", []), in_cell=in_cell, out=out)
            else:
                raise RenderError(f"unknown block kind {k!r}")
        return out

    @staticmethod
    def keep_together(xml_list):
        # Renderer choice (Step 30): keep a signature block on one page. Each element of the block
        # keeps with the next element of the block; the last element does not, so consecutive
        # blocks (one per vendor or purchaser) are not chained together. Tables are kept whole.
        out = []
        last = len(xml_list) - 1
        for n, x in enumerate(xml_list):
            if x.startswith("<w:tbl "):
                out.append(keep_table_together_xml(x, block_next=n < last))
            elif x.startswith("<w:p "):
                out.append(keep_paragraph_xml(x, next_too=n < last))
            else:
                out.append(x)
        return out

    # ---- header and footer -------------------------------------------------------
    def header_xml_list(self, blocks):
        out = []
        for b in blocks:
            if b.get("kind") != "paragraph":
                raise RenderError(f"header block kind {b.get('kind')!r} is not a paragraph")
            if b.get("alignment") is None:
                b = dict(b, alignment=self.profile["header"]["alignment"])
            out.append(self.paragraph_xml(b))
        if self.draft_label:
            lbl = self.profile["header"]["draft_label"]
            hp = int(lbl["half_points"])
            text = lbl["text"]
            self._check_printed(text)
            out.append(
                f'<w:p {W_NS}><w:pPr><w:pStyle w:val="Header"/><w:jc w:val="{ALIGN[lbl["alignment"]]}"/>'
                f'<w:rPr>{self.font}</w:rPr></w:pPr>'
                f'<w:r {W_NS}><w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial"/><w:b/>'
                f'<w:color w:val="{lbl["color"]}"/><w:sz w:val="{hp}"/><w:szCs w:val="{hp}"/></w:rPr>'
                f'<w:t xml:space="preserve">{_t(text)}</w:t></w:r></w:p>')
            self.counts["paragraph"] += 1
        return out

    def footer_xml_list(self, blocks):
        ft = self.profile["footer"]
        out = []
        for b in blocks:
            if b.get("kind") != "paragraph":
                raise RenderError(f"footer block kind {b.get('kind')!r} is not a paragraph")
            for r in b.get("runs", []):
                if r.get("kind") != "run":
                    raise RenderError("footer runs must be plain text")
                self._check_printed(r["text"])
                rpr = (f'<w:rPr><w:rFonts w:ascii="{ft["font"]}" w:hAnsi="{ft["font"]}" w:cs="{ft["font"]}"/>'
                       f'<w:color w:val="{ft["color"]}"/><w:sz w:val="{ft["half_points"]}"/>'
                       f'<w:szCs w:val="{ft["half_points"]}"/></w:rPr>')
                out.append(f'<w:p {W_NS}><w:pPr><w:pStyle w:val="{b.get("style", "Footer")}"/>{rpr}</w:pPr>'
                           f'<w:r {W_NS}>{rpr}<w:t xml:space="preserve">{_t(r["text"])}</w:t></w:r></w:p>')
        return out


def validate_schema(assembly, schema_path):
    with open(schema_path, encoding="utf-8") as f:
        schema = json.load(f)
    v = Draft202012Validator(schema, format_checker=FormatChecker())
    errors = sorted(v.iter_errors(assembly), key=lambda e: list(e.absolute_path))
    if errors:
        first = "; ".join(f"{'/'.join(str(p) for p in e.absolute_path) or '<root>'}: {e.message[:120]}"
                          for e in errors[:5])
        raise RenderError(f"assembly fails the Step 27 proposed schema ({len(errors)} errors): {first}")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        h.update(f.read())
    return h.hexdigest()


def render(assembly_path, out_path, template_path=TEMPLATE_PATH, profile_path=PROFILE_PATH,
           schema_path=SCHEMA_PATH, draft_label=True):
    with open(assembly_path, encoding="utf-8") as f:
        assembly = json.load(f)
    with open(profile_path, encoding="utf-8") as f:
        profile = json.load(f)

    validate_schema(assembly, schema_path)
    if assembly.get("kind") != "document" or assembly.get("document_key") != DOCUMENT_KEY:
        raise RenderError("input is not an F011 document assembly")
    if len(assembly.get("sections", [])) != 1:
        raise RenderError("F011 requires exactly one section")
    sec = assembly["sections"][0]
    if "header" not in sec or "footer" not in sec:
        raise RenderError("F011 requires a header and a footer")
    if len(assembly["numbering_definitions"]) != 3 or len(assembly["numbering_instances"]) != 3:
        raise RenderError("F011 requires exactly three numbering definitions and three instances")

    doc = Document(template_path)
    for req in assembly["required_styles"]:
        if req not in {s.style_id for s in doc.styles}:
            raise RenderError(f"required style '{req}' missing from the base template")

    body = doc.element.body
    sect = body.find(qn("w:sectPr"))
    pg = sect.find(qn("w:pgSz"))
    pm = sect.find(qn("w:pgMar"))
    if int(pg.get(qn("w:w"))) != sec["page_width"] or int(pg.get(qn("w:h"))) != sec["page_height"]:
        raise RenderError("template page size does not match the assembly section")
    for key, attr in (("margin_top", "top"), ("margin_bottom", "bottom"),
                      ("margin_left", "left"), ("margin_right", "right")):
        if int(pm.get(qn(f"w:{attr}"))) != sec[key]:
            raise RenderError(f"template {attr} margin does not match assembly {key}")

    rdr = Renderer(assembly, doc, profile, draft_label)
    rdr.install_numbering()

    body_xml = rdr.blocks_xml(sec["blocks"])
    for child in list(body):
        if child is not sect:
            body.remove(child)
    for x in body_xml:
        sect.addprevious(parse_xml(x))

    # Header: replace the template header paragraphs with the assembly header (dynamic PAGE field).
    section = doc.sections[0]
    hdr_el = section.header._element
    for child in list(hdr_el):
        hdr_el.remove(child)
    for x in rdr.header_xml_list(sec["header"]["blocks"]):
        hdr_el.append(parse_xml(x))

    ftr_el = section.footer._element
    for child in list(ftr_el):
        ftr_el.remove(child)
    for x in rdr.footer_xml_list(sec["footer"]["blocks"]):
        ftr_el.append(parse_xml(x))

    # Header/footer distances from the assembly section.
    if "header_distance" in sec:
        pm.set(qn("w:header"), str(int(sec["header_distance"])))
    if "footer_distance" in sec:
        pm.set(qn("w:footer"), str(int(sec["footer_distance"])))

    cp = doc.core_properties
    cp.title = assembly["title"]
    cp.subject = "Synthetic development draft - not an approved legal instrument"
    cp.author = "jusriAI F011 renderer"
    cp.last_modified_by = "jusriAI F011 renderer"
    cp.keywords = "F011; synthetic development draft; Step 28"
    cp.comments = "Synthetic development draft. Not legal advice, not reviewed by a lawyer, not approved."
    cp.category = "Draft"
    cp.revision = 1
    cp.created = datetime.datetime(2026, 11, 23, 0, 0, 0)
    cp.modified = datetime.datetime(2026, 11, 23, 0, 0, 0)

    out_dir = os.path.dirname(os.path.abspath(out_path))
    os.makedirs(out_dir, exist_ok=True)
    doc.save(out_path)

    return {
        "renderer": "render_f011_docx.py",
        "renderer_step": "Step 30",
        "assembly": os.path.abspath(assembly_path),
        "assembly_sha256": sha256(assembly_path),
        "template": os.path.abspath(template_path),
        "template_sha256": sha256(template_path),
        "profile": profile["profile_id"],
        "matter_ref": assembly.get("matter_ref"),
        "output": os.path.abspath(out_path),
        "output_sha256": sha256(out_path),
        "draft_label": draft_label,
        "schema_validation": "PASS",
        "counts": rdr.counts,
        "numbering_numids": rdr.num_ids,
        "open_space_blanks": rdr.blank_log,
        "overrides_applied": rdr.overrides_applied,
        "status": "SYNTHETIC DEVELOPMENT DRAFT - NOT AN APPROVED LEGAL INSTRUMENT",
    }


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--assembly", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--report", help="optional render report JSON path")
    ap.add_argument("--template", default=TEMPLATE_PATH)
    ap.add_argument("--profile", default=PROFILE_PATH)
    ap.add_argument("--no-draft-label", action="store_true")
    a = ap.parse_args(argv)
    try:
        log = render(a.assembly, a.out, a.template, a.profile, draft_label=not a.no_draft_label)
    except RenderError as e:
        print("RENDER_ABORTED:", e, file=sys.stderr)
        return 2
    if a.report:
        with open(a.report, "w", encoding="utf-8") as f:
            json.dump(log, f, indent=2, ensure_ascii=False)
    print("RENDER_OK", a.out, json.dumps(log["counts"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
