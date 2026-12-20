# Decision Log — Legacy HotDocs → jusriAI Skill Migration

**Status:** OPEN — no decision is final except where element 14 is filled in.
**Created:** 2026-08-04
**Scope:** all discrepancies identified while producing `docs/document-register.md` and `docs/shared-component-register.md`.
**Sources examined:** `legacy/document-families/{f010,f011,f050,f055,f060}/…` (`*.cmp`, `*.docx`), `legacy/shared-components/{info,i-hd,i-yf}`, `legacy/implementation/python/process_template.py`, `legacy/implementation/old-skill/SKILL.md`.

---

## Purpose and rules of this document

1. **Nothing under `legacy/` has been modified, renamed, moved or deleted.** Every legacy artefact remains as found. This log records *what* differs and *who must decide*, not a corrected version of the legacy system.
2. **`SKILL.md` has not been rewritten.** No skill, prompt or instruction file was changed as part of producing this log.
3. **The shared data model has not been built.** Field-name proposals in element 12 are candidate names for a future model, not an implemented schema.
4. **No legacy rule has been silently adopted as correct.** Where two document families disagree, both variants are recorded with their evidence and neither is marked authoritative unless element 10 says the question is purely technical.
5. **Element 14 (Final decision) is filled in only** where the issue is purely technical *and* the file evidence settles it without judgement. Everywhere else element 14 is deliberately blank and awaits the named owner.
6. **The following are never treated as technical decisions**, regardless of how obvious a "fix" looks: historical legislation and its commencement dates, GST rates and values, legal percentages, contractual wording, and legal consequences (who bears a cost, what is refundable, when risk passes). These are routed to legal review even when one variant looks like a typo, because a typo in a clause may have been relied on.

## Evidence conventions

| Marker | Meaning |
|---|---|
| `[FACT]` | Read directly out of a named source file. Quoted or paraphrased with the file and, where useful, the line. |
| `[INFER]` | An interpretation or inference drawn from facts. Reasonable, not verified. Anything depending on how HotDocs actually behaved at runtime is `[INFER]`. |
| `[REVIEW]` | Unresolved. Requires a human — business owner, legal SME — or an environment we do not have. |

### Verification limits that apply to this entire log

- **No working Python interpreter is available in this environment.** `python`/`python3` resolve to the Windows Store stub. `legacy/implementation/python/process_template.py` was **read, never executed**. No claim in this log about the Python pipeline's *runtime* behaviour has been observed; all such claims are read off the source.
- **HotDocs itself was never run.** Statements about what the HotDocs runtime did — in particular whether it auto-executes a dialog's script when a variable that dialog owns is referenced by a computation — are `[INFER]` and are the single largest source of uncertainty in this log. See DL-026.
- **No document has been generated.** Nothing here has been confirmed by producing an output DOCX and reading it.
- **`i-hd.cmp` and `i-yf.cmp` are binary HotDocs component files** (magic string `HotDocs Component File`). They were inspected as bytes with strings extraction, not parsed. Their component definitions are therefore reported as *observed strings*, not as a parsed component list.
- **The repository is not a git repository.** There is no history and no way to establish from version control which of two near-duplicate files came first. All lineage claims are inferred from file content alone.

---

## Index of decisions

| ID | Topic | Class | Owner | Status |
|---|---|---|---|---|
| DL-001 | F010 vs F010v2 lineage | Source-file defect / naming | Business | Awaiting business confirmation |
| DL-002 | F050 vs F050a lineage | Source-file defect / naming | Business | Awaiting business confirmation |
| DL-003 | F055 CMP title is wrong and collides with F050 | Source-file defect | Claude (technical) | Resolved technically |
| DL-004 | GST rate option sets differ across F050 / F050a / F055 | Outdated value or rule | Legal | Awaiting legal review |
| DL-005 | GST base and which party pays / when | Legal policy | Legal | Awaiting legal review |
| DL-006 | Option expiry date — inclusive vs exclusive `+1` | Calculation | Legal | Awaiting legal review |
| DL-007 | Completion date anchor — option expiry vs option exercise | Calculation | Legal | Awaiting legal review |
| DL-008 | `info` COMPLETIONPERIOD reverse calc omits `/7` | Calculation (unit error) | Claude (technical) | Resolved technically |
| DL-009 | Apportionment start date — `+1 DAYS` vs plain completion date | Calculation / legal policy | Legal | Awaiting legal review |
| DL-010 | Exercise payment — less option money or not | Calculation / legal policy | Legal | Awaiting legal review |
| DL-011 | Deposit definition (`PROPDEPOSIT`) | Calculation / legal policy | Legal | Awaiting legal review |
| DL-012 | Purchaser vs vendor completion total; dead F055 computations | Calculation | Business | Awaiting business confirmation |
| DL-013 | Stakeheld option monies added back; evaluation-order dependency | Calculation | Legal | Awaiting legal review |
| DL-014 | Property tax and maintenance apportionment formula | Calculation | Legal | Awaiting legal review |
| DL-015 | `RdemptionType` vs `RedemptionType` | Field naming | Claude (technical) | Resolved technically |
| DL-016 | `Commercial` vs `Commericial` | Field naming / document wording | Claude (technical) | Resolved technically |
| DL-017 | `VENAMECOMP` vs `VENNAMECOMP` | Field naming | Claude (technical) | Resolved technically |
| DL-018 | `SALESLESSRENTETC` vs `SalesLessRentEtc` | Field naming | Claude (technical) | Resolved technically |
| DL-019 | `PropVacancy` option set — `No TOP` present only in F011 | Field naming / business rule | Business | Awaiting business confirmation |
| DL-020 | `*Temp` bidirectional input pattern | Technical implementation | Claude (technical) | Resolved technically |
| DL-021 | `mlTe_` / `mlDa_` matter-link fields | Technical implementation | Business | Awaiting business confirmation |
| DL-022 | Field and computation duplication across CMP files | Technical implementation | Claude (technical) | Resolved technically |
| DL-023 | Two different repeat mechanisms | Technical implementation | Claude (technical) | Resolved technically |
| DL-024 | Party-count fields and vestigial `Pur No` / `Ven No` | Technical implementation | Claude (technical) | Resolved technically |
| DL-025 | Format-spec inconsistencies on the same field | Technical implementation | Claude (technical) | Resolved technically |
| DL-026 | Unreachable calculation dialogs in F050 / F050a / F055 | Source-file defect | Business | Awaiting business confirmation |
| DL-027 | `info` fields not exposed through any interview dialog | Source-file defect | Claude (technical) | Resolved technically |
| DL-028 | F011 `ELSE IF`, `!=`, `!ANSWERED` unsupported by the Python pipeline | Technical implementation | Claude (technical) | Resolved technically |
| DL-029 | F010 v1 contains test scaffolding | Source-file defect | Claude (technical) | Resolved technically |
| DL-030 | F010 v1 sale-price block has no `«ELSE»` | Source-file defect / wording | Legal | Awaiting legal review |
| DL-031 | `i-hd` is empty and its only reference is in deleted scaffolding | Source-file defect | Business | Awaiting business confirmation |
| DL-032 | `i-yf` has no known consumer | Source-file defect | Business | Awaiting business confirmation |
| DL-033 | Binary shared CMPs embed personal data | Technical implementation / data protection | Business | Awaiting business confirmation |
| DL-034 | Withholding-tax wording differs between F010 and F011 | Document wording / legal policy | Legal | Awaiting legal review |
| DL-035 | Delivery of completion items — 14 days before vs on completion | Document wording / legal policy | Legal | Awaiting legal review |
| DL-036 | Singular / plural party wording | Document wording | Business | Awaiting business confirmation |

---

# Detailed decision records

## DL-001 — F010 versus F010v2 lineage

1. **Decision ID:** DL-001
2. **Topic:** Two Option to Purchase templates exist under one family. Which is the production document, and does the other still have a role?
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp`
   - `legacy/document-families/f010-option-to-purchase/cmp/f010v2.cmp`
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx`
   - `legacy/document-families/f010-option-to-purchase/docx/f010v2.docx`
4. **Legacy field names or clauses involved:** `PropAddress`, `propame`, `PropAdd`, `PropType`, `OptionAmt`, the sale-price clause block, `«INSERT "i-hd.docx"»`, the string `test`.
5. **Variant A — `f010` / "F010 - Option to Purchase":** `[FACT]` Preferences: `REGISTER intelleigen_1329842`, `TEMPLATE TITLE "F010 - Option to Purchase"`, `TEMPLATE_ID 9fe3651e-bcfd-4d01-b9e7-bffd1d7f599e`. Defines two fields the v2 library does not: `text PropAddress` and `text propame`. `[FACT]` The DOCX body carries a block of scaffolding: a bare `«REPEAT Purchaser Details:A, B, & C»«PurName»«END REPEAT»`, an `«IF OptionAmt > 5000»` / `«ELSE»` pair whose branches read `(hereinafter called "«PropAddress»") is more than 5000` and `the «propame:LIKE THIS» less than 5000`, a standalone `«INSERT "i-hd.docx"»`, a standalone `«PropAdd:LIKE THIS»`, and a four-cell table reading `Description / Amount / «IF PropType = "Commericial"» No 1 «ELSE» No 2 «END IF» No 3 No 4`. `[FACT]` The sale-price block is `«IF PropType = "Commercial"» … «END IF»` with **no** `«ELSE»` (see DL-030).
6. **Variant B — `f010v2` / "F010 - Option to Purchase v2":** `[FACT]` Preferences: same `REGISTER intelleigen_1329842`, `TEMPLATE TITLE "F010 - Option to Purchase v2"`, `TEMPLATE_ID 3b189c64-a770-4a64-af50-8aabf0ae2156`. `[FACT]` Component name set is identical to `f010.cmp` **minus** `PropAddress` and `propame` — those are the only two component differences in the entire library. `[FACT]` The scaffolding block above is absent; the definition reads `(hereinafter called "the Property")`. `[FACT]` An `«ELSE»` has been added to the sale-price block.
   - **Common to both** `[FACT]`: the stray word `test` appears in the body of *both* DOCX files. Neither is free of test residue.
7. **Evidence from the files:** the component-level diff of the two CMPs is exactly two extra fields in v1; both extra fields are referenced only inside the scaffolding block that v2 deleted. Both share the same `REGISTER` (same HotDocs library registration) but carry **different** `TEMPLATE_ID` GUIDs, so HotDocs treated them as two separate templates, not two revisions of one. Footer text in both DOCX files is the same string, `F010 Option To Purchase` — the footer does not distinguish v2.
8. **Operational effect if left unresolved:** `[REVIEW]` the migration would have to carry two Option to Purchase documents with the same footer and near-identical field sets, and an operator picking by footer cannot tell them apart. If v1 is still in use, every Residential option it produces omits the sale-price clause entirely (DL-030) and may print scaffolding text into a signed contract. If v2 is the live one, v1's two extra fields would be migrated into the shared data model as real fields when they are debris.
9. **Classification:** source-file defect **and** field naming issue (two documents, one identity).
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** The file evidence establishes the *direction* of the change (v2 is v1 with debris removed and an `«ELSE»` restored) but not which template the firm actually issues, nor whether v1 must be retained for matters already opened on it.
11. **Recommended migration treatment:** `[INFER]` migrate **one** Option to Purchase document. Take v2's body as the content baseline, because it is v1 minus debris. Do **not** migrate `PropAddress` or `propame`. Retain `f010.docx`/`f010.cmp` under `legacy/` unchanged as the historical record. If the business confirms v1 is still issued, that is a separate document requiring its own record and its own review of DL-030.
12. **Proposed neutral field or rule name:** document key `option-to-purchase` (single canonical document); `property.address` replacing both `PropAdd` and `PropAddress`.
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

## DL-002 — F050 versus F050a lineage

1. **Decision ID:** DL-002
2. **Topic:** `f050` and `f050a` are near-identical completion accounts. Is `f050a` a replacement, an annexure, or a variant for a different scenario?
3. **Affected documents and exact source files:**
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp`
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050a.cmp`
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx`
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050a.docx`
4. **Legacy field names or clauses involved:** `GSTRate`, `GST`, `GSTCalculate`, `CompletionDateScheduled`, `PurCompletionTotal`.
5. **Variant A — `f050`:** `[FACT]` `TEMPLATE TITLE "F050 - Completion Account (to Client)"`, `TEMPLATE_ID 3e0ba35a-56e9-4216-bab6-f93e53230220`, `REGISTER intelleigen_935858`. `[FACT]` Declares `<hd:date name="CompletionDateScheduled" autoInterviewAction="gray">` with a `<hd:fieldWidth widthType="calculated"/>` child. `[FACT]` `GSTRate` has a single option `[7]` plus `<hd:singleSelection other="true"/>` — i.e. the operator may type a rate not on the list. `[FACT]` DOCX footer: `F050 - Completion Account to Purchaser`.
6. **Variant B — `f050a`:** `[FACT]` `TEMPLATE TITLE "F050a - Completion Account (to Client)"`, `TEMPLATE_ID 993e5f7f-f91c-4799-9dd7-d8e6b4686fe0`, same `REGISTER intelleigen_935858`. `[FACT]` `CompletionDateScheduled` has **no** `autoInterviewAction="gray"` and no `<hd:fieldWidth>`. `[FACT]` `GSTRate` offers `[7]` **and `[9]`** (prompt `9%`) and has **no** `other="true"`. `[FACT]` DOCX footer: `F050a - Completion Account to Purchaser`.
7. **Evidence from the files:** a full component-by-component diff of the two CMP libraries yields exactly four differences: template title, template ID, the `CompletionDateScheduled` grey/width attributes, and the added `9` option on `GSTRate`. **The set of component names is identical.** `[INFER]` The 9% option means `f050a` post-dates the Singapore GST increase to 9%, so `f050a` is the later file. `[INFER]` Removing `other="true"` while adding the second listed rate reads as tightening free-text entry once both live rates were enumerated. `[INFER]` The `a` suffix in Singapore conveyancing practice more often denotes an annexure or an alternate-scenario form than a revision, which cuts against the "straight replacement" reading — hence this is not safe to settle on file evidence.
8. **Operational effect if left unresolved:** `[REVIEW]` two completion accounts with the same field set and different available GST rates. An operator on `f050` cannot select 9% from the list (only via free text); an operator on `f050a` cannot enter a rate other than 7% or 9% at all. If `f050` is still the default, the current GST rate is reachable only by typing it into an "other" box, which is exactly the path most likely to produce an unvalidated value.
9. **Classification:** source-file defect **and** field naming issue; the GST content of the difference is separately DL-004.
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** Whether `a` means "replaces" or "annexure to" is firm practice, not something in the files.
11. **Recommended migration treatment:** `[INFER]` migrate a **single** purchaser completion account whose GST rate is data-driven (see DL-004) rather than baked into the option list, which makes the distinction between these two files disappear. Hold both legacy files unchanged pending confirmation.
12. **Proposed neutral field or rule name:** document key `completion-account-purchaser`; `tax.gstRatePercent` as a validated numeric input replacing the `GSTRate` option list.
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

## DL-003 — F055 CMP title is wrong and collides with F050

1. **Decision ID:** DL-003
2. **Topic:** F055 is a vendor-side completion account but names itself "to Purchaser" in two places, colliding with F050's footer.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (preferences block)
   - `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (`docProps/core.xml`, `word/footer1.xml`, `word/document.xml`)
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx` (`word/footer1.xml`) — the colliding name
4. **Legacy field names or clauses involved:** `TEMPLATE TITLE`, `dc:title`, footer text, `CompletionTotal`, `CalculateCompTemp1`, `VenSolBills`, `AgentCommission`, `CPFRefund`, `REDEMPTIONTOTALAMT`.
5. **Variant A — the name in the CMP and DOCX metadata:** `[FACT]` `f055.cmp` preferences: `TEMPLATE TITLE "F055 - Completion Account to Purchaser"`. `[FACT]` `f055.docx` `dc:title` = `F055 - Completion Account to Purchaser`.
6. **Variant B — the name in the DOCX footer, and the document's actual content:** `[FACT]` `f055.docx` footer1: `F055 - Completion Account to Vendor Client`. `[FACT]` The body is unambiguously vendor-side: its total, `CalculateCompTemp1`, **subtracts** `CPFRefund`, `REDEMPTIONTOTALAMT`, `AgentCommission` and `VenSolBills` from the price — deductions from *sale proceeds*, which only a vendor's account contains. Its asked dialogs include `Deductions from Sale Proceeds` and `Discharge Type Details`. Its bottom line prints as `COMPLETION TOTAL`, not "balance payable by Purchaser".
   - **Variant C — the collision** `[FACT]`: `f050.docx`'s own footer reads `F050 - Completion Account to Purchaser` — the exact string F055's CMP title and `dc:title` claim. So the name "Completion Account to Purchaser" is asserted by two different documents.
7. **Evidence from the files:** three names for one document (CMP title, `dc:title`, footer), two of which are the same wrong name, and that wrong name is already in use by F050. The vendor-side character of F055 is established by its arithmetic and its dialog list, not by its label. Note also that `CLAUDE.md`'s own table repeats the incorrect title `F055 - Completion Account to Purchaser`, i.e. the defect has already propagated out of the legacy files into project documentation.
8. **Operational effect if left unresolved:** `[FACT]`/`[INFER]` a document picker or index built from `TEMPLATE TITLE` or `dc:title` — the two machine-readable names — lists two documents called "Completion Account to Purchaser" and offers the vendor's account to a purchaser-side user. Because the two accounts differ in sign convention (F050 tells the purchaser what to pay; F055 tells the vendor what is left), sending the wrong one discloses the vendor's deductions — agent's commission, redemption figures, the firm's own bills — to the other side.
9. **Classification:** source-file defect.
10. **Whether Claude can safely resolve it:** **Yes — technical only.** The document's audience is determined by its arithmetic and its dialogs, both of which are unambiguous and internally consistent. No legal wording, rate or percentage is affected; only a label. Nothing under `legacy/` is changed — the correction applies to the migrated document's metadata.
11. **Recommended migration treatment:** *(proposed)* name the migrated document **"Completion Account to Vendor Client"**, matching the footer and the content, and reserve "Completion Account to Purchaser" for the F050 family alone. Carry the incorrect legacy titles as an `aliases` list on the document record so historical references still resolve. Do not edit `f055.cmp` or `f055.docx`. Separately, `CLAUDE.md` should be corrected — flagged, not done, as it is outside this task's scope.
12. **Proposed neutral field or rule name:** document key `completion-account-vendor`; display title `Completion Account to Vendor Client`; `aliases: ["F055 - Completion Account to Purchaser"]`.
13. **Status:** Resolved technically.
14. **Final decision:** **The migrated vendor completion account is titled "Completion Account to Vendor Client" (document key `completion-account-vendor`).** The legacy `TEMPLATE TITLE` and `dc:title` strings are recorded as aliases and are not treated as the document's name. Legacy files are unmodified. *(Proposed technical resolution, supported by the footer, the deduction arithmetic and the dialog list; open to reversal by the business owner if "to Purchaser" is a name the firm actually uses for this document.)*

---

## DL-004 — GST rate option sets differ across F050, F050a and F055

1. **Decision ID:** DL-004
2. **Topic:** Three completion-account libraries offer three different, non-overlapping sets of GST rates, and one of them offers only historical rates.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp` (`GSTRate`, `GSTCalculate`)
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050a.cmp` (`GSTRate`, `GSTCalculate`)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`GSTRate`, `GSTCalculate`)
4. **Legacy field names or clauses involved:** `GSTRate` (multiple choice), `GST` (number, greyed), `GSTCalculate` (dialog script), `PropPrice`.
5. **Variant A — `f050`:** `[FACT]` `GSTRate` options: `[7]` only, plus `<hd:singleSelection other="true"/>`. Script:
   ```
   DEFAULT GSTRate TO "7"
   IF GSTRate = "7"
     SET GST TO (PropPrice * 0.07)
   END IF
   IF GSTRate = "9"
     SET GST TO (PropPrice * 0.09)
   END IF
   GRAY GST
   ```
   So 9% is computable but **not selectable from the list**; it is reachable only through the free-text "other" box.
6. **Variant B — `f050a`:** `[FACT]` `GSTRate` options: `[7]` and `[9]` (prompt `9%`); **no** `other="true"`. Script is **identical** to `f050`'s, including `DEFAULT GSTRate TO "7"`. So the newer file still defaults to the older rate.
   **Variant C — `f055`:** `[FACT]` `GSTRate` prompt is `GST Rate (__%)`; options are `[3]`, `[4]`, `[5]`; **no** `DEFAULT`. Script:
   ```
   GRAY GST
   IF GSTRate = "3"
     SET GST TO (PropPrice * 0.03)
   ELSE IF GSTRate = "4"
     SET GST TO (PropPrice * 0.04)
   ELSE IF GSTRate = "5"
     SET GST TO (PropPrice * 0.05)
   END IF
   ```
   F055 therefore **cannot express 7% or 9% at all**. Its highest selectable rate is 5%.
