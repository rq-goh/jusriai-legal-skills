# Rendering Primitives

Reusable **non-legal** rendering behaviours shared across the five documents. These carry no clause wording:
they describe how stored values and structures become printed output.

**Governed by** [`docs/approved-migration-rules.md`](../../../docs/approved-migration-rules.md), principally
`TA-3` (rounding), `TA-5` (presentation is document-specific) and `AMR-002` (client wording authoritative).
Values come from [`matter-schema.md`](../schemas/matter-schema.md), figures from
[`calculation-rules.md`](../calculations/calculation-rules.md).

**Design constraint.** The renderer must reproduce the source documents **faithfully** — tables, merged cells,
selective borders, decimal tab stops, automatic multi-level numbering, bordered banners and deliberate blanks.
Reducing these documents to plain text would destroy load-bearing presentation: a completion account is read as
a balanced statement, and its ruled subtotal and two money columns carry meaning.

**Level**

| Level | Meaning |
|---|---|
| **Renderer** | Implemented once in the rendering engine; documents invoke it |
| **Document** | The document specification decides the behaviour; the renderer only provides the mechanism |

---

## 1. Money and numbers

### REN-001 — Money, figures

| | |
|---|---|
| **Inputs** | A `money` value |
| **Output** | Thousands-separated, exactly 2 decimals — the legacy `9,999.00` pattern |
| **Used by** | F010, F011, F050, F055 |
| **Evidence** | Every money token in the four documents carries `:9,999.00` |
| **Edge cases** | Zero prints `0.00`, not blank. Negative values never occur — a negative apportionment is a validation failure (VAL-S15), not a rendering case |
| **Level** | Renderer |

### REN-002 — Money, words

| | |
|---|---|
| **Inputs** | A `money` value |
| **Output** | Spelled out — the legacy `Nine Dollars and Twelve Cents` pattern |
| **Used by** | F010, F011 |
| **Evidence** | `«OptionAmt:Nine Dollars and Twelve Cents»`, `«PropPrice:Nine Dollars and Twelve Cents»`, `«PropTaxDeduction:Nine Dollars and Twelve Cents»` |
| **Edge cases** | Must agree exactly with the figures rendering of the same value (REN-003). Cents are spelled, not dropped |
| **Level** | Renderer |

### REN-003 — Words-then-figures pair

| | |
|---|---|
| **Inputs** | One `money` value, rendered twice |
| **Output** | `Singapore Dollars <words> ($<figures>)` — the same value in both renderings |
| **Used by** | F010 (option money ×2, sale price), F011 (option money ×2, sale price, property-tax stakeholding) |
| **Evidence** | F010-S-12, F010-C-01, F010-C-10; F011-S-09, F011-C-01, F011-C-08, F011-C-19 |
| **Edge cases** | **Both renderings must agree.** A divergence is a defect, not a formatting choice. The pair is one value, not two fields |
| **Level** | Renderer |

### REN-004 — Currency symbol placement

| | |
|---|---|
| **Inputs** | The literal `$` in the template, plus a money field |
| **Output** | `$` typed in the cell or sentence **before** the field; it is template text, not part of the value |
| **Used by** | all four money-bearing documents |
| **Evidence** | Account cells read `$«PropPrice:9,999.00»` |
| **Edge cases** | **Two documented absences must be preserved:** F011-C-08 prints the option money figure as `(«OptionAmt:9,999.00»)` with **no** `$`; F055-R-09 prints the monthly rent with **no** `$`, where F050 prefixes one. Do not normalise |
| **Level** | Document |

### REN-005 — Percentages

| | |
|---|---|
| **Inputs** | A `percent` value |
| **Output** | Three distinct patterns, by field and document: **integer** (`9999`) for the deposit percentage; **two-digit** (`99`) for the agent commission rate; **two decimals** (`9,999.00`) for the property-tax rate in F050 |
| **Used by** | F010, F011 (deposit, agent), F050, F055 (property-tax rate) |
| **Evidence** | `«OptionPercentage:9999»`, `«AgentCommissionRate:99»`, `«PropTaxRate:9,999.00»` (F050), `«PropTaxRate:09»` (F055) |
| **Edge cases** | F055's legacy `09` two-digit pattern cannot render 10.5%; it is **rendered at 2 dp instead** as an approved presentation fix (F055 §24 D-3). The stored value is unchanged |
| **Level** | Document |

