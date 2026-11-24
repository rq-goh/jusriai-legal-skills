#!/usr/bin/env python3
"""
Independent F011 DOCX validator (Step 28).

Reads the .docx package directly (zipfile + lxml). It does NOT import the renderer.
Expectations come from three independent sources:
  1. the ORIGINAL legacy f011.docx: wording, table grids, footer, page setup, numbering definitions;
  2. the preflight matter fixture for the scenario: gating facts and amounts;
  3. the F011 builder contract and Step 27 checkpoint: clause counts and numbering anchors.
The Step 27 assembly is used only for ASM-EQ-*: the DOCX body must equal the assembly text.

Every check is PASS or FAIL. INFO lines record facts that need a decision, not a verdict.
No visual fidelity is claimed: no rendered comparison was possible (no Word or LibreOffice).
Numbering as Word displays it is MODELLED from the source definitions and the spec anchors.

Usage:
  python validate_f011_docx.py --docx OUT.docx --fixture FIXTURE.json --assembly ASM.json
                               [--source legacy/.../f011.docx] [--report OUT.json] [--md OUT.md]
"""

import argparse
import datetime
import json
import os
import re
import sys
import zipfile

from lxml import etree

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
SOURCE_DOCX = os.path.join(REPO, "legacy", "document-families", "f011-option-under-development", "docx", "f011.docx")
W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
R = "{http://schemas.openxmlformats.org/officeDocument/2006/relationships}"
NS = {"w": W[1:-1]}

FOOTER_TEXT = "F011 Option for Property under Development "
TITLE = "F011 Option for Property under Development"
TEXT_WIDTH = 11907 - 2 * 1440  # 9027 twips
PRIVACY_PATTERN = "@"  # generic: no e-mail address anywhere in the package.
# The personal names carried by the ORIGINAL template's metadata are read at run time from the source
# DOCX (see validate()), so no personal name is written into this file.
TOKEN_RX = re.compile(r"«([^»]*)»")

# Hand-written expectations for fixture amounts (independent of the renderer and of num2words).
WORDS = {
    8000: "Eight Thousand Dollars",
    15000: "Fifteen Thousand Dollars",
    22000: "Twenty Two Thousand Dollars",
    800000: "Eight Hundred Thousand Dollars",
    1500000: "One Million Five Hundred Thousand Dollars",
    2200000: "Two Million Two Hundred Thousand Dollars",
}
GRID_SALE = (6723,)          # F011-S-03 recital table, 1 x 1
GRID_VENDOR = (4361, 4678)   # F011-X-02 vendor execution table, 3 x 2
GRID_PURCHASER = (4361, 4252)  # F011-A-07 purchaser execution table, 3 x 2


def fig(v):
    return "{:,.2f}".format(float(v))


def month_date(iso):
    d = datetime.date.fromisoformat(iso)
    return f"{d.day} {d.strftime('%B')} {d.year}"


def norm(s):
    return re.sub(r"\s+", " ", s.replace("\t", " ")).strip()


def squash(s):
    return re.sub(r"\s+", "", s)


class Results:
    def __init__(self):
        self.items = []

    def add(self, tid, group, ok, title, detail=""):
        self.items.append({"id": tid, "group": group, "result": "PASS" if ok else "FAIL",
                           "title": title, "detail": detail})

    def info(self, tid, group, title, detail=""):
        self.items.append({"id": tid, "group": group, "result": "INFO", "title": title, "detail": detail})

    def summary(self):
        p = sum(1 for i in self.items if i["result"] == "PASS")
        f = sum(1 for i in self.items if i["result"] == "FAIL")
        n = sum(1 for i in self.items if i["result"] == "INFO")
        return {"pass": p, "fail": f, "info": n, "total_checks": p + f}


# ---------- package and XML ------------------------------------------------------------
def read_package(path):
    with zipfile.ZipFile(path) as z:
        names = z.namelist()
        parts = {n: z.read(n) for n in names}
        bad = z.testzip()
    return names, parts, bad


def ptext(p):
    out = []
    for el in p.iter():
        if el.tag == W + "t":
            out.append(el.text or "")
        elif el.tag == W + "tab":
            out.append("\t")
        elif el.tag == W + "br" and el.get(W + "type") is None:
            out.append("\n")
    return "".join(out)


def para_info(p):
    pstyle = p.find("w:pPr/w:pStyle", NS)
    numpr = p.find("w:pPr/w:numPr", NS)
    num = None
    if numpr is not None:
        nid = numpr.find("w:numId", NS)
        lvl = numpr.find("w:ilvl", NS)
        if nid is not None:
            num = (nid.get(W + "val"), int(lvl.get(W + "val")) if lvl is not None else 0)
    ind = p.find("w:pPr/w:ind", NS)
    jc = p.find("w:pPr/w:jc", NS)
    return {
        "text": ptext(p),
        "style": pstyle.get(W + "val") if pstyle is not None else None,
        "num": num,
        "indent_left": ind.get(W + "left") if ind is not None else None,
        "first_line": ind.get(W + "firstLine") if ind is not None else None,
        "jc": jc.get(W + "val") if jc is not None else None,
    }


def table_info(tbl):
    grid = tuple(int(g.get(W + "w")) for g in tbl.findall("w:tblGrid/w:gridCol", NS))
    rows = []
    for tr in tbl.findall("w:tr", NS):
        cells = []
        for tc in tr.findall("w:tc", NS):
            w = tc.find("w:tcPr/w:tcW", NS)
            cells.append({"width": int(w.get(W + "w")) if w is not None else None,
                          "paras": [para_info(p) for p in tc.findall("w:p", NS)]})
        rows.append(cells)
    return {"grid": grid, "rows": rows}