7. **Evidence from the files:** the three option sets are `{7}`, `{7,9}` and `{3,4,5}` — F055's set is disjoint from both others. `[INFER]` Singapore's GST has been 3%, 4%, 5%, 7% and 9% at successive points since 1994, so F055's list dates from the 3–5% era and was never updated, while F050a's reflects the 9% era. `[INFER]` The `ELSE IF` chain in F055 versus the flat sequence of independent `IF`s in F050/F050a is a second sign the two were written at different times by different hands. `[FACT]` Because `process_template.py` does not implement `ELSE IF` (DL-028), F055's GST script would additionally fail under the Python pipeline even for 3–5%.
8. **Operational effect if left unresolved:** `[REVIEW]` a vendor completion account cannot state the correct GST on a commercial sale. Either GST is omitted from the vendor's figures or an operator works around it manually, and the account's stated total is then wrong by up to 9% of the sale price. On a commercial property this is a material sum and the account is a document the client relies on to fund completion.
9. **Classification:** **outdated value or rule** (primary); also calculation issue.
10. **Whether Claude can safely resolve it:** **No — legal review required.** GST rates are statutory values with commencement dates and transitional rules; which rate applies to a given transaction depends on the contract date, the tax point and any transitional provision. Under rule 6 of this log, rates and their applicability are never a technical decision — even though "add 9% to the F055 list" looks mechanical.
11. **Recommended migration treatment:** `[INFER]` do not migrate a hard-coded rate list at all. Represent GST as a single validated numeric rate on the transaction, sourced from a dated rate table maintained outside the document templates, with the applicable rate selected by the relevant date rather than by an operator picking from a stale dropdown. The historical rates (3/4/5/7/9) belong in that table with effective dates, supplied by legal. No default rate should be pre-filled (contrast `DEFAULT GSTRate TO "7"`), because a wrong default is silently accepted.
12. **Proposed neutral field or rule name:** `tax.gstRatePercent` (numeric, validated against `tax.gstRateTable` keyed by effective date); `tax.gstAmount` (derived); rule `gst.applicableRate`.
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-005 — GST base, and which party pays it and when

1. **Decision ID:** DL-005
2. **Topic:** GST is computed on the full sale price in all three libraries and is treated as an addition to the purchaser's completion payment. Whether that is the correct base, party and timing is not settled by the files.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp` and `.../f050a.cmp` (`GSTCalculate`, `SALESLESSRENTETC`)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`GSTCalculate`, `CalculateCompTemp1`, `SalesLessRentEtc`)
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx`, `legacy/document-families/f055-vendor-completion-account/docx/f055.docx`
4. **Legacy field names or clauses involved:** `GST`, `GSTRate`, `PropPrice`, `SALESLESSRENTETC`, `SalesLessRentEtc`, `CalculateCompTemp1`, `PropType`.
5. **Variant A — base and inclusion in F050/F050a:** `[FACT]` `SET GST TO (PropPrice * 0.07)` — the base is the **entire** `PropPrice`, with no reduction for any component and no test on `PropType`. `[FACT]` `SALESLESSRENTETC = PropPrice + GST - PROPDEPOSIT - TenantDeposit - RentApportion`, so GST is **added to** the amount the purchaser pays at completion.
6. **Variant B — F055:** `[FACT]` GST is computed on the same base (`PropPrice * rate`) but at 3/4/5% (DL-004), and enters the vendor's total through `CalculateCompTemp1 = ZERO(PropPrice) + ZERO(GST) - ZERO(PROPDEPOSIT) - ZERO(CPFRefund) - ZERO(REDEMPTIONTOTALAMT) - ZERO(TenantDeposit) - ZERO(AgentCommission) - ZERO(RentApportion) - ZERO(VenSolBills)` — GST is **added to what the vendor receives**. `[FACT]` The dead `SalesLessRentEtc` computation in the same file **omits GST entirely** (`ZERO(PropPrice) - ZERO(PROPDEPOSIT) - ZERO(TenantDeposit) - ZERO(RentApportion)`), so the file contains two mutually inconsistent views of whether GST belongs in the total. See DL-012.
   **Variant C — no applicability test anywhere** `[FACT]`: no library gates GST on `PropType = "Commercial"`, on the vendor's GST-registration status, or on anything else. If `GSTRate` is answered, GST is charged; F050 additionally `DEFAULT`s it to 7% whether or not GST applies.
7. **Evidence from the files:** the base is unconditionally `PropPrice`. There is no `IF` around any GST line in any CMP script. Within one file (F055) the live and dead totals disagree on whether GST is a component at all.
8. **Operational effect if left unresolved:** `[REVIEW]` on a residential sale where GST does not apply, F050's `DEFAULT GSTRate TO "7"` means an unattended interview produces a completion account overstating the purchaser's liability by 7% of the price unless the operator clears the field. Conversely a GST-registered vendor's account may understate output tax. Both are figures a client transfers money against.
9. **Classification:** **legal policy issue**; also calculation issue.
10. **Whether Claude can safely resolve it:** **No — legal review required.** Who bears GST, on what base, at what point, and whether it is added to or absorbed within the price are contractual and statutory questions. Rule 6 applies squarely.
11. **Recommended migration treatment:** `[INFER]` make GST applicability an **explicit, answered** condition rather than a default — no rate should be pre-filled, and the account should be blocked rather than produced if applicability is unstated. Model the base as a named quantity (`tax.gstBaseAmount`) rather than assuming `PropPrice`, so a legal instruction to exclude a component does not require touching document logic. Legal must state the applicability test, the base and the payment staging before this is implemented.
12. **Proposed neutral field or rule name:** `tax.gstApplicable` (boolean, required, no default), `tax.gstBaseAmount`, `tax.gstAmount`, `tax.gstBornBy` (`purchaser` | `vendor`), rule `gst.inclusionInCompletionAccount`.
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-006 — Option expiry date: inclusive versus exclusive day count

1. **Decision ID:** DL-006
2. **Topic:** The reverse calculation of the option period differs by exactly one day between F010 and F011/`info`.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` (`OPTIONPERIOD`)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010v2.cmp` (`OPTIONPERIOD`)
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp` (`OPTIONPERIOD`)
   - `legacy/shared-components/info/info.cmp` (`OPTIONPERIOD`)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` (`Completion Period Details` dialog script)
4. **Legacy field names or clauses involved:** `OptionDate`, `OptionPeriod`, `OptionPeriodTemp`, `OptionExpiryDate`, `OptionExpiryDateTemp`, `DAYS FROM`.
5. **Variant A — F010 / F010v2, with `+1`:** `[FACT]` `OPTIONPERIOD` reverse branch: `SET OptionPeriod TO (DAYS FROM (OptionDate, OptionExpiryDate)) +1`. `[INFER]` This is an **inclusive** count — an option dated the 1st expiring on the 14th is "14 days", counting both endpoints.
6. **Variant B — F011 and `info`, without `+1`:** `[FACT]` the same computation in `f011.cmp` and `info.cmp` reads `DAYS FROM (OptionDate, OptionExpiryDate)` with **no** `+1`. `[INFER]` An **exclusive** count — the same dates yield "13 days".
   **Variant C — the forward direction** `[FACT]`: `f010.cmp`'s `Completion Period Details` dialog computes forward as `SET OptionExpiryDateTemp TO OptionDate + OptionPeriodTemp DAYS` — plain addition, i.e. **exclusive**. So within F010 the forward and reverse directions of the same relationship use different conventions and are not inverses of each other: enter 14 days, get an expiry; read that expiry back, get 15 days.
7. **Evidence from the files:** three sites, two conventions, and a forward/reverse pair inside one file that do not round-trip. The printed clause in the F010 DOCX states the option period in days and the expiry date as a date, so a mismatch is visible on the face of the document.
8. **Operational effect if left unresolved:** `[REVIEW]` an option to purchase can be issued whose stated period and stated expiry date are inconsistent by one day. An option exercised on what the purchaser reads as the last day may be out of time on the vendor's reading. This is the class of defect that decides whether a contract exists.
9. **Classification:** **calculation issue** with direct legal consequence.
10. **Whether Claude can safely resolve it:** **No — legal review required.** Whether a period stated in days includes the day of the option is a question of construction, and the answer may differ by clause wording. Choosing the convention that makes the arithmetic self-consistent is not the same as choosing the legally correct one.
11. **Recommended migration treatment:** `[INFER]` implement **one** date-arithmetic rule, stated explicitly as inclusive or exclusive of the anchor day, used by both directions so the round trip is lossless, and applied identically to F010, F011 and the intake sheet. Do not adopt either legacy variant until legal states the convention. Until then, capture both the period and the expiry date as answered inputs and flag any inconsistency rather than deriving one silently from the other.
12. **Proposed neutral field or rule name:** `option.dateOfOption`, `option.periodDays`, `option.expiryDate`, rule `dateArithmetic.periodConvention` (`inclusiveOfAnchor` | `exclusiveOfAnchor`).
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-007 — Completion date anchor: option expiry versus option exercise

1. **Decision ID:** DL-007
2. **Topic:** The scheduled completion date is computed from **option expiry** by the dialog that actually runs, but from **option exercise** by the computation that does not.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` (`Completion Period Details` dialog script; `COMPLETIONPERIOD`; `COMPLETIONDATE`)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010v2.cmp` (same components)
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp` (`COMPLETIONPERIOD`, `COMPLETIONDATE`)
   - `legacy/shared-components/info/info.cmp` (`COMPLETIONPERIOD`), `legacy/shared-components/info/info.docx` (line 132)
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx`, `.../f010v2.docx`, `legacy/document-families/f011-option-under-development/docx/f011.docx`
4. **Legacy field names or clauses involved:** `OptionDate`, `OptionExpiryDate`, `OptionExpiryDateTemp`, `OptionExerciseDate`, `CompletionPeriod`, `CompletionPeriodTemp`, `CompletionDateScheduled`, `CompletionDateScheduledTemp`, `COMPLETIONPERIOD`, `COMPLETIONDATE`.
5. **Variant A — the dialog script, anchored on option expiry:** `[FACT]` `f010.cmp`, `Completion Period Details`:
   ```
   IF ANSWERED (OptionPeriodTemp)
     SET OptionExpiryDateTemp TO OptionDate + OptionPeriodTemp DAYS
   END IF
   IF ANSWERED(CompletionPeriodTemp)
     SET CompletionDateScheduledTemp TO OptionExpiryDateTemp + ( CompletionPeriodTemp * 7) DAYS
   END IF
   ```
   Completion is `option expiry + n weeks`.
6. **Variant B — the `COMPLETIONPERIOD` computation, anchored on option exercise:** `[FACT]` `f010.cmp`/`f011.cmp` `COMPLETIONPERIOD` forward branch: `(OptionExerciseDate + (CompletionPeriod * 7) DAYS)`. `[FACT]` `info.cmp` writes the same as `(OptionExerciseDate + (7 * CompletionPeriod) DAYS)` — same result, different operand order. Completion is `option exercise + n weeks`.
   **Variant C — `COMPLETIONPERIOD` is never invoked by any option template** `[FACT]`: a token sweep of the extracted body text of `f010.docx`, `f010v2.docx` and `f011.docx` finds `«COMPLETIONDATE»` — a pass-through — and **no** `«COMPLETIONPERIOD»`. The only file that invokes `«COMPLETIONPERIOD»` is `info.docx` (line 132, alongside `«OPTIONEXERCISEAMT»` and `«OPTIONPERIOD»`). `[INFER]` Therefore in the option documents themselves the **expiry-anchored** dialog rule is the one with effect, and the exercise-anchored computation is dead there; on the intake sheet the exercise-anchored rule is the one with effect. The two documents disagree about the same date.
7. **Evidence from the files:** the two anchors are different dates by construction — expiry is the last day the option *may* be exercised, exercise is the day it *was*. They coincide only if the purchaser exercises on the final day. The dialog and the computation are both present in the same library and are never reconciled.
8. **Operational effect if left unresolved:** `[REVIEW]` an option exercised early produces two different completion dates depending on which artefact computed it — the option contract (expiry-anchored) or the information summary (exercise-anchored). Every downstream figure keyed to completion moves with it: apportionment cut-offs (DL-009), interest, and the completion date itself as a contractual deadline. A party can be in default on one reading and not the other.
9. **Classification:** **calculation issue** with direct legal consequence.
10. **Whether Claude can safely resolve it:** **No — legal review required.** The anchor is a term of the contract. Note that the two options are not equivalent in the purchaser's favour and choosing the "safer" one is a legal judgement, not a technical one.
11. **Recommended migration treatment:** `[INFER]` one named rule, one anchor, used by every document that states or relies on a completion date. Model `option.exerciseDate` and `option.expiryDate` as distinct fields and make the anchor an explicit property of the rule so the choice is visible and auditable rather than buried in a dialog script. The dead `COMPLETIONPERIOD` computations should not be migrated as-is (DL-026 covers reachability generally).
12. **Proposed neutral field or rule name:** `completion.scheduledDate`, `completion.periodWeeks`, rule `completion.dateAnchor` (`optionExpiry` | `optionExercise`).
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-008 — `info`'s COMPLETIONPERIOD reverse calculation omits the `/7` unit conversion

1. **Decision ID:** DL-008
2. **Topic:** The intake sheet derives a completion period **in days** into a field whose own prompt and forward calculation are **in weeks**.
3. **Affected documents and exact source files:**
   - `legacy/shared-components/info/info.cmp` (`COMPLETIONPERIOD`, `CompletionPeriod` prompt)
   - `legacy/shared-components/info/info.docx` (lines 145–146)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` and `legacy/document-families/f011-option-under-development/cmp/f011.cmp` (`COMPLETIONPERIOD`) — the correct form
4. **Legacy field names or clauses involved:** `CompletionPeriod`, `CompletionPeriodTemp`, `CompletionDateScheduled`, `OptionExerciseDate`, `DAYS FROM`.
5. **Variant A — F010 / F011, with `/7`:** `[FACT]` reverse branch `((DAYS FROM (OptionExerciseDate, CompletionDateScheduled))/7)` — days converted to weeks.
6. **Variant B — `info`, without `/7`:** `[FACT]` the same computation in `info.cmp` reads `(DAYS FROM (OptionExerciseDate, CompletionDateScheduled))` — no division. `[FACT]` The field's own prompt in `info.docx` line 145 is `Completion Period (___weeks from exercise of option)` and it prints as `«CompletionPeriod:9999»`. `[FACT]` The forward branch in the same computation is `(OptionExerciseDate + (7 * CompletionPeriod) DAYS)`, i.e. it multiplies by 7 — so the forward and reverse branches of a single computation are not inverses, and the reverse branch contradicts the field's stated unit.
7. **Evidence from the files:** three independent confirmations that the unit is weeks (the prompt text, the forward branch's `* 7`, and the F010/F011 form of the identical computation) against one site that omits the division. The error is internal to `info.cmp` and self-evident from that file alone.
8. **Operational effect if left unresolved:** `[FACT]`/`[INFER]` a completion period entered as a date and read back produces roughly **seven times** the correct number — a 12-week completion prints as "84 weeks" on the information summary. Because the summary is the answer sheet operators work from, that value can then be re-entered as the period, and the error propagates into the completion date of every downstream document.
9. **Classification:** **calculation issue** — specifically a unit-conversion error, not a difference of practice.
10. **Whether Claude can safely resolve it:** **Yes — technical only.** This is a units bug with three corroborating sources inside the same file. It is not a choice between two defensible rules: no reading of any clause makes "84 weeks" the intended output for a 12-week period. It does not change any rate, percentage, wording or legal consequence — the *anchor* question, which does, is DL-007 and is separately routed to legal.
11. **Recommended migration treatment:** *(proposed)* implement a single weeks↔date conversion used in both directions so the round trip is lossless; the reverse direction divides by 7. If the quotient is not a whole number, surface it rather than truncating — the legacy `:9999` format would hide a fractional week. Do not edit `info.cmp`.
12. **Proposed neutral field or rule name:** `completion.periodWeeks` (integer, weeks), derived via rule `completion.periodFromDates`; internally hold `completion.periodDays` if a day-level figure is needed, and never overload one field with both units.
13. **Status:** Resolved technically.
14. **Final decision:** **The completion period is held in weeks; the date→period conversion divides the day count by 7.** The `info.cmp` reverse branch is treated as a defect and is not migrated. Non-integral results are surfaced, not truncated. *(Proposed technical resolution, supported by the field prompt, the forward branch's `* 7`, and the F010/F011 form of the same computation. This settles the **unit** only — the **anchor date** remains open under DL-007.)*

---

## DL-009 — Apportionment start date: `+1 DAYS` in F050 versus plain completion date in F055

1. **Decision ID:** DL-009
2. **Topic:** The purchaser's account starts apportionments the day **after** completion; the vendor's account starts them **on** completion. One day is either double-counted or lost.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx` (apportionment lines)
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050a.docx` (same)
   - `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (apportionment lines)
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp`, `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp`
4. **Legacy field names or clauses involved:** `CompletionDateScheduled`, `PropTaxApportion`, `MaintenanceApportion`, `RentApportion`, `MONTHS FROM`, `DAYS FROM`.
5. **Variant A — F050 / F050a, day after completion:** `[FACT]` the apportionment lines read `from «CompletionDateScheduled + 1 DAYS»`. `[INFER]` The purchaser is charged from the day after completion, i.e. completion day itself sits on the vendor's side.
6. **Variant B — F055, completion day itself:** `[FACT]` the corresponding lines read `from «CompletionDateScheduled»` with **no** `+ 1 DAYS`. `[INFER]` The vendor's account apportions including completion day, i.e. completion day sits on the purchaser's side.
7. **Evidence from the files:** the same conceptual period boundary written two different ways in two accounts for the two sides of the same transaction. `[INFER]` Since these two documents are produced for opposite parties in one matter and are expected to reconcile, the boundary must be identical in both; as written, the two accounts cannot tie. The affected amounts are property tax, maintenance/sinking fund and rent, each apportioned as `MONTHS FROM` plus residual `DAYS FROM`, so a one-day shift changes the residual day count on every line.
8. **Operational effect if left unresolved:** `[REVIEW]` the purchaser's and vendor's accounts for the same completion disagree, and one day of property tax, maintenance and rent is either charged twice or not at all. The discrepancy is small in money and large in credibility: it surfaces when the two firms reconcile at completion, at the moment funds must move.
9. **Classification:** **calculation issue** and **legal policy issue** — the boundary determines who bears one day of outgoings.
10. **Whether Claude can safely resolve it:** **No — legal review required.** Which party bears completion day is a matter of the contract and of the Law Society's Conditions of Sale as incorporated. Rule 6 applies: this is a legal consequence, not a formatting difference.
11. **Recommended migration treatment:** `[INFER]` one named apportionment-boundary rule, applied identically to both accounts and to every apportioned line, with the convention recorded explicitly. Both accounts must be generated from the same rule so they reconcile by construction. Retain the `MONTHS FROM` + residual `DAYS FROM` structure — it is not a plain day count and must not be simplified into one (see DL-014).
12. **Proposed neutral field or rule name:** `apportionment.startDate` derived by rule `apportionment.boundaryConvention` (`completionDay` | `dayAfterCompletion`), applied to `apportionment.propertyTax`, `apportionment.maintenance`, `apportionment.rent`.
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---
## DL-010 — Exercise-payment formula: less the option money, or not

1. **Decision ID:** DL-010
2. **Topic:** F010's printed clause promises a deposit **less the option money**; the dialog script that computes the printed figure does not deduct it.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` (`Sale Price Details` dialog script; `OPTIONEXERCISEAMT`)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010v2.cmp` (same components)
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx`, `.../f010v2.docx` (the exercise-payment clause)
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp` (`OPTIONEXERCISEAMT`)
   - `legacy/shared-components/info/info.cmp` (`OPTIONEXERCISEAMT`), `legacy/shared-components/info/info.docx` (lines 132, 160–164)
4. **Legacy field names or clauses involved:** `OptionAmt`, `OptionPercentage`, `OptionPercentageTemp`, `OptionExerciseAmt`, `OptionExerciseAmtTemp`, `PropPrice`, `OPTIONEXERCISEAMT`, and the clause text "…% of the purchase price (the Deposit) less the Option money".
5. **Variant A — the clause as printed:** `[FACT]` the F010 and F010v2 bodies state the sum payable on exercise as `«OptionPercentage»% of the purchase price (the Deposit)` **less the Option money** — i.e. the printed promise is `PropPrice × pct% − OptionAmt`.
6. **Variant B — the dialog script that produces the printed figure:** `[FACT]` `f010.cmp`, `Sale Price Details`, the only live script in that dialog:
   ```
   IF ANSWERED ( OptionPercentageTemp)
   SET OptionExerciseAmtTemp TO PropPrice * OptionPercentageTemp / 100
   END IF
   ```
   There is **no `- OptionAmt`**. `[FACT]` Because this script writes `OptionExerciseAmtTemp`, the `OPTIONEXERCISEAMT` computation subsequently takes its `ANSWERED(OptionExerciseAmtTemp)` branch — the branch that accepts the amount as given rather than deriving it — so the un-deducted figure is the one that reaches the page. `[INFER]` The printed number therefore exceeds the printed promise by exactly the option money.
   **Variant C — the other libraries** `[FACT]`: `f011.cmp` and `info.cmp` each define their own `OPTIONEXERCISEAMT` (DL-022 counts four copies). `info.docx` invokes `«OPTIONEXERCISEAMT»` at line 132 and prints `Amount Payable on Exercise of Option $ «OptionExerciseAmt»` at line 164, immediately under `Deposit as Percentage of Sale Price «OptionPercentage:9999»%` — so the intake sheet presents percentage and amount as a consistent pair without stating whether the amount is net of the booking fee.
   **Variant D — the Python re-implementation** `[FACT]`: `process_template.py` implements only the percentage→amount direction of the bidirectional pair and does not implement the reverse; whatever formula it hard-codes in `compute_fields()` is a third statement of the same rule in a different language (see DL-020, DL-022).
7. **Evidence from the files:** the mismatch is between the document's own words and its own arithmetic, inside one template. The `«OptionAmt»` figure is separately printed on the same document as the booking fee, so a reader can see the two numbers and check the subtraction.
8. **Operational effect if left unresolved:** `[REVIEW]` the option states a sum payable on exercise that is larger than the sum its own words define. The purchaser either overpays on exercise or pays the stated figure and is in dispute about whether the option money was to be credited. On a S$2m property at a 9% deposit with a S$1,000 booking fee the arithmetic error is small; on the standard 1% booking-fee structure it is not.
9. **Classification:** **calculation issue** and **legal policy issue** (whether the option money is credited against the deposit).
10. **Whether Claude can safely resolve it:** **No — legal review required.** The rule is a contractual term. Even though the internal contradiction is provable from the file, choosing which of the document's two statements is authoritative — the words or the number — decides how much money changes hands, and the answer may be that the wording is right and the script is wrong, or that both need changing.
11. **Recommended migration treatment:** `[INFER]` state the rule once, in one place, and generate both the clause wording and the figure from it, so the document cannot contradict itself. Model the booking fee, the deposit percentage, the gross deposit and the sum payable on exercise as four distinct named quantities rather than overloading `OptionExerciseAmt`. Do not migrate the un-deducted formula on the strength of it being what the legacy script did.
12. **Proposed neutral field or rule name:** `option.bookingFeeAmount` (was `OptionAmt`), `option.depositPercent` (was `OptionPercentage`), `option.depositGrossAmount`, `option.amountPayableOnExercise`, rule `option.exercisePaymentNetOfBookingFee` (boolean).
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-011 — Deposit formula: what `PROPDEPOSIT` comprises

1. **Decision ID:** DL-011
2. **Topic:** `PROPDEPOSIT` is defined as booking fee plus exercise payment and is then deducted from the price in both completion accounts — but F055 also adds the exercise payment back, and the definition assumes no other deposit component exists.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp` (`PROPDEPOSIT`, `SALESLESSRENTETC`)
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050a.cmp` (same)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`PROPDEPOSIT`, `CalculateCompTemp1`, `CompletionTotal`, `SalesLessRentEtc`)
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx` (`«PROPDEPOSIT:9,999.00»`), `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (`«PROPDEPOSIT:9,999.00»`)
4. **Legacy field names or clauses involved:** `PROPDEPOSIT`, `OptionAmt`, `OptionExerciseAmt`, `OptionStakeholdingType`, `SALESLESSRENTETC`, `CalculateCompTemp1`, `CompletionTotal`.
5. **Variant A — the shared definition:** `[FACT]` `PROPDEPOSIT = OptionAmt + OptionExerciseAmt` in all three completion-account libraries (three copies of one computation — DL-022). `[FACT]` It is invoked and printed by both accounts as `«PROPDEPOSIT:9,999.00»`, so it is a figure the client reads, not an internal temporary.
6. **Variant B — F050's use:** `[FACT]` `SALESLESSRENTETC = PropPrice + GST - PROPDEPOSIT - TenantDeposit - RentApportion`, then `PurCompletionTotal = SALESLESSRENTETC + PropTaxApportion + MaintenanceApportion`. The deposit is deducted once and not restored.
   **Variant C — F055's use:** `[FACT]` `CalculateCompTemp1` subtracts `ZERO(PROPDEPOSIT)` — which contains `OptionExerciseAmt` — and then `CompletionTotal = ZERO(CalculateCompTemp1) + ZERO(PropTaxApportion) + ZERO(MaintenanceApportion) + ZERO(OptionExerciseAmt)` **adds `OptionExerciseAmt` back**. `[INFER]` Net of the two steps, only `OptionAmt` is deducted from the vendor's proceeds; the exercise payment is treated as still coming to the vendor at completion. This is coherent as a stakeholding treatment (see DL-013) but means "deposit" denotes different money in the two accounts.
7. **Evidence from the files:** one shared name, `PROPDEPOSIT`, printed on both documents, with different effective content after each document's surrounding arithmetic. `[FACT]` No library models any deposit component other than the booking fee and the exercise payment — there is no field for a further deposit instalment, a top-up, or a deposit paid direct to a stakeholder outside these two amounts.
8. **Operational effect if left unresolved:** `[REVIEW]` the two accounts print a line called the same thing, derived from the same formula, that means different money. If the transaction's deposit structure has more than two components, neither account can represent it and the omitted amount silently disappears from the totals rather than producing an error.
9. **Classification:** **calculation issue** and **legal policy issue** (what constitutes the deposit and when it is credited).
10. **Whether Claude can safely resolve it:** **No — legal review required.** The composition of the deposit and its treatment at completion are contractual. Rule 6 applies.
11. **Recommended migration treatment:** `[INFER]` model the deposit as an itemised list of components with amounts and stakeholding status, and derive the deducted total from it, rather than hard-coding a two-term sum. That makes both the F050 and F055 treatments expressible without redefining the word "deposit", and makes an unmodelled component impossible to lose silently. Legal must confirm which components are credited against which account.
12. **Proposed neutral field or rule name:** `deposit.components[]` (each with `label`, `amount`, `heldBy`, `releasedAtCompletion`), `deposit.totalPaidAmount`, `deposit.amountCreditedAtCompletion`.
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-012 — Purchaser versus vendor completion total, and dead computations inside F055

1. **Decision ID:** DL-012
2. **Topic:** F055 contains two total-calculation chains. One is live and one is dead, they disagree, and the dead one omits GST.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`CalculateCompTemp1`, `CompletionTotal`, `PurCompletionTotal`, `SalesLessRentEtc`, `REDEMPTIONTOTALAMT`)
   - `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (`«CompletionTotal:9,999.00»`, `«CalculateCompTemp1:9,999.00»`, `«REDEMPTIONTOTALAMT:9,999.00»`)
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp` (`SALESLESSRENTETC`, `PurCompletionTotal`) and `.../docx/f050.docx` (`«SALESLESSRENTETC:9,999.00»`, `«PurCompletionTotal:9,999.00»`)
   - `legacy/implementation/python/process_template.py` (`compute_fields()`)
