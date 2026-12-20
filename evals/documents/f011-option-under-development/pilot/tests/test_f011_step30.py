#!/usr/bin/env python3
"""
Step 30 tests: signature-table pagination for the F011 draft renderer.

SYNTHETIC DEVELOPMENT DRAFT. NOT AN APPROVED LEGAL INSTRUMENT.

Run from the repository root:
  python -m unittest discover -s evals/documents/f011-option-under-development/pilot/tests -p "test_f011_step30.py" -v

Groups:
  * helper XML tests (no files needed);
  * landed (multi-party) render: every signature table is kept together at XML level;
  * all five Step 29 assemblies re-rendered: wording (w:t sequence), table grids, cell widths and
    row heights are identical to the Step 29 drafts; every signature table is kept together;
  * negative control: the Step 29 landed draft (defect) is not kept together, so the check must fail;
  * rendered pagination (LibreOffice + PyMuPDF): skipped with a stated reason if the tools are absent.

Nothing under outputs/ is written by these tests. Renders go to a temporary directory.
"""

import os
import shutil
import sys
import tempfile
import unittest
import zipfile
import json

from lxml import etree

HERE = os.path.dirname(os.path.abspath(__file__))
PILOT = os.path.abspath(os.path.join(HERE, ".."))
REPO = os.path.abspath(os.path.join(PILOT, "..", "..", "..", ".."))
sys.path.insert(0, PILOT)

import render_f011_docx as rend  # noqa: E402
import check_f011_pagination as pag  # noqa: E402

W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"
ASM_DIR = os.path.join(REPO, "outputs", "drafts", "f011-step29-assembly")
S29_DIR = os.path.join(REPO, "outputs", "drafts", "f011-step29")
SCENARIOS = [
    ("01-residential-no-top-single", "F011-NO-TOP-DRAFT"),
    ("02-residential-vacant-single", "F011-RESIDENTIAL-VACANT-DRAFT"),
    ("03-residential-tenanted-single", "F011-RESIDENTIAL-TENANTED-DRAFT"),
    ("04-commercial-with-agent", "F011-COMMERCIAL-AGENT-DRAFT"),
    ("05-landed-multiple-parties-zero-tax-hold", "F011-LANDED-MULTIPARTY-DRAFT"),
]
PPR_ORDER = ["pStyle", "keepNext", "keepLines", "pageBreakBefore", "framePr", "widowControl", "numPr",
             "suppressLineNumbers", "pBdr", "shd", "tabs", "suppressAutoHyphens", "kinsoku", "wordWrap",
             "overflowPunct", "topLinePunct", "autoSpaceDE", "autoSpaceDN", "bidi", "adjustRightInd",
             "snapToGrid", "spacing", "ind", "contextualSpacing", "mirrorIndents", "suppressOverlap", "jc",
             "textDirection", "textAlignment", "textboxTightWrap", "outlineLvl", "divId", "cnfStyle", "rPr",
             "sectPr", "pPrChange"]


def body_of(docx_path):
    with zipfile.ZipFile(docx_path) as z:
        return etree.fromstring(z.read("word/document.xml"))


def signature_tables(root):
    return [t for t in root.iter(W + "tbl") if "Signature of Witness" in "".join(t.itertext())]


def row_flags(tbl):
    rows = tbl.findall(W + "tr")
    cant = []
    keep = []
    for tr in rows:
        trpr = tr.find(W + "trPr")
        cant.append(trpr is not None and trpr.find(W + "cantSplit") is not None)
        keep.append([p.find(W + "pPr") is not None and p.find(W + "pPr").find(W + "keepNext") is not None
                     for p in tr.iter(W + "p")])
    return cant, keep


def kept_together(tbl):
    """True when every row cannot split, and every paragraph in every row but the last keeps with next."""
    cant, keep = row_flags(tbl)
    if not all(cant):
        return False
    for i, flags in enumerate(keep[:-1]):
        if not flags or not all(flags):
            return False
    return True


def text_sequence(root):
    return [t.text or "" for t in root.iter(W + "t")]


def geometry(root):
    out = []
    for tbl in root.iter(W + "tbl"):
        grid = [g.get(W + "w") for g in tbl.find(W + "tblGrid")]
        rows = []
        for tr in tbl.findall(W + "tr"):
            trh = tr.find(W + "trPr")
            h = None
            if trh is not None and trh.find(W + "trHeight") is not None:
                h = trh.find(W + "trHeight").get(W + "val")
            rows.append((h, [tc.find(W + "tcPr").find(W + "tcW").get(W + "w") for tc in tr.findall(W + "tc")]))
        out.append((grid, rows))
    return out