def body_model(xml_bytes):
    root = etree.fromstring(xml_bytes)
    body = root.find("w:body", NS)
    items = []
    for ch in body:
        if ch.tag == W + "p":
            items.append(("p", para_info(ch)))
        elif ch.tag == W + "tbl":
            items.append(("tbl", table_info(ch)))
    return items, body.find("w:sectPr", NS), root


def all_body_paragraph_texts(items):
    out = []
    for kind, it in items:
        if kind == "p":
            out.append(it["text"])
        else:
            for row in it["rows"]:
                for cell in row:
                    out.extend(p["text"] for p in cell["paras"])
    return out


def rels_map(parts):
    rels = etree.fromstring(parts["word/_rels/document.xml.rels"])
    return {r.get("Id"): r.get("Target") for r in rels}


def part_text(parts, rid, rmap, hdr=False):
    tgt = rmap.get(rid)
    if not tgt:
        return None, None
    root = etree.fromstring(parts["word/" + tgt])
    return root, "".join(ptext(p) for p in root.iter(W + "p"))


def lvl_sig(lvl):
    if lvl is None:
        return None
    ind = lvl.find("w:pPr/w:ind", NS)
    return (lvl.find("w:start", NS).get(W + "val"), lvl.find("w:numFmt", NS).get(W + "val"),
            lvl.find("w:lvlText", NS).get(W + "val"), ind.get(W + "left"), ind.get(W + "hanging"))


def numbering_index(numbering_root):
    lv0 = {}
    for an in numbering_root.findall("w:abstractNum", NS):
        lv0[an.get(W + "abstractNumId")] = an.find("w:lvl[@w:ilvl='0']", NS)
    n2a = {n.get(W + "numId"): n.find("w:abstractNumId", NS).get(W + "val")
           for n in numbering_root.findall("w:num", NS)}
    return lv0, n2a


def count_kind(obj, kind):
    n = 0
    if isinstance(obj, list):
        for x in obj:
            n += count_kind(x, kind)
    elif isinstance(obj, dict):
        if obj.get("kind") == kind:
            n += 1
        for v in obj.values():
            n += count_kind(v, kind)
    return n


def flatten_assembly(blocks):
    out = []
    for b in blocks:
        k = b.get("kind")
        if k in ("paragraph", "numbered_paragraph"):
            out.append(runs_text(b.get("runs", [])))
        elif k == "table":
            for row in b["rows"]:
                for cell in row["cells"]:
                    out.extend(flatten_assembly(cell.get("blocks", [])))
        elif k == "signature_block":
            out.extend(flatten_assembly(b.get("blocks", [])))
        elif k == "resolved_conditional":
            if b.get("outcome") == "included":
                out.extend(flatten_assembly(b.get("blocks", [])))
        elif k == "resolved_repeat":
            for it in b.get("iterations", []):
                out.extend(flatten_assembly(it.get("blocks", [])))
    return out


def runs_text(runs):
    parts = []
    for r in runs:
        if r.get("kind") == "run":
            parts.append(r.get("text", ""))
        elif r.get("kind") == "inline_manual_blank" and r.get("blank_style") == "underscore_run":
            parts.append("_" * int(r["length"]))
    return "".join(parts)


# ---------- fixture gates -----------------------------------------------------------------
def gates_from_fixture(fx):
    prop = fx["property"]
    f011 = fx.get("document_specific", {}).get("f011", {})
    return {
        "occupancy": prop["occupancy"],
        "commercial": prop["use_type"] == "commercial",
        "residential": prop["use_type"] == "residential",
        "landed": prop["building_type"] == "landed",
        "flat": prop["building_type"] == "flat",
        "address": prop["address"],
        "agent": fx.get("agent"),
        "tax_answered": "property_tax_stakeholding_amount" in f011,
        "tax_amount": f011.get("property_tax_stakeholding_amount"),
        "nominee": bool(fx["option"].get("nominee_permitted")),
        "furniture": bool(fx["option"].get("furniture_included")),
        "vendors": fx["vendors"]["entries"],
        "purchasers": fx["purchasers"]["entries"],
        "tenant": fx.get("tenancy"),
        "fee": fx["option"]["fee_amount"],
        "price": fx["sale"]["price_amount"],
        "payable_on_exercise": fx["deposit"].get("amount_payable_on_exercise"),
        "developer": f011.get("developer_name"),
        "dev_date": f011.get("developer_agreement_date"),
        "completion": fx["completion"],
        "option_period_days": fx["option"].get("period_days"),
    }


