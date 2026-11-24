# jusriAI v2 | F011 Step 27 independent ChatGPT review

**Date:** 22 November 2026 (Singapore)  
**Status:** Development review only; no approval to change the shared assembly schema or use for clients.

## Source examined

User-provided `jusriai-F011-step27-sync.zip` (13 valid entries, ZIP CRC check passed), Step 27 proposed-model ASM report, and Step 27 checkpoint. The approved assembly schema had previously been retrieved directly from the project Google Drive master and was available for comparison.

## Independently reproduced checks

1. Draft 2020-12 proposed schema compilation: PASS.
2. Proposed schema accepts each of five F011 assembly JSON files: **5/5 PASS** (zero schema errors).
3. Approved shared schema rejects each of those same files: **5/5 rejected**, as expected because the optional `header_distance` / `footer_distance` fields and header PAGE field are not currently modelled.
4. Nine independent mutated negative inputs were rejected by the proposed schema: **9/9 PASS** (unknown section property, PAGE in body, PAGE in footer, negative/string/decimal/oversized distance, DATE header field, extra field property).
5. Independent recursive count of distinct main-clause identifiers, excluding GST nested numbering: **22, 23, 23, 24, 26**, matching the recorded case counts.

The JSON summary for these independent reproductions is `f011-step27-independent-review.json`.

## Evidence from Claude-supplied reports (not rerun here)

- `f011-step27-compatibility-report.json`: 30 passed, 0 failed (9 schema, 11 negative/positive, 5 clause counts, 5 independent-manifest collapsed-order checks).
- `f011-step27-asm-report-proposed.json`: 11 ASM PASS × 5 assemblies = 55 PASS, with ASM-07 separately marked REPLACED for each case. Do not count ASM-07 as an ordinary PASS.
- `f011-step27-asm-report-shared.json`: ASM-01 FAIL × 5 cases; other applicable generic ASM checks PASS; ASM-07 REPLACED.
- The reported F010 baseline compatibility test was not independently rerun by ChatGPT in this review because the baseline assembly file was not in the uploaded Step 27 ZIP.

## Schema proposal review

A structural comparison with the approved shared schema shows these additions to the proposed copy:

- Two optional section properties, `header_distance` and `footer_distance`, integers from 0 to 5000 twips.
- One strict `field` object with `kind=field`, `field_type=PAGE`, `instruction=PAGE` and standard trace and order data.
- One `header_paragraph` type allowing PAGE fields in header paragraph runs, with the section header's `blocks` references changed to the new type.
- A title update signalling that the model is proposed, not approved.

**Compatibility caveat:** Changing the header `blocks` definition from the general `block` union to `header_paragraph` may reject future or other-family documents with a table or other non-paragraph object in the header. Before any shared-schema promotion, check the actual other-family assemblies and confirm that this is the intended contract; a narrower union extending existing legal header types may be safer. Do not silently promote the proposal solely because F010 baseline and F011 cases pass.

## Remaining blockers and next stage

The shared schema has not changed. F011 therefore remains blocked by the approved schema gate. The next useful development action is a draft-only, **F011-specific DOCX renderer prototype** using the isolated proposed assembly as input, keeping the original F011 DOCX/CMP immutable. Test dynamic PAGE field, three coordinated numbering lists, signature tables and acceptance copy, protected blanks, document formatting and source text. Renderer test success is not legal or visual approval. Obtain lawyer review before actual-client use.