### REN-006 — Date, prose form

| | |
|---|---|
| **Inputs** | A `date` value |
| **Output** | `15 June 1990` pattern |
| **Used by** | F011 (developer agreement date), F050, F055 (period dates), F060 (completion date) |
| **Evidence** | `«DevSaleAgreementDate:15 June 1990»`; account period text |
| **Edge cases** | Dates are stored as dates and formatted at render time, never stored as strings (`TA-5`) |
| **Level** | Renderer |

### REN-007 — Date, long form

| | |
|---|---|
| **Inputs** | A `date` value |
| **Output** | `15th day of June, 1990` pattern — ordinal day |
| **Used by** | Available to all; present in the legacy format library |
| **Evidence** | Legacy format definitions recovered from the shared component library |
| **Edge cases** | Ordinal suffixes (`1st`, `2nd`, `3rd`, `11th`) must be correct |
| **Level** | Renderer |

### REN-008 — Number in words

| | |
|---|---|
| **Inputs** | An integer |
| **Output** | Uppercase words — the legacy `NINE` pattern — paired with the figure |
| **Used by** | F010, F011 (option period) |
| **Evidence** | `«OptionPeriod:NINE» («OptionPeriod:9999»)` at F010-S-14, F010-C-13, F011-S-11, F011-C-11 |
| **Edge cases** | Same agreement requirement as REN-003 |
| **Level** | Renderer |

### REN-009 — Rounding at the presentation boundary

| | |
|---|---|
| **Inputs** | A full-precision computed value |
| **Output** | Rounded **once**, where the value becomes a money field: 2 dp, half-up |
| **Used by** | F050, F055 |
| **Evidence** | `TA-3`; legacy applies no rounding anywhere, so this is new behaviour by necessity |
| **Edge cases** | Statement totals are computed from the **rounded** line items so the printed column adds up (VAL-S17). Apportionment multipliers are **never** rounded — they are exact integer numerator/denominator pairs |
| **Level** | Renderer |

### REN-010 — Billing-period enum labels

| | |
|---|---|
| **Inputs** | `month | quarter | half_year | year` |
| **Output** | The document's own word for the period |
| **Used by** | `info` intake; the accounts use the derived monthly figure rather than the label |
| **Evidence** | Legacy `«RentPeriod:month/quarter/six monthly/annum»` vs `«MaintenancePeriod:month/quarter/six month/annum»` — the same code rendered with different words |
| **Edge cases** | The legacy label drift ("six monthly" vs "six month") is presentational; the canonical enum is single |
| **Level** | Document |

### REN-011 — Unanswered placeholder text

| | |
|---|---|
| **Inputs** | An unanswered field with a `defMergeProps` unanswered value |
| **Output** | The specified placeholder rather than a marker |
| **Used by** | F060 (`VenSolName` prints a single space when unanswered) |
| **Evidence** | `f060.cmp` `unansweredText=" "` |
| **Edge cases** | Distinct from a manual blank (REN-012, REN-013): this is a field that *could* have had a value. Where validation requires the field, this path should never be reached |
| **Level** | Renderer |

---

## 2. Deliberate blanks

### REN-012 — Manual date blank

| | |
|---|---|
| **Inputs** | None — nothing is bound |
| **Output** | An open blank for day, month **and year**. No partial year is printed and **no year is auto-inserted** |
| **Used by** | F010-X-01, F010-A-06, F011-X-01, F011-A-06, F060-L-01 |
| **Evidence** | Legacy `Dated this ___ day of ___ 200 .` — the `200 ` stub is a fill-in artefact, not wording (`TA-11`). F060's `Date: ` has no field and no underscores at all |
| **Edge cases** | Never populate with the generation date or `completion.scheduled_date`. F060's variant prints the label and nothing else |
| **Level** | Renderer, invoked per document |

### REN-013 — Manual writing blank

