# F011 Builder Contract

**Status: PROPOSED REVIEW DRAFT, 17 November 2026. Not an implemented or tested builder.**

**Document:** F011 Option for Property under Development  
**Canonical document key:** `option-under-development`  
**Implementation-plan step:** Phase 7d, after F010  
**Strategy:** explicit F011 document builder producing the shared assembly model, followed by a separate renderer  
**Companion:** [`f011-block-manifest.proposed.json`](f011-block-manifest.proposed.json)

## 1. Authority and scope

The authoritative legal wording, source order, conditions and exclusions come from:

- `knowledge/documents/f011-option-under-development/document-spec.md` (§§1–28);
- `legacy/document-families/f011-option-under-development/docx/f011.docx`;
- `legacy/document-families/f011-option-under-development/cmp/f011.cmp`;
- approved shared rules and the canonical matter schema.

`knowledge/documents/f010-option-to-purchase/builder-contract.md` and `f010-block-manifest.json` are **structural reference designs only**. Copy their audited assembly approach, not their legal clauses or content-specific conditions. F010 and F011 are mutually exclusive (`AMR-018`). The machine-readable F011 manifest is **audit and test data**, never an executable source of legal wording. Do not paraphrase legal clauses using a language model.

No original specification, builder, DOCX, CMP, golden fixture or Google Drive master file is changed by this draft. F011 wording must be implemented separately and then checked against the legal source before golden fixtures are frozen.

## 2. Document selection and fail-fast gate

Accept only a canonical matter with `matter.workflow = option_under_development` and `property.occupancy` equal to **exactly one of** `no_top`, `vacant` or `tenanted`.

Do not infer `no_top` merely from the under-development workflow. An F011 matter can be vacant or tenanted. Do not generate F011 for `option_completed`, do not generate F010 and F011 together, and do not fall back from one to the other. No F011 can be generated without an Original Agreement to assign. A missing or unrecognised occupancy value must block: F011-C-10 has a chained `ELSE IF` with **no default** (§§2–3, 12, 23, 24).

The builder is invoked only after the shared validation, calculation and condition stages. If any stage fails, no incomplete assembly or DOCX is emitted. Report all input-validation failures together, without inventing missing values. Unknown condition syntax must produce `CONDITION_UNRESOLVED`, never a silent `false`.

## 3. Boundary: data that F011 may and may not use

F011 consumes the canonical matter, its validated `*_input_side` selections, derived values from **CALC-001–007, CALC-023 and CALC-024**, and shared condition results. **CALC-018 is not a derivation**: the agent commission rate may be printed when required, but no commission amount is calculated.

Always require the F011-specific fields `document_specific.f011.developer_name` and `document_specific.f011.developer_agreement_date`. They define the Developer and the Original Agreement in F011-C-04. The following must **not** become new canonical fields or calculated figures: the amount still due to the developer, progress-payment instalment amounts or schedule, architect-certificate dates, the paramount mortgage discharge amount, or a flag for requesting a fresh agreement. The assignment and the fresh-agreement-on-request provisions are unconditional wording in the same clause. The request occurs outside document generation; it is not a new conditional gate (§§4–7, 13–16).

Other prohibited output: `property.titles[]` particulars, printed GST amount or numerical GST rate, any derived agent commission amount, completion-account CALC-008–017 or CALC-019–022, CALC-025 (`vendors.addresses_joined`), any F010-only clause or wording, and values for manual blanks. Commercial F011 mentions the prevailing GST rate in **words only**; it neither asks for `gst.rate_percent` nor computes GST.

## 4. Root document, header, footer and page layout

| Assembly property | Required value |
|---|---|
| `kind` | `document` |
| `document_key` | `option-under-development` |
| `title` | `F011 Option for Property under Development` |
| `base_styles` | Proposed identifier `legacy-f011-v1`, subject to renderer/style registration |
| Numbering definitions and instances | Exactly **3** each |
| Document sections | **1**, matching the source's single page section |
| Header | **Present**, with a dynamic `PAGE` field |
| Footer text | `F011 Option for Property under Development` |

**Source DOCX measurements (twips)**: page `11907 × 16840`; margins top/bottom/left/right `1440`; header and footer distances `720`. Source contains 148 top-level body paragraphs and three body tables (166 paragraphs including table cells). These are **source audit measurements**, not a promise that the assembly will contain the same count after token removal and repeat expansion.

Do not hardcode the cached page number `1` found inside the legacy header field's result; the generated header must retain a dynamic `PAGE` field. The renderer must retain the footer, source table layout and legacy page settings. Visual equivalence, especially numbering, remains **unverified** and requires the later renderer phase.

## 5. Block order and non-printing source markers