4. **Legacy field names or clauses involved:** `CalculateCompTemp1`, `CompletionTotal`, `PurCompletionTotal`, `SalesLessRentEtc`, `SALESLESSRENTETC`, `REDEMPTIONTOTALAMT`, `CPFRefund`, `AgentCommission`, `VenSolBills`, `TenantDeposit`, `RentApportion`, `GST`.
5. **Variant A — F055's live chain:** `[FACT]`
   ```
   CalculateCompTemp1 = 0 / ZERO(PropPrice) + ZERO(GST) - ZERO(PROPDEPOSIT) - ZERO(CPFRefund)
     - ZERO(REDEMPTIONTOTALAMT) - ZERO(TenantDeposit) - ZERO(AgentCommission)
     - ZERO(RentApportion) - ZERO(VenSolBills)
   CompletionTotal [defFormat 9,999.00] = 0 / ZERO(CalculateCompTemp1) + ZERO(PropTaxApportion)
     + ZERO(MaintenanceApportion) + ZERO(OptionExerciseAmt)
   ```
   Both are invoked by the DOCX; `«CompletionTotal:9,999.00»` is the printed `COMPLETION TOTAL`.
6. **Variant B — F055's dead chain:** `[FACT]`
   ```
   SalesLessRentEtc = ZERO(PropPrice) - ZERO(PROPDEPOSIT) - ZERO(TenantDeposit) - ZERO(RentApportion)
   PurCompletionTotal = 0 / ZERO(SalesLessRentEtc) + ZERO(PropTaxApportion) + ZERO(MaintenanceApportion)
   ```
   `[FACT]` Neither `«SalesLessRentEtc»` nor `«PurCompletionTotal»` appears anywhere in `f055.docx`. `[FACT]` `SalesLessRentEtc` **omits `GST`**, whereas the F050 computation of the same name (`SALESLESSRENTETC`, differently cased — DL-018) **includes** it. `[INFER]` F055's dead pair is a copy of F050's chain, left in place when the vendor-side chain was written, and it drifted.
   **Variant C — F050's chain, which is live** `[FACT]`: `SALESLESSRENTETC = PropPrice + GST - PROPDEPOSIT - TenantDeposit - RentApportion`; `PurCompletionTotal = SALESLESSRENTETC + PropTaxApportion + MaintenanceApportion`; both invoked and printed. So the name `PurCompletionTotal` is live in F050 and dead in F055, with different definitions.
   **Variant D — the Python** `[FACT]`: `compute_fields()` hard-codes this arithmetic in Python rather than interpreting the `<hd:script>`, so a fourth statement of the same rules exists in a different language and can drift independently. It was read, not run.
7. **Evidence from the files:** token sweeps of the extracted body text of `f050.docx` and `f055.docx` establish which computations are invoked. An earlier, narrower token pattern in this review wrongly suggested the whole F050 calculation layer was uninvoked; re-checking with formats included (`«NAME:format»`) and by reading the document tails directly found `«SALESLESSRENTETC:9,999.00»`, `«PROPDEPOSIT:9,999.00»`, `«PurCompletionTotal:9,999.00»`, `«CalculateCompTemp1:9,999.00»`, `«CompletionTotal:9,999.00»` and `«REDEMPTIONTOTALAMT:9,999.00»`. The corrected position is: **nothing is dead in F050; `SalesLessRentEtc` and `PurCompletionTotal` are dead in F055 only.**
8. **Operational effect if left unresolved:** `[REVIEW]` a migration that reads F055's CMP as the specification has to choose between two contradictory chains with no marker saying which was live, and the GST-omitting one is the one whose name (`PurCompletionTotal`) matches F050's live total. Picking it produces a vendor account missing GST. Separately, the dead code makes the file unsafe to read as a legal calculation spec without cross-checking the DOCX.
9. **Classification:** **calculation issue**; the dead code is also a **source-file defect**.
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** Deleting demonstrably uninvoked computations looks technical, but the reason F055 carries a purchaser-shaped chain may be that a purchaser variant of the vendor account was planned or is produced by another route we cannot see. Confirming that no other template or export consumes these components requires knowledge of the wider HotDocs library, which is not in this repository.
11. **Recommended migration treatment:** `[INFER]` migrate **one** total-calculation rule per account, named after the account, derived from the chain the DOCX actually invokes, with the vendor and purchaser accounts sharing components where they genuinely share meaning. Do not migrate `SalesLessRentEtc`/`PurCompletionTotal` from F055. Record them here as excluded rather than silently dropping them, and re-check once the business confirms no external consumer.
12. **Proposed neutral field or rule name:** `completionAccount.purchaser.balancePayable` (was F050 `PurCompletionTotal`), `completionAccount.vendor.netProceeds` (was F055 `CompletionTotal`), intermediate `completionAccount.vendor.proceedsBeforeApportionments` (was `CalculateCompTemp1`).
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

## DL-013 — Stakeheld option monies are added back, and the zeroing `SET` lives in the document body

1. **Decision ID:** DL-013
2. **Topic:** F055 releases stakeheld option monies to the vendor by adding `OptionExerciseAmt` back into the total, and zeroes it — when not stakeheld — with a `«SET»` directive placed inside the DOCX rather than in a computation.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (the stakeholding paragraph)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`CompletionTotal`, `PROPDEPOSIT`, `OptionStakeholdingType`)
   - `legacy/implementation/python/process_template.py` (`«SET Field TO 0»` is not implemented)
4. **Legacy field names or clauses involved:** `OptionStakeholdingType`, `OptionExerciseAmt`, `PROPDEPOSIT`, `CompletionTotal`, `«SET OptionExerciseAmt TO 0»`.
5. **Variant A — stakeheld (`OptionStakeholdingType = "Yes"`):** `[FACT]` the body reads
   ```
   «IF OptionStakeholdingType = "Yes"»Release of Option Monies held in Stakeholding … $«OptionExerciseAmt:9,999.00»«ELSE»«SET OptionExerciseAmt TO 0»«END IF»
   ```
   and `CompletionTotal` adds `ZERO(OptionExerciseAmt)`. So the exercise payment — already subtracted inside `PROPDEPOSIT` — is restored to the vendor as a release from stakeholding.
6. **Variant B — not stakeheld:** `[FACT]` the `«ELSE»` branch sets `OptionExerciseAmt` to 0, so the add-back contributes nothing and the amount stays deducted. `[INFER]` The intended semantics are coherent; the mechanism is not: the value of a field used by a computation is mutated by a directive in the document body, which makes the printed total depend on the order in which the body is rendered relative to computation evaluation.
   **Variant C — under the Python pipeline** `[FACT]`: `«SET Field TO 0»` is **not implemented** by `process_template.py`. `[INFER]` The zeroing therefore does not occur, and a non-stakeheld matter would have the exercise payment added back anyway — overstating the vendor's proceeds by that amount. Not verified by execution (no interpreter available).
