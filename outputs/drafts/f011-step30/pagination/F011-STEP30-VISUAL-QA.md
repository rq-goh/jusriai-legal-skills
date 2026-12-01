# F011 Step 30 visual QA (LibreOffice render)

**SYNTHETIC DEVELOPMENT DRAFT. NOT AN APPROVED LEGAL INSTRUMENT.** No lawyer has reviewed these documents.

## What was rendered

- Renderer: `evals/documents/f011-option-under-development/pilot/render_f011_docx.py` (Step 30 pagination fix).
- Renderer: LibreOffice (`soffice.exe`, installed 2026-11-23). Conversion of all five drafts to PDF succeeded.
- Renderer: this is **LibreOffice, not Microsoft Word**. Word pagination is not verified.
- PDFs: `outputs/drafts/f011-step30/pagination/pdf/`. PNG pages at 110 dpi: `outputs/drafts/f011-step30/pagination/png/`.

## Automated checks (`check_f011_pagination.py`)

| Document | Pages | Result | Signature tables (witness/NRIC label pages) | Page-top findings |
|---|---|---|---|---|
| F011-NO-TOP-DRAFT | 4 | PASS | (4,4), (4,4) | none |
| F011-RESIDENTIAL-VACANT-DRAFT | 4 | PASS | (4,4), (4,4) | none |
| F011-RESIDENTIAL-TENANTED-DRAFT | 5 | PASS | (4,4), (5,5) | none |
| F011-COMMERCIAL-AGENT-DRAFT | 5 | PASS | (4,4), (5,5) | none |
| F011-LANDED-MULTIPARTY-DRAFT | 5 | PASS | (4,4), (5,5), (5,5), (5,5) | none |

**Control:** the Step 29 landed draft (the known defect) is FAIL: `table-top-without-leading-signing-line` on page 5. The checker's first version passed that file, so the checker was revised before these results. The label-pair check alone does not detect this defect; the page-top rules do. The rules are heuristics, so the visual review below is the decisive evidence.

## Visual review of the rendered pages (PNG, read directly)

- **Landed (F011-LANDED-MULTIPARTY-DRAFT).** Page 4: IN WITNESS line, first vendor table complete (signing line, Signature of Witness, Signature of Vendor, SIGNED By, NRIC). Page 5 starts with the second vendor table complete, including its signing line above "Signature of Witness", the name line, and NRIC. The two purchaser tables follow intact. **The second vendor table is not split.** Step 29's defect (its signing line on page 4, labels on page 5) is gone.
- **Commercial.** Page 4: IN WITNESS, vendor table complete with NRIC, then ACCEPTANCE COPY heading and the start of the acceptance text. Page 5: acceptance text continues, then the purchaser table complete. No split.
- **No-top.** Page 4 (last page): IN WITNESS, vendor table complete, ACCEPTANCE COPY, purchaser table complete. No split.
- **Vacant.** Page 4 (last page): IN WITNESS, vendor table complete, ACCEPTANCE COPY, purchaser table complete. No split.
- **Tenanted.** Page 4: IN WITNESS, vendor table complete, ACCEPTANCE COPY, acceptance text. Page 5: "Dated this" line moved with the purchaser table, which is complete. No split.

## Content integrity

- Paragraph sequence and w:t text sequence match Step 29 exactly for all five drafts (`identical_sequence=True`).
- Table grids, cell widths and row heights match Step 29 for all five drafts (unit test `test_table_geometry_identical_to_step29`).
- No missing, duplicated or reordered content found in the rendered pages reviewed.

## Limits and observations (not defects of Step 30)

1. **LibreOffice, not Word.** Word pagination is unverified. Page breaks may differ in Word.
2. **Numbering display** (7.1–7.6, 15.1–15.10) was read from the PNG pages only where it appeared; it was not checked against the spec in detail.
3. **Layout inherited from Step 29, unchanged:** "ACCEPTANCE COPY" follows the vendor table with no vertical spacing in the no-top and tenanted drafts. This is the same as Step 29; not a Step 30 regression.
4. **Acceptance text flows across pages** in the commercial draft. This is ordinary paragraph flow, not a split signature block.
5. **Checker limits:** the page-top rules look for the specific split signature, so other kinds of displacement would not be caught by the checker. Visual review covered every page that carries a signature block.

## Verdict

Visual QA for the Step 30 pagination fix: **PASS for the rendered LibreOffice pages reviewed**, including the second vendor signature table in the landed draft. **Not verified in Microsoft Word.** Legal approval: none.

## Addendum: Microsoft Word visual QA (recorded 23 November 2026)

This addendum was added after the verdict above. The verdict above is unchanged and remains accurate for the LibreOffice render it describes.

| Document | Word result | Evidence source |
|---|---|---|
| F011-LANDED-MULTIPARTY-DRAFT.docx | PASS | **Reported by the user**: independently reviewed screenshot evidence by ChatGPT. Not in this repository; not examined in this session. |
| F011-NO-TOP-DRAFT.docx | PASS | **User-reported**: user visual check in Word. |
| F011-RESIDENTIAL-VACANT-DRAFT.docx | PASS | **User-reported**: user visual check in Word. |
| F011-RESIDENTIAL-TENANTED-DRAFT.docx | PASS | **User-reported**: user visual check in Word. |
| F011-COMMERCIAL-AGENT-DRAFT.docx | PASS | **User-reported**: user visual check in Word. |

- Microsoft Word visual inspection of all five Step 30 drafts is complete.
- Screenshot-verified in this repository: the LibreOffice results above only. Word results rest on the user's report and, for the landed draft, on ChatGPT's screenshot review as reported.
- Not claimed: legal approval. No document, source, golden or shared schema was modified. Nothing was regenerated or retested for this addendum.