# ---------- validation --------------------------------------------------------------------
def validate(docx_path, fixture_path, assembly_path, source_path=SOURCE_DOCX):
    res = Results()
    with open(fixture_path, encoding="utf-8") as f:
        fx = json.load(f)
    with open(assembly_path, encoding="utf-8") as f:
        asm = json.load(f)
    g = gates_from_fixture(fx)
    n_p = len(g["purchasers"])
    n_v = len(g["vendors"])
    occ = g["occupancy"]

    # PKG
    names, parts, bad = read_package(docx_path)
    res.add("PKG-01", "package", bad is None, "zip container integrity (testzip)", f"first bad entry: {bad}")
    required = ["[Content_Types].xml", "_rels/.rels", "word/document.xml", "word/styles.xml",
                "word/numbering.xml", "word/settings.xml", "word/_rels/document.xml.rels"]
    missing = [r for r in required if r not in names]
    res.add("PKG-02", "package", not missing, "required package parts present", f"missing: {missing}")
    malformed = []
    for n in names:
        if n.endswith((".xml", ".rels")):
            try:
                etree.fromstring(parts[n])
            except etree.XMLSyntaxError as e:
                malformed.append(f"{n}: {e}")
    res.add("PKG-03", "package", not malformed, "every XML part is well-formed", "; ".join(malformed[:3]))
    rmap = rels_map(parts)
    dangling = [t for t in rmap.values() if t and not t.startswith("http") and ("word/" + t) not in names]
    res.add("PKG-04", "package", not dangling, "document relationships resolve to package parts", f"unresolved: {dangling}")
    ct = parts["[Content_Types].xml"].decode("utf-8")
    hdr_parts = [n for n in names if re.match(r"word/header\d*\.xml$", n)]
    ftr_parts = [n for n in names if re.match(r"word/footer\d*\.xml$", n)]
    res.add("PKG-05", "package", bool(hdr_parts) and bool(ftr_parts) and
            all(("/" + n) in ct for n in hdr_parts + ftr_parts),
            "header and footer parts declared in content types", f"headers={hdr_parts} footers={ftr_parts}")
    core = parts.get("docProps/core.xml", b"").decode("utf-8", "replace")
    title = re.search(r"<dc:title>(.*?)</dc:title>", core)
    creator = re.search(r"<dc:creator>(.*?)</dc:creator>", core)
    lastmod = re.search(r"<cp:lastModifiedBy>(.*?)</cp:lastModifiedBy>", core)
    res.add("PKG-06", "package", title is not None and title.group(1) == TITLE,
            "document title set to the F011 title", f"title={title.group(1) if title else None}")
    # Needles: any e-mail-like '@', plus the personal creator and last-modifier names of the ORIGINAL
    # template (read from its own core.xml), so none of them can survive into an output.
    with zipfile.ZipFile(source_path) as _sz:
        src_core = _sz.read("docProps/core.xml").decode("utf-8", "replace") if "docProps/core.xml" in _sz.namelist() else ""
    personal = set()
    for tag in ("dc:creator", "cp:lastModifiedBy"):
        m = re.search(rf"<{tag}>(.*?)</{tag}>", src_core)
        if m and m.group(1).strip():
            personal.add(m.group(1).strip().lower())
    needles = [PRIVACY_PATTERN] + sorted(personal)
    leaks = sorted({n for n in names if not n.endswith("theme1.xml")
                    for needle in needles if needle.encode() in parts[n].lower()})
    res.add("PRIV-01", "privacy", not leaks, "no personal names (from the source metadata) or e-mail addresses in any package part",
            f"parts with a personal needle: {leaks[:5]}")
    res.add("PRIV-02", "privacy", creator is not None and "renderer" in creator.group(1) and
            lastmod is not None and "renderer" in lastmod.group(1),
            "creator and lastModifiedBy are the neutral renderer name",
            f"creator={creator.group(1) if creator else None}; lastModifiedBy={lastmod.group(1) if lastmod else None}")

    items, sect, root = body_model(parts["word/document.xml"])
    src_items, src_sect, src_root = body_model(zipfile.ZipFile(source_path).read("word/document.xml"))
    with zipfile.ZipFile(source_path) as sz:
        src_parts = {n: sz.read(n) for n in sz.namelist()}
    src_rmap = rels_map(src_parts)

    # PAGE
    pg, pm = sect.find("w:pgSz", NS), sect.find("w:pgMar", NS)
    spg, spm = src_sect.find("w:pgSz", NS), src_sect.find("w:pgMar", NS)
    geo = [pg.get(W + "w"), pg.get(W + "h"), pm.get(W + "top"), pm.get(W + "bottom"),
           pm.get(W + "left"), pm.get(W + "right"), pm.get(W + "header"), pm.get(W + "footer")]
    sgeo = [spg.get(W + "w"), spg.get(W + "h"), spm.get(W + "top"), spm.get(W + "bottom"),
            spm.get(W + "left"), spm.get(W + "right"), spm.get(W + "header"), spm.get(W + "footer")]
    res.add("PAGE-01", "layout", geo == sgeo and geo[0] == "11907" and geo[1] == "16840",
            "A4 page size, margins and header/footer distances equal the original",
            f"output={geo} source={sgeo}")
    res.add("PAGE-02", "layout", len(root.findall(".//w:sectPr", NS)) == 1, "exactly one section, as in the source")

    # HDR / FTR
    hdr_ref = sect.find("w:headerReference[@w:type='default']", NS)
    ftr_ref = sect.find("w:footerReference[@w:type='default']", NS)
    hroot, hdr_text = part_text(parts, hdr_ref.get(R + "id"), rmap) if hdr_ref is not None else (None, "")
    froot, ftr_text = part_text(parts, ftr_ref.get(R + "id"), rmap) if ftr_ref is not None else (None, None)
    instr = [t.text.strip() for t in hroot.iter(W + "instrText")] if hroot is not None else []
    fld = [f.get(W + "fldCharType") for f in hroot.iter(W + "fldChar")] if hroot is not None else []
    res.add("HDR-01", "header", instr == ["PAGE"] and fld == ["begin", "separate", "end"],
            "header carries a real PAGE field (begin, instrText, separate, end)",
            f"instrText={instr} fldChar={fld}")
    res.add("HDR-02", "header", "SYNTHETIC DEVELOPMENT DRAFT" in (hdr_text or "") and
            "NOT AN APPROVED LEGAL INSTRUMENT" in (hdr_text or ""), "draft label present in header",
            (hdr_text or "")[:100])
    src_ftr_ref = src_sect.find("w:footerReference[@w:type='default']", NS)
    _, src_ftr = part_text(src_parts, src_ftr_ref.get(R + "id"), src_rmap) if src_ftr_ref is not None else (None, None)
    res.add("FTR-01", "footer", ftr_text == FOOTER_TEXT and ftr_text == src_ftr,
            "footer text identical to the original footer", f"output={ftr_text!r} source={src_ftr!r}")

    # LEG: wording against the original
    out_all = all_body_paragraph_texts(items) + [hdr_text or "", ftr_text or ""]
    out_lines = [norm(t) for t in out_all]
    out_blob = " ".join(out_lines)
    out_squash = squash("".join(out_all))

    # Conditional depth is tracked ACROSS paragraphs: an IF opened in one paragraph and closed
    # in a later one (for example the GST schedule, source P019 to P025) makes the paragraphs
    # between them conditional, even when they carry no token themselves.
    fixed, depth0 = [], []
    depth = 0
    for k, it in src_items:
        if k != "p":
            continue
        t = it["text"]
        toks = list(TOKEN_RX.finditer(t))
        if not toks:
            if t.strip() and depth == 0:
                fixed.append(t)
            continue
        pos = 0
        for m in toks:
            lit = t[pos:m.start()]
            if depth == 0 and norm(lit):
                depth0.append(lit)
            tok = m.group(1)
            if tok.startswith("IF "):
                depth += 1
            elif tok == "END IF":
                depth = max(0, depth - 1)
            pos = m.end()
        if depth == 0 and norm(t[pos:]):
            depth0.append(t[pos:])
    stub = "Dated this\t\tday of\t\t\t\t200 ."
    fixed_check = [f for f in fixed if f != stub]
    missing_fixed = [norm(f)[:70] for f in fixed_check if norm(f) not in out_blob]
    res.add("LEG-01", "wording", not missing_fixed,
            f"{len(fixed_check)} token-free source paragraphs printed verbatim (tabs and whitespace normalised)",
            f"missing: {missing_fixed[:6]}")
    res.add("LEG-02", "wording", not re.search(r"\b200\s*\.", " ".join(out_lines)) and "Dated this" in out_blob,
            "obsolete '200 .' acceptance-year stub is not printed", "")
    seg_checked = [d for d in depth0 if len(norm(d)) >= 12]
    missing_seg = [norm(d)[:80] for d in seg_checked if norm(d) not in out_blob]
    res.add("LEG-03", "wording", not missing_seg,
            f"{len(seg_checked)} unconditional literal segments from token paragraphs appear in the DOCX",
            f"missing: {missing_seg[:8]}")
    distinct = ["investigate or may any requisition", "PuRCHASE OF Property AT :", "Each party shall bear the stamp duty",
                "fourteen (14) days before the date of completion", "seven (7) days before the date of completion",
                "three weeks before the date fixed for completion", "on completion:-",
                "withholding tax on the deposit paid to the Comptroller"]
    miss = [d for d in distinct if d not in out_blob]
    res.add("LEG-04", "wording", not miss, "distinctive F011 wording and timing preserved verbatim", f"missing: {miss}")

    # TOK: printed text must carry no unresolved HotDocs token, control word, trace id or legacy field name
    tok_rx = {
        "guillemet": r"[«»]",
        "control word": r"\b(END IF|ELSE IF|END REPEAT|ANSWERED|ASK [A-Z]|REPEAT [A-Z])\b",
        "replacement character": "�",
        "trace identifier": r"F011-[A-Z]",
        "legacy field name": r"\b(PurName|VenName|PurAdd|VenAdd|OptionAmt|PropPrice|PropAdd|OPTIONEXERCISEAMT|VENCLEANUPCOMP)\b",
    }
    tok_hits = [k for k, rx in tok_rx.items() if re.search(rx, "\n".join(out_all))]
    res.add("TOK-01", "tokens", not tok_hits,
            "no unresolved HotDocs token, control word, replacement character, trace id or legacy field name in printed text",
            f"hits: {tok_hits}")
    # Needles are F010-only terms. "Option to Purchase" is NOT a needle: the original F011 A-03 text
    # itself reads "contained in this Option to Purchase" (verified against the source), so it is F011 wording.
    f010_only = ["MCST", "Management Corporation", "valuer", "Valuer"]
    f010_hits = [w for w in f010_only if w in "\n".join(out_all)]
    res.add("EXCL-01", "scope", not f010_hits, "no F010-only wording (MCST, valuer)", f"hits: {f010_hits}")
    src_a03 = [it["text"] for k, it in src_items if k == "p" and "Option to Purchase" in it["text"]]
    res.info("SRC-OBS-01", "wording", "source wording refers to 'this Option to Purchase' in A-03 (preserved; for lawyer review)",
             f"source paragraphs containing the phrase: {len(src_a03)}. The document title is 'Option for Property under Development'. Not changed.")

    # Money and dates from the fixture
    fee_w, price_w = WORDS.get(int(g["fee"])), WORDS.get(int(g["price"]))
    res.add("MON-01", "money", fee_w is not None and f"{fee_w} only ({fig(g['fee'])})" in out_blob,
            "option money: words then figures (S-09 and C-08) match fixture",
            f"expected '{fee_w} only ({fig(g['fee'])})'")
    res.add("MON-02", "money", price_w is not None and f"Singapore Dollars {price_w} (${fig(g['price'])})" in out_blob,
            "sale price: words then figures (C-01) match fixture", f"expected 'Singapore Dollars {price_w} (${fig(g['price'])})'")
    cheque = [t for t in out_all if t.startswith("We enclose our cheque")]
    exp = g["payable_on_exercise"]
    res.add("MON-03", "money", bool(cheque) and fig(exp) in cheque[0],
            "F011-A-04 prints the CALC-006 deposit amount (amount_payable_on_exercise) in figures",
            f"expected {fig(exp)}; line: {cheque[0][:100] if cheque else None!r}")
    res.add("DATE-01", "dates", month_date(g["dev_date"]) in out_blob and (g["developer"] or "") in out_blob,
            "F011-C-04 Original Agreement date and developer name match fixture",
            f"expected '{month_date(g['dev_date'])}' and '{g['developer']}'")
    comp = g["completion"]
    if comp.get("scheduled_date") and comp.get("period_input_side") == "date":
        res.add("DATE-02", "dates", month_date(comp["scheduled_date"]) in out_blob,
                "F011-C-05 fixed completion date matches fixture", month_date(comp["scheduled_date"]))
    if comp.get("period_weeks") is not None:
        res.add("DATE-03", "dates", f"expiring {comp['period_weeks']} weeks from" in out_blob,
                "F011-C-05 completion period in weeks matches fixture", f"{comp['period_weeks']} weeks")
    days = g["option_period_days"]
    if days is not None:
        res.add("DATE-04", "dates", f"({days}) days" in out_blob, "F011-C-11 option period figures match fixture",
                f"{days} days")
    res.add("CASE-01", "wording", all(v["name"].upper() in out_blob for v in g["vendors"]) and
            all(p["name"].upper() in out_blob for p in g["purchasers"]),
            "party names printed in uppercase in recital and signature blocks", "")

    # Branches (gates from the fixture)
    branches = {"no_top": "entered into between the Vendor and the Developers",
                "vacant": "is sold with vacant possession to be delivered on completion",
                "tenanted": "is sold subject to the existing Tenancy between the Vendor and"}
    present = [k for k, v in branches.items() if v in out_blob]
    res.add("BR-01", "branch", present == [occ], "F011-C-10 prints exactly the branch for the occupancy",
            f"occupancy={occ}; present={present}")
    if occ == "tenanted":
        res.add("BR-02", "branch", g["tenant"]["tenant_name"] in out_blob and
                month_date(g["tenant"]["agreement_date"]) in out_blob,
                "tenanted branch names the tenant and the tenancy date", g["tenant"]["tenant_name"])
    c25 = "If required by the Purchaser, the Vendor shall permit the Purchaser"
    res.add("BR-03", "branch", (c25 in out_blob) == (occ != "no_top"),
            "F011-C-25 access clause present exactly when occupancy is not no_top",
            f"occupancy={occ}; present={c25 in out_blob}")
    gst = "The Purchaser shall pay to the Vendors the Goods and Services Tax"
    res.add("BR-04", "branch", (gst in out_blob) == g["commercial"],
            "commercial GST sentence and schedule exactly when property is commercial", f"commercial={g['commercial']}")
    sale_n = sum(1 for t in out_all if t.startswith("The sale price shall be Singapore Dollars"))
    res.add("BR-05", "branch", sale_n == 1, "sale-price sentence prints exactly once", f"count={sale_n}")
    res.add("BR-06", "branch", ("AND / OR NOMINEE" in out_blob) == g["nominee"],
            "nominee wording follows option.nominee_permitted", f"nominee_permitted={g['nominee']}")
    res.add("BR-07", "branch", ("inclusive of the furniture and fixtures" in out_blob) == g["furniture"],
            "furniture inventory phrase follows option.furniture_included", f"furniture_included={g['furniture']}")
    agent_on = "The Vendor agree to pay to" in out_blob
    res.add("BR-08", "branch", agent_on == bool(g["agent"]), "F011-C-14 agent clause present exactly when an agent is answered",
            f"agent answered={bool(g['agent'])}")
    if g["agent"]:
        rate, aname = g["agent"]["commission_rate_percent"], g["agent"]["name"]
        res.add("BR-09", "branch", f"a commission of {rate}% of the sale price" in out_blob and aname in out_blob,
                "agent clause prints name and rate from the matter", f"rate={rate} name={aname}")
        res.add("BR-10", "branch", not re.search(r"commission of [^.]*\$", out_blob),
                "agent clause prints no derived commission amount (CALC-018 gives no derivation)", "")
        res.info("BR-11", "branch", "agent commission rate format (spec says a two-digit integer, 99 pattern)",
                 f"matter rate {rate} printed as '{rate}'. Spec §11/§23 says two-digit; decision needed on '02' or '2'.")
    tax_on = "As the Property has not yet been included in the valuation list" in out_blob
    res.add("BR-12", "branch", tax_on == g["tax_answered"],
            "F011-C-19 stakeholding clause present exactly when the amount is answered (zero counts as answered)",
            f"answered={g['tax_answered']} amount={g['tax_amount']}")
    if g["tax_answered"]:
        res.add("BR-13", "branch", f"(${fig(g['tax_amount'])})" in out_blob, "stakeholding sum printed in figures, zero included",
                fig(g["tax_amount"]))
    c20 = "The Purchaser warrants that the Purchaser is a Singapore citizen"
    res.add("BR-14", "branch", (c20 in out_blob) == (g["landed"] and g["residential"]),
            "F011-C-20 Residential Property Act clause exactly for landed residential property",
            f"landed={g['landed']} residential={g['residential']}")
    common = "common property of the estate/development"
    res.add("BR-15", "branch", (common in out_blob) == g["flat"],
            "flat-only common-property wording in sub-items 7.2 and 7.5 exactly for flats", f"flat={g['flat']}")

    # Numbering-independent acceptance wording
    a03 = [t for t in out_all if t.startswith(("I ", "We ")) and "HEREBY ACCEPT" in t]
    if a03:
        plural_ok = (a03[0].startswith("I ") and "as Purchaser HEREBY" in a03[0]) if n_p == 1 else \
                    (a03[0].startswith("We ") and "as Purchasers HEREBY" in a03[0])
    else:
        plural_ok = False
    res.add("ACC-01", "acceptance", plural_ok, "F011-A-03 singular or plural acceptance wording matches purchaser count",
            f"purchasers={n_p}; line={a03[0][:50] if a03 else None!r}")

    # NUMBERING (source definitions, usage, model)
    numbering = etree.fromstring(parts["word/numbering.xml"])
    lv0_out, n2a_out = numbering_index(numbering)
    src_num = etree.fromstring(src_parts["word/numbering.xml"])
    lv0_src, n2a_src = numbering_index(src_num)
    src_sigs = {"EARLY": lvl_sig(lv0_src[n2a_src["8"]]), "GST": lvl_sig(lv0_src[n2a_src["9"]]),
                "LATE": lvl_sig(lv0_src[n2a_src["10"]])}
    usage = {}
    for k, it in items:
        paras = [it] if k == "p" else [p for row in it["rows"] for cell in row for p in cell["paras"]]
        if k == "tbl":
            paras = [p for row in it["rows"] for cell in row for p in cell["paras"]]
        for p in paras:
            if p["num"]:
                usage.setdefault(p["num"][0], []).append(p["num"][1])
    matched = {}
    for nid in usage:
        sig = lvl_sig(lv0_out.get(n2a_out.get(nid)))
        matched[nid] = [k for k, v in src_sigs.items() if v == sig]
    declared = sorted(src_sigs)  # EARLY, GST, LATE in the source
    out_declared = {k for k, v in src_sigs.items() if any(lvl_sig(lv0_out.get(a)) == v for a in n2a_out.values())}
    expected_used = {"EARLY", "LATE"} | ({"GST"} if g["commercial"] else set())
    used_tags = sorted(sum(matched.values(), []))
    ok_defs = (all(len(v) == 1 for v in matched.values()) and set(used_tags) == expected_used
               and len(used_tags) == len(set(used_tags)) and out_declared == {"EARLY", "GST", "LATE"})
    res.add("NUM-01", "numbering", ok_defs,
            "numbering: all three source definitions declared; used instances equal the scenario's lists "
            "(EARLY and LATE always, GST only for commercial); each used instance equals one source definition",
            f"declared {sorted(out_declared)}; used numIds {sorted(usage)}; matched {matched}; expected use {sorted(expected_used)}")
    early = next((nid for nid, m in matched.items() if m == ["EARLY"]), None)
    late = next((nid for nid, m in matched.items() if m == ["LATE"]), None)
    gst = next((nid for nid, m in matched.items() if m == ["GST"]), None)

    def count(nid, lvl):
        return sum(1 for x in usage.get(nid, []) if x == lvl) if nid else 0

    omitted = [c for c, cond in [("C-14", not g["agent"]), ("C-19", not g["tax_answered"]),
                                  ("C-20", not (g["landed"] and g["residential"])),
                                  ("C-25", occ == "no_top")] if cond]
    exp_l0 = 19 - len(omitted)
    res.add("NUM-02", "numbering", count(early, 0) == 7, "clauses C-01 to C-07 use the EARLY list (7)",
            f"found {count(early, 0)}")
    res.add("NUM-03", "numbering", count(late, 1) == 16, "later list level 1: six requisition and ten completion sub-items",
            f"found {count(late, 1)}")
    res.add("NUM-04", "numbering", count(late, 0) == exp_l0,
            "later list level 0 holds C-08 to C-26 less omitted conditional clauses",
            f"expected {exp_l0} (omitted {omitted}); found {count(late, 0)}")
    res.add("NUM-05", "numbering", count(gst, 0) == (1 if g["commercial"] else 0),
            "GST list has one (c) item only for commercial property", f"found {count(gst, 0)}")
    expected_last = {"no_top": 22, "vacant": 23, "tenanted": 23, "commercial": 24, "landed": 26}
    key = "commercial" if g["commercial"] else ("landed" if (g["landed"] and g["residential"]) else occ)
    model_last = 7 + count(late, 0)
    res.add("NUM-06", "numbering", model_last == expected_last[key],
            "last clause number equals the Step 27 checkpoint count (22, 23, 23, 24, 26)",
            f"modelled last clause {model_last}; checkpoint {expected_last[key]} ({key})")

    # Modelled display (spec §22: level-0 of the later list starts at 7; first displayed later item is 8)
    labelled = []
    for k, it in items:
        paras = [it] if k == "p" else []
        for p in paras:
            if p["num"]:
                nid, lvl = p["num"]
                tag = "EARLY" if nid == early else "LATE" if nid == late else "GST" if nid == gst else "?"
                labelled.append((tag, lvl, p["text"]))
    e_n = l_n = sub_n = 0
    cur = 7
    labels = []
    for tag, lvl, text in labelled:
        if tag == "EARLY" and lvl == 0:
            e_n += 1
            labels.append((text, f"{e_n}."))
        elif tag == "LATE" and lvl == 0:
            l_n += 1
            cur = 7 + l_n
            sub_n = 0
            labels.append((text, str(cur)))
        elif tag == "LATE" and lvl == 1:
            sub_n += 1
            labels.append((text, f"{cur}.{sub_n}"))
        elif tag == "GST":
            labels.append((text, "(c)"))

    def label_of(prefix):
        for text, lab in labels:
            if text.startswith(prefix):
                return lab
        return None

    if key == "landed":
        anchors = [
            ("C-02 Conditions of Sale", 'The sale is subject to the "Singapore Law Society', "2."),
            ("C-07.1 first requisition sub-item", "no reply to any legal requisition", "7.1"),
            ("C-10 occupancy clause (any branch)", "The Property ", "10"),
            ("C-15 lead-in", "The Vendor or his solicitors shall deliver", "15"),
            ("C-15.1", "this Option (original);", "15.1"),
            ("C-15.10", "Discharge of the paramount mortgage", "15.10"),
            ("C-20 Residential Property Act", "The Purchaser warrants", "20"),
            ("C-22 withholding tax", "In the event that the Vendor is not a resident", "22"),
            ("C-23 acknowledgement", "The Vendor hereby acknowledges that any withholding", "23"),
            ("C-25 access", "If required by the Purchaser", "25"),
            ("C-26 non-merger", "Notwithstanding the completion", "26"),
        ]
        bad = [f"{n}: expected {e}, model {label_of(p)}" for n, p, e in anchors if label_of(p) != e]
        res.add("NUM-07", "numbering", not bad,
                "modelled clause labels equal the anchors confirmed by the spec and the lawyer's review (full configuration)",
                "; ".join(bad) if bad else f"{len(anchors)} anchors match")
    res.info("NUM-MODEL", "numbering", "Word display of numbering is modelled, not rendered",
             "Rendered numbering has not been observed in Word or LibreOffice. The modelled labels follow the spec's rule.")
    req_items = [it["text"] for k, it in items if k == "p" and it["num"] and it["num"][0] == late and it["num"][1] == 1]
    src_req = [it["text"] for k, it in src_items if k == "p" and it["num"] and it["num"][0] == "10" and it["num"][1] == 1]
    sub_ok = len(req_items) == 16 and len(src_req) == 16 and all(
        norm(a)[:40] == norm(b)[:40] for a, b in zip(req_items, src_req))
    res.add("NUM-08", "numbering", sub_ok,
            "sub-items are the source's sixteen level-1 items in source order (six requisitions, ten completion documents)",
            f"output {len(req_items)}, source {len(src_req)}")

    # Signature tables
    tbls = [it for k, it in items if k == "tbl"]
    grids = [it["grid"] for it in tbls]
    exp_grids = [GRID_SALE] * n_p + [GRID_VENDOR] * n_v + [GRID_PURCHASER] * n_p
    res.add("TBL-01", "signatures", grids == exp_grids,
            "recital and execution tables: order and count follow party counts; grids equal the source",
            f"expected {exp_grids}; found {grids}")
    src_grids = {it["grid"] for k, it in src_items if k == "tbl"}
    res.add("TBL-02", "signatures", set(grids) <= src_grids and len(src_grids) == 3,
            "table grids are the source grids (twips)", f"source grids {sorted(src_grids)}")
    res.info("TBL-03", "layout", "vendor execution grid total versus text width",
             f"grid {sum(GRID_VENDOR)} twips against text width {TEXT_WIDTH}: the source has the same overhang")
    sig_tables = [t for t in tbls if t["grid"] in (GRID_VENDOR, GRID_PURCHASER)]
    witness_n = sum(1 for t in sig_tables for row in t["rows"] for c in row for p in c["paras"]
                    if p["text"] == "Signature of Witness")
    res.add("SIG-01", "signatures", witness_n == n_v + n_p, "one witness line per execution table",
            f"found {witness_n}, expected {n_v + n_p}")
    nric_n = sum(1 for t in sig_tables for row in t["rows"] for c in row for p in c["paras"]
                 if p["text"].startswith("NRIC / Passport No:"))
    res.add("SIG-02", "signatures", nric_n == n_v + n_p, "one NRIC / Passport No. label per execution table",
            f"found {nric_n}")

    def branch_check(parties, grid):
        bad = []
        tables = [t for t in tbls if t["grid"] == grid]
        for party, t in zip(parties, tables):
            cell = t["rows"][1][1]["paras"][0]["text"]
            if party["party_type"] == "company":
                if not cell.startswith("SIGNED By ") or not cell.endswith(party["name"].upper()):
                    bad.append(party["name"])
            else:
                if cell != "Name:" + party["name"].upper():
                    bad.append(party["name"])
        return bad
    bad_v = branch_check(g["vendors"], GRID_VENDOR)
    bad_p = branch_check(g["purchasers"], GRID_PURCHASER)
    res.add("SIG-03", "signatures", not bad_v, "vendor individual / company branch per party (F011-X-02)",
            f"mismatch: {bad_v}")
    res.add("SIG-04", "signatures", not bad_p, "purchaser individual / company branch per party (F011-A-07)",
            f"mismatch: {bad_p}")

    # BLANKS
    underscores = [len(u) for u in re.findall(r"_+", out_blob.replace(" ", ""))]
    co = sum(1 for v in g["vendors"] if v["party_type"] == "company") + \
        sum(1 for p in g["purchasers"] if p["party_type"] == "company")
    res.add("BLK-01", "blanks", underscores.count(23) == n_v + n_p,
            "witness signature blanks (23 underscores): one per execution table",
            f"found {underscores.count(23)}, expected {n_v + n_p}")
    res.add("BLK-02", "blanks", underscores.count(22) == n_v + n_p + co,
            "party signature blanks (22) plus corporate signatory blanks for company parties",
            f"found {underscores.count(22)}, expected {n_v + n_p + co}")
    res.add("BLK-03", "blanks", underscores.count(25) == 1, "cheque payee blank (25) printed once",
            f"found {underscores.count(25)}")
    res.add("BLK-04", "blanks", underscores.count(16) == 1 and underscores.count(46) == 1,
            "purchaser solicitor name (16) and address (46) blanks printed once each",
            f"found 16:{underscores.count(16)} 46:{underscores.count(46)}")
    exec_line = [t for t in out_all if t.startswith("IN WITNESS")]
    acc_line = [t for t in out_all if t.startswith("Dated this")]
    res.add("BLK-05", "blanks",
            bool(exec_line) and re.search(r"this\s{5,}day of\s{5,}\.", exec_line[0]) is not None and
            bool(acc_line) and re.search(r"day of\s{5,}\.$", acc_line[0]) is not None,
            "execution and acceptance date lines are open blanks, with no typed day, month or year",
            f"exec={exec_line[0][:70] if exec_line else None!r}; acc={acc_line[0][:70] if acc_line else None!r}")
    id_cells = []
    for t in sig_tables:
        for row in t["rows"]:
            if row[0]["paras"] and row[0]["paras"][0]["text"].startswith("NRIC / Passport No:"):
                id_cells.append("".join(p["text"] for p in row[1]["paras"]).strip())
    res.add("BLK-06", "blanks", len(id_cells) == n_v + n_p and all(c == "" for c in id_cells),
            "identity-number value cells stay empty (manual); no value is typed into an NRIC / Passport No. cell",
            f"cells={len(id_cells)} non-empty={[c for c in id_cells if c][:2]}")

    # ACCEPTANCE COPY
    heading = [i for i, t in enumerate(out_all) if t == "ACCEPTANCE COPY"]
    subj = [i for i, t in enumerate(out_all) if t.startswith("PuRCHASE OF Property AT : ")]
    last_witness = max((i for i, t in enumerate(out_all) if t.startswith("IN WITNESS")), default=-1)
    res.add("ACC-02", "acceptance", len(heading) == 1 and len(subj) == 1 and last_witness < heading[0] < subj[0],
            "acceptance copy: heading once, after execution and before the subject line",
            f"heading {heading}, subject {subj}, last IN WITNESS {last_witness}")
    if subj:
        res.add("ACC-03", "acceptance", out_all[subj[0]] == "PuRCHASE OF Property AT : " + g["address"].upper(),
                "acceptance subject line keeps the source mixed-case 'PuRCHASE' and the uppercase address",
                out_all[subj[0]])
    acc_tables = [t for t in tbls if t["grid"] == GRID_PURCHASER]
    res.add("ACC-04", "acceptance", len(acc_tables) == n_p,
            "one purchaser acceptance table per purchaser", f"found {len(acc_tables)}")
    res.add("ACC-05", "acceptance", any(t.startswith("We enclose our cheque") for t in out_all) and
            any(t.startswith("The solicitor acting for") for t in out_all),
            "cheque (A-04) and solicitor (A-05) sentences present", "")

    # ASM-EQ: DOCX body equals assembly text
    asm_texts = [squash(t) for t in flatten_assembly(asm["sections"][0]["blocks"]) if squash(t)]
    body_texts = [squash(t) for t in all_body_paragraph_texts(items) if squash(t)]
    eq = body_texts == asm_texts
    first = None
    if not eq:
        for i, (a, b) in enumerate(zip(body_texts, asm_texts)):
            if a != b:
                first = (i, a[:70], b[:70])
                break
        if first is None:
            first = ("length", len(body_texts), len(asm_texts))
    res.add("ASM-EQ-01", "renderer", eq, "DOCX body text equals assembly text in order (whitespace and tabs ignored)",
            f"first difference: {first}")
    asm_tables = count_kind(asm["sections"][0]["blocks"], "table")
    res.add("ASM-EQ-02", "renderer", len(tbls) == asm_tables, "table count equals assembly table count",
            f"docx {len(tbls)}, assembly {asm_tables}")

    meta = {"scenario": os.path.basename(fixture_path), "occupancy": occ,
            "parties": {"vendors": n_v, "purchasers": n_p}, "omitted_conditional_clauses": omitted,
            "modelled_last_clause": model_last}
    return res, meta


