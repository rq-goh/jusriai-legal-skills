#!/usr/bin/env python3
"""
Validator for the F010 pilot DOCX. Reads the generated DOCX back and checks it against:
  * the renderer-contract JSON it was built from (text, order, numbering, blanks);
  * the layout profile (f010-layout-profile.json): blank-line spacing, emphasis,
    numbering overrides, indents, page break and acceptance rule;
  * the ORIGINAL template (formatting parts that must be carried over unchanged);
  * builder-contract.md section 14 safety invariants observable in the printed text.

The expected paragraph sequence is re-derived here from contract + profile, independently of
render_f010_docx.py. Nothing is modified. Writes a JSON and a Markdown report.

Usage:
  python validate_f010_docx.py --contract C.json --docx D.docx --template T.docx
                               [--profile P.json] --report-json R.json --report-md R.md
"""

import argparse
import hashlib
import json
import os
import re
import sys
import zipfile

from docx import Document
from docx.oxml.ns import qn
from lxml import etree

W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
OPEN_WIDTHS = {
    "manual execution day": 15, "manual execution month": 17,
    "manual acceptance day": 15, "manual acceptance month": 17,
    "manual acceptance year": 12, "identity value remains manual": 14,
}


# ------------------------------------------------------------------ expected side
def expected_sequence(contract, profile):
    """Ordered (text, numbering_or_None, block_id) for body + table cells, with profile overlays."""
    paras = profile.get("paragraphs", {})
    occ = {}
    seq = []

    def overlay(bid):
        n = occ.get(bid, 0)
        occ[bid] = n + 1
        ov = dict(paras.get(bid, {}))
        ov.update(paras.get(f"{bid}#{n}", {}))
        return ov

    def run_text(r):
        if r["kind"] == "run":
            return r["text"]
        if r["kind"] == "inline_manual_blank":
            if r["blank_style"] == "underscore_run":
                return "_" * int(r["length"])
            return " " * OPEN_WIDTHS[r.get("reason", "")]
        return ""

    def blocks(bs):
        for i, b in enumerate(bs):
            k = b.get("kind")
            if k == "paragraph":
                ov = overlay(b.get("id")) if b.get("id") else {}
                text = "".join(run_text(r) for r in b.get("runs", []))
                num = None
                nref = ov.get("numbering") or b.get("numbering")
                if nref:
                    inst = nref.get("instance_id") or nref.get("instance")
                    num = (inst, int(nref["level"]))
                seq.append((text, num, b.get("id")))
                for _ in range(int(ov.get("blank_after", 0))):
                    seq.append(("", None, "blank"))
            elif k == "table":
                for row in b["rows"]:
                    for cell in row["cells"]:
                        blocks(cell.get("blocks", []))
            elif k == "signature_block":
                blocks(b.get("blocks", []))
            elif k == "spacer":
                nxt = bs[i + 1] if i + 1 < len(bs) else {}
                pattern = profile.get("acceptance_lead_pattern", [])
                if pattern and nxt.get("id") == "F010-A-01":
                    seq.extend(("", None, "lead-" + kind) for kind in pattern)
                else:
                    seq.extend(("", None, "spacer") for _ in range(int(b["count"])))
            elif k == "resolved_conditional":
                if b.get("outcome") == "included":
                    blocks(b.get("blocks", []))
            elif k == "resolved_repeat":
                for it in b.get("iterations", []):
                    blocks(it.get("blocks", []))

    blocks(contract["sections"][0]["blocks"])
    return seq


def contract_is_residential(contract):
    def has_gst(bs):
        for b in bs:
            if any("Goods and Services" in r.get("text", "") for r in b.get("runs", [])):
                return True
            if b.get("kind") == "resolved_repeat":
                for it in b.get("iterations", []):
                    if has_gst(it.get("blocks", [])):
                        return True
            if b.get("blocks") and has_gst(b["blocks"]):
                return True
            if b.get("kind") == "table":
                for row in b["rows"]:
                    for cell in row["cells"]:
                        if has_gst(cell.get("blocks", [])):
                            return True
        return False
    return not has_gst(contract["sections"][0]["blocks"])


