# F055 — Step 28 Rendering Checkpoint

Date: 17 December 2026

Status: COMPLETE within the recorded technical acceptance scope.

## 1. Development scope

F055 Completion Account to Vendor Client.

Step 28 implemented and accepted the document-specific
DOCX rendering layer using the previously accepted
F055 assembly representation.

The renderer does not calculate financial amounts,
resolve legal conditions or generate legal wording.

Step 27 core implementation remains the upstream
assembly foundation.

## 2. Implementation files

- pilot/layout-profile.f055.json
- pilot/f055_rendering_helpers.py
- pilot/render_f055_docx.py

The rendering helpers reuse the applicable F050
rendering architecture.

F055-specific orchestration preserves its own document
contract, physical rows, borders, merged final label,
currency formatting and absence of a header.

The legacy styles and theme are intentionally retained.

## 3. Rendering profile

- A4 page geometry: 11907 x 16840 twips.
- Top and bottom margins: 1152 twips.
- Left and right margins: 1440 twips.
- Header and footer distances: 720 twips.
- One section.
- One fixed-layout table.
- Twenty physical table rows.
- Three grid columns: 4518, 2340 and 2385 twips.
- Final row merges the first two columns.
- Five explicit visible cell border exceptions.
- No rule below the final completion total.
- Decimal tab positions: 5040 and 7020 twips.
- Main table typography: Arial 10 pt.
- Title: Arial 10 pt, bold and centred.
- No header part.
- One footer part.
- Original property address case preserved.

## 4. Resolved Word compatibility defect

The initial generated DOCX passed XML and content
inspection but Microsoft Word rejected it as corrupted.

Diagnostic controls isolated the problem to the legacy
styles XML transplantation.

Copying attributes and children into the existing styles
root lost the w15 namespace declaration while retaining
its reference in mc:Ignorable.

The approved permanent correction preserves the
complete legacy styles XML root using a deep copy
and verifies namespace integrity.

The correction uses python-docx internal part._element
access. This is a documented implementation dependency
that requires regression testing after library upgrades.

The original renderer was preserved in:

pilot/render_f055_docx.py.pre-step28e2h.bak

Only the approved F055 renderer was modified during
the correction.

The potential equivalent F050 namespace weakness
has not been investigated or corrected.

## 5. Recorded acceptance evidence

| Step | Result |
|---|---|
| 28D initial DOCX generation | PASS |
| 28E.1 initial structural and content checks | 139/139 |
| 28E.2G namespace correction candidate | PASS |
| 28E.2H permanent renderer correction | PASS |
| 28E.2I corrected rendering acceptance | 52/52 |
| 28E.3A formatting and confidentiality screen | 44/44 |
| 28E.3B.1 metadata provenance | 24/24 |
| 28E.3B.2 preliminary screenshot visual review | PASS |
| 28F eight-scenario rendering acceptance | 336/336 |

Step 28F additionally confirmed:

- Eight of eight scenarios accepted.
- 160 of 160 independent content rows accepted.
- Eight of eight DOCX files opened in Microsoft Word
  without requesting repair.
- Eight of eight documents fitted on one page.
- Eight of eight generated DOCX files remained unchanged
  after automated Word review.
- Zero failed acceptance checks.
- Zero Word cleanup errors.
- 557 of 557 protected repository files unchanged.
- Legacy source document unchanged.

The 139 initial structural checks preceded the namespace
correction. Later checks establish corrected-document
compatibility and relevant content and formatting acceptance.

These results are recorded from the completed work session.
The checkpoint does not rerun the acceptance tests.

## 6. Accepted rendering scenarios

| Scenario | Completion total | Word pages |
|---|---:|---:|
| baseline-no-redemption | $476,088.71 | 1 |
| commercial-gst | $521,088.71 | 1 |
| cpf-only | $396,088.71 | 1 |
| loan-multiple-same-mortgagee | $276,088.71 | 1 |
| cpf-and-loan-coexist | $196,088.71 | 1 |
| tenanted | $457,024.19 | 1 |
| mcst-and-stakeholding | $500,495.16 | 1 |
| full-complexity | $453,154.84 | 1 |

## 7. Visual review

The synthetic full-complexity document was inspected
from a Microsoft Word screenshot.

The heading, address, financial columns, subtotal,
completion total, closing sentence and footer were
readable and appropriately positioned.

Long descriptions wrapped without visible clipping.

The unusual partial table borders were retained
in accordance with the F055 contract.

Considerable white space below the closing sentence
was observed and was not treated as a defect.