def write_markdown(path, res, meta, docx_path):
    lines = [f"# F011 DOCX validation: {os.path.basename(docx_path)}", "",
             "**SYNTHETIC DEVELOPMENT DRAFT - NOT AN APPROVED LEGAL INSTRUMENT.** Not legal advice; not reviewed by a lawyer.",
             "", f"Fixture: {meta['scenario']}; occupancy {meta['occupancy']}; parties {meta['parties']}; "
             f"omitted conditional clauses {meta['omitted_conditional_clauses']}; modelled last clause {meta['modelled_last_clause']}",
             "", "| ID | Result | Check | Detail |", "|---|---|---|---|"]
    for it in res.items:
        d = (it["detail"] or "").replace("|", "/").replace("\n", " ")
        lines.append(f"| {it['id']} | {it['result']} | {it['title']} | {d[:320]} |")
    s = res.summary()
    lines += ["", f"**Summary:** {s['pass']} PASS, {s['fail']} FAIL, {s['info']} INFO ({s['total_checks']} PASS/FAIL checks).",
              "", "Not performed: rendered visual comparison with the original (no Word or LibreOffice available)."]
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--docx", required=True)
    ap.add_argument("--fixture", required=True)
    ap.add_argument("--assembly", required=True)
    ap.add_argument("--source", default=SOURCE_DOCX)
    ap.add_argument("--report")
    ap.add_argument("--md")
    a = ap.parse_args(argv)
    res, meta = validate(a.docx, a.fixture, a.assembly, a.source)
    s = res.summary()
    if a.report:
        with open(a.report, "w", encoding="utf-8") as f:
            json.dump({"docx": os.path.abspath(a.docx), "meta": meta, "summary": s, "results": res.items},
                      f, indent=2, ensure_ascii=False)
    if a.md:
        write_markdown(a.md, res, meta, a.docx)
    for it in res.items:
        if it["result"] == "FAIL":
            print(f"FAIL {it['id']}: {it['title']} :: {it['detail'][:220]}")
    print(f"VALIDATION {os.path.basename(a.docx)}: {s['pass']} PASS, {s['fail']} FAIL, {s['info']} INFO")
    return 0 if s["fail"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