7. **Evidence from the files:** the `«SET»` is in `word/document.xml`, not in any `<hd:script>`. `f050`/`f055` use this pattern heavily in `«ELSE»` branches to zero inapplicable lines, so the exposure is not limited to this one field. The subtract-then-add-back structure is visible across `PROPDEPOSIT` and `CompletionTotal` in the same library.
8. **Operational effect if left unresolved:** `[REVIEW]` on the pipeline as written, a non-stakeheld matter's vendor account overstates net proceeds by the full exercise payment — typically 4–9% of the price, the largest single error in this log by amount. More generally, calculation state mutated from document body text cannot be audited from the calculation layer, so no review of the CMP alone can establish what the printed total means.
9. **Classification:** **calculation issue** (primary) and technical implementation issue; the underlying question of who is entitled to stakeheld monies at completion is a **legal policy issue**.
10. **Whether Claude can safely resolve it:** **No — legal review required.** Whether stakeheld option monies are released to the vendor at completion, and on what condition, determines who receives money. The mechanism (moving the zeroing out of the document body) is technical, but it cannot be separated from the entitlement rule without legal stating the rule first — and implementing the mechanism alone would change the printed figure on non-stakeheld matters.
11. **Recommended migration treatment:** `[INFER]` no calculation state may be mutated from document text. Model stakeholding as an input on the deposit component (see DL-011's `heldBy` / `releasedAtCompletion`) and derive both the printed line and the total from it. Once that holds, the `«SET … TO 0»` pattern disappears everywhere it is used, which also removes the unimplemented-directive exposure across F050 and F055.
12. **Proposed neutral field or rule name:** `deposit.components[].heldInStakeholding` (boolean), `deposit.components[].releasedToVendorAtCompletion` (boolean), `completionAccount.vendor.stakeholdingReleaseAmount`.
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-014 — Property tax and maintenance apportionment formula

1. **Decision ID:** DL-014
2. **Topic:** Apportionments are computed as whole months plus residual days, from an annual figure derived from an IRAS Annual Value and a rate — with the rate formula stated in only one library and the period basis stated inconsistently.
3. **Affected documents and exact source files:**
   - `legacy/shared-components/info/info.cmp` (`PROPTAXAMT`), `legacy/shared-components/info/info.docx` (lines 246–262, 281–293)
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp` (`PropTaxCalculate`, `MaintenanceAmtCalculate`, `RentPeriodCalculate`)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (same three dialogs)
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx`, `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (apportionment lines)
4. **Legacy field names or clauses involved:** `PROPTAXAMT`, `PropTaxRate`, `PropTaxAV`, `PropTaxPeriod`, `PropTaxApportion`, `MaintenanceFee`, `MonthlyMaintenance`, `MaintenancePeriod`, `MaintenanceApportion`, `Rent`, `RentPeriod`, `RentApportion`, `MONTHS FROM`, `DAYS FROM`.
5. **Variant A — annual property tax from AV and rate:** `[FACT]` `info.cmp`: `PROPTAXAMT = PropTaxRate * PropTaxAV / 100`, printed on `info.docx` line 262 as `$ «PROPTAXAMT» pa`. This is the **only** library that states the formula; F050/F050a/F055 consume `PropTaxRate`, `PropTaxAV` and `PropTaxApportion` without defining the derivation. `[FACT]` `info.docx` also captures `Property Tax Payment Period — Per «PropTaxPeriod»`, so the payment cycle is an input separate from the annual amount.
6. **Variant B — period basis on the accounts:** `[FACT]` the apportionment lines are computed as `MONTHS FROM` plus a residual `DAYS FROM`, not as a plain day count. `[FACT]` `MaintenanceFee` is captured per `«MaintenancePeriod:month/quarter/six month/annum»` on the intake sheet, while the accounts use a `MonthlyMaintenance` figure — so a conversion from the captured period to a monthly figure is required and is performed by the `MaintenanceAmtCalculate` dialog. `[FACT]` `RentPeriod` on `info.docx` line 278 offers `month/quarter/six monthly/annum` — note **"six monthly"** here versus **"six month"** for maintenance, two spellings of the same period.
   **Variant C — the dialogs that perform these conversions are unreachable** `[FACT]`: `PropTaxCalculate`, `MaintenanceAmtCalculate` and `RentPeriodCalculate` are defined in F050, F050a and F055 and are **not** `«ASK»`ed by any of those DOCX files and **not** nested as `<hd:item>` in any other dialog. See DL-026 — that reachability question is what decides whether these conversions ever ran.
   **Variant D — formatting of the same fields differs between accounts** `[FACT]`: F050 prints `«PropTaxRate:9,999.00»` and `$«MonthlyMaintenance:9,999.00»`; F055 prints `«PropTaxRate:09»` and `«MonthlyMaintenance»` unformatted. See DL-025.
7. **Evidence from the files:** the derivation chain (AV × rate → annual → period conversion → months + residual days) is spread across four files, is stated in full in none, and the components that perform the middle steps are unreachable from the documents that need them.
8. **Operational effect if left unresolved:** `[REVIEW]` the apportioned figures on both accounts cannot be reproduced from any single source, so they cannot be checked. If the conversion dialogs never ran, `MonthlyMaintenance` and `PropTaxApportion` were operator-entered and the "calculation" was manual all along — in which case migrating the formulas would change the numbers the firm currently issues.
9. **Classification:** **calculation issue**; the choice of period basis and rounding also has **legal policy** content (it determines the amount each party pays).
10. **Whether Claude can safely resolve it:** **No — legal review required.** Apportionment method, rounding and the treatment of part-months determine money owed between the parties, and the property tax rate is a statutory value applied to a statutory Annual Value. Rule 6 applies.
11. **Recommended migration treatment:** `[INFER]` state the whole chain once, explicitly: capture the outgoing at its native period with its period unit, convert to a monthly and daily rate by a named rule, and apportion as whole months plus residual days from the boundary set by DL-009. Preserve the months-plus-residual-days structure — flattening it to a day count changes the result. Record rounding explicitly. Legal must supply the method and the rounding rule.
12. **Proposed neutral field or rule name:** `propertyTax.annualValueAmount`, `propertyTax.ratePercent`, `propertyTax.annualAmount`, `propertyTax.paymentPeriod`, `maintenance.feeAmount` + `maintenance.feePeriod`, `maintenance.monthlyAmount` (derived), `rent.amount` + `rent.period`, rule `apportionment.method` (`wholeMonthsPlusResidualDays`), rule `apportionment.rounding`. Canonical period enum: `month | quarter | halfYear | year` — replacing both `six month` and `six monthly`.
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-015 — `RdemptionType` versus `RedemptionType`

1. **Decision ID:** DL-015
2. **Topic:** Two similarly named fields exist. They are **different concepts**, and one of the two names is misspelled.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` lines 197 (`RdemptionType`) and 208 (`RedemptionType`)
   - `legacy/shared-components/info/info.cmp` lines 411 (`RdemptionType`) and 422 (`RedemptionType`)
   - `legacy/shared-components/info/info.docx` lines 166 (`«IF RdemptionType = "CPF"»`), 191 (`«IF RdemptionType = "Loan"»`), 196 (`«RedemptionType»`), 232 (`«IF BankVenBorrowerType = "Yes" AND RdemptionType = "Loan"»`)
   - `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (`Discharge Type Details` dialog)
4. **Legacy field names or clauses involved:** `RdemptionType`, `RedemptionType`, `REDEMPTIONTOTALAMT`, `RedemptionHousingLoanAmt`, `RedemptionOverdraftAmt`, `RedemptionCertNo`, `CPFDischCertNo`.
5. **Variant A — `RdemptionType` (missing the first `e`):** `[FACT]` prompt `State Mortgage/Charge to be redeemed (Select all that apply)`; options `CPF` (prompt "CPF Charge") and `Loan`; `<hd:multipleSelection noneOfTheAbove="true"/>`. This field selects **which encumbrances exist** on the property. `[FACT]` In `info.docx` it gates two entire sections of the intake sheet — the CPF refund block (lines 166–189) and the loan redemption block (lines 191–230) — plus the third-party borrower block (line 232).
6. **Variant B — `RedemptionType` (correctly spelled):** `[FACT]` options `Overdraft` and `Housing Loan`. This field records **what kind of bank facility** is being redeemed, and is only meaningful once `RdemptionType` includes `Loan` — `info.docx` prints it at line 196 inside the `«IF RdemptionType = "Loan"»` block.
7. **Evidence from the files:** the two option sets are disjoint (`{CPF, Loan}` vs `{Overdraft, Housing Loan}`), one is multi-select and the other single, and the correctly spelled one is nested inside a block gated by the misspelled one. `[INFER]` These are therefore genuinely two fields, not a duplicate with a typo — which is the trap: renaming `RdemptionType` to `RedemptionType` to "fix the spelling" would collide with an existing, different field and silently merge two concepts. `[FACT]` Both spellings appear in both libraries consistently, so the misspelling is systematic, not a one-off transcription error. `[FACT]` `REDEMPTIONTOTALAMT = RedemptionOverdraftAmt + RedemptionHousingLoanAmt` (after `!ANSWERED` guards) mirrors `RedemptionType`'s two options, confirming which field means what.
8. **Operational effect if left unresolved:** `[FACT]`/`[INFER]` any developer or model doing the obvious spelling correction merges the encumbrance list with the facility type, which collapses the CPF branch — `RdemptionType = "CPF"` has no counterpart in `RedemptionType`'s options, so the CPF refund section of the intake sheet would never render and CPF figures would silently vanish from the vendor's account. The misspelling is currently the only thing keeping the two apart.
9. **Classification:** **field naming issue.**
10. **Whether Claude can safely resolve it:** **Yes — technical only.** The distinction between the two fields is established by their option sets, their multi/single-select attributes and their nesting in `info.docx`. Renaming does not change any rate, wording, percentage or legal consequence — the CPF and loan *content* is untouched. The important technical finding is the negative one: these must **not** be merged.
11. **Recommended migration treatment:** *(proposed)* rename both to unambiguous, non-confusable names and keep them separate. Record the legacy names as aliases so the mapping is traceable. Do not edit `f055.cmp` or `info.cmp`. Because the two names differ by one character, add a migration check asserting the two migrated fields have different option sets, so a future merge is caught.
12. **Proposed neutral field or rule name:** `encumbrances.typesToRedeem[]` with values `cpfCharge | bankLoan` (was `RdemptionType`); `encumbrances.bankFacilityType` with values `overdraft | housingLoan` (was `RedemptionType`).
13. **Status:** Resolved technically.
14. **Final decision:** **The two fields are distinct and are migrated separately as `encumbrances.typesToRedeem[]` (multi-select) and `encumbrances.bankFacilityType` (single-select).** The legacy misspelling `RdemptionType` is not carried forward as a name but is recorded as an alias. The two must never be merged; a migration assertion enforces this. *(Proposed technical resolution, supported by the disjoint option sets, the multi/single-select attributes, and the nesting in `info.docx`. Note DL-027: `RdemptionType` is not exposed by any dialog in `info` — a separate defect on the same field.)*

---

## DL-016 — `Commercial` versus `Commericial`

1. **Decision ID:** DL-016
2. **Topic:** The property-type option is spelled correctly as a value everywhere but misspelled in every prompt, and one template tests the misspelling as a value — a condition that can never be true.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` line 202 (prompt)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010v2.cmp` line 207 (prompt)
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp` line 171 (prompt)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` line 186 (prompt)
   - `legacy/shared-components/info/info.cmp` line 369 (prompt)
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx` (`«IF PropType = "Commericial"»` in the scaffolding table)
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp`, `.../f050a.cmp` (no prompts at all)
4. **Legacy field names or clauses involved:** `PropType`, its options `Residential` and `Commercial`, the `<hd:prompt>` text, and the conditions `«IF PropType = "Commercial"»` / `«IF PropType = "Commericial"»`.
5. **Variant A — the option *name*, always correct:** `[FACT]` in all five libraries that define `PropType` with options, the option name is `Commercial`. Conditions in the live template bodies test `PropType = "Commercial"` and therefore work.
6. **Variant B — the `<hd:prompt>`, always misspelled:** `[FACT]` the displayed prompt text reads `Commericial` in `f010.cmp:202`, `f010v2.cmp:207`, `f011.cmp:171`, `f055.cmp:186` and `info.cmp:369` — five of five, i.e. the misspelling is in every library that has a prompt. `[FACT]` `f050.cmp` and `f050a.cmp` define no prompts for this field, so they are unaffected.
   **Variant C — the misspelling used as a value** `[FACT]`: `f010.docx`'s scaffolding table contains `«IF PropType = "Commericial"» No 1 «ELSE» No 2 «END IF»`. `[INFER]` Since no option is named `Commericial`, this condition is never true and the `«ELSE»` branch always renders. It sits inside the block F010v2 deleted (DL-029), so the live templates are not affected.
7. **Evidence from the files:** a clean split between names (correct, load-bearing) and prompts (misspelled, cosmetic), consistent across five files. The one place the misspelling is load-bearing is dead scaffolding.
8. **Operational effect if left unresolved:** `[INFER]` operators see a misspelling on the interview screen for every conveyancing matter — a visible quality defect on a client-facing professional system, though it does not change any generated document, because prompts are not printed. The real hazard is the reverse of the obvious one: "fixing" the misspelling by changing option *names* to match the prompts would break every working `«IF PropType = "Commercial"»` condition.
9. **Classification:** **field naming issue** with **document wording** exposure (the prompt is user-visible text).
10. **Whether Claude can safely resolve it:** **Yes — technical only.** The correct spelling of an English word used as a UI label is not a legal question, and the value that carries meaning is already correct. No clause text, rate or consequence is affected — the misspelling appears in no generated document.
11. **Recommended migration treatment:** *(proposed)* migrate the prompt as **`Residential or Commercial`**, spelled correctly, and the values as a fixed enum. Do not edit the legacy CMP files. Do not preserve `Commericial` as an accepted value — the F010 scaffolding condition that uses it is dead and is not migrated (DL-029). If any legacy `.anx` answer file is ever imported, treat a literal `Commericial` value as an error rather than mapping it silently.
12. **Proposed neutral field or rule name:** `property.useType` with values `residential | commercial`; prompt `Residential or Commercial`.
13. **Status:** Resolved technically.
14. **Final decision:** **The prompt is spelled `Commercial`; the migrated value enum is `residential | commercial`.** The misspelling `Commericial` is not carried forward in any form, and the dead `«IF PropType = "Commericial"»` condition in F010 v1's scaffolding is not migrated. Legacy files unmodified. *(Proposed technical resolution, supported by all five option names being correctly spelled and the misspelling appearing only in non-printing prompt text plus one dead condition.)*

---

## DL-017 — `VENAMECOMP` versus `VENNAMECOMP`

1. **Decision ID:** DL-017
2. **Topic:** The vendor-name computation exists under two names differing by one letter, in different libraries, apparently doing the same job.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f060-sale-proceeds-authority/cmp/f060.cmp` (`VENAMECOMP` — its only computation)
   - `legacy/document-families/f060-sale-proceeds-authority/docx/f060.docx` line 4 (`«VENAMECOMP»`)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp`, `.../f010v2.cmp`, `legacy/document-families/f011-option-under-development/cmp/f011.cmp` (`VENNAMECOMP`)
4. **Legacy field names or clauses involved:** `VENAMECOMP`, `VENNAMECOMP`, `PURNAMECOMP`, `VenName`, `Vendor Details`, `FORMAT "A, B and C"`.
5. **Variant A — `VENAMECOMP`, F060 only:** `[FACT]` defined once, in `f060.cmp`, which has exactly one computation. Invoked at `f060.docx` line 4 as the addressee block, above `«VenAdd»`.
6. **Variant B — `VENNAMECOMP`, three libraries:** `[FACT]` defined in `f010.cmp`, `f010v2.cmp` and `f011.cmp` — three copies of one name (DL-022). `[INFER]` Both forms assemble the repeated `Vendor Details` names into a single joined string; `VEN` + `NAME` + `COMP` is the pattern that `PURNAMECOMP` also follows, so `VENAMECOMP` is `VENNAMECOMP` with a dropped `N`.
7. **Evidence from the files:** the naming pattern is confirmed by the matching `PURNAMECOMP` (three copies), which is spelled with both `N`s. `[FACT]` F060 also prints `«REPEAT Vendor Details»«VenName»«END REPEAT»` at its foot for the signature block, so it uses both the joined and the itemised forms of the same data — the same combination F010/F011 use. This corroborates that the two computations serve the same purpose.
8. **Operational effect if left unresolved:** `[INFER]` a migration that indexes computations by name treats these as two distinct rules and carries two implementations of one concept, one of which is reachable from only one document. Any later attempt to consolidate them by name-matching misses the pair. Nothing in the generated documents is currently wrong.
9. **Classification:** **field naming issue.**
10. **Whether Claude can safely resolve it:** **Yes — technical only.** Naming a single derived string used as an addressee block involves no rate, no wording of a clause, no percentage and no legal consequence. The output text is unchanged. Note the contrast with DL-015, where the near-identical names denoted genuinely different things — here the option/output shape is the same and the join purpose is the same.
11. **Recommended migration treatment:** *(proposed)* one derived value serving all four documents, replacing both names. Record `VENAMECOMP` and `VENNAMECOMP` as aliases. Before consolidating, confirm the join format is identical in all four copies — if any copy uses a different separator or conjunction, that difference is a wording matter and belongs with DL-036 rather than being flattened here.
12. **Proposed neutral field or rule name:** `vendor.namesJoined` (derived from `vendor.parties[].name`); companion `purchaser.namesJoined` replacing `PURNAMECOMP`.
13. **Status:** Resolved technically.
14. **Final decision:** **`VENAMECOMP` and `VENNAMECOMP` are the same derived value and are migrated once as `vendor.namesJoined`.** Both legacy names are recorded as aliases. Legacy files unmodified. *(Proposed technical resolution, supported by the shared purpose, the corroborating `PURNAMECOMP` spelling, and F060's use of the same joined-plus-itemised pattern as F010/F011. Conditional on the join format being identical across the four copies; any divergence there is routed to DL-036.)*

---

## DL-018 — `SALESLESSRENTETC` versus `SalesLessRentEtc`

1. **Decision ID:** DL-018
2. **Topic:** The same computation name exists in two casings in two libraries, and the two definitions differ in substance — one includes GST, the other does not.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp` (`SALESLESSRENTETC`) and `.../cmp/f050a.cmp` (same)
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx` (`«SALESLESSRENTETC:9,999.00»`)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`SalesLessRentEtc`)
4. **Legacy field names or clauses involved:** `SALESLESSRENTETC`, `SalesLessRentEtc`, `PropPrice`, `GST`, `PROPDEPOSIT`, `TenantDeposit`, `RentApportion`, `PurCompletionTotal`.
5. **Variant A — `SALESLESSRENTETC` (F050 / F050a), upper case, includes GST, live:** `[FACT]` `PropPrice + GST - PROPDEPOSIT - TenantDeposit - RentApportion`; invoked and printed by `f050.docx`.
6. **Variant B — `SalesLessRentEtc` (F055), mixed case, omits GST, dead:** `[FACT]` `ZERO(PropPrice) - ZERO(PROPDEPOSIT) - ZERO(TenantDeposit) - ZERO(RentApportion)` — no `GST` term. `[FACT]` Not invoked anywhere in `f055.docx` (see DL-012).
7. **Evidence from the files:** identical names modulo case, materially different formulas, one live and one dead. `[INFER]` HotDocs component names are generally treated case-insensitively, which means these two would collide if the libraries were ever merged — and the collision would be silent, resolving to whichever definition loaded last. `[FACT]` The same casing inconsistency appears across the codebase generally: computations are variously `ALLCAPS` (`PROPDEPOSIT`, `REDEMPTIONTOTALAMT`), mixed (`PurCompletionTotal`, `CalculateCompTemp1`) and inconsistently so for the same concept.
8. **Operational effect if left unresolved:** `[INFER]` merging the libraries — which is the natural direction of the migration, given 117 names are already shared (DL-022) — collides these two and silently picks one formula for both accounts. If the F055 version wins, the purchaser's account loses GST; if the F050 version wins, F055's dead computation becomes live with a GST term it never had. Either way the failure is silent.
9. **Classification:** **field naming issue** (the substantive formula difference is DL-012 and DL-005).
10. **Whether Claude can safely resolve it:** **Yes — technical only** *for the naming question*. Adopting a single case convention and giving distinct concepts distinct names changes no rate, wording or consequence. **The formula difference is not resolved here** — whether the vendor's intermediate figure should include GST is DL-005/DL-012 and is not technical.
11. **Recommended migration treatment:** *(proposed)* adopt one naming convention for all derived values and never distinguish two concepts by case alone. Because the two legacy definitions differ in substance, they migrate to **two differently named** values, not one — this is the point: resolving the *casing* must not be allowed to imply the *formulas* are the same.
12. **Proposed neutral field or rule name:** `completionAccount.purchaser.priceLessCredits` (was `SALESLESSRENTETC`, F050, live); the F055 `SalesLessRentEtc` is not migrated (DL-012). General convention: `lowerCamelCase` dotted paths for all fields and derived values; no `ALLCAPS`; no two names differing only by case.
13. **Status:** Resolved technically.
14. **Final decision:** **A single naming convention (`lowerCamelCase` dotted paths) applies to all migrated fields and derived values, and no two migrated names may differ only by case.** `SALESLESSRENTETC` migrates as `completionAccount.purchaser.priceLessCredits`; F055's `SalesLessRentEtc` is excluded pending DL-012. A migration assertion rejects case-only name collisions. *(Proposed technical resolution covering naming only. The GST-inclusion difference between the two definitions is expressly **not** resolved here — see DL-005 and DL-012.)*

---
## DL-019 — `PropVacancy` option set: `No TOP` exists only in F011

1. **Decision ID:** DL-019
2. **Topic:** F011 offers a third occupancy state that no other library recognises, and tests it with an operator the Python pipeline does not support.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp` (`PropVacancy`)
   - `legacy/document-families/f011-option-under-development/docx/f011.docx` lines 60, 114
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp`, `.../f010v2.cmp`, `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp`, `.../f050a.cmp`, `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp`, `legacy/shared-components/info/info.cmp` (`PropVacancy`)
   - `legacy/document-families/f060-sale-proceeds-authority/cmp/f060.cmp` (does not define it)
   - `legacy/shared-components/info/info.docx` lines 109–110, 264
4. **Legacy field names or clauses involved:** `PropVacancy`, options `No TOP` / `Vacant` / `Tenanted`; `PropDevType`; `«ELSE IF PropVacancy = "Vacant"»`; `«IF PropVacancy != "No TOP"»`; `«IF PropVacancy = "Tenanted"»`.
5. **Variant A — F011, three options:** `[FACT]` `No TOP`, `Vacant`, `Tenanted`. `[INFER]` "No TOP" means Temporary Occupation Permit not yet issued — the property does not physically exist in occupiable form, which is precisely the situation F011 (Option for Property under Development) addresses. It is therefore a state of the *development*, not of occupancy.
6. **Variant B — F010, F010v2, F050, F050a, F055, `info`, two options:** `[FACT]` `Vacant`, `Tenanted` only. `[FACT]` `info.docx` line 109 prompts `Vacant or Tenanted` and line 264 gates the rental block on `«IF PropVacancy = "Tenanted"»`.
   **Variant C — F060, not defined at all** `[FACT]`: `f060.cmp` has no `PropVacancy` component.
   **Variant D — how F011 uses the third option** `[FACT]`: `f011.docx` line 60 is a three-way `«IF» / «ELSE IF PropVacancy = "Vacant"» / «ELSE IF PropVacancy = "Tenanted"»` chain; line 114 reads `«IF PropVacancy != "No TOP"»`. Both `ELSE IF` and `!=` are unsupported by `process_template.py` (DL-028), so under the Python pipeline these branches are silently dropped.
7. **Evidence from the files:** one library with three options and a genuine use for the third; six with two; one with none. `[INFER]` `info` is the intake sheet for the whole family, so a matter for a property under development cannot record "No TOP" on the intake sheet at all — the state exists only inside the one document that needs it, and cannot be captured upstream.
8. **Operational effect if left unresolved:** `[REVIEW]` for a development matter, the occupancy state captured on the information summary can only be `Vacant` or `Tenanted`, neither of which is true. If the shared data model is built from `info`, F011's third state has no home and the document's three-way branch collapses to its first case. Whether "No TOP" belongs on `PropVacancy` at all, or is properly a value of `PropDevType`, is a modelling question with business content: it determines what a fee earner is asked.
9. **Classification:** **field naming issue** shading into a **business rule** question (what states a property can be in, and which field records them).
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** Whether "No TOP" is an occupancy state or a development state, and whether the two-option libraries are simply missing it or correctly exclude it because those documents are never used pre-TOP, is firm practice. Collapsing it into `PropDevType` unilaterally would change what the interview asks.
11. **Recommended migration treatment:** `[INFER]` separate the two concepts the single legacy field is carrying: development status (pre-TOP / TOP issued / title issued) and occupancy (vacant / tenanted), with occupancy only asked once the property can be occupied. That makes F011's three-way branch expressible and removes the need for a `!= "No TOP"` test. Confirm with the business before adopting, since it changes the interview.
12. **Proposed neutral field or rule name:** `property.developmentStatus` (`preTOP | topIssued | titleIssued`, absorbing `PropDevType` and `No TOP`), `property.occupancy` (`vacant | tenanted`, asked only when `developmentStatus != preTOP`).
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

## DL-020 — The `*Temp` bidirectional input pattern

1. **Decision ID:** DL-020
2. **Topic:** Three quantities can be entered from either side, with `ANSWERED(...Temp)` selecting the direction. The Python re-implementation supports only one direction, and the pattern does not say which side is the stored value.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` (`OPTIONEXERCISEAMT`, `OPTIONPERIOD`, `COMPLETIONPERIOD`; `Sale Price Details` and `Completion Period Details` dialog scripts)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010v2.cmp` (same)
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp` (same three computations)
   - `legacy/shared-components/info/info.cmp` (same three computations)
   - `legacy/implementation/python/process_template.py` (`compute_fields()`)
4. **Legacy field names or clauses involved:** `OptionExerciseAmtTemp`, `OptionPercentageTemp`, `OptionPeriodTemp`, `OptionExpiryDateTemp`, `CompletionPeriodTemp`, `CompletionDateScheduledTemp`, and their non-`Temp` counterparts; `ANSWERED()`.
5. **Variant A — the HotDocs pattern:** `[FACT]` for each pair, the `*Temp` field is the user-entered side and the computation branches on `ANSWERED(...Temp)` to decide which direction to derive. Twelve fields (six pairs across amount, percentage, period and date) implement three logical relationships. `[FACT]` The forward and reverse arithmetic is not always inverse — DL-006 (`+1` on one side only) and DL-008 (`/7` missing) are both failures of this pattern's round-trip property.
6. **Variant B — the Python re-implementation:** `[FACT]` `process_template.py` implements **only the percentage→amount direction** of `OPTIONEXERCISEAMT` and does not implement the reverse. `[INFER]` A matter where the operator entered the amount rather than the percentage therefore has no percentage available to print. Not verified by execution (no interpreter).
   **Variant C — what the `.anx` stores** `[FACT]`: answer files carry whatever was entered, so a `.anx` may contain either side of a pair, and there is no marker in the file saying which side was authoritative. `[INFER]` Re-running a matter from a `.anx` can therefore produce a different derivation path than the original interview took.
7. **Evidence from the files:** twelve `*Temp` fields, three computations each branching on `ANSWERED`, two documented failures of inverse-consistency, and a Python implementation covering one direction of one pair. `[FACT]` The dialog scripts add a further wrinkle: `f010.cmp`'s `Sale Price Details` writes `OptionExerciseAmtTemp` from the percentage, which then makes `ANSWERED(OptionExerciseAmtTemp)` true and diverts `OPTIONEXERCISEAMT` down its amount-given branch (see DL-010) — so the pattern can be triggered by a script rather than by the user, defeating its own purpose.
8. **Operational effect if left unresolved:** `[REVIEW]` the same matter yields different printed figures depending on which side of each pair was typed, and the document does not record which. Combined with the non-inverse arithmetic, a value entered, derived, and re-derived does not return to itself.
9. **Classification:** **technical implementation issue.**
10. **Whether Claude can safely resolve it:** **Yes — technical only.** The question here is *how* to represent a two-way derivable quantity, not *what* the arithmetic should be. The arithmetic questions are DL-006, DL-007, DL-008 and DL-010 and are separately routed. Deciding to store the entered side plus a marker, and to derive the other, changes no rate, wording or consequence.
11. **Recommended migration treatment:** *(proposed)* for each relationship, hold one canonical stored quantity plus an explicit record of which side the user supplied, and derive the other on demand from a single rule used in both directions. Never let a script write the `*Temp` field on the user's behalf. Assert round-trip consistency in tests, which is exactly the check that would have caught DL-006 and DL-008. Do not migrate the twelve `*Temp` fields as fields.
12. **Proposed neutral field or rule name:** for each pair, `<x>.value` plus `<x>.derivedFrom` (`userEntered` | `derived`); e.g. `option.periodDays` / `option.expiryDate` with `option.periodInputSide`; `completion.periodWeeks` / `completion.scheduledDate` with `completion.periodInputSide`; `option.depositPercent` / `option.amountPayableOnExercise` with `option.depositInputSide`.
13. **Status:** Resolved technically.
14. **Final decision:** **Bidirectional quantities are migrated as one stored value plus an explicit input-side marker, with a single rule used for both directions and a round-trip assertion in tests.** The twelve legacy `*Temp` fields are not migrated as fields. Scripts may not write the user-input side. *(Proposed technical resolution covering representation only; the arithmetic of each relationship remains open under DL-006, DL-007, DL-008 and DL-010.)*

---

## DL-021 — `mlTe_` / `mlDa_` matter-link fields

1. **Decision ID:** DL-021
2. **Topic:** A family of fields is seeded by `DEFAULT` from an external matter-management system that is not part of this repository, and the Python pipeline does not implement them.
3. **Affected documents and exact source files:**
   - `legacy/document-families/*/cmp/*.cmp` and `legacy/shared-components/info/info.cmp` (`mlTe_*`, `mlDa_*` field definitions and the `DEFAULT` statements that consume them)
   - `legacy/implementation/python/process_template.py` (no handling)
4. **Legacy field names or clauses involved:** `mlTe_MatterNo`, `mlDa_CompletionDate_1`, and the other `mlTe_` (text) / `mlDa_` (date) prefixed fields; `DEFAULT <field> TO mlTe_…`.
5. **Variant A — the HotDocs behaviour:** `[FACT]` these fields exist to be populated by an external system and are then used to `DEFAULT` ordinary fields, so the interview opens pre-filled with matter data (matter number, completion date, and similar). `[INFER]` The `ml` prefix denotes "matter link" and the `Te`/`Da` infix the data type; the numeric suffix (`_1`) indicates positional slots.
6. **Variant B — the Python pipeline:** `[FACT]` `process_template.py` has no handling for these fields; they are not populated and their `DEFAULT`s therefore contribute nothing. `[INFER]` Any field that relied on a matter-link default is simply unanswered unless the operator supplies it, which is safe (blank rather than wrong) but silently shifts data-entry burden.
   **Variant C — the external system is absent** `[FACT]`: nothing in this repository identifies the matter-management product, its field names, or the mapping. `[FACT]` The `REGISTER` values in the CMP preferences (`intelleigen_1329842`, `intelleigen_935858`, `intelleigen_1186496`, `intelleigen_1389042`, `intelleigen_261403`) are the only trace of the surrounding platform, and they differ per family — five distinct registrations across seven templates.
7. **Evidence from the files:** the fields and their `DEFAULT` consumers are present; the source of their values is not. `[REVIEW]` Whether the matter-management integration is still in use, and whether the migrated skill is expected to reproduce it, cannot be determined from the repository.
8. **Operational effect if left unresolved:** `[REVIEW]` the migrated system either re-keys matter data by hand for every document (slower, and a fresh opportunity for transcription error in figures like the completion date) or integrates with a system whose interface is undocumented here. Under the legacy Python path this is already the situation, so migrating without integration is not a regression — but it may be a step away from how the firm actually works.
9. **Classification:** **technical implementation issue** with a business dependency.
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** Whether the practice-management integration exists, is still live, and must be preserved is a question about the firm's systems. The `REGISTER` values also suggest a wider HotDocs library beyond this repository, which the business must confirm or rule out.
11. **Recommended migration treatment:** `[INFER]` do not migrate `mlTe_`/`mlDa_` as fields. Define the small set of values they actually seed as ordinary inputs of the shared model, and record separately that those inputs *may* be pre-filled from an external matter record — an integration point, not a field family. Treat every such input as required-if-unfilled rather than allowing a silent blank, consistent with the legacy skill's rule against autofilling.
12. **Proposed neutral field or rule name:** `matter.reference` (was `mlTe_MatterNo`), `completion.scheduledDate` (already proposed at DL-007, which `mlDa_CompletionDate_1` seeds); integration point `matter.prefillSource`.
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

## DL-022 — Field and computation duplication across CMP files

1. **Decision ID:** DL-022
2. **Topic:** Most field and computation definitions are duplicated across libraries, so the same concept is defined many times and can drift independently — which it demonstrably has.
3. **Affected documents and exact source files:** all eight XML component libraries —
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp`, `.../f010v2.cmp`
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp`
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp`, `.../f050a.cmp`
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp`
   - `legacy/document-families/f060-sale-proceeds-authority/cmp/f060.cmp`
   - `legacy/shared-components/info/info.cmp`
4. **Legacy field names or clauses involved:** `PropAdd`, `CompletionDateScheduled`, `PropVacancy`, `PropType`, `PropPrice`, `PropFlatType`, `OptionExerciseAmt`, `OptionAmt`, `VenSolFirm`, `VenSolAdd`, `VenNumber`, `VenName`, `VenAdd`, and 104 further shared names; computations `OPTIONPERIOD`, `OPTIONEXERCISEAMT`, `COMPLETIONPERIOD`, `VENNAMECOMP`, `PurCompletionTotal`, `PURNAMECOMP`, `PROPDEPOSIT`, `COMPLETIONDATE`.
5. **Variant A — the measured position:** `[FACT]` **450 field definitions** across the eight XML libraries resolve to **172 distinct names**; **117 names are defined in two or more libraries.** Highest duplication: `PropAdd` and `CompletionDateScheduled` in **8** libraries (all of them); `PropVacancy`, `PropType`, `PropPrice`, `PropFlatType`, `OptionExerciseAmt`, `OptionAmt` in **7** each; `VenSolFirm`, `VenSolAdd`, `VenNumber`, `VenName`, `VenAdd` in **5** each.
6. **Variant B — computations, same picture:** `[FACT]` counts per library — f010 **10**, f010v2 **10**, f011 **6**, f050 **3**, f050a **3**, f055 **6**, f060 **1**, info **4**. Duplicated computation names: `OPTIONPERIOD` ×4, `OPTIONEXERCISEAMT` ×4, `COMPLETIONPERIOD` ×4, `VENNAMECOMP` ×3, `PurCompletionTotal` ×3, `PURNAMECOMP` ×3, `PROPDEPOSIT` ×3, `COMPLETIONDATE` ×3, plus five further names appearing twice.
   **Variant C — no sharing mechanism is in use** `[FACT]`: no XML CMP contains `ADDITIONAL_TEMPLATES` or `POINTED TO CMP`, and the only `INSERT` anywhere in `legacy/` is `«INSERT "i-hd.docx"»` in F010 v1's deleted scaffolding (DL-031). `[INFER]` So the duplication is not a shared-library arrangement with local overrides; each template genuinely carries its own copy.
   **Variant D — the drift is real, not theoretical** `[FACT]`: the duplicated copies of `OPTIONPERIOD` differ by `+1` (DL-006); the copies of `COMPLETIONPERIOD` differ by `/7` (DL-008) and by operand order; `SALESLESSRENTETC`/`SalesLessRentEtc` differ by a GST term and by case (DL-018); `PurCompletionTotal` has different definitions in F050 and F055 (DL-012); `VENAMECOMP`/`VENNAMECOMP` differ by a letter (DL-017). Every one of those is a drift between duplicates. `[FACT]` A ninth statement of some of the same rules exists in Python in `compute_fields()`.
7. **Evidence from the files:** the counts above, obtained by extracting every component name from each library and tabulating. The drift cases are each independently documented in their own records here.
8. **Operational effect if left unresolved:** `[FACT]`/`[INFER]` there is no single place to state a rule, so every legal or business change must be applied in up to eight files and any missed copy diverges silently. Five of the calculation discrepancies in this log exist *only because* of duplication. A migration that preserves per-document field definitions inherits this failure mode permanently.
9. **Classification:** **technical implementation issue** (architecture).
10. **Whether Claude can safely resolve it:** **Yes — technical only.** Deciding that one concept has one definition is an architectural choice about where rules live, not a decision about what any rule says. Every substantive difference between duplicates is recorded separately in this log and is **not** resolved by this record — consolidation must wait on those, which is why element 11 makes the ordering explicit.
11. **Recommended migration treatment:** *(proposed)* one shared data dictionary; each field and each derived rule defined exactly once; documents reference the dictionary and never redefine. Where duplicates currently differ, the difference is a **decision to be taken in the relevant record**, not something consolidation may silently resolve — so DL-006, DL-007, DL-008, DL-010, DL-012, DL-017 and DL-018 must all be settled before their fields can be consolidated. `info` is the best structural starting point for the dictionary — it is a 98-field intake sheet defining the canonical dialogs — but it is not automatically authoritative on any individual rule: DL-008 shows `info` holding the defective version of a computation, and DL-027 shows it exposing fields through no dialog. Use `info` for structure; take each rule from its own record.
12. **Proposed neutral field or rule name:** a single `knowledge/data-model` dictionary keyed by dotted `lowerCamelCase` paths (per DL-018), with the legacy name of every consolidated component recorded as an alias so provenance is traceable back to `legacy/`.
13. **Status:** Resolved technically.
14. **Final decision:** **One concept, one definition: the migration uses a single shared data dictionary, and no document redefines a field or rule.** `info` supplies the structural starting point, not automatic authority over individual rules. Consolidation of any field whose duplicates differ is blocked until the corresponding record (DL-006, DL-007, DL-008, DL-010, DL-012, DL-017, DL-018) is settled. Legacy names are retained as aliases. *(Proposed technical resolution covering architecture only; it decides where rules live, not what they say.)*

---

## DL-023 — Two different repeat mechanisms for the same concept

1. **Decision ID:** DL-023
2. **Topic:** Repeated parties are modelled with a spreadsheet-on-parent control in one family and a plain repeated dialog in others, and the templates use three different rendering forms.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp`, `.../f010v2.cmp` (`<hd:spreadsheetOnParent hideButtons="true"/>`)
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp`, `legacy/document-families/f060-sale-proceeds-authority/cmp/f060.cmp`, `legacy/shared-components/info/info.cmp` (`<hd:repeated/>`)
   - `legacy/shared-components/info/info.docx` lines 7, 35, 55, 77, 120, 130; `legacy/document-families/f060-sale-proceeds-authority/docx/f060.docx` lines 43–48
   - `legacy/implementation/python/process_template.py` (`RptValue`/`Record` handling; the `A, B, & C` join form)
4. **Legacy field names or clauses involved:** `Vendor Details`, `Purchaser Details`, `Property Title Details`, `VenNumber`, `PurNo`, `VenNo`, `PropCTNo`, `LIMIT`, `«VENCLEANUPCOMP»`, `«REPEAT … :A, B, & C»`.
5. **Variant A — spreadsheet on parent (F010, F010v2):** `[FACT]` the repeated party dialog is declared `<hd:spreadsheetOnParent hideButtons="true"/>`, i.e. rendered as a fixed grid embedded in the parent dialog with add/remove buttons hidden. `[INFER]` Row count is therefore governed entirely by the `LIMIT` script and cannot be varied by the operator.
6. **Variant B — plain repeated dialog (F011, F060, `info`):** `[FACT]` `<hd:repeated/>` — a conventional repeat the operator iterates. `[FACT]` `info.docx` drives these with `«ASK VenNo»`, `«ASK PurNo»`, `«ASK PropCTNo»` immediately before each `«REPEAT»`, i.e. the count is asked first and then the rows.
   **Variant C — three rendering forms in the templates** `[FACT]`: (i) block form `«REPEAT Vendor Details» … «END REPEAT»` (`info.docx:7–35`, `f060.docx:43–48`); (ii) join form with no closing tag `«REPEAT Purchaser Details:A, B, & C»«PurName»«END REPEAT»` (F010 v1 scaffolding, DL-029), which renders as "A, B and C"; (iii) the joined-name computations `VENNAMECOMP`/`PURNAMECOMP`/`VENAMECOMP` doing the same join inside the calculation layer (DL-017). So the same "list the parties" requirement is met three ways.
   **Variant D — row cleanup is manual** `[FACT]`: a `LIMIT VenNumber` script caps rows and `«VENCLEANUPCOMP»`-style computations blank rows beyond the count. `[INFER]` This is a workaround for the grid always materialising its maximum rows; a genuinely variable-length list needs neither.
7. **Evidence from the files:** the two CMP attributes are mutually exclusive declarations of the same repeated dialog concept, and `Vendor Details` / `Purchaser Details` appear under both. `[FACT]` `process_template.py` reads both as `RptValue`/`Record` lists into lists of dicts, so at the answer-file level the distinction has already collapsed — it is purely an interview-presentation difference plus the cleanup baggage.
8. **Operational effect if left unresolved:** `[INFER]` two interview behaviours for the same data (fixed grid vs iterated dialog), a hard row cap on the F010 family, and cleanup computations that exist only to undo the grid's fixed size. Migrating both mechanisms means maintaining both, and the cleanup computations would be carried forward as if they were business rules when they are artefacts.
9. **Classification:** **technical implementation issue.**
10. **Whether Claude can safely resolve it:** **Yes — technical only.** How a list of parties is collected and rendered is a data-structure and UI question. It changes no clause wording, no figure and no legal consequence. The one wording-adjacent aspect — the conjunction used when joining names ("A, B and C") — is preserved as-is and any variation between copies is routed to DL-036.
11. **Recommended migration treatment:** *(proposed)* one variable-length list per party role in the shared model, with no maximum-row artefact and therefore no cleanup rule. Provide a single derived joined-names value (DL-017) used wherever the join form or the `*NAMECOMP` computations were used, so the three rendering forms collapse to one. Do not migrate `LIMIT`/`*CLEANUPCOMP` as rules; record them here as artefacts. Keep the party count as a derived length, not an input — noting DL-024 on the vestigial count fields.
12. **Proposed neutral field or rule name:** `vendor.parties[]`, `purchaser.parties[]`, `property.titles[]` (variable length); `vendor.namesJoined`, `purchaser.namesJoined` (derived, per DL-017); counts derived as `vendor.parties.length`.
13. **Status:** Resolved technically.
14. **Final decision:** **Repeated data is migrated as variable-length lists, one per role, with no row cap; `LIMIT` and `*CLEANUPCOMP` are treated as legacy artefacts and not migrated as rules.** The three legacy rendering forms are served by one derived joined-names value. *(Proposed technical resolution covering data structure and interview presentation only; the conjunction wording is preserved unchanged and any variation is routed to DL-036.)*

---

## DL-024 — Party-count fields and vestigial `Pur No` / `Ven No`

1. **Decision ID:** DL-024
2. **Topic:** The number of parties is captured by differently named fields in different libraries, some asked through a dedicated dialog and some apparently left over.
3. **Affected documents and exact source files:**
   - `legacy/shared-components/info/info.cmp` and `legacy/shared-components/info/info.docx` lines 7, 52, 120 (`«ASK VenNo»`, `«ASK PurNo»`, `«ASK PropCTNo»`)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp`, `.../f010v2.cmp` (`VenNumber`, `LIMIT`)
   - `legacy/document-families/f011-option-under-development/cmp/f011.cmp`, `legacy/document-families/f060-sale-proceeds-authority/cmp/f060.cmp`
4. **Legacy field names or clauses involved:** `VenNo`, `PurNo`, `VenNumber`, `PropCTNo`, `LIMIT VenNumber`, `COUNT()`, `COUNTER`.
5. **Variant A — count as an asked dialog (`info`):** `[FACT]` `info.docx` asks `VenNo`, `PurNo` and `PropCTNo` as dialogs immediately before each corresponding `«REPEAT»`. `[INFER]` These are count-entry dialogs whose answer sizes the repeat.
6. **Variant B — count as a numeric field driving `LIMIT` (F010):** `[FACT]` `VenNumber` is capped by a `LIMIT VenNumber` script, and `VenNumber` is one of the names defined in five libraries (DL-022). `[INFER]` `VenNo` and `VenNumber` are two names for the party count, arrived at independently.
   **Variant C — inconsistent presence** `[FACT]`: the count names are among the 117 duplicated names but are not present in all eight libraries, so some documents repeat parties without an explicit count field.
7. **Evidence from the files:** two naming schemes (`*No` and `*Number`) for the same quantity, one asked as a dialog and one used as a `LIMIT` operand, in a codebase where `COUNT()` is available and would make an explicit count field unnecessary. `[INFER]` The count exists as an input only because the fixed-grid repeat mechanism (DL-023) needs to know its size in advance; with a variable-length list it is derivable.
8. **Operational effect if left unresolved:** `[INFER]` the operator is asked how many vendors there are and then enters them, so the two can disagree — an entered count of 2 with 3 rows filled, or vice versa, with `LIMIT` and the cleanup computations deciding the outcome. Migrating the count as an input preserves that inconsistency, and preserves two names for it.
9. **Classification:** **technical implementation issue.**
10. **Whether Claude can safely resolve it:** **Yes — technical only.** A count that is derivable from a list is a data-structure question with no legal or business content. The number of parties itself is of course substantive — but it is fully determined by the party list, which is unchanged.
11. **Recommended migration treatment:** *(proposed)* do not migrate `VenNo`, `PurNo`, `VenNumber` or `PropCTNo` as input fields; derive each count as the length of its list (DL-023). This removes the possibility of count/rows disagreement and removes the `LIMIT` operand. Retain the legacy names as aliases so a legacy `.anx` can still be interpreted, and on import validate the stored count against the number of records rather than trusting it.
12. **Proposed neutral field or rule name:** derived `vendor.parties.length`, `purchaser.parties.length`, `property.titles.length`; no corresponding input fields.
13. **Status:** Resolved technically.
14. **Final decision:** **Party and title counts are derived from list length and are not migrated as input fields.** `VenNo`, `PurNo`, `VenNumber` and `PropCTNo` are recorded as aliases for import purposes only, and a legacy count that disagrees with the record count is reported as an error rather than silently preferred. *(Proposed technical resolution; depends on DL-023's variable-length lists.)*

---

## DL-025 — Format-spec inconsistencies on the same field between documents

1. **Decision ID:** DL-025
2. **Topic:** The same field is printed with different format specifications in different documents, including one case where a percentage is formatted as money and another where an amount is unformatted.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx` (`«PropTaxRate:9,999.00»`, `$«MonthlyMaintenance:9,999.00»`)
   - `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (`«PropTaxRate:09»`, `«MonthlyMaintenance»`)
   - `legacy/shared-components/info/info.docx` lines 140, 146, 149, 152, 161, 253, 278, 292 (`«OptionPeriod:9999»`, `«CompletionPeriod:9999»`, `«CompletionDateScheduled:15 June 1990»`, `«OptionExerciseDate:15 June 1990»`, `«OptionPercentage:9999»%`, `«PropTaxRate»%`, `«RentPeriod:month/quarter/six monthly/annum»`, `«MaintenancePeriod:month/quarter/six month/annum»`)
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx` (`«CompletionDateScheduled:15th day of June, 1990»`)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`CompletionTotal` `<hd:defFormat>` `9,999.00`)
   - `legacy/implementation/python/process_template.py` (format-spec handling; `_fill_paragraph`, `_cleanup_generated_doc`)