The F011 specification §9 contains **47 source-order IDs**: 12 front-matter (`F011-S-01` to `S-12`), 26 terms (`F011-C-01` to `C-26`), two execution (`F011-X-01`, `X-02`) and seven acceptance (`F011-A-01` to `A-07`). The accompanying manifest records every ID in source order, its canonical fields, legacy fields, conditions, calculations, repeat status and rendering notes from §10.

The only non-printing mapped source blocks are:

| Source block | Treatment |
|---|---|
| F011-S-08 | `ASK` interview-order markers; no output text |
| F011-S-10 | Legacy calculation-trigger markers; calculations happen upstream |

Therefore **45 of the 47 mapped blocks emit assembly content** before expanding repeats or nested sub-items. The source DOCX also has blank layout paragraphs. The manifest separately records two blank top-level body paragraphs between the end of the vendor repeat and the acceptance heading; these are layout evidence, **not a new legal clause or a 48th spec ID**. Any representation of source spacing must be checked against the renderer contract.

The source has **no** `INSERT` dependency and **no** F010-style trailing scaffolding tables. `ASK`, `REPEAT`, `IF`, `ELSE IF`, `END IF` and calculation tokens must never survive as printed text. Only active, resolved, F011-owned content is included.

## 6. Numbering: three distinct but coordinated lists

Extracted from `f011.docx` `word/numbering.xml` and corroborated with specification §22:

| Instance | Legacy numId / abstractNumId | Uses | Level 0 | Level 1 |
|---|---|---|---|---|
| `F011-NUM-EARLY` | `8 / 5` | C-01 through C-07 | decimal, start 1, `%1.`; tab/left/hanging 567/567/567 | available in source definition but not used for F011 requisition sub-items |
| `F011-NUM-GST` | `9 / 2` | Only third commercial GST schedule item | lower-letter, start 3, `(%1)`; tab/left/hanging 1444/1444/735 | not needed for the third item |
| `F011-NUM-LATE` | `10 / 4` | C-07 and C-15 sub-items, C-08 onward | decimal, start 7, `%1`; tab/left/hanging 360/360/360 | decimal, start 1, `%1.%2`; tab/left/hanging 1080/1080/360 |

**Coordination rule:** C-07's six requisition sub-items use level 1 of the **later** list, appearing under the preceding clause as `7.1`–`7.6`; the later list then continues with top-level `8`, `9`, and so on. C-15's ten sub-items use later-list level 1, displaying `15.1`–`15.10` in the full-condition reference. The GST schedule's `(a)` and `(b)` are literal; only its `(c)` is generated using the separate start-at-3 list.

**Never hardcode visible clause or sub-item numbers in legal text.** When conditional numbered clauses are omitted, surviving clauses must be renumbered with no gaps. The source's difference in trailing punctuation (`1.`–`7.` versus `8` onwards without a full stop) is intentional and preserved (§§22–23 D-8, 26). This contract does not claim Word/LibreOffice has visually verified the numbering behaviour.

## 7. Conditions and branch chains

The manifest proposes F011-only condition identifiers. These IDs are **new draft audit identifiers**, not claims that they already exist in the source CMP or shared condition registry.

### Block-level conditional numbered clauses

| Block | Gate |
|---|---|
| F011-C-14 | `agent.name` answered; require `agent.commission_rate_percent` |
| F011-C-19 | `document_specific.f011.property_tax_stakeholding_amount` answered; **zero counts as answered** |
| F011-C-20 | `property.building_type = landed AND property.use_type = residential` |
| F011-C-25 | `property.occupancy != no_top` |

### Conditions inside otherwise present blocks

- **F011-C-01:** the sale-price sentence always prints exactly once. Only its GST wording and `(a)`–`(c)` schedule are gated by `property.use_type = commercial`; the furniture phrase has its own inline gate. Do **not** import F010's `AMR-023` defect correction as if F011 had the same defect.
- **F011-C-05:** the completion wording selects the fixed-date or N-weeks branch via `completion.period_input_side`, following the validated entered side and shared calculations.
- **F011-C-07:** `building_type = flat` adds source-specific common-property phrases to sub-items 7.2 and 7.5.
- **F011-C-10:** chain `no_top → vacant → tenanted`, selected by `property.occupancy`. Exactly **one** branch completes the stem. Missing/invalid/unmatched input blocks generation; do not invent an `ELSE` fallback.
- **F011-S-05, S-09, S-11, X-01, A-03 and A-05:** resolve the approved nominee, stakeholder and singular/plural wording inside existing blocks.
- **F011-X-02 and A-07:** evaluate individual versus company wording **for each repeated party**, not once for the entire matter.

The condition grammar must parse chained `ELSE IF`, `!=`, compound `AND`, and `ANSWERED (…)` with or without whitespace before the opening parenthesis. Unexpected syntax must fail fast (§23 D-10). An absent amount is not the same as zero.