def ppr_order_ok(root):
    for ppr in root.iter(W + "pPr"):
        names = [c.tag.replace(W, "") for c in ppr]
        idx = [PPR_ORDER.index(n) for n in names if n in PPR_ORDER]
        if idx != sorted(idx):
            return False
    return True


class KeepHelperTests(unittest.TestCase):
    def _tbl(self, rows=3):
        body = []
        for r in range(rows):
            body.append(f'<w:tr><w:tc><w:tcPr><w:tcW w:w="4000" w:type="dxa"/></w:tcPr>'
                        f'<w:p><w:pPr><w:pStyle w:val="Normal"/></w:pPr><w:r><w:t>row {r}</w:t></w:r></w:p>'
                        f'</w:tc></w:tr>')
        xml = (f'<w:tbl {rend.W_NS}><w:tblPr><w:tblW w:w="4000" w:type="dxa"/></w:tblPr>'
               f'<w:tblGrid><w:gridCol w:w="4000"/></w:tblGrid>' + "".join(body) + "</w:tbl>")
        return xml

    def test_table_rows_cannot_split_and_keep_except_last(self):
        out = rend.keep_table_together_xml(self._tbl(3), block_next=False)
        tbl = etree.fromstring(out)
        self.assertTrue(kept_together(tbl))
        cant, keep = row_flags(tbl)
        self.assertEqual(cant, [True, True, True])
        self.assertEqual([all(k) for k in keep], [True, True, False])

    def test_block_next_true_keeps_last_row_with_next_element(self):
        out = rend.keep_table_together_xml(self._tbl(2), block_next=True)
        _, keep = row_flags(etree.fromstring(out))
        self.assertTrue(all(all(k) for k in keep))

    def test_table_geometry_and_text_unchanged(self):
        src = etree.fromstring(self._tbl(3))
        out = etree.fromstring(rend.keep_table_together_xml(self._tbl(3), block_next=False))
        self.assertEqual(geometry(src), geometry(out))
        self.assertEqual(text_sequence(src), text_sequence(out))

    def test_keep_next_is_not_duplicated_and_schema_order_holds(self):
        p = (f'<w:p {rend.W_NS}><w:pPr><w:pStyle w:val="Normal"/><w:keepNext/>'
             f'<w:spacing w:before="0"/></w:pPr><w:r><w:t>x</w:t></w:r></w:p>')
        out = etree.fromstring(rend.keep_paragraph_xml(p, next_too=True))
        ppr = out.find(W + "pPr")
        self.assertEqual(len(ppr.findall(W + "keepNext")), 1)
        self.assertEqual([c.tag.replace(W, "") for c in ppr][:3], ["pStyle", "keepNext", "keepLines"])
        self.assertTrue(ppr_order_ok(out))

    def test_last_paragraph_of_block_does_not_chain_to_next_block(self):
        a = f'<w:p {rend.W_NS}><w:pPr><w:pStyle w:val="Normal"/></w:pPr><w:r><w:t>a</w:t></w:r></w:p>'
        b = f'<w:p {rend.W_NS}><w:pPr><w:pStyle w:val="Normal"/></w:pPr><w:r><w:t>b</w:t></w:r></w:p>'
        kept = rend.Renderer.keep_together([a, b])
        first, last = etree.fromstring(kept[0]), etree.fromstring(kept[1])
        self.assertIsNotNone(first.find(W + "pPr").find(W + "keepNext"))
        self.assertIsNone(last.find(W + "pPr").find(W + "keepNext"))
        self.assertIsNotNone(last.find(W + "pPr").find(W + "keepLines"))


class LandedRenderTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="f011s30-landed-")
        cls.asm = os.path.join(ASM_DIR, "05-landed-multiple-parties-zero-tax-hold.assembly.json")
        cls.out = os.path.join(cls.tmp, "landed.docx")
        cls.log = rend.render(cls.asm, cls.out, draft_label=True)
        cls.root = body_of(cls.out)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def test_render_reports_four_kept_signature_blocks(self):
        self.assertEqual(self.log["counts"]["keep_together_blocks"], 4)
        self.assertEqual(self.log["counts"]["keep_together_lead_in"], 2)
        self.assertEqual(self.log["renderer_step"], "Step 30")

    def test_four_signature_tables_all_kept_together(self):
        tables = signature_tables(self.root)
        self.assertEqual(len(tables), 4)
        for i, t in enumerate(tables, 1):
            self.assertTrue(kept_together(t), f"signature table {i} is not kept together")

    def test_each_signature_table_row_cannot_split(self):
        for t in signature_tables(self.root):
            cant, _ = row_flags(t)
            self.assertTrue(all(cant))

    def test_lead_in_paragraphs_keep_with_their_blocks(self):
        texts = {}
        for p in self.root.iter(W + "p"):
            txt = "".join(p.itertext())
            for lead in ("IN WITNESS", "Dated this"):
                if txt.startswith(lead):
                    texts[lead] = p.find(W + "pPr").find(W + "keepNext") is not None
        self.assertEqual(texts, {"IN WITNESS": True, "Dated this": True})

    def test_pPr_schema_order_holds_in_document(self):
        self.assertTrue(ppr_order_ok(self.root))