4. **Legacy field names or clauses involved:** `PropTaxRate`, `MonthlyMaintenance`, `CompletionDateScheduled`, `OptionPeriod`, `CompletionPeriod`, `OptionPercentage`, `RentPeriod`, `MaintenancePeriod`, `CompletionTotal`; format specs `9,999.00`, `09`, `9999`, `15 June 1990`, `15th day of June, 1990`, `LIKE THIS`, `Nine Dollars and Twelve Cents`.
5. **Variant A — F050:** `[FACT]` `«PropTaxRate:9,999.00»` — a percentage printed with thousands separators and two decimals, i.e. money formatting on a rate. `$«MonthlyMaintenance:9,999.00»` — money, correctly formatted, with the `$` in the template text.
6. **Variant B — F055:** `[FACT]` `«PropTaxRate:09»` — two-digit zero-padded integer, so a rate of 10.5% cannot render correctly. `«MonthlyMaintenance»` — **no format at all**, so a money amount prints unformatted.
   **Variant C — dates, three patterns** `[FACT]`: `CompletionDateScheduled` prints as `15 June 1990` on `info.docx`, as `15th day of June, 1990` on `f010.docx`, and is the single most duplicated field in the codebase (8 libraries, DL-022). `[INFER]` The `15th day of June, 1990` form is contract prose and the `15 June 1990` form is a data sheet; both are legitimate, so date formatting is presentation and must be per-use, not per-field.
   **Variant D — period enums spelled differently** `[FACT]`: `«RentPeriod:month/quarter/six monthly/annum»` versus `«MaintenancePeriod:month/quarter/six month/annum»` — "six monthly" versus "six month" for the same period (also noted at DL-014).
   **Variant E — defaults exist but are not relied on** `[FACT]`: `f055.cmp` gives `CompletionTotal` an `<hd:defFormat>` of `9,999.00` *and* the DOCX also specifies `«CompletionTotal:9,999.00»`, while `MonthlyMaintenance` has neither — so the default-format mechanism is used inconsistently.
7. **Evidence from the files:** the same two fields formatted incompatibly between the two completion accounts, three date patterns for one field, and two spellings of one period value. `[FACT]` `_fill_paragraph` in the Python has three fallback paths of decreasing fidelity ending in "dump all text into the first run", and `_cleanup_generated_doc` strips run-level highlight/shading/colour document-wide afterwards — so formatting problems here interact with a fragile rendering path and, per `CLAUDE.md`, must be verified by opening the output DOCX rather than by reading XML. No output DOCX has been generated in this review.
8. **Operational effect if left unresolved:** `[INFER]` a property tax rate of 10.5% renders as `10` on the vendor's account (`:09`) and as `10.50` on the purchaser's; a maintenance figure prints unformatted on one account and as `1,234.00` on the other. Two documents for the same matter show the same underlying values differently, which reads as an error to the client even when the arithmetic is right. The `:09` case is a genuine loss of information, not merely a presentation difference.
9. **Classification:** **technical implementation issue** (presentation).
10. **Whether Claude can safely resolve it:** **Yes — technical only.** Choosing how a stored number is rendered — decimal places, separators, date pattern — changes no stored value, no rate, no clause wording and no legal consequence. The one substantive point, that `:09` truncates a fractional rate, is a defect with a single correct answer: do not lose the value.
11. **Recommended migration treatment:** *(proposed)* separate value from presentation. Each field carries a declared type and precision in the data model; each *use site* selects a presentation appropriate to its context, so contract prose can keep `15th day of June, 1990` while a data sheet uses `15 June 1990`. Rates are never rendered with a format that truncates them. Money is always rendered with two decimals and thousands separators, on both accounts. Normalise the period enum to one set of values (DL-014) and render the label per document. Verify by opening generated DOCX files once an interpreter is available — this record is not confirmed by generated output.
12. **Proposed neutral field or rule name:** `propertyTax.ratePercent` (decimal, 2 dp), `maintenance.monthlyAmount` (money, 2 dp), `completion.scheduledDate` (date); presentation profiles `format.money`, `format.percent`, `format.dateProse`, `format.dateShort`; canonical period enum `month | quarter | halfYear | year`.
13. **Status:** Resolved technically.
14. **Final decision:** **Values and presentation are separated: the data model declares type and precision, and each use site selects a presentation profile.** `«PropTaxRate:09»` is treated as a defect — rates are never rendered with a truncating format. Money is rendered consistently across both completion accounts. The period enum is normalised. Legacy files unmodified. *(Proposed technical resolution. Not verified by generating a document — no Python interpreter is available — and the `_fill_paragraph` fallback paths mean output fidelity must be confirmed by opening a produced DOCX before this is considered closed.)*

