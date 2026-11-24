#!/usr/bin/env python3
"""
Step 30 rendered pagination check for F011 draft DOCX files.

SYNTHETIC DEVELOPMENT DRAFT. NOT AN APPROVED LEGAL INSTRUMENT.

What it checks: at real page boundaries, every signature table is complete on one page.
Method (independent of the renderer's XML):
  1. Convert each DOCX to PDF with LibreOffice (headless).
  2. Extract the text of each PDF page with PyMuPDF.
  3. Each signature table has exactly one "Signature of ..." label and one "NRIC / Passport No" label.
     Pair the i-th label occurrence of each kind in reading order (document order).
     A table is kept together if its signature label and its NRIC label are on the same page.
  4. Save one PNG per page as visual QA evidence.

Limits (stated, not hidden):
  * LibreOffice is not Microsoft Word. A pass here is LibreOffice pagination evidence only.
  * Only the label pairing is checked. Visual inspection of the PNG pages is still required.
  * If LibreOffice or PyMuPDF is missing, the result is SKIPPED, never PASS.

Usage (from the repository root):
  python evals/documents/f011-option-under-development/pilot/check_f011_pagination.py \
      --docx-dir outputs/drafts/f011-step30 --out-dir outputs/drafts/f011-step30/pagination
"""

import argparse
import glob
import json
import os
import shutil
import subprocess
import sys
import tempfile
import warnings

LO_CANDIDATES = [
    r"C:\Program Files\LibreOffice\program\soffice.exe",
    r"C:\Program Files\LibreOffice\program\soffice.com",
    r"C:\Program Files (x86)\LibreOffice\program\soffice.exe",
]
SIG_LABEL = "Signature of Witness"  # one per signature table; "Signature of Vendor/Purchaser" is not counted
NRIC_LABEL = "NRIC / Passport No"


def find_soffice():
    for c in LO_CANDIDATES:
        if os.path.exists(c):
            return c
    return shutil.which("soffice")


def load_fitz():
    try:
        warnings.filterwarnings("ignore", category=FutureWarning)
        import fitz  # PyMuPDF
        return fitz
    except ImportError:
        return None


def docx_to_pdf(soffice, docx, outdir, timeout=180):
    # Absolute paths: the LibreOffice command line does not resolve repository-relative paths reliably.
    docx = os.path.abspath(docx)
    outdir = os.path.abspath(outdir)
    cmd = [soffice, "--headless", "--norestore", "--convert-to", "pdf", "--outdir", outdir, docx]
    proc = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    pdf = os.path.join(outdir, os.path.splitext(os.path.basename(docx))[0] + ".pdf")
    if proc.returncode != 0 or not os.path.exists(pdf):
        raise RuntimeError(f"LibreOffice conversion failed (exit {proc.returncode}): {proc.stderr[:300]}")
    return pdf


def pair_pages(pages_text):
    """pages_text: list of page strings. Returns the paired table records and label counts."""
    sig_pages, nric_pages = [], []
    for pno, txt in enumerate(pages_text, start=1):
        # Count labels per page in reading order; each occurrence is one label.
        sig_pages += [pno] * txt.count(SIG_LABEL)
        nric_pages += [pno] * txt.count(NRIC_LABEL)
    tables = []
    for i, (sp, npg) in enumerate(zip(sig_pages, nric_pages), start=1):
        tables.append({"table_index": i, "signature_label_page": sp, "nric_label_page": npg,
                       "kept_on_one_page": sp == npg})
    return tables, len(sig_pages), len(nric_pages)


SIG_TERMS = ("Signature of", "Name:", "NRIC / Passport", "SIGNED By", "Witness", "duly authorized",
             "behalf of")
CONTINUATION_START = ("Name:", "NRIC / Passport", "SIGNED By", "duly authorized", "behalf of")


def _is_underscore_line(t):
    s = t.strip()
    return len(s) >= 5 and set(s) <= {"_"}


def body_lines(page):
    """Body text lines (header and footer bands excluded), top to bottom: (text, y0, y1)."""
    H = page.rect.height
    out = []
    d = page.get_text("dict")
    for b in d.get("blocks", []):
        for ln in b.get("lines", []):
            text = "".join(s.get("text", "") for s in ln.get("spans", []))
            x0, y0, x1, y1 = ln["bbox"]
            if not text.strip() or y0 < 0.085 * H or y1 > 0.92 * H:
                continue
            out.append((text.strip(), y0, y1))
    out.sort(key=lambda r: r[1])
    return out


def is_sig_line(t):
    return _is_underscore_line(t) or any(term in t for term in SIG_TERMS)