| | |
|---|---|
| **Inputs** | None |
| **Output** | A run of literal underscore characters after a label, at the authored length |
| **Used by** | F010 (cheque payee, purchaser's solicitor, corporate signatory), F011 (same), F060 (five payment blanks, corporate signatory not applicable) |
| **Evidence** | Five underscore runs verified in `f060.docx`; underscore runs in the acceptance copies of F010 and F011 |
| **Edge cases** | Reproduce as authored — **not** tab leaders, **not** form fields. Underscore-run lengths differ between F010 and F011 on the solicitor line and are preserved |
| **Level** | Renderer |

### REN-014 — Manual bank and payment blank

| | |
|---|---|
| **Inputs** | None — **and nothing may ever be bound** |
| **Output** | Label plus underscore run, always empty |
| **Used by** | F060 only — bank name, account holder, account number, cheque payee, collecting person |
| **Evidence** | F060 §12, §22; `AMR-022`, `TP-19` |
| **Edge cases** | A distinct primitive from REN-013 because it carries a **prohibition**: the renderer must refuse a bound value here even if one is supplied. Prohibited sources are enumerated in F060 §22 and enforced by VAL-D11 |
| **Level** | Renderer, with a hard guard |

---

## 3. Text transforms

### REN-015 — Uppercase

| | |
|---|---|
| **Inputs** | A string field |
| **Output** | Uppercased — the legacy `LIKE THIS` format |
| **Used by** | F010, F011 (party names, property address, purchaser ID), F060 (`VenSolName`, `PropAdd` via `defFormat`) |
| **Evidence** | `«PurName:LIKE THIS»`, `«PropAdd:LIKE THIS»`; `f060.cmp` `defFormat` on `PropAdd` and `VenSolName` |
| **Edge cases** | **Applied by default format, not only by an inline token** — F060's body prints bare `«PropAdd»` yet the address renders uppercase because the CMP sets the default. **F050 and F055 do not uppercase the address**: no inline token and no default format. Addresses printed inline in prose (`purchasers[].address`, `vendors[].address`) are **not** uppercased |
| **Level** | Document |

### REN-016 — Party-name join

| | |
|---|---|
| **Inputs** | An ordered list of party names |
| **Output** | One name alone; two joined by " and "; three or more separated by ", " with " and " before the last — the legacy `A, B and C` format |
| **Used by** | F010, F011, F060 |
| **Evidence** | `VENNAMECOMP`, `PURNAMECOMP`, `VENAMECOMP` (CALC-024) |
| **Edge cases** | Empty list is a validation failure (VAL-S09), not a rendering case. The legacy `VENAMECOMP` misspelling is one concept with one derivation |
| **Level** | Renderer |

### REN-017 — Number agreement

| | |
|---|---|
| **Inputs** | A derived plural flag (`vendors.is_plural`, `purchasers.is_plural`) |
| **Output** | The correct variant of I/We, me/us, my/our, Purchaser/Purchasers, and the presence or absence of "together" |
| **Used by** | F010 (~19 vendor occurrences), F011 (6 blocks) |
| **Evidence** | `«IF VenNumber = 1»I«ELSE»We«END IF»` and equivalents (CALC-023) |
| **Edge cases** | Driven by **one** derived flag, not by repeating the conditional at every site. The variant pairs are document text and stay in the document spec; only the selection mechanism is shared |
| **Level** | Renderer mechanism, document-supplied variants |

### REN-018 — Absence of number agreement

| | |
|---|---|
| **Inputs** | None |
| **Output** | Fixed first-person-plural wording regardless of party count |
| **Used by** | F060 |
| **Evidence** | F060 has **zero** `VenNumber` conditionals — verified by grep against the DOCX. "our Property", "We hereby instruct" print for a sole vendor |
| **Edge cases** | This is a **deliberate non-application** of REN-017, recorded so nobody "fixes" it. Preserved under `AMR-002` (F060 §19 D-1) |
| **Level** | Document |

### REN-019 — Party recital line

| | |
|---|---|
| **Inputs** | `name`, `id_type`, `id_number` for one party |
| **Output** | `<NAME> (<ID TYPE> No. <ID NUMBER>)`, name and number uppercased |
| **Used by** | F010-S-04, F011-S-03 |
| **Evidence** | Verified identical in both documents: `«PurName:LIKE THIS» («PurIDType» No. «PurID:LIKE THIS»)` |
| **Edge cases** | Rendered inside a single-cell table row, once per purchaser. Classified as a primitive rather than a shared fragment because it is an identification **format**, not clause text |
| **Level** | Renderer |

### REN-020 — Address, inline

| | |
|---|---|
| **Inputs** | An address value |
| **Output** | Printed as stored, line structure preserved, **not** uppercased |
| **Used by** | F010-S-05, F011-S-04, F011-S-09, F060-H-02 |
| **Evidence** | Bare `«PurAdd»` / `«VenAdd»` tokens with no format spec |
| **Edge cases** | F060's is centred and bold inside a bordered banner (REN-036); the others are plain |
| **Level** | Document |

### REN-021 — Address, flattened

| | |
|---|---|
| **Inputs** | A multi-line address |
| **Output** | Line breaks replaced by `, ` — one continuous line |
| **Used by** | **F010 only** |
| **Evidence** | `VENADDCOMP` = `REPLACE(VenAdd, "\l", ", ")` (CALC-025) |
| **Edge cases** | F011 prints the address directly instead and has no equivalent computation. That is an F011 characteristic, not an omission |
| **Level** | Renderer |

### REN-022 — Multi-line address preservation

| | |
|---|---|
| **Inputs** | An address with internal line breaks |
| **Output** | Line structure preserved as data and as output, except where REN-021 flattens it |
| **Used by** | all |
| **Evidence** | `property.address` and party addresses are `text` (multi-line) in the schema |
| **Edge cases** | Line breaks are data, not formatting — they survive the round trip |
| **Level** | Renderer |

---

## 4. Repeats and execution

### REN-023 — Repeated party block

| | |
|---|---|
| **Inputs** | `vendors[]` or `purchasers[]`; a block template |
| **Output** | The block emitted once per list entry, in list order |
| **Used by** | F010 (purchaser recital, purchaser signatures, vendor signatures), F011 (purchaser recital, both signature blocks), F060 (vendor signatures) |
| **Evidence** | `«REPEAT Purchaser Details»` / `«REPEAT Vendor Details»`; legacy `LIMIT VenNumber` becomes list length (`AMR-021`) |
| **Edge cases** | **Two legacy mechanisms unify here** — F010's `spreadsheetOnParent` and F011/F060's `<hd:repeated/>` produce the same output. Legacy row-blanking (`VENCLEANUPCOMP`, `PURCLEANUPCOMP`) has no counterpart: a variable-length list cannot have surplus rows |
| **Level** | Renderer |

### REN-024 — First-entry-only field inside a repeat

| | |
|---|---|
| **Inputs** | A list; a field bound outside the repeat |
| **Output** | The first entry's value |
| **Used by** | F060-H-02 (vendor address); F011 party addresses |
| **Evidence** | Legacy `IF COUNTER > 1 GRAY VenAdd` in `f011.cmp` and `f060.cmp` — only the first was ever captured |
| **Edge cases** | Settled by `TA-10`: the array holds one address per party and a single entry may serve all; the graying is a rendering choice, not a cardinality rule |
| **Level** | Renderer |

### REN-025 — Signature block

| | |
|---|---|
| **Inputs** | One party; `party_type` |
| **Output** | Two shapes, by document family |
| **Used by** | F010, F011 (full form); F060 (minimal form) |
| **Evidence** | Verified in both sources |
| **Edge cases** | **Full form** (F010, F011): a table per party — witness signature line, party signature line, `Name:`, the execution branch (REN-026), and an identification label. **Minimal form** (F060): three blank paragraphs then the printed name — **no ruled line, no witness, no labels, no identification, no date**, verified by the absence of underscores and paragraph borders inside the repeat. Identification-label punctuation differs between F010's purchaser block and every other block and is preserved |
| **Level** | Document, using renderer table and repeat mechanisms |

### REN-026 — Corporate versus individual execution branch

| | |
|---|---|
| **Inputs** | `party_type` |
| **Output** | `individual` → `Name:`; `company` → the approved corporate sentence (FRAG-001) followed by the company name |
| **Used by** | F010, F011 — four sites |
| **Evidence** | `«IF VenType = "Individual"»Name:«ELSE»SIGNED By ______ …«END IF»` |
| **Edge cases** | The corporate sentence is the one extracted shared fragment. Its `______` is a manual writing blank (REN-013). No distinction between corporate execution methods is drawn, and none is added (`TP-17`). Both branches are preceded by a separate bare `Name:` cell — the duplicated label in the individual branch is preserved |
| **Level** | Renderer branch, shared fragment text |

---

## 5. Document structure

### REN-027 — Headings

| | |
|---|---|
| **Inputs** | Heading text; a style name |
| **Output** | The paragraph rendered in the named Word style |
| **Used by** | all five |
| **Evidence** | `Title` style — F010-S-01, F050-H-01/H-03, F055-H-01/H-03; `Heading 2` — F060-B-03 (`OR`); plain bold — F010-S-16 (`TERMS OF SALE`), F060 subject lines |
| **Edge cases** | Styles carry the visual weight; do not substitute direct formatting where the source uses a style, or vice versa. F050 and F055 apply `Title` to the property-address paragraph as well as the heading |
| **Level** | Document |

### REN-028 — Bold and emphasis

| | |
|---|---|
| **Inputs** | A run |
| **Output** | Bold applied to that run only |
| **Used by** | all five, sparingly and asymmetrically |
| **Evidence** | Verified run by run |
| **Edge cases** | The asymmetries are real and must be reproduced: **F050** bolds the inline `ADD` in the GST label and the final amount, but **not** its subtotal, **not** the `LESS`/`ADD` section markers and **not** the final row's label. **F055** bolds the inline `ADD`, **its subtotal amount**, and **both** the `COMPLETION TOTAL` label and amount. **F060** bolds only the sender banner and the two subject lines. Nothing anywhere is underlined or italic |
| **Level** | Document |

### REN-029 — Automatic paragraph numbering

| | |
|---|---|
| **Inputs** | A numbered-list definition; the sequence of numbered paragraphs actually emitted |
| **Output** | Numbers generated automatically at render time |
| **Used by** | F010, F011 |
| **Evidence** | F010 list `numId 30` (decimal `%1.`, sub-items `%1.%2.`); F011 lists `numId 8`, `9`, `10` |
| **Edge cases** | **Clause numbers must never be hardcoded.** Several numbered clauses are conditional, so the rendered numbers shift between configurations. Prose cross-references must not be generated from them |
| **Level** | Renderer |

### REN-030 — Coordinated multi-level numbering

| | |
|---|---|
| **Inputs** | Two or more list definitions with deliberate start offsets |
| **Output** | A single continuous visible sequence spanning several underlying lists |
| **Used by** | F011 |
| **Evidence** | `numId 8` numbers clauses 1–7 as `1.`–`7.`; `numId 10` sets level-0 start to **7** so its level-1 items render `7.1`–`7.6` beneath clause 7, and its own level-0 items then continue `8`–`26`. `numId 9` starts at 3 so the GST schedule's third item renders `(c)` after two literal lines. F010 uses the same `(c)` device |
| **Edge cases** | Renders correctly only if list identity, start values and level assignments are all preserved. The sequence was independently confirmed against five clause references in the lawyer's review. **Level-0 formats differ between F011's two clause lists** — `%1.` with a trailing stop for clauses 1–7, `%1` without for clauses 8–26 — and that difference is preserved |
| **Level** | Renderer |

### REN-031 — Spacer paragraphs

| | |
|---|---|
| **Inputs** | None |
| **Output** | Empty paragraphs at the authored positions and counts |
| **Used by** | all five, heavily in F060 |
| **Evidence** | F060 has 17 spacer blocks; F050 and F055 carry blank table rows; F010 and F011 separate blocks with blank paragraphs |
| **Edge cases** | **Spacing is layout, not noise.** F060's two-paragraph gaps before the date line and the sign-off differ from its single-paragraph gaps. F055 and F050 use blank *table rows* that also carry border edges (REN-035) |
| **Level** | Document |

### REN-032 — Section markers

| | |
|---|---|
| **Inputs** | None |
| **Output** | A short literal marker in the label column |
| **Used by** | F050 (`LESS`, `ADD`), F055 (`LESS`, `ADD`) |
| **Evidence** | F050-R-04/R-09, F055-R-04/R-15 |
| **Edge cases** | Not bold in either document, unlike the inline `ADD` inside the GST label. They occupy their own table row |
| **Level** | Document |

---

## 6. Tables and layout

### REN-033 — Table grid

| | |
|---|---|
| **Inputs** | Column widths; row set |
| **Output** | A table at the authored column widths |
| **Used by** | F050, F055 (account tables); F010, F011 (recital and signature tables) |
| **Evidence** | F050 `4428 / 2430 / 2385` twips; F055 `4518 / 2340 / 2385`; auto table width |
| **Edge cases** | The two accounts have **different** column widths and both are preserved. F060 has **no table at all** |
| **Level** | Document |

### REN-034 — Merged cells

| | |
|---|---|
| **Inputs** | A row; a span count |
| **Output** | Cells merged across columns |
| **Used by** | F050 (rows 10–12 span columns 1–2), F055 (row 20 spans columns 1–2) |
| **Evidence** | `gridSpan 2` on those rows |
| **Edge cases** | F055's merged total-row label is **right-aligned** against the amount column, unlike every other label in that table |
| **Level** | Document |

### REN-035 — Selective cell borders

| | |
|---|---|
| **Inputs** | A table declaring borders; per-cell overrides |
| **Output** | Only the non-overridden edges print |
| **Used by** | F050, F055 |
| **Evidence** | Both tables declare single borders and then override virtually every cell edge to `nil`. **F050:** row 7 bottom / row 8 top (rule above the subtotal), row 11 bottom / row 12 top and row 12 bottom (total enclosed above and below). **F055:** row 12 bottom (rule above subtotal), row 14 top (rule below subtotal), row 19 bottom (rule above total) — and **no rule beneath the total**, unlike F050 |
| **Edge cases** | F055 additionally carries **two stray vertical segments** (row 13 middle-cell right edge, row 20 spanned-cell right edge), preserved as authored. A renderer that applies table-level borders naively will produce a fully gridded table — badly wrong |
| **Level** | Document |

### REN-036 — Tab stops and decimal alignment

| | |
|---|---|
| **Inputs** | Tab-stop definitions |
| **Output** | Figures aligned on the decimal point |
| **Used by** | F050, F055 |
| **Evidence** | F050 decimal stops at 5040 and 7020 twips, plus centre stops; F055 decimal stops at 5040 and 7020 |
| **Edge cases** | Decimal alignment must survive however the output is produced. If the renderer cannot set tab stops, an equivalent right-alignment on a fixed decimal position is required |
| **Level** | Renderer |

### REN-037 — Two money columns

| | |
|---|---|
| **Inputs** | A row; a column assignment |
| **Output** | Deduction amounts in the **inner** column, running figures in the **outer** column |
| **Used by** | F050, F055 |
| **Evidence** | F050 — deposit and both tenancy amounts inner; price, GST, subtotal, both apportionments and the total outer. F055 — seven deduction rows inner; price, GST, subtotal, both apportionments, the add-back and the total outer |
| **Edge cases** | **Load-bearing.** Collapsing to one column destroys the statement's readability. F055 carries far more weight in the inner column than F050 |
| **Level** | Document |

### REN-038 — Subtotal and total rules

| | |
|---|---|
| **Inputs** | Row positions |
| **Output** | Horizontal rules above a subtotal, and above (and in F050 below) a final total |
| **Used by** | F050, F055 |
| **Evidence** | Realised through REN-035 cell-border overrides on **blank spacer rows** adjacent to the figure |
| **Edge cases** | The rules live on neighbouring blank rows, not on the figure's own row. F050's subtotal row carries no label at all — a bare figure under a rule, which is the accountancy convention |
| **Level** | Document |

### REN-039 — Bordered paragraph banner

| | |
|---|---|
| **Inputs** | One or more paragraphs; border definitions |
| **Output** | A boxed block formed by decorative paragraph borders |
| **Used by** | **F060 only** |
| **Evidence** | F060 ¶1–2 carry `thinThickSmallGap` above and `thickThinSmallGap` below; these are the **only** paragraph borders in the document, verified |
| **Edge cases** | Distinct from table borders (REN-035). The banner is centred and bold, forming a letterhead-style sender block |
| **Level** | Document |

### REN-040 — Page setup, header and footer

| | |
|---|---|
| **Inputs** | Section properties; footer text |
| **Output** | Page size, margins, and a per-page footer |
| **Used by** | all five |
| **Evidence** | F010 footer `F010 Option To Purchase`, **no header part**. F011 footer `F011 Option for Property under Development`, **header carrying a `PAGE` field**. F050 footer `F050 - Completion Account to Purchaser`, header part present but **empty**. F055 footer `F055 - Completion Account to Vendor Client`, **no header**. F060 footer `F060 – Letter of Authority to Vendors Solicitors (regarding payment of sale proceeds)`, **no header** |
| **Edge cases** | Only F011 paginates. Footer strings are printed content and are preserved verbatim, including F060's en-dash and its missing apostrophe in "Vendors" |
| **Level** | Document |

### REN-041 — Page breaks

| | |
|---|---|
| **Inputs** | Content flow |
| **Output** | Natural pagination |
| **Used by** | all five |
| **Evidence** | No explicit page-break directive in any canonical document |
| **Edge cases** | Repeats can extend a document — the party signature blocks in F010, F011 and F060, and the account rows in F050 and F055 with conditional lines. **A signature block should not be split across pages**; if the renderer supports keep-with-next, apply it to signature blocks. No document defines this, so it is a renderer quality choice, not source behaviour |
| **Level** | Renderer |

---

## 7. Conditions

### REN-042 — Conditional block

| | |
|---|---|
| **Inputs** | A predicate over canonical fields; a block |
| **Output** | The block emitted or omitted entirely |
| **Used by** | F010 (11 conditional blocks), F011 (12), F050 (4 rows), F055 (9 rows). **F060 has none** |
| **Evidence** | `«IF …»` / `«ELSE»` / `«END IF»` |
| **Edge cases** | An omitted account row contributes **zero** to its total; the zeroing lives in the rule layer, because the legacy template-side `«SET … TO 0»` is not migrated |
| **Level** | Renderer |

### REN-043 — Inline conditional fragment

| | |
|---|---|
| **Inputs** | A predicate; a short text variant |
| **Output** | A variant substituted mid-sentence, without breaking the paragraph |
| **Used by** | F010, F011 |
| **Evidence** | Number agreement (REN-017), the nominee phrase, the furniture phrase, the flat-specific phrases inside requisition sub-items |
| **Edge cases** | Several occur in a single paragraph — F010-C-15 carries seven. Substitution must not disturb run boundaries or spacing |
| **Level** | Renderer |

### REN-044 — Chained `ELSE IF`

| | |
|---|---|
| **Inputs** | An ordered set of predicates |
| **Output** | The first matching branch only |
| **Used by** | **F011 only** |
| **Evidence** | F011-C-10, the three-way delivery clause — the only `«ELSE IF»` chain in the canonical set |
| **Edge cases** | **No default branch.** If no predicate matches, the sentence stem prints with nothing after it, so an unmatched value must be prevented by validation (VAL-S10), not by inventing a fallback |
| **Level** | Renderer |

### REN-045 — Negation and compound conditions

| | |
|---|---|
| **Inputs** | A predicate using `!=`, `AND` or `OR` |
| **Output** | Correct evaluation |
| **Used by** | F011 (`!=` at C-25), F010 and F011 (`AND` in the Residential Property Act warranty) |
| **Evidence** | `«IF PropVacancy != "No TOP"»`; `«IF PropFlatType = "Landed" AND PropType = "Residential"»` |
| **Edge cases** | The legacy Python returned `False` for anything it could not parse, **silently dropping the branch**. That failure mode must not survive (REN-047) |
| **Level** | Renderer |

### REN-046 — `ANSWERED` tolerance

| | |
|---|---|
| **Inputs** | A presence predicate |
| **Output** | True when the field has a value |
| **Used by** | F010, F011 (agent, completion date), F055 (agent commission, solicitor's bills) |
| **Evidence** | Written both as `ANSWERED(X)` and `ANSWERED (X)` — with a space — in F011, F055 and `i-yf` |
| **Edge cases** | The parser must tolerate the space. **Absent and zero are not equivalent**: a zero amount prints its row, an absent one does not |
| **Level** | Renderer |

### REN-047 — Fail-fast on unsupported conditions

| | |
|---|---|
| **Inputs** | Any condition the grammar cannot parse |
| **Output** | **Abort with a report.** Never treated as false, never silently dropped |
| **Used by** | all five |
| **Evidence** | `DL-028`; `_evaluate_condition` in the legacy Python returns `False` on no match, silently dropping `AND`, `!=` and `ELSE IF` branches |
| **Edge cases** | This is the single most important renderer safety property: a silently dropped branch produces a document that looks complete and is legally wrong. Enforced by VAL-S20 |
| **Level** | Renderer |

---

## 8. Integrity and fidelity

### REN-048 — Placeholder styling strip

| | |
|---|---|
| **Inputs** | The filled document |
| **Output** | Run-level highlight, shading and colour used to mark field placeholders removed |
| **Used by** | all five |
| **Evidence** | The legacy templates mark placeholders with run-level styling; the legacy Python strips it after filling |
| **Edge cases** | Strip **only** placeholder styling. Bold and heading styles are content (REN-027, REN-028) and must survive |
| **Level** | Renderer |

### REN-049 — Run-split token resolution

| | |
|---|---|
| **Inputs** | A template where one `«Token»` spans several runs |
| **Output** | Substitution on the logical token |
| **Used by** | all five |
| **Evidence** | Word splits tokens across `<w:r>` elements; this is the central difficulty in the legacy Python |
| **Edge cases** | A token may also span paragraph boundaries in conditional blocks. Naive per-run replacement silently misses most occurrences |
| **Level** | Renderer |

### REN-050 — Preservation of legacy spelling and punctuation

| | |
|---|---|
| **Inputs** | Client wording |
| **Output** | Reproduced exactly, including apparent errors |
| **Used by** | all five |
| **Evidence** | Preserved by decision: "investigate or **may** any requisition" (F010, F011); "Comptroller of **income** Tax" (F010, F011); `PuRCHASE OF Property AT :` (F010, F011); the stray `$` in F050's GST label; F011's two clauses ending without a full stop; F060's "Vendors Solicitors"; curly quotes and typographic apostrophes in F011 |
| **Edge cases** | **Never normalise.** No spell-check, no smart-quote conversion, no punctuation tidying. Typographic quotes stay typographic; straight quotes stay straight (`AMR-002`) |
| **Level** | Renderer, enforced globally |

---

## 9. Coverage map

| Required by the brief | Primitive |
|---|---|
| Money formatting | REN-001 to REN-004, REN-009 |
| Date formatting | REN-006, REN-007 |
| Manual date blanks | REN-012 |
| Manual writing blanks | REN-013 |
| Manual bank/payment blanks | REN-014 |
| Party-name joining | REN-016 |
| Singular/plural agreement | REN-017, REN-018 |
| Repeated vendor blocks | REN-023, REN-024 |
| Repeated purchaser blocks | REN-023 |
| Signature blocks | REN-025 |
| Corporate versus individual execution | REN-026 |
| Address rendering | REN-020, REN-021 |
| Multi-line addresses | REN-022 |
| Headings | REN-027 |
| Paragraph numbering | REN-029 |
| Coordinated multi-level numbering | REN-030 |
| Conditional blocks | REN-042, REN-043 |
| `ELSE IF` chains | REN-044 |
| `!=` conditions | REN-045 |
| Tables | REN-033 |
| Merged cells | REN-034 |
| Borders | REN-035, REN-039 |
| Tab stops | REN-036 |
| Decimal alignment | REN-036 |
| Subtotal/final-total rules | REN-038 |
| Bold/emphasis | REN-028 |
| Page breaks | REN-041 |
| Preservation of legacy spelling/punctuation | REN-050 |
| Fail-fast for unsupported conditions | REN-047 |

**50 primitives.** 27 are renderer-level, 23 document-level.

## 10. Minimum renderer capability

A renderer that cannot do the following **cannot** reproduce these documents:

1. Tables with fixed column widths, merged cells and **per-cell border overrides** (REN-033 to REN-035).
2. Decimal tab stops or an equivalent decimal alignment (REN-036).
3. Automatic multi-level list numbering with **per-list start offsets** (REN-029, REN-030).
4. Paragraph borders distinct from table borders (REN-039).
5. Run-level bold independent of paragraph style (REN-028).
6. Named paragraph styles (REN-027).
7. Headers and footers, present or absent per document (REN-040).
8. Conditional inclusion with chained `ELSE IF`, `!=` and `AND`, and **abort on unparsed** (REN-042 to REN-047).
9. Repeats over variable-length lists (REN-023).
10. Literal underscore runs preserved at authored lengths (REN-013).

Plain-text or Markdown output satisfies none of items 1 to 7 and is not a viable target.


### REN-051 — Inline manual-completion blank

| | |
|---|---|
| **Inputs** | Authored blank style and length; no matter value |
| **Output** | A handwriting blank retained inside the surrounding paragraph line |
| **Used by** | F010 |
| **Evidence** | F010-X-01 execution date; F010-A-04 cheque payee; F010-A-05 purchaser solicitor; F010-A-06 acceptance date; corporate signatory and identity blanks in F010-X-02 / F010-A-07 |
| **Edge cases** | Day/month/year may require several independent blanks on one line. A blank must never be promoted to a separate paragraph. No canonical value is inferred or inserted |
| **Level** | Renderer |