---
## DL-026 — Unreachable calculation dialogs in F050, F050a and F055

1. **Decision ID:** DL-026
2. **Topic:** Each completion-account library defines four dialogs that perform its GST, maintenance, property-tax and rent-period calculations. None is asked by its own template and none is nested in another dialog.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp` (`GSTCalculate`, `MaintenanceAmtCalculate`, `PropTaxCalculate`, `RentPeriodCalculate`)
   - `legacy/document-families/f050-purchaser-completion-account/cmp/f050a.cmp` (same four)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (same four)
   - `legacy/document-families/f050-purchaser-completion-account/docx/f050.docx` (asks only `Contract Details`, `Property Details`)
   - `legacy/document-families/f055-vendor-completion-account/docx/f055.docx` (asks `Contract Details`, `Deductions from Sale Proceeds`, `Discharge Type Details`, `Property Details`)
4. **Legacy field names or clauses involved:** `GSTCalculate`, `MaintenanceAmtCalculate`, `PropTaxCalculate`, `RentPeriodCalculate`; the fields they set — `GST`, `MonthlyMaintenance`, `PropTaxApportion`, `RentApportion` — and `«ASK»`.
5. **Variant A — the dialogs exist and contain the calculations:** `[FACT]` all four are defined in all three libraries, each with a `<hd:script>` performing a real conversion or derivation. `GSTCalculate` is quoted in full at DL-004; the other three perform the period conversions described at DL-014. Several also `GRAY` their output field, which is the standard idiom for "this is computed, do not type into it".
6. **Variant B — nothing asks them:** `[FACT]` a sweep of the extracted body text of `f050.docx`, `f050a.docx` and `f055.docx` finds `«ASK»` only for the dialogs listed above — never for any `*Calculate` dialog. `[FACT]` A search of all three CMP files finds none of the four nested as an `<hd:item>` inside any other dialog. So there is no path from any template to these scripts through either mechanism.
   **Variant C — what this means depends on unverified HotDocs behaviour** `[REVIEW]`: if the HotDocs runtime evaluated a dialog's script whenever a variable that dialog owns was referenced, these calculations ran despite never being asked, and they are live business logic. If it did not, they never ran, and `GST`, `MonthlyMaintenance`, `PropTaxApportion` and `RentApportion` were operator-entered — in which case the "calculations" in these files were never the source of the firm's numbers. **HotDocs was not run in this review and this question is not answerable from the files.** It is the single largest uncertainty in this log.
   **Variant D — under the Python pipeline** `[FACT]`: `process_template.py` does not implement `«ASK»` at all (harmless when answers come from a `.anx`) and hard-codes arithmetic in `compute_fields()` rather than interpreting `<hd:script>`. `[INFER]` So on the Python path the dialog scripts are definitively inert, and whatever `compute_fields()` does is the only calculation that happens.
7. **Evidence from the files:** the definitions are present, both reachability mechanisms are absent, and the fields they would set are consumed by live computations (`SALESLESSRENTETC` uses `GST`; `CalculateCompTemp1` uses `GST`, `RentApportion`; `CompletionTotal` uses `PropTaxApportion`, `MaintenanceApportion`). So the outputs matter even though the producers are unreachable.
8. **Operational effect if left unresolved:** `[REVIEW]` we cannot say whether the firm's completion accounts have been produced from computed or hand-entered figures. That determines whether migrating these formulas **reproduces** current practice or **changes** the numbers the firm issues — and if the figures have been hand-entered, implementing the formulas would silently alter client-facing money. It also determines whether `GST`, `MonthlyMaintenance`, `PropTaxApportion` and `RentApportion` are captured inputs or derived values in the shared data model, which is why this record blocks the model.
9. **Classification:** **source-file defect** (unreachable components) with an unresolved runtime-behaviour question.
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** Two things are needed and neither is in the repository: how HotDocs actually behaved (which the business's HotDocs owner or a live installation can settle), and whether fee earners in fact typed these figures in. Deleting the dialogs as dead code, or implementing them as live rules, are opposite actions and the file evidence supports neither.
11. **Recommended migration treatment:** `[INFER]` do not migrate these four dialogs in either direction until the question is answered. In the interim, treat each affected field as **captured input, explicitly required**, so a document cannot be produced without a stated figure — consistent with the legacy skill's rule never to invent or autofill a required value. Once the business confirms, either promote the conversions to named derived rules (per DL-004, DL-005, DL-014) or record them here as excluded artefacts. The cheapest way to settle it is to open one of these libraries in HotDocs and observe whether the greyed fields populate.
12. **Proposed neutral field or rule name:** `tax.gstAmount`, `maintenance.monthlyAmount`, `apportionment.propertyTax`, `apportionment.rent` — each flagged `derivationStatus: unconfirmed` until this record closes.
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

## DL-027 — `info` fields defined but not exposed through any interview dialog

1. **Decision ID:** DL-027
2. **Topic:** Eight fields in the intake sheet's library belong to no dialog. Six are legitimately computation-derived; two are genuine orphaned inputs, and one of those gates two whole sections of the sheet.
3. **Affected documents and exact source files:**
   - `legacy/shared-components/info/info.cmp` (field definitions; dialog `<hd:item>` lists)
   - `legacy/shared-components/info/info.docx` lines 132 (`«COMPLETIONPERIOD»«OPTIONEXERCISEAMT»«OPTIONPERIOD»`), 140–164, 166, 191, 232
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`Discharge Type Details` — where `RdemptionType` *is* asked)
4. **Legacy field names or clauses involved:** `BankVenSolPC`, `CompletionDateScheduled`, `CompletionPeriod`, `OptionExerciseAmt`, `OptionExpiryDate`, `OptionPercentage`, `OptionPeriod`, `RdemptionType`.
5. **Variant A — six fields legitimately absent from dialogs:** `[FACT]` `CompletionDateScheduled`, `CompletionPeriod`, `OptionExerciseAmt`, `OptionExpiryDate`, `OptionPercentage` and `OptionPeriod` are all outputs of the three computations `«COMPLETIONPERIOD»`, `«OPTIONEXERCISEAMT»` and `«OPTIONPERIOD»`, which `info.docx` invokes at line 132 immediately before printing them at lines 140–164. `[INFER]` Their absence from dialogs is correct: they are derived, and their user-entered counterparts are the `*Temp` fields (DL-020), which *are* in the `Contract Details` dialog asked at line 132.
6. **Variant B — `RdemptionType`, a genuinely orphaned input:** `[FACT]` not an output of any computation, and present in no `info` dialog — yet `info.docx` uses it at line 166 (`«IF RdemptionType = "CPF"»`), line 191 (`«IF RdemptionType = "Loan"»`) and line 232 (`«IF BankVenBorrowerType = "Yes" AND RdemptionType = "Loan"»`) to gate the CPF refund block, the loan redemption block and the third-party borrower block. `[FACT]` In `f055.cmp` the same field **is** asked, via `Discharge Type Details`. `[INFER]` So the field is askable and F055 asks it; `info` simply never wired it into a dialog.
   **Variant C — `BankVenSolPC`, also orphaned** `[FACT]`: defined, in no dialog, and not a computation output. `[INFER]` Likely a postal code for the bank's solicitors, alongside the `BankVenFirmAdd` captured at line 226; no template invokes it, so it appears simply unused.
7. **Evidence from the files:** the eight names were obtained by differencing every field definition in `info.cmp` against the union of all `<hd:item>` members of its dialogs; the six derived ones were then matched to the computations that write them and to the invocation at line 132. `[FACT]` The three sections gated by `RdemptionType` are among the largest in the sheet — roughly lines 166–244, covering CPF refund details, bank and loan redemption details, and third-party borrower details.
8. **Operational effect if left unresolved:** `[FACT]`/`[INFER]` on the intake sheet `RdemptionType` can never be answered through the interview, so all three conditions are false and the CPF, loan-redemption and third-party-borrower sections never render. The information summary — the sheet the whole family works from — silently omits the encumbrance data, and nothing signals the omission: the sections simply are not there. Those figures then feed the vendor's completion account via `CPFRefund` and `REDEMPTIONTOTALAMT`.
9. **Classification:** **source-file defect.**
10. **Whether Claude can safely resolve it:** **Yes — technical only.** That a field which gates document content must be answerable is not a matter of judgement, and F055 already demonstrates the intended dialog placement for the same field. Nothing about the CPF or redemption *content* is decided here — only that the question gets asked. The field's naming problem is DL-015 and its option semantics are unchanged.
11. **Recommended migration treatment:** *(proposed)* every field that gates document content must be a reachable, required question in the migrated interview. Add a structural check: no rule or template may reference a field that is neither derived nor askable — that check catches this class of defect generally rather than only these two instances. Migrate `RdemptionType` (as `encumbrances.typesToRedeem[]`, per DL-015) as an asked field on the intake path, mirroring F055's `Discharge Type Details` placement. Do not migrate `BankVenSolPC`: it is referenced by nothing. Do not edit `info.cmp`.
12. **Proposed neutral field or rule name:** `encumbrances.typesToRedeem[]` (asked, required, gates the CPF / loan / borrower sections); `BankVenSolPC` — excluded, no consumer. The six derived fields map to the names already proposed at DL-006, DL-007, DL-010 and DL-020.
13. **Status:** Resolved technically.
14. **Final decision:** **Fields that gate document content must be askable: `encumbrances.typesToRedeem[]` is migrated as a required question on the intake path, and a structural check rejects any reference to a field that is neither derived nor askable.** `BankVenSolPC` is excluded as unreferenced. The six computation-derived fields are correctly not asked and remain derived. Legacy files unmodified. *(Proposed technical resolution, supported by the dialog-membership difference against `info.cmp`'s field list, the three gating conditions in `info.docx`, and F055's existing `Discharge Type Details` placement of the same field.)*

---

## DL-028 — F011's `ELSE IF`, `!=` and `!ANSWERED` are unsupported by the Python pipeline

1. **Decision ID:** DL-028
2. **Topic:** Templates and computations use conditional syntax that `process_template.py` does not implement, and its failure mode is a silent `False` — the branch disappears rather than erroring.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f011-option-under-development/docx/f011.docx` line 60 (`«ELSE IF PropVacancy = "Vacant"»`, `«ELSE IF PropVacancy = "Tenanted"»`), line 114 (`«IF PropVacancy != "No TOP"»`)
   - `legacy/document-families/f055-vendor-completion-account/cmp/f055.cmp` (`REDEMPTIONTOTALAMT`, `GSTCalculate`)
   - `legacy/shared-components/info/info.docx` line 232 (`«IF BankVenBorrowerType = "Yes" AND RdemptionType = "Loan"»`)
   - `legacy/implementation/python/process_template.py` (`_evaluate_condition`)
4. **Legacy field names or clauses involved:** `«ELSE IF»`, `!=`, `!ANSWERED()`, `AND`, `OR`; `PropVacancy`, `RedemptionOverdraftAmt`, `RedemptionHousingLoanAmt`, `GSTRate`, `BankVenBorrowerType`, `RdemptionType`, `PropFlatType`, `PropType`.
5. **Variant A — what the legacy artefacts use:** `[FACT]` `f011.docx:60` is a three-way `«IF» / «ELSE IF» / «ELSE IF»` chain over `PropVacancy`. `[FACT]` `f011.docx:114` uses `«IF PropVacancy != "No TOP"»`. `[FACT]` `f055.cmp`'s `REDEMPTIONTOTALAMT` opens with `IF !ANSWERED(RedemptionOverdraftAmt) SET RedemptionOverdraftAmt TO 0 END IF` and the same for `RedemptionHousingLoanAmt`. `[FACT]` `f055.cmp`'s `GSTCalculate` uses an `ELSE IF` chain (DL-004). `[FACT]` `info.docx:232` and template conditions such as `«IF PropFlatType = "Landed" AND PropType = "Residential"»` use `AND`.
6. **Variant B — what the Python implements:** `[FACT]` per `CLAUDE.md` and the source, `_evaluate_condition` supports `ANSWERED(Field)` and `=`/`>`/`<` against a quoted string or number, and **returns `False` when nothing matches**. `«ELSE IF»`, `!=`, `!ANSWERED`, `AND` and `OR` are all unimplemented. `[INFER]` Every construct above therefore evaluates false and its branch is dropped without a diagnostic. Read from the source; not verified by execution, as no interpreter is available.
7. **Evidence from the files:** the constructs are present at the cited lines; the evaluator's supported grammar is narrower; the default return is `False` rather than an exception. `[FACT]` The failure is silent by construction — a dropped branch leaves no trace in the output document, and there is no validation pass that would flag an unparsed condition.
8. **Operational effect if left unresolved:** `[INFER]` F011 loses the `Vacant` and `Tenanted` variants of its occupancy clause (only the first `«IF»` branch can render) and loses whatever line 114 guards. `f055`'s GST is never set for any rate. `REDEMPTIONTOTALAMT`'s zero-guards do not run, so an unanswered overdraft or housing-loan amount propagates rather than being treated as zero. Every `AND` condition across the codebase drops its branch. In a legal document, a missing clause is not visibly missing — this is the most dangerous failure mode in the pipeline.
9. **Classification:** **technical implementation issue.**
10. **Whether Claude can safely resolve it:** **Yes — technical only.** Supporting `ELSE IF`, `!=`, `!ANSWERED`, `AND` and `OR` is expression-evaluator completeness, not a legal decision — the conditions themselves are already written in the legacy artefacts and are not being changed or reinterpreted. Which branch is legally correct where a chain has substantive variants is a separate matter and, where relevant, is recorded elsewhere (DL-019 for `PropVacancy`, DL-035 for the F011 delivery variants).
11. **Recommended migration treatment:** *(proposed)* the migrated condition evaluator must support the full grammar the legacy artefacts actually use — chained else-if, negated equality, negated `ANSWERED`, and boolean `AND`/`OR` — and must **fail loudly on any condition it cannot parse** rather than returning false. A silent false is the defect; unsupported syntax must stop generation, consistent with the legacy skill's rule to stop and report rather than proceed on guesses. Add a validation pass that parses every condition in every template before generation and reports unparseable ones as a list.
12. **Proposed neutral field or rule name:** not a field. Rule: `conditions.grammar` must cover `=`, `!=`, `<`, `>`, `ANSWERED`, `!ANSWERED`, `AND`, `OR`, chained `ELSE IF`; rule `conditions.onParseFailure = abortAndReport`.
13. **Status:** Resolved technically.
14. **Final decision:** **The migrated evaluator supports the full grammar used by the legacy artefacts, and any condition it cannot parse aborts generation with a report instead of silently evaluating false.** A pre-generation validation pass lists unparseable conditions. *(Proposed technical resolution covering evaluator capability and failure mode only; it does not decide the content of any branch. Read from `process_template.py` source — not verified by execution, as no Python interpreter is available.)*

---

## DL-029 — F010 v1 contains test scaffolding in the template body

1. **Decision ID:** DL-029
2. **Topic:** The v1 Option to Purchase template carries a block of development scaffolding — placeholder prose, a "more than 5000" test condition, a stray `INSERT`, and a junk table — plus the word `test`, which is also present in v2.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx` (the scaffolding block; the word `test`)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` (`PropAddress`, `propame`)
   - `legacy/document-families/f010-option-to-purchase/docx/f010v2.docx` (scaffolding absent; the word `test` still present)
4. **Legacy field names or clauses involved:** `PropAddress`, `propame`, `OptionAmt`, `PropAdd`, `PropType`, `PurName`, `«INSERT "i-hd.docx"»`, `«REPEAT Purchaser Details:A, B, & C»`, the literal `test`.
5. **Variant A — F010 v1, scaffolding present:** `[FACT]` the body contains, as a contiguous block:
   ```
   «REPEAT Purchaser Details:A, B, & C»«PurName»«END REPEAT»
   «IF OptionAmt  > 5000»
   (hereinafter called "«PropAddress»") is more than 5000
   «ELSE»
   the «propame:LIKE THIS» less than 5000
   «END IF»
   «INSERT "i-hd.docx"»
   «PropAdd:LIKE THIS»
   ...
   Description / Amount / «IF PropType = "Commericial"» No 1 «ELSE» No 2 «END IF» No 3 No 4
   ```
   `[FACT]` `PropAddress` and `propame` are defined **only** in `f010.cmp` and referenced **only** here (DL-001). `[FACT]` `propame` is itself a misspelling — apparently of "prop name". `[FACT]` The condition tests the misspelled value `Commericial`, which no option matches, so it is dead even within the scaffolding (DL-016).
6. **Variant B — F010 v2, scaffolding removed:** `[FACT]` the block is absent; the definition parenthetical reads `(hereinafter called "the Property")`; the two junk fields are not defined; an `«ELSE»` has been added to the sale-price block (DL-030).
   **Variant C — residue common to both** `[FACT]`: the stray word `test` appears in the body of **both** `f010.docx` and `f010v2.docx`. So the cleanup that produced v2 was not complete.
7. **Evidence from the files:** the block is self-identifying as scaffolding — it prints "is more than 5000" / "less than 5000" as visible prose, uses a placeholder field name, and contains an unlabelled `Description / Amount / No 1 / No 2 / No 3 / No 4` table. `[FACT]` It also holds the only `«INSERT "i-hd.docx"»` in the whole of `legacy/`, which is why DL-031 turns on this block.
8. **Operational effect if left unresolved:** `[FACT]`/`[INFER]` if v1 is ever generated, the resulting Option to Purchase — a contractual document sent to the other side — contains the words "is more than 5000" or "less than 5000", an empty letterhead insertion, a bare uppercase property address, and a four-cell junk table. The word `test` appears in output from **both** versions. Migrating v1's field set would also import `PropAddress` and `propame` as if they were real fields.
9. **Classification:** **source-file defect.**
10. **Whether Claude can safely resolve it:** **Yes — technical only** *as to the scaffolding*. Placeholder text that names its own test threshold, and fields referenced only by it, are not candidate legal wording; excluding them decides nothing about the document's clauses. Two adjacent matters are **not** technical and are routed elsewhere: the missing `«ELSE»` in v1's sale-price block is DL-030 (legal), and which version is the production document is DL-001 (business).
11. **Recommended migration treatment:** *(proposed)* do not migrate the scaffolding block or `PropAddress`/`propame`. Take v2's body as the content baseline, subject to DL-001. **Remove the stray `test` from the migrated content of both versions** — it is in v2 as well, so taking v2 as the baseline does not by itself deal with it. Add a pre-migration check for placeholder residue (bare `test`, "more than"/"less than" test prose, unlabelled `No 1`/`No 2` tables) so no further residue reaches a client-facing document. Do not edit `f010.docx`.
12. **Proposed neutral field or rule name:** `PropAddress` and `propame` — excluded, no consumer; `property.address` (per DL-001) is the single address field.
13. **Status:** Resolved technically.
14. **Final decision:** **The F010 v1 scaffolding block and the fields `PropAddress` and `propame` are not migrated, and the stray literal `test` is removed from the migrated content of both v1 and v2.** A placeholder-residue check runs before migration. Legacy files unmodified. *(Proposed technical resolution covering the scaffolding only. The missing `«ELSE»` is DL-030 and requires legal review; which version is authoritative is DL-001 and requires business confirmation.)*

---

## DL-030 — F010 v1's sale-price block has no `«ELSE»`, so a residential option prints no sale price