class AllFiveRegressionTests(unittest.TestCase):
    """Re-render the five unchanged Step 29 assemblies and compare with the Step 29 drafts."""

    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.mkdtemp(prefix="f011s30-all-")
        cls.pairs = {}
        for asm_name, out_name in SCENARIOS:
            asm = os.path.join(ASM_DIR, asm_name + ".assembly.json")
            out = os.path.join(cls.tmp, out_name + ".docx")
            rend.render(asm, out, draft_label=True)
            cls.pairs[out_name] = (body_of(os.path.join(S29_DIR, out_name + ".docx")), body_of(out))

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def test_wording_identical_to_step29(self):
        for name, (old, new) in self.pairs.items():
            with self.subTest(document=name):
                self.assertEqual(text_sequence(old), text_sequence(new))

    def test_table_geometry_identical_to_step29(self):
        for name, (old, new) in self.pairs.items():
            with self.subTest(document=name):
                self.assertEqual(geometry(old), geometry(new))

    def test_every_signature_table_kept_together(self):
        for name, (_, new) in self.pairs.items():
            with self.subTest(document=name):
                tables = signature_tables(new)
                self.assertGreater(len(tables), 0)
                for i, t in enumerate(tables, 1):
                    self.assertTrue(kept_together(t), f"{name}: signature table {i} not kept together")

    def test_signature_table_count_unchanged_from_step29(self):
        for name, (old, new) in self.pairs.items():
            with self.subTest(document=name):
                self.assertEqual(len(signature_tables(old)), len(signature_tables(new)))


class Step29DefectControlTests(unittest.TestCase):
    """Negative control: the Step 29 landed draft has the defect, so the keep check must flag it."""

    def test_step29_landed_draft_signature_tables_are_not_kept_together(self):
        path = os.path.join(S29_DIR, "F011-LANDED-MULTIPARTY-DRAFT.docx")
        tables = signature_tables(body_of(path))
        self.assertEqual(len(tables), 4)
        self.assertFalse(all(kept_together(t) for t in tables),
                         "control failed: the Step 29 draft should not satisfy the keep check")
        self.assertFalse(all(all(row_flags(t)[0]) for t in tables),
                         "control failed: Step 29 rows should not all carry cantSplit")


class RenderedPaginationTests(unittest.TestCase):
    """Real page boundaries, LibreOffice + PyMuPDF. Skipped (with reason) when tools are absent."""

    @classmethod
    def setUpClass(cls):
        cls.soffice = pag.find_soffice()
        cls.fitz = pag.load_fitz()
        cls.tmp = tempfile.mkdtemp(prefix="f011s30-pages-")

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmp, ignore_errors=True)

    def setUp(self):
        if self.soffice is None:
            self.skipTest("LibreOffice not found: rendered pagination not checked (not a pass)")
        if self.fitz is None:
            self.skipTest("PyMuPDF not installed: rendered pagination not checked (not a pass)")

    def test_step29_landed_draft_split_is_detected_when_rendered(self):
        src = os.path.join(S29_DIR, "F011-LANDED-MULTIPARTY-DRAFT.docx")
        rec = pag.check_docx(self.fitz, self.soffice, src, self.tmp, self.tmp)
        self.assertEqual(rec["status"], "FAIL", json.dumps(rec, indent=1)[:600])
        # Label pairing alone does not see this split (both labels land on page 5); the page-top rule does.
        rules = [f["rule"] for f in rec["boundary_findings"]]
        self.assertIn("table-top-without-leading-signing-line", rules)

    def test_step30_landed_render_has_no_split_signature_table(self):
        out = os.path.join(self.tmp, "F011-LANDED-MULTIPARTY-DRAFT.docx")
        rend.render(os.path.join(ASM_DIR, "05-landed-multiple-parties-zero-tax-hold.assembly.json"),
                    out, draft_label=True)
        rec = pag.check_docx(self.fitz, self.soffice, out, self.tmp, self.tmp)
        self.assertEqual(rec["status"], "PASS", json.dumps(rec.get("signature_tables"), indent=1))
        self.assertEqual(len(rec["signature_tables"]), 4)


if __name__ == "__main__":
    unittest.main(verbosity=2)