The generated full-complexity document occupied one
page. The original legacy document occupied two pages.

This difference is recorded without claiming exact
legacy visual equivalence.

The screenshot review is preliminary technical visual
acceptance, not lawyer acceptance.

## 8. Confidentiality and package provenance

The automated screen found no unexpected embedded
objects, macros, media or external relationships.

No tracked changes, comment markers or explicit
hidden-text formatting were detected in the body.

Standard metadata, custom XML, thumbnail and auxiliary
package components were verified against a fresh
python-docx standard document.

The generated document title matched the F055 title.

All package differences from the standard document
were accounted for.

The copied legacy styles and theme remain intentional
dependencies. Their provenance has been verified,
but confidentiality approval for external distribution
remains outstanding.

## 9. Local dependencies

Repository:

C:\Projects\jusriai-legal-skills-github

Legacy F055 DOCX:

C:\Projects\jusriai-legal-skills\legacy\document-families\f055-vendor-completion-account\docx\f055.docx

Runtime and acceptance environment:

- Python 3.12.10, 64-bit.
- python-docx.
- lxml.
- pywin32 312.
- Microsoft Word 16.0.

Microsoft Word and pywin32 are used for local acceptance
testing, not required by the core DOCX renderer.

The legacy style source is currently a local dependency.
Portable deployment and confidentiality clearance
remain outstanding.

## 10. Outstanding limitations

- F055 upstream end-to-end calculation and validation
  integration remains pending.
- F055 GenAI matter extraction and pilot integration
  remain pending.
- F055 lawyer acceptance remains pending.
- Exact legacy visual equivalence is not established.
- Confidentiality clearance of legacy styles and theme
  remains pending.
- F050 potential namespace compatibility issue remains
  unverified.
- F050 lawyer acceptance remains pending.
- F011 integration remains pending.
- Independent full-assembly golden compliance remains
  outstanding from Step 27.
- Permanent Full-mode fixture runner execution remains
  outstanding, although the underlying full shared
  assembly validation passed previously.
- Fresh cross-document runtime regression remains
  outstanding.
- Existing local backups and pre-existing modifications
  must be preserved.
- No commit, push or merge is authorised by this checkpoint.

## 11. Next development phase

Step 29 — F055 GenAI pilot integration.

Reuse existing shared calculation, validation,
condition, assembly and rendering infrastructure.

Review F050 pilot orchestration before implementing
F055-specific integration.

The intended pilot workflow is:

Natural-language matter details
-> structured matter extraction
-> condition-first requiredness
-> PRE_CALC validation
-> applicable shared calculations
-> CALC_DEPENDENT and POST_CALC validation
-> F055 assembly
-> DOCX rendering
-> output for lawyer review.

Missing or unsupported material inputs must not
be silently invented.

The GenAI layer must not independently determine
financial totals or replace approved legal wording.

## 12. Repository and output evidence

Branch: feature/restore-latest-step30
HEAD: 0f894632f7c0c959c1987942e7721ec7b4a97806
Renderer SHA256: 37B579D19520CD5A9B8740C0ECAD06D3B5B706A51D3F603588B1FD1672AA76EB

Accepted output directory:
C:\Users\Asus\JusriAI-Pilot-Outputs\F055\Step28F-20261217-205628-718198

Output SHA256 fingerprints:
- F055-baseline-no-redemption.docx: 44E4F3707353F25BD56A8A3B5F2C390A6F9AB8DED51F5B08E896A93597F93E87
- F055-commercial-gst.docx: D6A3496100C26F7602B5EEEFA367076F66678AA745E92D7C1A31AC04876EC3EB
- F055-cpf-only.docx: 67D3346E81928506C6D8C61E5E471219EC1FA3B38AFC2FED586A8FAD60EF62A5
- F055-loan-multiple-same-mortgagee.docx: 32D9A3022C48C9038F347F5892E613901153DB409BAC5229592652488233AF44
- F055-cpf-and-loan-coexist.docx: D4D7BF02452D92B972E37C96A7F958C9C7DCE89DFB426DBB15B329CDAB38C5AC
- F055-tenanted.docx: EF43AC2DD16258286FA9273FFEC584291BC1B488CC66CD1A06FEE0F19D0232F5
- F055-mcst-and-stakeholding.docx: 173528297944527C1A95A349DFAC8AB16C1F7E5AE4B75C580D064F0DBC5BE857
- F055-full-complexity.docx: 25E9D324B87990CE7E5D538675E48F3C73C3A89FED5715E28F3146DCA6C920FF

End of Step 28 checkpoint.