## 8. Developer agreement, payments, dates and unchanged legal wording

F011-C-04 always contains both the assignment of rights under the Original Agreement and the provision for a fresh Sale and Purchase Agreement at the purchaser's request. Do not create an assignment-versus-fresh-agreement selector. Preserve F011's actual legal wording instead of harmonising it with F010.

F011-C-05 refers in words to outstanding sums payable to the developer and does **not** calculate an outstanding amount. F011-C-06 contains its own seven-day return and fourteen-day forwarding requirements. F011-C-15 contains ten documents delivered **on completion**, not F010's fourteen-days-before timing. F011-C-17 preserves the **three-week** obligation for architect's certificates and progress-payment receipts. F011-C-18 preserves developer progress-instalment liability. F011-C-24 and C-26 refer to the Original Agreement and Deed of Assignment. These periods are fixed legal text, not derived matter dates (§§11, 14–17).

For `no_top`, F011-C-10 uses the Original Agreement delivery branch and F011-C-25 is absent. For `vacant` and `tenanted`, C-25 may print; the tenanted branch requires the tenant's name and agreement date. Do not convert this to F010's two-way possession logic.

## 9. Repeats, joins and indexed addresses

| Block | Canonical collection or value | Requirement |
|---|---|---|
| F011-S-03 | `purchasers.entries[]` | One single-cell table/recital per purchaser; name and ID number uppercase |
| F011-S-04 | `purchasers.entries[0].address` | Address outside the repeat, per §10; preserve source's first-address behaviour |
| F011-S-09 | `vendors.names_joined` and direct vendor address | Joined vendor names from CALC-024; **no** CALC-025 address-flattening computation |
| F011-X-02 | `vendors.entries[]` | One vendor signature table per vendor; corporate/individual wording per item |
| F011-A-03 | `purchasers.names_joined` plus purchaser address | Joined purchaser names; confirm the exact outside-repeat address index in the builder tests before freezing goldens |
| F011-A-07 | `purchasers.entries[]` | One purchaser signature table per purchaser; corporate/individual wording per item |

Source table grids in twips: F011-S-03 `[6723]`, **1 row × 1 column**; F011-X-02 `[4361, 4678]`, **3 rows × 2 columns**; F011-A-07 `[4361, 4252]`, **3 rows × 2 columns**. Preserve cell order and repeated signature structures (§§8, 18–19, 22).

The builder must not fabricate individual identity numbers in the vendor signature; the signed form contains an `NRIC / Passport No:` label and a manual blank. Shared `purchasers[].id_number` appears in the front purchaser recital, **not** in the acceptance signature blank.

## 10. Manual-completion blanks and the acceptance copy

Use the existing shared assembly kind `inline_manual_blank` (introduced for F010), never a bound canonical value and never a generated underscore string disguised as legal prose. Each slot is marked `prohibited_to_populate: true`. There are **16 audit slots across six F011 blocks**; the two repeat tables expand their slots for each party.

| Block | Slots |
|---|---|
| F011-X-01 | execution day; execution month |
| F011-X-02 | witness signature; vendor signature; corporate signatory name; NRIC/passport value |
| F011-A-04 | cheque payee |
| F011-A-05 | purchaser solicitor name; purchaser solicitor address |
| F011-A-06 | acceptance day; month; **year** |
| F011-A-07 | witness signature; purchaser signature; corporate signatory name; NRIC/passport value |

The obsolete literal `200 .` in the legacy acceptance date **must not print**: render an open year blank (`TA-11`). Keep the dated execution and acceptance fields manual; do not insert today's date. Accepting a solicitor name, vendor identity number or cheque payee in other canonical fields does not authorise filling these blanks (§§23 D-7, 25).

After the vendor execution block, retain the F011 acceptance-copy structure: heading, property subject line, purchaser acceptance, cheque for the balance of the deposit, purchaser-solicitor blanks, acceptance date blanks and one purchaser signature table per purchaser. F011-A-04 uses `deposit.amount_payable_on_exercise` (CALC-006), printed in standard money format even though the legacy token has no explicit format spec (§23 D-6).

## 11. Rendering invariants and deliberate source characteristics

Preserve these F011-specific features:

- exact punctuation, spelling, smart quotes, capitalisation and letter spacing in legal wording;
- the unusual text **“investigate or may any requisition”** in F011-C-03; do not silently replace “may”;
- duplicated `Name:` labels in signature tables for the individual branch;
- missing final full stop in C-20 and C-24;
- the mixed-case acceptance heading `PuRCHASE OF Property AT :`;
- option-money figures at C-08 **without** a `$` prefix; other words-and-figures pairs as specified;
- the literal wording of the 15% withholding provision and the different withholding-tax refund wording from F010;
- the source's third-person wording in relevant clauses and the corporate `SIGNED By` phrasing;
- option period in words and figures, money at two decimal places (half-up), deposit percentage as integer, agent commission rate in two-digit format;
- uppercase transformations only where the F011 spec calls for them; strip template highlight/shading/colour from replaced placeholders;
- header dynamic `PAGE` field, footer and page measurements, table-cell dimensions and the three list definitions.

Known irregularities in §23 D-1 through D-10 are handled **exactly** as documented, including the intentionally preserved defects. F011's absence of a completed-title description and of F010-specific MCST/valuer/as-is wording is deliberate, not a missing branch.

## 12. Preconditions and assembly acceptance checks

Before releasing a F011 assembly for renderer handoff, require all applicable checks below, in addition to the shared ASM-01–ASM-12 assertions and the validated F011-specific input requirements (§24):

1. Workflow is `option_under_development`; F010 is not selected; occupancy is valid and answered.
2. The developer's name and Original Agreement date are supplied; no new developer monetary fields have been invented.
3. Every active conditional field is answered after evaluating input gates; all failures are reported together.
4. The sale-price sentence exists **once** in every property-use scenario; residential output contains no GST schedule, commercial output contains exactly one.
5. F011-C-10 prints exactly one of three branches, and C-25 is omitted for `no_top`.
6. Four conditionally included numbered clauses omit cleanly with no numbering gaps.
7. All three numbering instances preserve the source start offsets, formats and nested sub-item counts.
8. C-07 contains six requisition sub-items and C-15 contains ten completion-document sub-items in source order.
9. All purchaser/vendor repeats use canonical collection lengths and preserve each party's individual/company branch.
10. Source table widths and cell order, page settings, dynamic PAGE header and footer remain intact.
11. No manual blank carries a populated value or becomes ordinary generated underscore prose; no `200 .` acceptance stub remains.
12. Developer-sums, progress-payment, GST and commission figures are not guessed or calculated; all foreign-document values are excluded.
13. No F010 legal wording, legacy control tokens, or document-scaffolding content enters printed runs.
14. Distinctive F011 wording, timing and punctuation are not silently corrected or harmonised with F010.
15. Required words/figures pairs reconcile; all amounts use accepted rounding rules.
16. The emitted assembly validates and its renderer-contract payload contains no trace leakage.

Do not count a file's existence as a passing test. Golden scenarios must be independently reviewed and negative controls must fail for the expected reason. A structurally correct assembly does **not** establish visual DOCX fidelity.

## 13. Proposed F011 golden scenarios (not yet created)

Phase 7d budgets **five** F011 assembly goldens. The following coverage plan is a **proposal**, not an approved fixture list or tested outcome:

| Proposed fixture | Primary assertions |
|---|---|
| `residential-no-top-single` | No TOP branch; C-25 absent; no GST; all mandatory developer details |
| `residential-vacant-single` | Vacant branch; C-25 included; optional numbered blocks omitted cleanly |
| `residential-tenanted-single` | Tenancy name and date; tenanted branch; variable completion input |
| `commercial-agent` | Commercial GST schedule `(a)`–`(c)`; agent gate and rate, no commission amount |
| `corporate-multiple-parties-full-leakage-trap` | Both party repeats and corporate execution; landed/residential `AND`; optional tax stakeholding; manual blanks; foreign values cannot leak |

In addition, add **negative fixtures** for wrong workflow, incomplete developer agreement details, missing or unknown occupancy, unsatisfied `ELSE IF` chain, `!=` parsing, missing conditional fields, prohibited manual autofill, numbering gaps, and prohibited GST/commission calculation. Keep these negative cases separate from the five golden acceptance scenarios.

**Documented plan-count discrepancy:** the planned per-document golden counts are 3 + 5 + 8 + 6 + 5 = **27**, while `docs/implementation-plan.md` calls the total **26**. Do not delete, rename or change earlier goldens to make the arithmetic fit. Submit the plan's total for a separate, approved documentation update.

## 14. Scope of this Step 22 draft and next gate

This contract and manifest are design outputs only. They **do not** supply executable F011 wording, a PowerShell builder, F011 matter fixtures, golden assemblies or a renderer. The original `f011.docx` and `f011.cmp` remain the wording sources. F010's builder is a reference harness, not a template to copy wholesale. No production language or renderer is selected by this draft.

Before implementation, approve the contract/manifest together and confirm source-to-canonical field mappings and numbering behaviour through source tests. In particular, the F011-A-03 address outside the repeat must be verified against the original component semantics; it is currently an explicit check, not a silently fixed assumption. A later DOCX renderer evaluation must verify the coordinated numbering visually.