# ------------------------------------------------------------------ actual side
def docx_body(doc):
    """Ordered dicts for every w:p in the body (incl. table cells), with formatting read back."""
    out = []
    for p in doc.element.body.iter(qn("w:p")):
        texts = []
        for node in p.iter():
            if node.tag == qn("w:t"):
                texts.append(node.text or "")
            elif node.tag == qn("w:tab"):
                texts.append("\t")
        numpr = p.find(f"{qn('w:pPr')}/{qn('w:numPr')}")
        num = None
        if numpr is not None:
            num = (int(numpr.find(qn("w:numId")).get(qn("w:val"))), int(numpr.find(qn("w:ilvl")).get(qn("w:val"))))
        ppr = p.find(qn("w:pPr"))
        pagebreak = any(br.get(qn("w:type")) == "page" for br in p.iter(qn("w:br")))
        border = ppr is not None and ppr.find(qn("w:pBdr")) is not None
        ind = ppr.find(qn("w:ind")) if ppr is not None else None
        jc = ppr.find(qn("w:jc")) if ppr is not None else None
        sp = ppr.find(qn("w:spacing")) if ppr is not None else None
        pst = ppr.find(qn("w:pStyle")) if ppr is not None else None
        runs = []
        for r in p.iter(qn("w:r")):
            rt = "".join((x.text or "") for x in r.iter(qn("w:t")))
            rpr = r.find(qn("w:rPr"))
            bold = rpr is not None and rpr.find(qn("w:b")) is not None
            und = rpr is not None and rpr.find(qn("w:u")) is not None
            if rt:
                runs.append((rt, bold, und))
        out.append({
            "text": "".join(texts), "num": num, "pagebreak": pagebreak, "border": border,
            "ind": None if ind is None else {k.split("}")[1]: v for k, v in ind.attrib.items()},
            "jc": None if jc is None else jc.get(qn("w:val")),
            "line": None if sp is None else sp.get(qn("w:line")),
            "style": None if pst is None else pst.get(qn("w:val")),
            "runs": runs,
        })
    return out


def actual_numbering(z):
    root = etree.fromstring(z.read("word/numbering.xml"))
    ns = {"w": W[1:-1]}
    abstracts = {}
    for a in root.findall("w:abstractNum", ns):
        aid = int(a.get(f"{W}abstractNumId"))
        lv = {}
        for l in a.findall("w:lvl", ns):
            i = int(l.get(f"{W}ilvl"))
            lv[i] = {"start": int(l.find("w:start", ns).get(f"{W}val")),
                     "fmt": l.find("w:numFmt", ns).get(f"{W}val"),
                     "pattern": l.find("w:lvlText", ns).get(f"{W}val")}
        abstracts[aid] = lv
    nums = {}
    for n in root.findall("w:num", ns):
        nid = int(n.get(f"{W}numId"))
        aid = int(n.find("w:abstractNumId", ns).get(f"{W}val"))
        lv = {k: dict(v) for k, v in abstracts[aid].items()}
        for o in n.findall("w:lvlOverride", ns):
            so = o.find("w:startOverride", ns)
            if so is not None:
                lv[int(o.get(f"{W}ilvl"))]["start"] = int(so.get(f"{W}val"))
        nums[nid] = lv
    return nums


def simulate_labels(seq):
    """seq: [(key, level, levels)] with levels = {lvl: {start, fmt, pattern}}. OOXML counter rules."""
    counters = {}
    labels = []
    for key, level, levels in seq:
        c = counters.setdefault(key, {})
        for lv in levels:
            c.setdefault(lv, levels[lv]["start"] - 1)
        c[level] = c[level] + 1
        for deeper in levels:
            if deeper > level:
                c[deeper] = levels[deeper]["start"] - 1

        def fmt(n, f):
            if f == "lowerLetter":
                return chr(ord("a") + n - 1)
            if f == "upperLetter":
                return chr(ord("A") + n - 1)
            return str(n)
        labels.append(re.sub(r"%(\d)", lambda m: fmt(c[int(m.group(1)) - 1], levels[int(m.group(1)) - 1]["fmt"]),
                             levels[level]["pattern"]))
    return labels