1. **Decision ID:** DL-030
2. **Topic:** In v1, both sale-price paragraphs sit inside a `PropType = "Commercial"` condition with no alternative branch. A residential option therefore states no sale price at all. v2 adds the `«ELSE»`.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx` (the sale-price block)
   - `legacy/document-families/f010-option-to-purchase/docx/f010v2.docx` (the same block, with `«ELSE»`)
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp`, `.../f010v2.cmp` (`PropType`)
4. **Legacy field names or clauses involved:** `PropType` (`Residential` / `Commercial`), `PropPrice`, `GST`, `OptionAmt`, `OptionPercentage`, `OptionExerciseAmt`, `«IF»`/`«ELSE»`/`«END IF»`.
5. **Variant A — F010 v1, no `«ELSE»`:** `[FACT]` both sale-price paragraphs are enclosed in `«IF PropType = "Commercial"» … «END IF»`. `[INFER]` When `PropType` is `Residential` — the majority of conveyancing matters — neither paragraph renders, and the option contains no statement of the purchase price.
6. **Variant B — F010 v2, `«ELSE»` added:** `[FACT]` v2's sale-price block has an `«ELSE»` branch. `[INFER]` The commercial branch presumably states the price plus GST and the residential branch the price alone, consistent with the GST treatment in DL-005 — but the exact wording of each branch is a matter for the reviewer of the actual text, not an inference to be relied on here.
7. **Evidence from the files:** the presence of `«ELSE»` in v2 and its absence in v1, in the same structural position. `[INFER]` This is the substantive difference between the two versions, and it is the strongest indication that v2 is a corrective revision rather than a variant — v1 has a defect that v2 fixes. That reading supports, but does not settle, DL-001.
8. **Operational effect if left unresolved:** `[REVIEW]` if v1 has been in use for residential matters, options may have been issued that omit the purchase price — a term without which the document may not be a complete or enforceable option. The scope of that exposure is a question about past matters, not about the migration, and it is the reason this record is routed to legal rather than treated as a code fix.
9. **Classification:** **source-file defect** with **document wording** and legal-consequence content.
10. **Whether Claude can safely resolve it:** **No — legal review required.** Two reasons. First, adding a missing clause to a contract template is supplying contractual wording, which rule 6 places outside technical resolution — and v2's `«ELSE»` text must be read and approved, not assumed correct because it exists. Second, if v1 has been issued on residential matters, the consequence for those matters is a legal question the migration should surface rather than quietly close.
11. **Recommended migration treatment:** `[INFER]` the migrated Option to Purchase must state the sale price on every branch, with the commercial/residential difference limited to the GST treatment (DL-005). Legal should approve the wording of both branches. Legal should also be told, explicitly, that v1 may have produced price-less residential options, so the question of past matters is theirs to consider.
12. **Proposed neutral field or rule name:** `property.useType` (per DL-016) as the branch condition; `sale.priceAmount`, `sale.gstAmount`; rule `option.salePriceClauseVariant` (`residential` | `commercial`) — required, with no null branch permitted.
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-031 — `i-hd` is empty, and its only reference is inside deleted scaffolding

1. **Decision ID:** DL-031
2. **Topic:** The letterhead shared component contains no content, and the single `INSERT` that pulls it in exists only in the F010 v1 scaffolding block that v2 deleted.
3. **Affected documents and exact source files:**
   - `legacy/shared-components/i-hd/i-hd.docx` (11,842 bytes; body empty)
   - `legacy/shared-components/i-hd/i-hd.cmp` (8,192 bytes; binary HotDocs component file)
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx` (`«INSERT "i-hd.docx"»`, inside the DL-029 scaffolding)
   - all other templates (no `INSERT` of any kind)
   - `CLAUDE.md` (describes `i-hd` as the letterhead "pulled in by `«INSERT "i-hd.docx"»`")
4. **Legacy field names or clauses involved:** `«INSERT "i-hd.docx"»`; the author/solicitor lookup strings embedded in `i-hd.cmp`; `dc:title` = `I-HD - Writer's Information`.
5. **Variant A — the documented expectation:** `[FACT]` `CLAUDE.md` states that `i-hd` is the letterhead, pulled in by `«INSERT "i-hd.docx"»`. `[INFER]` The name and the `dc:title` (`I-HD - Writer's Information`) both support the intent: a shared block carrying the firm's letterhead and the writer's details.
6. **Variant B — what the file actually contains:** `[FACT]` `i-hd.docx` has **no body content**: the tag-stripped `word/document.xml` is blank. It has 11 zip entries and **no media** — so there is not even an embedded logo image. `[FACT]` `i-hd.cmp` is a **binary** HotDocs component file (magic `HotDocs Component File`), not the 2009 XML schema, so it cannot be parsed by the same reader as the other libraries; it was inspected as bytes. `[FACT]` Extracted strings show hard-coded author/solicitor lookup logic of the form `IF AuthorType = "Mrs Param" SET Author TO "Mrs Param" SET AuthorDID TO "6538 3611" END IF`, i.e. the writer's-information logic lives in the binary CMP, not in the empty DOCX.
   **Variant C — the dependency status** `[FACT]`: the **only** `INSERT` anywhere under `legacy/` is `«INSERT "i-hd.docx"»` in `f010.docx`, and it sits inside the scaffolding block that F010 v2 removed (DL-029). No XML CMP declares `ADDITIONAL_TEMPLATES` or `POINTED TO CMP`. `[INFER]` So on the current templates, `i-hd` is referenced by nothing — and even in v1 the reference would have inserted an empty document.
7. **Evidence from the files:** an empty body, no media, one reference in dead scaffolding, and the substantive logic located in a binary file that the rest of the toolchain cannot read. `[INFER]` The most likely explanation is that letterhead is applied by Word template or printer stationery rather than by document content, and `i-hd`'s real payload is the author lookup — but this cannot be confirmed from the repository.
8. **Operational effect if left unresolved:** `[REVIEW]` if the migration treats `i-hd` as the letterhead source, generated documents have no letterhead and nothing indicates the omission. If it treats `i-hd` as dead and drops it, the author/DID lookup embedded in the binary CMP is lost — and that lookup determines the signing solicitor's name and phone number on correspondence. Note also that `CLAUDE.md`'s description is disproven, so project documentation currently points a reader the wrong way.
9. **Classification:** **source-file defect** (an empty component with a stated purpose), with an unresolved dependency question.
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** Where letterhead actually comes from, and whether the author/DID lookup is still needed and current, are facts about the firm's document production that the repository does not contain. The binary CMP may also have consumers outside this repository, which the `REGISTER` values (DL-021) make plausible.
11. **Recommended migration treatment:** `[INFER]` do not migrate `i-hd` as a content include. Establish first where letterhead is applied. Treat the author/DID lookup as a **separate concern** — a firm-personnel reference list, correctly modelled as data rather than as template logic, and subject to DL-033 on the personal data it contains. Do not delete anything under `legacy/`. Separately, `CLAUDE.md`'s letterhead description should be corrected — flagged here, not done, as it is outside this task's scope.
12. **Proposed neutral field or rule name:** `firm.letterheadSource` (an environment/production setting, not a document field); `author.name`, `author.directDialNumber`, sourced from a `firm.personnel` reference list.
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

## DL-032 — `i-yf` has no known consumer

1. **Decision ID:** DL-032
2. **Topic:** The "Yours faithfully" sign-off component is fully written and referenced by nothing in this repository.
3. **Affected documents and exact source files:**
   - `legacy/shared-components/i-yf/i-yf.docx` (12,784 bytes; body present)
   - `legacy/shared-components/i-yf/i-yf.cmp` (8,192 bytes; binary HotDocs component file)
   - all templates under `legacy/document-families/` (no `INSERT` of `i-yf`)
4. **Legacy field names or clauses involved:** `AuthorType`, `Author`, `AuthorDID`, `ENCL2`, `CC`, `«ASK Author Details»`.
5. **Variant A — the component is complete and functional:** `[FACT]` `i-yf.docx`'s body is:
   ```
    Yours faithfully
   «ASK Author Details»
   «AuthorType»
   «IF ANSWERED (ENCL2) »«IF ENCL2 = "No"»«ELSE»enc«END IF»«END IF»
   «IF ANSWERED (CC) »«IF ANSWERED (CC) »cc.«END IF» «IF ANSWERED (CC) »«CC»«END IF» «END IF»
   ```
   `[INFER]` A conventional letter sign-off with enclosure and copy-to notations — coherent, finished work, not a stub. `[FACT]` Its `«ASK Author Details»` is the counterpart of the author/DID lookup embedded in the binary CMPs (DL-031).
6. **Variant B — nothing references it:** `[FACT]` the only `INSERT` under `legacy/` is `«INSERT "i-hd.docx"»` (DL-031); there is **no** `INSERT` of `i-yf.docx` anywhere. No XML CMP declares `ADDITIONAL_TEMPLATES` or `POINTED TO CMP`. `[INFER]` `i-yf` is orphaned within this repository — more definitively than `i-hd`, which at least has a reference in dead scaffolding.
   **Variant C — the documents that would need it** `[FACT]`: F060 is a letter (`Dear Sirs`, `Thank You,`, a vendor signature block) and ends with `«REPEAT Vendor Details»«VenName»«END REPEAT»` — it signs off in its own body rather than including `i-yf`. `[INFER]` Correspondence templates that would naturally consume a sign-off block either do not exist in this repository or handle it inline.
7. **Evidence from the files:** a complete, coherent component with zero references. `[INFER]` The most likely explanation is that `i-yf` serves correspondence templates held outside this repository — which the five distinct `REGISTER` values (DL-021) and the absence of any `F0xx` letters other than F060 both make plausible. The alternative, that it is genuinely abandoned, is equally consistent with the files.
8. **Operational effect if left unresolved:** `[REVIEW]` we cannot tell whether the migration scope is complete. If `i-yf` has consumers outside this repository, then documents exist that the migration has not accounted for, and the register of families is incomplete. If it does not, then a shared sign-off block and its `Author Details` interview are being carried forward for no consumer. The `AuthorType`/`Author`/`AuthorDID`/`ENCL2`/`CC` fields' place in the shared data model turns on the answer.
9. **Classification:** **source-file defect** (orphaned component), with an unresolved scope question.
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** This is the sharpest form of the scope question: whether the seven templates in this repository are the whole migration. Only the business can say, and the answer affects the shared data model, not just this component.
11. **Recommended migration treatment:** `[INFER]` do not migrate `i-yf` as a content include until its consumers are known. Ask the business directly whether further templates exist outside this repository — this record and DL-021 are the two places that question surfaces, and it should be asked once, plainly. If correspondence templates are in scope, model the sign-off as a reusable block with `author`, `enclosures` and `copyTo` inputs, drawing the author details from the `firm.personnel` list proposed at DL-031. Do not delete anything under `legacy/`.
12. **Proposed neutral field or rule name:** `letter.signOffBlock` (reusable block); `author.type`, `author.name`, `author.directDialNumber` (from `firm.personnel`); `letter.hasEnclosures` (was `ENCL2`), `letter.copyTo[]` (was `CC`).
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

## DL-033 — The binary shared CMPs embed personal data

1. **Decision ID:** DL-033
2. **Topic:** `i-hd.cmp` and `i-yf.cmp` are binary and contain hard-coded solicitor names and direct phone numbers inside template logic.
3. **Affected documents and exact source files:**
   - `legacy/shared-components/i-hd/i-hd.cmp` (8,192 bytes, binary)
   - `legacy/shared-components/i-yf/i-yf.cmp` (8,192 bytes, binary)
   - `legacy/shared-components/i-yf/i-yf.docx` (`«ASK Author Details»`, `«AuthorType»`)
4. **Legacy field names or clauses involved:** `AuthorType`, `Author`, `AuthorDID`, and the embedded lookup statements.
5. **Variant A — the lookup as it exists:** `[FACT]` extracted strings from both binary CMPs contain author/solicitor lookup tables with real names and direct-dial numbers, e.g. `IF AuthorType = "Mrs Param" SET Author TO "Mrs Param" SET AuthorDID TO "6538 3611" END IF`. `[INFER]` One `IF` per fee earner, so the firm's personnel list is encoded as template logic, and adding or removing a solicitor requires editing a binary component.
6. **Variant B — how the rest of the codebase handles reference data:** `[FACT]` every other library is UTF-8 XML and greppable; these two alone are binary and cannot be read by the same parser. `[INFER]` So the one place holding personal data is also the one place that resists inspection, diffing and review — the combination is what makes this worth a record rather than a note.
7. **Evidence from the files:** the magic string `HotDocs Component File` identifies the format; the lookup statements were recovered as strings, not parsed, so the extraction is partial by nature and there may be more entries than were observed. `[FACT]` Both files are exactly 8,192 bytes, consistent with a fixed-size binary container rather than content-sized XML.
8. **Operational effect if left unresolved:** `[REVIEW]` personal data (names, direct-dial numbers) is carried into a new system embedded in template logic, where it is neither reviewable nor maintainable by the people responsible for it, and where stale entries — a departed fee earner's name and number — persist silently and can print on outgoing correspondence. Whether the individuals are current, and what the firm's obligations are in respect of that data, is not determinable from the files.
9. **Classification:** **technical implementation issue** with a data-protection dimension.
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** The technical direction is clear — reference data belongs in maintained data, not in template logic — but the content is personal data about identifiable people. Whether these individuals are current, whether the list may be carried into a new system, and who owns it are the firm's decisions, not technical ones. This record deliberately does not reproduce the extracted entries beyond the single illustrative line already present in the shared-component register.
11. **Recommended migration treatment:** `[INFER]` do not migrate the embedded lookups as logic. Model firm personnel as a maintained reference list, owned and reviewed by the firm, with the document selecting an entry rather than containing the table. Have the business confirm the current list rather than importing the legacy entries — importing would carry forward stale data with no review. Do not modify or delete the legacy binaries. Note that the strings extraction is partial: a complete list must come from the business, not from these files.
12. **Proposed neutral field or rule name:** `firm.personnel[]` (each with `name`, `directDialNumber`, `active`); `author.selectedPersonnelId` on the document; replacing `AuthorType` / `Author` / `AuthorDID`.
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---
## DL-034 — Withholding-tax wording differs between F010 and F011

1. **Decision ID:** DL-034
2. **Topic:** On a failed sale where withholding tax has been paid to the Comptroller of Income Tax, F010 refunds the deposit **without** deduction for that tax and F011 refunds it **taking into account** that tax. The two are economically opposite.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx` line 119
   - `legacy/document-families/f010-option-to-purchase/docx/f010v2.docx` line 102
   - `legacy/document-families/f011-option-under-development/docx/f011.docx` line 110
4. **Legacy field names or clauses involved:** the withholding-tax clause; `OptionAmt`, `OptionExerciseAmt`, `PROPDEPOSIT` (the sum being refunded); `VenNatType`, `VenNat` (the vendor nationality fields that make withholding tax relevant).
5. **Variant A — F010 and F010v2:** `[FACT]` "…the Vendor's liability shall be to refund the deposit in full **without any deduction to take into account** the withholding tax so paid to the Comptroller of Income Tax." `[INFER]` The vendor refunds the whole deposit and bears the withholding tax already remitted.
6. **Variant B — F011:** `[FACT]` "…refund the deposit in full **taking into account** the withholding tax so paid…" `[INFER]` The refund is reduced by the withholding tax, so the purchaser bears it. `[INFER]` The phrase "in full … taking into account" is internally awkward, which leaves open whether F011's drafting is deliberate or a corruption of F010's clause — that ambiguity is itself a reason this needs a lawyer rather than a diff.
7. **Evidence from the files:** the two clauses occupy the same position in the same clause structure of two closely related option templates, and both are present verbatim in the current files. The change is a single inserted/removed negation ("without any deduction to"), so the drafting relationship between them is close.
8. **Operational effect if left unresolved:** `[REVIEW]` two option templates from the same firm allocate the same tax cost to opposite parties. On a foreign-vendor transaction the withholding amount is a percentage of the price, so the difference is material money. If a migration standardises on either wording without instruction, it changes the firm's position on live matters — and if it preserves both, the firm continues issuing inconsistent terms.
9. **Classification:** **document wording issue** and **legal policy issue.**
10. **Whether Claude can safely resolve it:** **No — legal review required.** This is contractual wording with a direct financial consequence, and it is exactly what rule 6 excludes from technical resolution. It is also not safe to assume the majority reading (two files to one) is correct — F010 and F010v2 are near-duplicates of each other, so they are one drafting decision counted twice, not two independent confirmations.
11. **Recommended migration treatment:** `[INFER]` carry both wordings forward **as distinct, labelled clause variants** pending instruction, and do not merge them. Record explicitly that F010/F010v2 are one drafting lineage, so the apparent 2:1 majority is not evidence. Legal must state which allocation is intended, and whether it should differ between a completed property and one under development — there may be a substantive reason F011 differs.
12. **Proposed neutral field or rule name:** clause `option.withholdingTaxRefundTreatment` with variants `refundWithoutDeduction` (F010 lineage) and `refundNetOfWithholdingTax` (F011); `vendor.isNonResident` as the condition that makes the clause operative.
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-035 — Delivery of completion items: at least 14 days before completion versus on completion

1. **Decision ID:** DL-035
2. **Topic:** F010 requires the vendor to deliver completion items at least 14 days before completion; F011 requires delivery on completion. F011 also carries a three-way vacant-possession variant F010 does not have.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx` line 105
   - `legacy/document-families/f010-option-to-purchase/docx/f010v2.docx` line 88
   - `legacy/document-families/f011-option-under-development/docx/f011.docx` lines 72 and 60
4. **Legacy field names or clauses involved:** the delivery-of-items clause; `PropVacancy` (`No TOP` / `Vacant` / `Tenanted`); `PropDevType`; `CompletionDateScheduled`.
5. **Variant A — F010 and F010v2:** `[FACT]` "…shall deliver to the Purchasers' solicitors the following items **at least 14 days before completion**."
6. **Variant B — F011:** `[FACT]` "…shall deliver to the Purchasers' solicitors the following **on completion**." `[INFER]` A property under development may not have the relevant documents available in advance, which would explain the difference — but that is a rationale to be confirmed, not a finding.
   **Variant C — F011's three-way occupancy branch** `[FACT]`: `f011.docx` line 60 is an `«IF» / «ELSE IF PropVacancy = "Vacant"» / «ELSE IF PropVacancy = "Tenanted"»` chain whose first branch covers the `No TOP` case and refers to an Original Agreement and to the Developers — a variant with no counterpart in F010. `[FACT]` Line 114 further guards content with `«IF PropVacancy != "No TOP"»`. `[FACT]` Both constructs are unsupported by the Python pipeline (DL-028), so under that pipeline only the first branch of the chain can render and line 114's content is dropped.
7. **Evidence from the files:** the two clauses are the same clause in the same position with different timing. The F011 branch structure is visible in the extracted body text at the cited lines. `[INFER]` The `No TOP` / Original Agreement / Developers content is genuinely specific to a development sale, so F011's clause set is not simply a stale copy of F010's — the two documents address different transactions and may legitimately differ.
8. **Operational effect if left unresolved:** `[REVIEW]` a purchaser under one template gets 14 days to examine title documents and under the other gets them at completion. That difference determines whether defects can be raised before funds move, so it is a real allocation of risk. Separately, under the Python pipeline F011's occupancy variants collapse to a single branch, so the document may state the wrong delivery arrangement for a `Vacant` or `Tenanted` development sale — a wording error produced by a technical defect.
9. **Classification:** **document wording issue** and **legal policy issue**; the branch-collapse aspect is technical and is DL-028.
10. **Whether Claude can safely resolve it:** **No — legal review required.** Delivery timing is a contractual term allocating risk. Unlike DL-034, there is a plausible substantive reason for the two documents to differ, so the correct outcome may be to keep both — but only legal can say that, and only legal can confirm F011's three-way variant wording.
11. **Recommended migration treatment:** `[INFER]` keep the two documents' delivery clauses as separate, labelled variants — do not standardise. Have legal confirm that the difference is intended and that F011's development-specific branches are correct as drafted. Fixing DL-028 is a prerequisite: until the evaluator supports `ELSE IF` and `!=`, F011 cannot render its variants correctly regardless of what legal decides, and DL-019 must settle where the `No TOP` state lives.
12. **Proposed neutral field or rule name:** clause `option.completionItemsDeliveryTiming` with variants `atLeast14DaysBeforeCompletion` (F010) and `onCompletion` (F011); condition `property.developmentStatus` (per DL-019).
13. **Status:** Awaiting legal review.
14. **Final decision:** *(blank — legal review)*

---

## DL-036 — Singular and plural party wording

1. **Decision ID:** DL-036
2. **Topic:** Templates mix singular and plural forms for the parties, and party names are joined into running text by three different mechanisms, so the surrounding grammar cannot adapt to the number of parties.
3. **Affected documents and exact source files:**
   - `legacy/document-families/f010-option-to-purchase/docx/f010.docx`, `.../f010v2.docx` ("the Purchasers' solicitors" alongside singular "the Vendor's liability")
   - `legacy/document-families/f011-option-under-development/docx/f011.docx` (same mixture)
   - `legacy/document-families/f060-sale-proceeds-authority/docx/f060.docx` lines 4, 20, 43–48 (`«VENAMECOMP»`, "our Property", `«REPEAT Vendor Details»«VenName»«END REPEAT»`)
   - `legacy/shared-components/info/info.docx` lines 7–35, 55–77
   - `legacy/document-families/f010-option-to-purchase/cmp/f010.cmp` (`VENNAMECOMP`, `PURNAMECOMP`)