def page_boundary_rules(fitz_doc):
    """Returns a list of findings for signature blocks at page tops (split-table symptoms)."""
    findings = []
    prev_last_sig = False
    for pno, page in enumerate(fitz_doc, start=1):
        lines = body_lines(page)
        if lines:
            first = lines[0][0]
            # Rule A: a page starts with a signature row-0 label but its leading signing line is not
            # on this page, so the table was split and its signing line is on the previous page.
            if first.startswith("Signature of Witness"):
                findings.append({"page": pno, "rule": "table-top-without-leading-signing-line",
                                 "line": first[:60]})
            # Rule B: a page starts with a continuation row of a signature block that began on the
            # previous page (the previous page ended inside a signature block).
            if prev_last_sig and first.startswith(CONTINUATION_START):
                findings.append({"page": pno, "rule": "signature-block-continues-across-page",
                                 "line": first[:60]})
            prev_last_sig = is_sig_line(lines[-1][0])
        else:
            prev_last_sig = False
    return findings


def check_docx(fitz, soffice, docx, pdf_dir, png_dir):
    name = os.path.splitext(os.path.basename(docx))[0]
    rec = {"docx": docx.replace("\\", "/"), "status": None, "pages": None,
           "signature_tables": [], "signature_label_count": None, "nric_label_count": None,
           "pdf": None, "png": []}
    try:
        pdf = docx_to_pdf(soffice, docx, pdf_dir)
    except Exception as e:  # conversion failure is reported, not hidden
        rec["status"] = "NOT_CHECKED"
        rec["reason"] = repr(e)[:300]
        return rec
    rec["pdf"] = pdf.replace("\\", "/")
    doc = fitz.open(pdf)
    texts = [p.get_text() for p in doc]
    rec["pages"] = len(texts)
    tables, n_sig, n_nric = pair_pages(texts)
    rec["signature_tables"] = tables
    rec["signature_label_count"] = n_sig
    rec["nric_label_count"] = n_nric
    rec["boundary_findings"] = page_boundary_rules(doc)
    for pno, page in enumerate(doc, start=1):
        pix = page.get_pixmap(dpi=110)
        png = os.path.join(png_dir, f"{name}-page{pno}.png")
        pix.save(png)
        rec["png"].append(png.replace("\\", "/"))
    doc.close()
    split = [t for t in tables if not t["kept_on_one_page"]]
    problems = []
    if n_sig == 0 or n_sig != n_nric:
        problems.append(f"label counts do not pair: signature={n_sig}, nric={n_nric}")
    if split:
        problems.append("split signature table(s): " + ", ".join(
            f"#{t['table_index']} (label page {t['signature_label_page']}, NRIC page {t['nric_label_page']})"
            for t in split))
    for f in rec["boundary_findings"]:
        problems.append(f"page {f['page']}: {f['rule']} ('{f['line']}')")
    if problems:
        rec["status"] = "FAIL"
        rec["reason"] = "; ".join(problems)
    else:
        rec["status"] = "PASS"
    return rec


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--docx", nargs="*", default=[])
    ap.add_argument("--docx-dir")
    ap.add_argument("--out-dir", required=True)
    a = ap.parse_args(argv)
    docs = list(a.docx) + (sorted(glob.glob(os.path.join(a.docx_dir, "*.docx"))) if a.docx_dir else [])
    os.makedirs(a.out_dir, exist_ok=True)
    png_dir = os.path.join(a.out_dir, "png")
    os.makedirs(png_dir, exist_ok=True)
    pdf_dir = os.path.join(a.out_dir, "pdf")
    os.makedirs(pdf_dir, exist_ok=True)

    soffice = find_soffice()
    fitz = load_fitz()
    report = {"check": "F011 rendered signature-table pagination (LibreOffice + PyMuPDF)",
              "status_note": "SYNTHETIC DEVELOPMENT DRAFT - NOT AN APPROVED LEGAL INSTRUMENT",
              "soffice": soffice, "pymupdf": fitz is not None, "documents": []}
    if soffice is None or fitz is None:
        report["overall"] = "SKIPPED"
        report["reason"] = ("LibreOffice not found" if soffice is None else "") + \
                           ("; " if soffice is None and fitz is None else "") + \
                           ("PyMuPDF not installed" if fitz is None else "")
    else:
        for d in docs:
            report["documents"].append(check_docx(fitz, soffice, d, pdf_dir, png_dir))
        statuses = [d["status"] for d in report["documents"]]
        report["overall"] = "PASS" if statuses and all(s == "PASS" for s in statuses) else "FAIL"
    with open(os.path.join(a.out_dir, "pagination-report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False)
    for d in report["documents"]:
        extra = f" - {d['reason']}" if d.get("reason") else ""
        print(f"{d['status']:12} pages={d.get('pages')} {os.path.basename(d['docx'])}{extra}")
    print("OVERALL", report["overall"], report.get("reason", ""))
    return 0 if report["overall"] in ("PASS", "SKIPPED") else 1


if __name__ == "__main__":
    sys.exit(main())