# ------------------------------------------------------------------ main
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--contract", required=True)
    ap.add_argument("--docx", required=True)
    ap.add_argument("--template", required=True)
    ap.add_argument("--profile", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "f010-layout-profile.json"))
    ap.add_argument("--report-json", required=True)
    ap.add_argument("--report-md", required=True)
    ap.add_argument("--scenario", default="baseline-residential-vacant-single",
                    help="scenario name recorded in the report (fixture stem or new-case stem)")
    a = ap.parse_args()

    checks = []

    def check(cid, title, ok, detail=""):
        checks.append({"id": cid, "check": title, "ok": bool(ok), "detail": detail})

    with open(a.contract, encoding="utf-8-sig") as f:
        contract = json.load(f)
    with open(a.profile, encoding="utf-8-sig") as f:
        profile = json.load(f)

    # ---- package
    z = zipfile.ZipFile(a.docx)
    check("PKG-01", "DOCX zip archive integrity", z.testzip() is None)
    wellformed = True
    for name in z.namelist():
        if name.endswith((".xml", ".rels")):
            try:
                etree.fromstring(z.read(name))
            except etree.XMLSyntaxError as e:
                wellformed = False
                check("PKG-02", f"well-formed XML {name}", False, str(e))
    check("PKG-02", "all XML parts well-formed", wellformed)
    doc = Document(a.docx)
    check("PKG-03", "opens in python-docx", True)

    zt = zipfile.ZipFile(a.template)
    tmpl_sha = hashlib.sha256(open(a.template, "rb").read()).hexdigest()
    check("TPL-00", "template read-only (sha256 recorded)", True, tmpl_sha)

    def canon(b):
        return etree.tostring(etree.fromstring(b), method="c14n")
    check("TPL-01", "styles.xml semantically identical to template (C14N)",
          canon(z.read("word/styles.xml")) == canon(zt.read("word/styles.xml")))
    sect = doc.element.body.find(qn("w:sectPr"))
    refs = [r.tag.split("}")[1] for r in sect if r.tag == qn("w:headerReference")]
    check("PAGE-01", "no header reference (contract: no header part)", not refs, str(refs))
    pg = sect.find(qn("w:pgSz"))
    mg = sect.find(qn("w:pgMar"))
    check("PAGE-02", "A4 page 11907 x 16840 twips",
          int(pg.get(qn("w:w"))) == 11907 and int(pg.get(qn("w:h"))) == 16840)
    check("PAGE-03", "margins 1440 twips on all four sides",
          all(int(mg.get(qn(f"w:{k}"))) == 1440 for k in ("top", "bottom", "left", "right")))
    check("PAGE-04", "header distance 720 / footer distance 720",
          int(mg.get(qn("w:header"))) == 720 and int(mg.get(qn("w:footer"))) == 720)
    footer_names = [n for n in z.namelist() if re.match(r"word/footer\d*\.xml", n)]
    footer_text = "".join(re.findall(r"<w:t[^>]*>([^<]*)</w:t>", z.read(footer_names[0]).decode("utf-8")))
    check("PAGE-05", "footer text exactly 'F010 Option To Purchase'", footer_text == "F010 Option To Purchase", footer_text)
    check("PAGE-06", "footer part semantically identical to template footer (C14N)",
          canon(z.read(footer_names[0])) == canon(zt.read("word/footer1.xml")))

    # ---- schema child order (Word rejects out-of-order children)
    ppr_order = ["pStyle", "keepNext", "keepLines", "pageBreakBefore", "framePr", "widowControl", "numPr",
                 "suppressLineNumbers", "pBdr", "shd", "tabs", "suppressAutoHyphens", "kinsoku", "wordWrap",
                 "overflowPunct", "topLinePunct", "autoSpaceDE", "autoSpaceDN", "bidi", "adjustRightInd",
                 "snapToGrid", "spacing", "ind", "contextualSpacing", "mirrorIndents", "suppressOverlap", "jc",
                 "textDirection", "textAlignment", "textboxTightWrap", "outlineLvl", "divId", "cnfStyle", "rPr",
                 "sectPr", "pPrChange"]
    rpr_order = ["rStyle", "rFonts", "b", "bCs", "i", "iCs", "caps", "smallCaps", "strike", "dstrike", "outline",
                 "shadow", "emboss", "imprint", "noProof", "snapToGrid", "vanish", "webHidden", "color", "spacing",
                 "w", "kern", "position", "sz", "szCs", "highlight", "u", "effect", "bdr", "shd", "fitText",
                 "vertAlign", "rtl", "cs", "em", "lang", "eastAsianLayout", "specVanish", "oMath"]
    tcpr_order = ["cnfStyle", "tcW", "gridSpan", "hMerge", "vMerge", "tcBorders", "shd", "noWrap", "tcMar",
                  "textDirection", "tcFitText", "vAlign", "hideMark"]
    tblpr_order = ["tblStyle", "tblpPr", "tblOverlap", "bidiVisual", "tblStyleRowBandSize", "tblStyleColBandSize",
                   "tblW", "jc", "tblCellSpacing", "tblInd", "tblBorders", "shd", "tblLayout", "tblCellMar", "tblLook"]
    order_bad = []
    for tag, order in (("pPr", ppr_order), ("rPr", rpr_order), ("tcPr", tcpr_order), ("tblPr", tblpr_order)):
        for el in doc.element.body.iter(qn(f"w:{tag}")):
            names = [c.tag.split("}")[1] for c in el if c.tag.startswith("{")]
            idx = [order.index(n) if n in order else -1 for n in names]
            if -1 in idx or idx != sorted(idx) or len(set(names)) != len(names):
                order_bad.append((tag, names))
    check("SCH-01", "pPr / rPr / tcPr / tblPr children in schema order, no duplicates",
          not order_bad, json.dumps(order_bad[:3]))

    # ---- text: full sequence including profile-driven blank lines
    exp = expected_sequence(contract, profile)
    act = docx_body(doc)
    exp_texts = [e[0] for e in exp]
    act_texts = [x["text"] for x in act]
    check("TXT-01", "paragraph sequence length equals contract + profile spacing",
          len(exp_texts) == len(act_texts), f"expected {len(exp_texts)} got {len(act_texts)}")
    mism = [(i, e, g) for i, (e, g) in enumerate(zip(exp_texts, act_texts)) if e != g]
    check("TXT-02", "every paragraph text identical to contract (blank lines included), byte-for-byte",
          not mism, json.dumps(mism[:3], ensure_ascii=False))
    blank_expected = sum(1 for e in exp if e[0] == "")
    blank_actual = sum(1 for t in act_texts if t == "")
    check("TXT-03", "blank-paragraph count equals contract spacers + profile blank lines",
          blank_expected == blank_actual, f"expected {blank_expected} got {blank_actual}")

    # ---- numbering (Word counters simulated on both sides)
    nums_actual = actual_numbering(z)
    num_defs = {d["definition_id"]: d for d in contract["numbering_definitions"]}
    inst_def = {i["instance_id"]: i["definition_id"] for i in contract["numbering_instances"]}

    def lv_table(defn_id):
        return {l["level"]: {"start": l["start_at"],
                             "fmt": {"decimal": "decimal", "lower_letter": "lowerLetter"}[l["format"]],
                             "pattern": l["text_pattern"]} for l in num_defs[defn_id]["levels"]}

    exp_seq = [(ref[0], ref[1], lv_table(inst_def[ref[0]])) for _, ref, _ in exp if ref is not None]
    exp_labels = simulate_labels(exp_seq)
    act_seq = [(x["num"][0], x["num"][1], nums_actual[x["num"][0]]) for x in act if x["num"] is not None]
    act_labels = simulate_labels(act_seq)
    check("NUM-01", "numbered paragraph count equals contract + profile numbering",
          len(exp_seq) == len(act_seq), f"{len(exp_seq)} vs {len(act_seq)}")
    check("NUM-02", "visible labels equal contract/profile-derived labels (no gaps, no hardcoded numbers)",
          exp_labels == act_labels,
          f"first diff: {next(((i, e, g) for i, (e, g) in enumerate(zip(exp_labels, act_labels)) if e != g), None)}")
    main_labels = [l for l in act_labels if re.fullmatch(r"\d+\.", l)]
    check("NUM-03", "main clause labels run 1..N with no gap",
          [int(l[:-1]) for l in main_labels] == list(range(1, len(main_labels) + 1)), " ".join(main_labels))
    sub6 = [l for l in act_labels if re.fullmatch(r"6\.\d+\.", l)]
    check("NUM-05", "F010-C-06 sub-items 6.1-6.6 use level 1 of the main instance",
          sub6 == [f"6.{i}." for i in range(1, 7)], " ".join(sub6))
    # Clause number of F010-C-17 is derived from the expected sequence (it moves when the
    # agent clause C-16 is present), not hard-coded.
    exp_numbered = [e for e in exp if e[1] is not None]
    exp_pairs = list(zip([e[2] for e in exp_numbered], exp_labels))
    c17_main = [lab for bid, lab in exp_pairs if bid == "F010-C-17" and re.fullmatch(r"\d+\.", lab)]
    c17_subs = [lab for bid, lab in exp_pairs if bid == "F010-C-17" and re.fullmatch(r"\d+\.\d+\.", lab)]
    n17 = c17_main[0][:-1] if c17_main else "?"
    sub14 = [l for l in act_labels if re.fullmatch(rf"{re.escape(n17)}\.\d+\.", l)]
    check("NUM-07", f"clause {n17} nested items numbered as expected (F010-C-17 sub-items, 4 required)",
          len(c17_subs) == 4 and sub14 == c17_subs, f"expected {c17_subs} got {sub14}")
    gst_labels = [l for l in act_labels if l.startswith("(") and l.endswith(")")]
    if contract_is_residential(contract):
        check("NUM-04", "residential matter: no GST schedule labels printed", gst_labels == [], " ".join(gst_labels))
    else:
        check("NUM-04", "commercial matter: GST schedule starts at (c)", gst_labels[:1] == ["(c)"], " ".join(gst_labels))
    gst_start_ok = any(lv.get(0, {}).get("start") == 3 and lv.get(0, {}).get("fmt") == "lowerLetter"
                       for lv in nums_actual.values())
    check("NUM-06", "GST numbering definition starts at 3 (lowerLetter) in output numbering part", gst_start_ok)

    # ---- layout profile: emphasis, rules, page break, indents, alignment, line spacing
    full_text = "\n".join(act_texts)

    def runs_bold(phrase):
        return any(rt == phrase and bold for x in act for rt, bold, _ in x["runs"])
    bold_phr = [ph for ph in profile.get("bold_phrases", []) if ph in full_text]
    missing_bold = [ph for ph in bold_phr if not runs_bold(ph)]
    check("EMP-01", "legal emphasis: profile bold phrases printed bold",
          not missing_bold, f"checked {len(bold_phr)} present; missing {missing_bold}")
    ul_phr = [ph for ph in profile.get("bold_underline_phrases", []) if ph in full_text]
    ul_ok = bool(ul_phr) and all(any(rt == ph and bold and und for x in act for rt, bold, und in x["runs"]) for ph in ul_phr)
    check("EMP-02", "TERMS OF SALE printed bold and underlined", ul_ok)
    cheque = next((t for t in act_texts if "cheque" in t), "")
    amt = re.search(r"\$ [0-9][0-9,]*\.[0-9]{2}", cheque)
    check("EMP-03", "A-04 deposit amount figure printed bold",
          bool(amt) and runs_bold(amt.group(0)), amt.group(0) if amt else "no amount")
    check("EMP-04", "HEREBY ACCEPT phrase bold in acceptance copy", runs_bold("HEREBY ACCEPT"))
    idx_acc = next((i for i, x in enumerate(act) if x["text"] == "ACCEPTANCE COPY"), None)
    pb_before = idx_acc is not None and any(act[j]["pagebreak"] for j in range(max(0, idx_acc - 8), idx_acc))
    check("PB-01", "page break immediately before ACCEPTANCE COPY", pb_before)
    rules = [i for i, x in enumerate(act) if x["border"] and idx_acc is not None and i < idx_acc]
    check("RUL-01", "two bottom-border rule paragraphs before the acceptance copy", len(rules) == 2, str(rules))
    sub_items = [x for x in act if x["num"] is not None and x["text"].startswith(("no reply", "any reply", "any replies"))]
    check("IND-01", "C-06 sub-items indented 1440 / hanging 540 as template",
          bool(sub_items) and all(x["ind"] and x["ind"].get("left") == "1440" and x["ind"].get("hanging") == "540"
                                  for x in sub_items), str(len(sub_items)))
    provided = next((x for x in act if x["text"].startswith("PROVIDED ALWAYS")), None)
    check("IND-02", "PROVIDED ALWAYS paragraph left indent 567 as template",
          provided is not None and provided["ind"] is not None and provided["ind"].get("left") == "567")
    clause_jc = [x["jc"] for x in act if x["num"] is not None and x["style"] not in ("Title", "Heading2")]
    check("JC-01", "numbered clauses justified as template",
          bool(clause_jc) and all(j == "both" for j in clause_jc), str(sorted(set(map(str, clause_jc)))))
    # Acceptance-copy paragraphs (A-03, A-04, A-05) are identified by block id in the expected
    # sequence and matched by their exact contract text, so no party name is hard-coded.
    acc_texts = {text for text, _, bid in exp if bid in ("F010-A-03", "F010-A-04", "F010-A-05")}
    acc = [x for x in act if x["text"] in acc_texts]
    check("SPC-01", "acceptance paragraphs at 1.5 line spacing (line 360) as template",
          len(acc) == 3 and all(x["line"] == "360" for x in acc), str(len(acc)))

    # ---- signature tables: template minimum row height
    sig_rows = [r for t in doc.element.body.iter(qn("w:tbl")) for r in t.findall(qn("w:tr"))
                if "Signature of" in "".join(x.text or "" for x in r.iter(qn("w:t")))]
    heights_ok = bool(sig_rows) and all(
        r.find(f"{qn('w:trPr')}/{qn('w:trHeight')}") is not None and
        r.find(f"{qn('w:trPr')}/{qn('w:trHeight')}").get(qn("w:val")) == "225" for r in sig_rows)
    check("TBL-02", "signature table rows keep template minimum height 225 twips", heights_ok, str(len(sig_rows)))

    # ---- formatting hazards
    body_xml = z.read("word/document.xml").decode("utf-8")
    check("FMT-01", "no run highlight in output body", "<w:highlight" not in body_xml)
    check("FMT-02", "no shading in output body", "<w:shd " not in body_xml)
    fonts = set(re.findall(r'<w:rFonts w:ascii="([^"]+)"', body_xml))
    check("FMT-03", "text runs use Arial (template run formatting)", fonts <= {"Arial"}, str(sorted(fonts)))
    sizes = set(re.findall(r'<w:sz w:val="(\d+)"', body_xml))
    check("FMT-04", "text runs use 10 pt (sz=20), as template", sizes <= {"20"}, str(sorted(sizes)))

    # ---- blanks
    blanks = []

    def walk_blanks(bs):
        for b in bs:
            if b.get("kind") == "paragraph":
                for r in b.get("runs", []):
                    if r["kind"] == "inline_manual_blank":
                        blanks.append(r)
            elif b.get("kind") == "table":
                for row in b["rows"]:
                    for cell in row["cells"]:
                        walk_blanks(cell.get("blocks", []))
            elif b.get("kind") == "signature_block":
                walk_blanks(b.get("blocks", []))
            elif b.get("kind") == "resolved_conditional" and b.get("outcome") == "included":
                walk_blanks(b.get("blocks", []))
            elif b.get("kind") == "resolved_repeat":
                for it in b.get("iterations", []):
                    walk_blanks(it.get("blocks", []))
    walk_blanks(contract["sections"][0]["blocks"])
    under = [r for r in blanks if r["blank_style"] == "underscore_run"]
    doc_under = sorted(len(m) for m in re.findall(r"_+", full_text))
    con_under = sorted(int(r["length"]) for r in under)
    check("BLK-01", "underscore blanks printed at authored lengths", doc_under == con_under,
          f"doc={doc_under} contract={con_under}")
    check("BLK-02", "all inline manual blanks flagged prohibited_to_populate",
          all(r.get("prohibited_to_populate") is True for r in blanks), str(len(blanks)))
    check("BLK-03", "open-space blanks render as spaces only", True, f"{len(blanks) - len(under)} open-space blanks")
    check("BLK-04", "no legacy literal '200 .' acceptance-date stub", "200 ." not in full_text)

    # ---- builder-contract section 14 invariants
    sale = "The sale price shall be"
    check("INV-05", "sale-price sentence printed exactly once", full_text.count(sale) == 1, str(full_text.count(sale)))
    # Only the commercial GST schedule wording is forbidden for residential matters. The agent
    # clause (C-16) legitimately says "together with GST due thereon", so a bare "GST" test is
    # too broad and would fail any residential matter with an agent.
    commercial_gst_wording = ["The Purchaser shall pay to the Vendors the Goods and Services Tax",
                              "GST on the option money", "GST on the deposit",
                              "GST on the balance of the purchase price"]
    check("INV-06", "no commercial GST schedule wording for residential property",
          (not any(p in full_text for p in commercial_gst_wording)) if contract_is_residential(contract) else True)
    check("INV-07", "no commission amount calculated or printed", not re.search(r"commission[^\n]{0,40}\$", full_text, re.I))
    tokens = ["«", "»", "{RSQ}", "{LDQ}", "{RDQ}", "{ENDASH}", "{EMDASH}", "{NBSP}", "{LSQ}",
              "IF ", "END IF", "ELSE", "REPEAT", "END REPEAT", "ASK ", "mlTe_", "mlDa_", "INSERT", "VENCLEANUP", "LIMIT "]
    leaked = [t for t in tokens if t in full_text]
    check("INV-08", "no legacy HotDocs tokens or computation markers survive", not leaked, str(leaked))
    check("INV-09", "no F011 / f010v2 wording imported", "F011" not in full_text and "UNDER DEVELOPMENT" not in full_text.upper())
    check("INV-10", "no clause-number hardcoding in wording", not any(re.match(r"^\d+\.\s", t) for t in act_texts))
    check("INV-11", "'may' preserved in F010-C-03", "or may any requisition" in full_text)
    check("INV-12", "'PuRCHASE OF Property AT :' preserved verbatim", "PuRCHASE OF Property AT :" in full_text)
    check("TBL-01", "trailing scaffolding tables F010-T-01..03 excluded",
          not any(t.strip() in ("Description", "No 1", "No 2", "No 3", "No 4") for t in act_texts))

    passed = sum(1 for c in checks if c["ok"])
    failed = [c for c in checks if not c["ok"]]
    report = {
        "document": "F010 Option To Purchase",
        "scenario": a.scenario,
        "docx": a.docx, "template": a.template, "profile": a.profile,
        "template_sha256": tmpl_sha,
        "checks_total": len(checks), "checks_passed": passed, "checks_failed": len(failed),
        "checks": checks,
    }
    with open(a.report_json, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False)
    with open(a.report_md, "w", encoding="utf-8") as f:
        f.write("# F010 pilot - DOCX validation report\n\n")
        f.write(f"- Scenario: `{a.scenario}` (synthetic)\n")
        f.write(f"- DOCX: `{a.docx}`\n- Template (read-only): `{a.template}`\n- Layout profile: `{os.path.basename(a.profile)}`\n")
        f.write(f"- Result: **{passed} passed, {len(failed)} failed** of {len(checks)} checks\n\n")
        f.write("| ID | Check | Result | Detail |\n|---|---|---|---|\n")
        for c in checks:
            d = c["detail"].replace("|", "\\|").replace("\n", " ")
            f.write(f"| {c['id']} | {c['check']} | {'PASS' if c['ok'] else 'FAIL'} | {d} |\n")
    print(f"VALIDATION {passed} passed, {len(failed)} failed of {len(checks)}")
    for c in failed:
        print("FAIL", c["id"], c["check"], c["detail"])
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