4. **Legacy field names or clauses involved:** `VENNAMECOMP`, `PURNAMECOMP`, `VENAMECOMP`, `VenName`, `PurName`, `«REPEAT … :A, B, & C»`, `FORMAT "A, B and C"`, `VenNumber`, `VenNo`, `PurNo`.
5. **Variant A — fixed plural:** `[FACT]` F010, F010v2 and F011 use "the Purchasers' solicitors" — plural possessive — regardless of how many purchasers there are. `[INFER]` With one purchaser the document is grammatically wrong; the firm has evidently accepted this.
6. **Variant B — fixed singular:** `[FACT]` the same documents use "the Vendor's liability" (DL-034's clause) — singular possessive — regardless of how many vendors. `[FACT]` F060 writes "our Property" and "we hereby instruct", first-person plural, while addressing a vendor block that may hold one name.
   **Variant C — joined names in running text, three mechanisms** `[FACT]`: the `«REPEAT … :A, B, & C»` join form; the `VENNAMECOMP`/`PURNAMECOMP`/`VENAMECOMP` computations with `FORMAT "A, B and C"`; and plain `«REPEAT»` blocks listing names on separate lines. `[INFER]` The joined forms insert one or several names into a sentence whose verbs and possessives are fixed, so the grammar can only ever be right for one arity.
7. **Evidence from the files:** singular and plural possessives coexist in the same document for the two party roles, and the party lists are genuinely variable-length (`VenNumber`, `VenNo`, `PurNo`, `LIMIT` — DL-024). `[INFER]` No template contains any number-agreement conditional — there is no `«IF»` on a party count anywhere — so the mismatch is unhandled rather than handled inconsistently.
8. **Operational effect if left unresolved:** `[INFER]` client-facing legal documents contain grammatical mismatches — "the Purchasers' solicitors" on a single-purchaser option, "the Vendor's liability" where there are two vendors. This is a presentation-quality defect on documents that go to the other side and reflects on the firm. It does not change the meaning: legal documents conventionally treat singular and plural as interchangeable, often expressly, so the risk is to credibility rather than to construction.
9. **Classification:** **document wording issue.**
10. **Whether Claude can safely resolve it:** **No — business owner confirmation required.** Although the mismatch is grammatical rather than substantive, correcting it means changing the text of contractual documents, and rule 6 keeps contractual wording out of technical resolution. The business (with legal if it prefers) should decide whether to invest in number agreement at all — many firms deliberately keep fixed forms and rely on an interpretation clause, which is a legitimate answer and cheaper than the alternative. This is routed to business rather than legal because the question is whether to do the work, not what the law requires; if the business decides to change clause text, legal should approve the result.
11. **Recommended migration treatment:** `[INFER]` present the options rather than choosing: (a) keep fixed forms and confirm each document carries an interpretation clause covering number; or (b) make possessives and verbs agree with the party count, which the shared model supports once party lists are variable-length (DL-023) and counts are derived (DL-024). If (b), the single joined-names value proposed at DL-017 should carry the arity so agreement is derivable at each use site. Do not change any clause text before the business decides.
12. **Proposed neutral field or rule name:** `vendor.parties[]`, `purchaser.parties[]` with derived `vendor.isPlural`, `purchaser.isPlural`; presentation rule `wording.numberAgreement` (`fixedForms` | `agreeWithPartyCount`).
13. **Status:** Awaiting business confirmation.
14. **Final decision:** *(blank — business owner)*

---

# Summary tables

## A. Safe technical decisions Claude recommends accepting

All entries below are **proposed** technical resolutions. Each changes only naming, structure, presentation or tooling behaviour — never a rate, a percentage, a clause's wording, or a legal consequence. Nothing under `legacy/` is modified by any of them. Each is stated in element 14 of its record.

| ID | Proposed technical decision | Basis in the files | Caveat |
|---|---|---|---|
| DL-003 | Name the vendor account "Completion Account to Vendor Client"; keep the two legacy titles as aliases | Footer, deduction arithmetic and dialog list are all vendor-side; the CMP/`dc:title` name duplicates F050's footer | Reversible if the firm genuinely calls it "to Purchaser" |
| DL-008 | Completion period is held in weeks; the date→period conversion divides by 7 | Field prompt says weeks; the forward branch multiplies by 7; F010/F011 include the `/7` | Settles the **unit** only — the anchor date is DL-007 (legal) |
| DL-015 | Migrate `RdemptionType` and `RedemptionType` as two separate fields; never merge them | Disjoint option sets; multi- vs single-select; `RedemptionType` nested inside `RdemptionType = "Loan"` | The important finding is the negative one: merging would silently drop the CPF branch |
| DL-016 | Prompt is spelled `Commercial`; values are `residential` \| `commercial` | All five option *names* are already correct; the misspelling is prompt-only plus one dead condition | Do not "fix" by renaming values — that breaks working conditions |
| DL-017 | `VENAMECOMP` and `VENNAMECOMP` are one derived value, `vendor.namesJoined` | Same purpose; `PURNAMECOMP` confirms the spelling pattern; F060 uses the same joined+itemised pattern as F010/F011 | Conditional on the join format being identical in all four copies; any divergence → DL-036 |
| DL-018 | One naming convention (`lowerCamelCase` dotted paths); no two names differ only by case | The two casings would collide silently on library merge | Naming only — the GST-inclusion difference is DL-005/DL-012 |
| DL-020 | Bidirectional quantities: one stored value plus an input-side marker, one rule for both directions, round-trip assertion | Twelve `*Temp` fields, three computations, two proven non-inverse pairs | Representation only — the arithmetic is DL-006/007/008/010 |
| DL-022 | One shared data dictionary; one concept, one definition; no document redefines a field | 450 definitions → 172 names → 117 shared; five of this log's calculation defects exist only because of duplication | Consolidating any differing field is **blocked** until its own record closes |
| DL-023 | Variable-length lists per party role; `LIMIT` and `*CLEANUPCOMP` are artefacts, not rules | Two mutually exclusive repeat mechanisms for the same dialogs; the Python already collapses both to lists | Join conjunction preserved as-is |
| DL-024 | Counts derived from list length; `VenNo`/`PurNo`/`VenNumber`/`PropCTNo` not migrated as inputs | Two naming schemes for one quantity; `COUNT()` available; count exists only to size a fixed grid | Legacy count that disagrees with record count → error, not silent preference |
| DL-025 | Separate value from presentation; declared type and precision per field, presentation profile per use site | `:09` truncates a fractional rate; `MonthlyMaintenance` formatted on one account and not the other; three date patterns | **Not verified by generating a document** — no interpreter available |
| DL-027 | Fields that gate content must be askable: migrate `encumbrances.typesToRedeem[]` as a required question; exclude `BankVenSolPC` | `RdemptionType` gates three sections of `info.docx` and is in no `info` dialog; F055 already asks it | Add a structural check for the general class of defect |
| DL-028 | Evaluator supports the full legacy grammar; unparseable conditions abort with a report instead of evaluating false | `ELSE IF`, `!=`, `!ANSWERED`, `AND` all present in the artefacts; `_evaluate_condition` returns `False` by default | Capability and failure mode only — decides no branch's content |
| DL-029 | Do not migrate F010 v1's scaffolding, `PropAddress` or `propame`; remove the stray `test` from **both** versions | Block prints its own test thresholds as prose; the two fields are referenced only there; `test` is in v2 too | The missing `«ELSE»` is DL-030 (legal); which version is live is DL-001 (business) |

**Count: 14.**

## B. Decisions requiring business-owner confirmation

| ID | Question for the business owner | Why it cannot be settled from the files |
|---|---|---|
| DL-001 | Which Option to Purchase does the firm issue — F010 or F010v2? Is v1 still needed for matters already opened on it? | Same `REGISTER`, different `TEMPLATE_ID`, identical footers; no version control |
| DL-002 | Is F050a a replacement for F050 or an annexure / alternate-scenario form? | Only four differences, one of them the 9% GST option; the `a` suffix is ambiguous in practice |
| DL-012 | Is anything outside this repository consuming F055's `SalesLessRentEtc` / `PurCompletionTotal`? | They are uninvoked in `f055.docx`, but the wider HotDocs library is not here |
| DL-019 | Is "No TOP" an occupancy state or a development state, and should the intake sheet capture it? | Present in one library of eight; changing it changes what fee earners are asked |
| DL-021 | Is the matter-management integration live, and must the migrated system reproduce it? | The `mlTe_`/`mlDa_` consumers are here; the source system is not |
| DL-026 | **Did the four `*Calculate` dialogs ever run?** Were GST, monthly maintenance and the apportionments computed or typed in? | Requires HotDocs runtime behaviour plus knowledge of actual practice — neither is in the repository |
| DL-031 | Where does letterhead actually come from, and is the author/DID lookup still needed and current? | `i-hd.docx` is empty; its only reference is in dead scaffolding; the logic is in an unparseable binary |
| DL-032 | **Do further templates exist outside this repository?** | `i-yf` is complete and referenced by nothing; five distinct `REGISTER` values suggest a wider library |
| DL-033 | May the embedded personnel list be carried forward, and who owns it? Which entries are current? | Personal data about identifiable people; strings extraction is partial by nature |
| DL-036 | Invest in singular/plural agreement, or keep fixed forms and rely on an interpretation clause? | A cost/quality choice about contractual text; if text changes, legal should approve the result |

**Count: 10.**

## C. Decisions requiring legal review

| ID | Question for legal | Money or risk at stake |
|---|---|---|
| DL-004 | Which GST rates apply to which transactions, with effective dates? F055 offers only 3/4/5% | Up to 9% of the sale price, absent from the vendor's account |
| DL-005 | Does GST apply, on what base, borne by whom, and when? No library tests applicability; F050 defaults to 7% | An unattended residential interview overstates the purchaser's liability by 7% |
| DL-006 | Is a period stated in days inclusive of the day of the option? | Whether an option exercised on the last day is in time |
| DL-007 | Is completion anchored on option **expiry** or option **exercise**? | Every figure keyed to completion; whether a party is in default |
| DL-009 | Which party bears completion day for apportionment purposes? | One day of property tax, maintenance and rent; the two accounts cannot currently reconcile |
| DL-010 | Is the sum payable on exercise net of the option money? The clause says yes, the script says no | The option money, on every option issued |
| DL-011 | What comprises the deposit, and which components are credited in which account? | `PROPDEPOSIT` prints on both accounts meaning different money |
| DL-013 | Are stakeheld option monies released to the vendor at completion, and on what condition? | Typically 4–9% of the price — the largest single exposure in this log |
| DL-014 | Apportionment method, period basis and rounding for property tax, maintenance and rent | Amounts owed between the parties on every completion |
| DL-030 | Approve the sale-price clause wording for both branches. **F010 v1 may have issued residential options with no stated price** | Whether those options were complete; past matters |
| DL-034 | Is the deposit refunded without deduction for withholding tax (F010) or net of it (F011)? | A percentage of the price on foreign-vendor transactions |
| DL-035 | Is the delivery-timing difference intended (14 days before vs on completion)? Confirm F011's development-specific branches | Whether the purchaser can raise title defects before funds move |

**Count: 12.**

## D. Legacy defects that should not be migrated

| ID | What is excluded | Why |
|---|---|---|
| DL-029 | F010 v1's scaffolding block; fields `PropAddress`, `propame`; the stray literal `test` in **both** versions | Placeholder prose that prints its own test thresholds; the two fields have no other consumer |
| DL-016 | The prompt spelling `Commericial`, and the dead condition `«IF PropType = "Commericial"»` | No option is named `Commericial`; the condition can never be true |
| DL-015 | The field name `RdemptionType` (kept as an alias only) | Misspelling; but the **field** is retained and must never be merged with `RedemptionType` |
| DL-017 | The duplicate name `VENAMECOMP` (alias only) | Same derived value as `VENNAMECOMP` |
| DL-018 | F055's `SalesLessRentEtc` | Uninvoked, and omits GST that the F050 equivalent includes — subject to DL-012 |
| DL-012 | F055's `PurCompletionTotal` | Uninvoked; its name collides with F050's live total while carrying a different definition |
| DL-020 | The twelve `*Temp` fields as fields | Artefacts of the bidirectional pattern; replaced by a value plus an input-side marker |
| DL-023 | `LIMIT` scripts and `*CLEANUPCOMP` computations | Artefacts of the fixed-grid repeat; unnecessary with variable-length lists |
| DL-024 | `VenNo`, `PurNo`, `VenNumber`, `PropCTNo` as input fields (aliases only) | Derivable as list length; as inputs they can contradict the records |
| DL-025 | The format spec `:09` on `PropTaxRate`; unformatted money | `:09` truncates a fractional rate — a loss of value, not a presentation choice |
| DL-027 | `BankVenSolPC` | Defined, in no dialog, referenced by nothing |
| DL-013 | The `«SET Field TO 0»`-in-document-body pattern | Calculation state mutated from template text; also unimplemented by the pipeline. **Mechanism excluded; the entitlement rule is DL-013 and is open** |
| DL-021 | `mlTe_*` / `mlDa_*` as fields | Replaced by ordinary inputs plus a named integration point — subject to DL-021 |
| DL-031 | `i-hd` as a content include | The DOCX is empty and has no media; its only reference is in deleted scaffolding |
| DL-033 | The embedded author/DID lookup tables as template logic | Personal data belongs in a maintained reference list — subject to DL-033 |

Nothing in this table has been deleted from `legacy/`. Exclusion means "not carried into the migrated system", and every entry remains available as historical evidence.

## E. Proposed canonical field-name corrections

All **proposed**. Legacy names are retained as aliases so provenance back to `legacy/` stays traceable, and so a legacy `.anx` can still be interpreted.

| Legacy name(s) | Proposed canonical name | Record | Note |
|---|---|---|---|
| `RdemptionType` | `encumbrances.typesToRedeem[]` (`cpfCharge` \| `bankLoan`) | DL-015, DL-027 | Multi-select; gates the CPF / loan / borrower sections; must be askable |
| `RedemptionType` | `encumbrances.bankFacilityType` (`overdraft` \| `housingLoan`) | DL-015 | Single-select; **distinct** from the above |
| `PropType` (+ prompt `Commericial`) | `property.useType` (`residential` \| `commercial`) | DL-016 | Prompt spelled correctly; values unchanged in meaning |
| `VENAMECOMP`, `VENNAMECOMP` | `vendor.namesJoined` | DL-017 | Derived; `PURNAMECOMP` → `purchaser.namesJoined` |
| `SALESLESSRENTETC` | `completionAccount.purchaser.priceLessCredits` | DL-018 | F055's `SalesLessRentEtc` excluded (DL-012) |
| `PurCompletionTotal` (F050) | `completionAccount.purchaser.balancePayable` | DL-012 | F055's same-named computation excluded |
| `CompletionTotal`, `CalculateCompTemp1` | `completionAccount.vendor.netProceeds`, `…​.proceedsBeforeApportionments` | DL-012 | |
| `PropVacancy` (+ `No TOP`), `PropDevType` | `property.occupancy` (`vacant` \| `tenanted`) + `property.developmentStatus` (`preTOP` \| `topIssued` \| `titleIssued`) | DL-019 | Splits two concepts — **awaiting business** |
| `PropAdd`, `PropAddress` | `property.address` | DL-001, DL-029 | `PropAddress` excluded |
| `OptionAmt` | `option.bookingFeeAmount` | DL-010 | |
| `OptionPercentage` | `option.depositPercent` | DL-010 | |
| `OptionExerciseAmt` | `option.amountPayableOnExercise` | DL-010 | Formula open — legal |
| `OptionPeriod` / `OptionPeriodTemp` | `option.periodDays` + `option.periodInputSide` | DL-006, DL-020 | |
| `OptionExpiryDate` / `…Temp` | `option.expiryDate` | DL-006, DL-020 | |
| `CompletionPeriod` / `…Temp` | `completion.periodWeeks` + `completion.periodInputSide` | DL-008, DL-020 | Unit settled; anchor open |
| `CompletionDateScheduled` / `…Temp` | `completion.scheduledDate` | DL-007, DL-025 | Most duplicated field in the codebase (8 libraries) |
| `PROPDEPOSIT` | `deposit.components[]` + `deposit.amountCreditedAtCompletion` | DL-011, DL-013 | Itemised — composition open |
| `GSTRate`, `GST` | `tax.gstRatePercent`, `tax.gstAmount` (+ `tax.gstApplicable`, `tax.gstBaseAmount`) | DL-004, DL-005 | Rate from a dated table; no default |
| `PropTaxRate`, `PropTaxAV`, `PROPTAXAMT`, `PropTaxPeriod` | `propertyTax.ratePercent`, `.annualValueAmount`, `.annualAmount`, `.paymentPeriod` | DL-014, DL-025 | |
| `MaintenanceFee`, `MaintenancePeriod`, `MonthlyMaintenance` | `maintenance.feeAmount`, `.feePeriod`, `.monthlyAmount` | DL-014, DL-025 | |
| `Rent`, `RentPeriod` | `rent.amount`, `rent.period` | DL-014 | |
| `six month` / `six monthly` | period enum `month` \| `quarter` \| `halfYear` \| `year` | DL-014, DL-025 | One spelling for one period |
| `RedemptionOverdraftAmt`, `RedemptionHousingLoanAmt`, `REDEMPTIONTOTALAMT` | `encumbrances.overdraftAmount`, `.housingLoanAmount`, `.redemptionTotalAmount` | DL-012, DL-028 | |
| `VenNo`, `VenNumber`, `PurNo`, `PropCTNo` | derived `vendor.parties.length`, `purchaser.parties.length`, `property.titles.length` | DL-024 | Not migrated as inputs |
| `Vendor Details`, `Purchaser Details`, `Property Title Details` | `vendor.parties[]`, `purchaser.parties[]`, `property.titles[]` | DL-023 | Variable length |
| `mlTe_MatterNo` | `matter.reference` | DL-021 | Integration point, not a field family |
| `AuthorType`, `Author`, `AuthorDID` | `firm.personnel[]` + `author.selectedPersonnelId` | DL-031, DL-033 | Reference data, not template logic |
| `ENCL2`, `CC` | `letter.hasEnclosures`, `letter.copyTo[]` | DL-032 | |
| `BankVenSolPC`, `PropAddress`, `propame` | *(excluded)* | DL-027, DL-029 | No consumer |

General conventions proposed: `lowerCamelCase` dotted paths; no `ALLCAPS`; no two names differing only by case (DL-018); every legacy name recorded as an alias (DL-022).

---

# Questions for the legal subject-matter expert

Ordered by the amount of money or risk each controls. Each maps to a record above.

1. **Stakeheld option monies (DL-013).** On completion, are option monies held in stakeholding released to the vendor? On what condition? The vendor's account currently subtracts the exercise payment inside the deposit and then adds it back, with the zeroing performed by a directive in the document body — and that directive is not implemented by the pipeline, so a non-stakeheld matter may overstate the vendor's proceeds by the full exercise payment (typically 4–9% of the price).
2. **GST applicability, base and incidence (DL-005), and the applicable rates (DL-004).** Does GST apply to a given transaction, on what base, borne by which party, and at what point? No library tests applicability, all compute on the full sale price, and F050 defaults the rate to 7% — so an unattended residential interview can produce an account overstating the purchaser's liability by 7%. Separately, F055 offers only 3%, 4% and 5%, so a vendor's account cannot state GST at the current rate. Please supply the rates with their effective dates and the rule for selecting between them.
3. **Completion date anchor (DL-007).** Is the scheduled completion date computed from the **expiry** of the option or from its **exercise**? The option templates use expiry (via a dialog script) and the information summary uses exercise (via a computation). They coincide only if the purchaser exercises on the final day. Every figure keyed to completion moves with the answer.
4. **Sum payable on exercise (DL-010).** Is it the deposit percentage of the price **less** the option money? The printed clause says "less the Option money"; the script that produces the printed figure does not deduct it. Which of the document's two statements is authoritative?
5. **Deposit composition (DL-011).** What comprises the deposit, and which components are credited in the purchaser's account and in the vendor's? `PROPDEPOSIT` is printed on both accounts as booking fee plus exercise payment, but after each account's surrounding arithmetic it denotes different money. Are there deposit components beyond these two that the documents should be able to represent?
6. **Apportionment: who bears completion day (DL-009)?** The purchaser's account apportions from the day **after** completion; the vendor's from completion day **itself**. As drafted the two accounts for one matter cannot reconcile.
7. **Apportionment method and rounding (DL-014).** Confirm the method (whole months plus residual days), the treatment of part-months, and the rounding, for property tax, maintenance/sinking fund and rent. Confirm also that annual property tax is the IRAS Annual Value multiplied by the rate.
8. **Option period day count (DL-006).** Is a period stated in days inclusive of the day of the option? F010 counts inclusively in one direction and exclusively in the other, so its stated period and stated expiry date can differ by a day — which decides whether an exercise on the last day is in time.
9. **Withholding tax on a failed sale (DL-034).** Is the deposit refunded in full **without** deduction for withholding tax paid to the Comptroller (F010/F010v2) or **net of** it (F011)? Please note F010 and F010v2 are near-duplicates, so they are one drafting decision, not two independent confirmations — there is no majority here.
10. **Sale-price clause wording, and a matter to consider about past matters (DL-030).** Please approve the wording of the sale-price clause for both the residential and commercial branches. Separately, and for your consideration rather than ours: F010 v1 encloses **both** sale-price paragraphs in a `PropType = "Commercial"` condition with no alternative branch, so a residential option generated from v1 states no purchase price at all. F010v2 adds the missing branch. Whether v1 was used for residential matters is a question for the business (DL-001); the consequence for any such matter is one we are flagging to you rather than resolving.
11. **Delivery of completion items (DL-035).** Is the difference intended — F010 requires delivery at least 14 days before completion, F011 on completion? A development sale may not have the documents available in advance, which would explain it, but we should not assume so. Please also confirm F011's three-way occupancy variant (the pre-TOP branch referring to the Original Agreement and the Developers) is correct as drafted.
12. **Number agreement in party references (DL-036).** Templates use "the Purchasers' solicitors" (plural) and "the Vendor's liability" (singular) irrespective of how many parties there are. Do these documents carry an interpretation clause covering number, so fixed forms are acceptable? If we make the wording agree with the party count instead, we would ask you to approve the resulting text.

