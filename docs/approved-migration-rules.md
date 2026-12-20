# Approved Migration Rules

Consolidated, **confirmed** rules for the HotDocs → Claude-skill migration. Supersedes earlier assumptions in
[`document-register.md`](document-register.md), [`shared-component-register.md`](shared-component-register.md) and
[`decision-log.md`](decision-log.md) wherever they conflict.

**Status:** approved. These are implementation inputs, not open questions. Historical questions that are now
answered are not restated here — see the decision log for provenance.

**Sources referenced below**

| Tag | Meaning |
|---|---|
| `TP-n` | Lawyer's answer to question *n* in `docs/review/2026-08-20_Questions from TP.docx` — **confirmed business rule** |
| `PD-n` | Project decision *n* supplied by the business owner (overrides earlier analysis) |
| `DL-nnn` | Decision-log record, now closed by a `TP`/`PD` source |
| file path | Read directly out of `legacy/` |

Field names below are the **legacy** names, because they are what `legacy/` and the `.anx` answer files actually
contain. Proposed neutral names, where one exists, are cited from the decision log so the data model can adopt them.

Nothing under `legacy/` is modified by this document.

---

## Governance rules

### AMR-001 — Canonical legacy sources

- **Rule:** Exactly one legacy source per document family. `f010v2` and `f050a` are **out of scope** — not migrated, not diffed, not consulted.
- **Applies to:** all families.
- **Source:** `PD-1`, `PD-2`; closes `DL-001`, `DL-002`.
- **Input fields:** —
- **Derived fields:** —
- **Implementation note:** Canonical set is `f010`, `f011`, `f050`, `f055`, `f060`, `info`. Two consequences of using `f010` (not v2) as the Option source: (a) `PropAddress` and `propame` exist in `f010.cmp` but are referenced **only** inside the developer test block (`«IF OptionAmt > 5000»` … `test` … `less than 5000`) and the misspelled `«IF PropType = "Commericial"»` placeholder table — exclude all of it from the data model and from the migrated body (`DL-029`); (b) `f010`'s sale-price/GST block has no `«ELSE»`, so a non-commercial option prints no sale price at all (`DL-030`) — resolved as a control-flow defect by **AMR-023**.

### AMR-002 — Client wording is the source of truth

- **Rule:** The supplied DOCX wording is authoritative and is migrated verbatim. Do not modernise, harmonise or correct substantive clauses. Where F010 and F011 word the same concept differently, **both wordings are preserved**, each in its own document.
- **Applies to:** all documents; specifically the Conditions of Sale 1999 reference, other historical statutory and government-body references, withholding-tax clauses, the foreign-purchaser / Residential Property Act warranty, and corporate execution wording.
- **Source:** `PD-4`, `PD-5`, `TP-11`, `TP-14`, `TP-17`, `TP-18`; closes `DL-030` (wording only), `DL-034`, `DL-035`.
- **Input fields:** existing clause-gating fields only — `VenType`, `PurType` (execution blocks); `PropFlatType` + `PropType` (RPA warranty); vendor residency as worded in F010 cl. 21 / F011 cl. 22.
- **Derived fields:** —
- **Implementation note:** The F010/F011 withholding-tax divergence ("without any deduction" vs "taking into account") and the delivery-timing divergence ("at least 14 days before completion" vs "on completion") are **not** defects to reconcile — they are per-document wording. Keep them as document-scoped clause text, never as one shared clause with a variant flag. The RPA warranty keeps its legacy trigger `PropFlatType = "Landed" AND PropType = "Residential"`, so the rule engine **must** support `AND` (`DL-028`; `process_template.py` silently drops it).

### AMR-003 — Lawyer's rules govern; worked-example arithmetic does not

- **Rule:** Where a worked example in the lawyer's response contradicts the stated rule, the **rule** is implemented and the example is treated as a typo.
- **Applies to:** all calculation rules below.
- **Source:** `PD-6`.
- **Input fields:** —
- **Derived fields:** —
- **Implementation note:** Known typos, for reviewer confidence: `TP-1` "1/8/2026 + 14 days = 25/8/2026" (is 15/8/2026); `TP-3` second worked example "100,000 − 1,000 = 24,000" (is 99,000); `TP-6` "100 x 14/32" (is 14/31); `TP-2` reverse example is labelled "Option Period" and carries copy-pasted dates from `TP-1`, but its figure (66 days) is correct for 20/8/2026 → 25/10/2026. Do **not** build eval fixtures from these example numbers — build them from the rules.

---

## Option and deposit rules

### AMR-004 — Option expiry ⇄ option period (bidirectional, exclusive count)

- **Rule:** Whichever side the user enters, derive the other. `OptionExpiryDate = OptionDate + OptionPeriod days`; `OptionPeriod = OptionExpiryDate − OptionDate`. No `+1`.
- **Applies to:** F010, F011, `info`.
- **Source:** `TP-1`; closes `DL-006`.
- **Input fields:** `OptionDate`, plus **exactly one** of `OptionPeriodTemp` (days) or `OptionExpiryDateTemp` (date).
- **Derived fields:** `OptionPeriod`, `OptionExpiryDate` (whichever was not entered).
- **Implementation note:** The exclusive convention makes the pair round-trip losslessly, so store both and re-derive on either edit. F010's `OPTIONPERIOD` computation adds `+1` to the reverse direction — **that `+1` is not migrated**; F011 and `info` already match this rule. Keep the `*Temp` input-side pattern (`DL-020`) but record which side the user supplied (proposed `option.periodInputSide`) rather than inferring it from `ANSWERED(...)` at render time.

### AMR-005 — Completion date ⇄ completion period, anchored on the exercise date

- **Rule:** The anchor is **`OptionExerciseDate`**, never `OptionExpiryDate`. The canonical model **always** stores `OptionExerciseDate` and `CompletionDateScheduled`. The user's actual input is preserved:
  - **period entered** → store the entered `CompletionPeriod` in **weeks** as given, and derive `CompletionDateScheduled = OptionExerciseDate + (CompletionPeriod × 7) days`;
  - **date entered** → store `CompletionDateScheduled` as given, and derive the exact elapsed duration **in days** for internal use only.
- **Applies to:** F010, F011, `info`; every downstream date in F050, F055, F060.
- **Source:** `TP-2`, `PD-8`, `TA-4`; closes `DL-007`, `DL-008`.
- **Input fields:** `OptionExerciseDate`, plus exactly one of `CompletionPeriodTemp` (weeks) or `CompletionDateScheduledTemp` (date); plus the input-side marker.
- **Derived fields:** `CompletionDateScheduled` or the internal elapsed-days duration, whichever was not entered.
- **Implementation note:** A derived day count is **never** written into `CompletionPeriod` and never rendered into a clause that reads "«CompletionPeriod» weeks". When the date is the entered side, F010/F011 already print the fixed date via `ANSWERED(CompletionDateScheduled)`, so the weeks figure is not rendered at all — display is a per-document rendering decision, not a schema concern (`TA-4`). F010's `Completion Period Details` dialog anchors on `OptionExpiryDateTemp` — **not migrated**; the `COMPLETIONPERIOD` computation's exercise-date anchor becomes the single rule for both documents and the intake sheet. `info.cmp`'s reverse branch omits the `/7` (`DL-008`) and is not migrated; under this rule no weeks value is derived from dates at all, so the unit bug cannot recur.

### AMR-006 — Deposit ⇄ deposit percentage; amount payable on exercise

- **Rule:** Deposit may be entered as a percentage **or** an amount; derive the other from `PropPrice`. Then `amount payable on exercise = Deposit − Option Fee`.
- **Applies to:** F010, F011, `info`; consumed by F050, F055.
- **Source:** `TP-3`, `PD-8`; closes `DL-010`, `DL-011`.
- **Input fields:** `PropPrice`, `OptionAmt` (the Option fee / booking fee), plus exactly one of `OptionPercentageTemp` or a directly entered deposit amount.
- **Derived fields:** `OptionPercentage`, total deposit (`PropPrice × OptionPercentage / 100`), `OptionExerciseAmt` = deposit − `OptionAmt`.
- **Implementation note:** The legacy `OPTIONEXERCISEAMT` computation (`((PropPrice * OptionPercentage) / 100) - OptionAmt`) is correct and matches the F010 clause "less the Option money". The `Sale Price Details` **dialog** script omits the subtraction — not migrated. The legacy model has no field for a user-entered deposit *amount* (only `OptionExerciseAmtTemp`, the net figure); the data model needs an explicit gross deposit field so the amount-entered direction is expressible. Note the identity `PROPDEPOSIT = OptionAmt + OptionExerciseAmt = total deposit`, which is a useful invariant to assert in evals.

### AMR-007 — Deposit presentation in the completion accounts

- **Rule:** Both completion accounts show the deposit as a single figure comprising the Option fee plus the amount paid on exercise. In **F055** the label is corrected to **"Deposit (Option fee + fee paid on exercise of option)"**.
- **Applies to:** F050, F055.
- **Source:** `TP-4`, `PD-8`.
- **Input fields:** `OptionAmt`, `OptionExerciseAmt` (per AMR-006).
- **Derived fields:** `PROPDEPOSIT`.
- **Implementation note:** This is the **only** F055 wording change authorised. Legacy F055 reads "Option Fee + Deposit (paid on exercise of Option)" (`legacy/document-families/f055-vendor-completion-account/docx/f055.docx`), which mislabels the components; F050's existing "Deposit Paid (Option Fee + Amount paid on exercise of Option)" already conforms and is left alone. The figure itself does not change.

### AMR-008 — Stakeheld option monies are added back in F055

- **Rule:** Option monies held in stakeholding are added back to the vendor's total. This is **not** double counting — the stakeheld sum is the vendor's money, part of the deposit, and the account exists to tell the vendor what they receive.
- **Applies to:** F055.
- **Source:** `TP-4`, `PD-8`; closes `DL-013`.
- **Input fields:** `OptionStakeholdingType` (Yes/No).
- **Derived fields:** stakeholding release amount, equal to `OptionExerciseAmt`.
- **Implementation note:** Legacy F055 reuses `«OptionExerciseAmt»` for the release line **and** zeroes that same field in the `«ELSE»` branch (`«SET OptionExerciseAmt TO 0»`), while `PROPDEPOSIT = OptionAmt + OptionExerciseAmt` reads it too. That makes the deposit line depend on evaluation order and silently understate it whenever stakeholding is "No". Give the release its **own** derived field and never mutate the deposit component. `process_template.py` implements no `«SET»` at all, so this bug is latent rather than observed.

---

## Completion-account rules

### AMR-009 — Apportionment starts one day after completion

- **Rule:** The vendor bears the scheduled completion date; the purchaser's apportionment starts the **following day**. Apportionment start `[A]` = `CompletionDateScheduled + 1 day`, applied identically to rent, property tax, maintenance and any other outgoing, in **both** accounts.
- **Applies to:** F050, F055.
- **Source:** `TP-5`, `PD-8`; closes `DL-009`.
- **Input fields:** `CompletionDateScheduled` (per AMR-005).
- **Derived fields:** apportionment start date `[A]`.
- **Implementation note:** F050 already renders `«CompletionDateScheduled + 1 DAYS»`; **F055 does not** — its three apportionment lines read `«CompletionDateScheduled»`. F055 is corrected to `+ 1 DAYS` so the two accounts reconcile by construction. This is a rule correction, not a wording change: the printed sentence is unchanged apart from the date it resolves to. One shared derived field must feed every apportioned line in both documents.

### AMR-010 — Apportionment methodology (whole months + boundary day fractions)

- **Rule:** For start `[A]` and end `[B]`, compute three multipliers and apply them to the monthly amount:
  `Apportionment = monthlyAmount × (X + Y + Z)`.

  Let `A2` = days in month of `[A]`, `B2` = days in month of `[B]`, `A1 = A2 − dd[A] + 1`, `B1 = dd[B]`, and `M = 12 × (yyyy[B] − yyyy[A]) + MM[B] − MM[A]`. `firstA` = `dd[A]` is the 1st; `lastB` = `dd[B]` is the last day of its month.

  | Case | X | Y | Z |
  |---|---|---|---|
  | same month and year, and **not** (`firstA` and `lastB`) | 0 | `(dd[B] − dd[A] + 1) / A2` | 0 |
  | `firstA` and `lastB` | `M + 1` | 0 | 0 |
  | not `firstA`, and `lastB` | `M` | `A1 / A2` | 0 |
  | `firstA`, and not `lastB` | `M` | 0 | `B1 / B2` |
  | not `firstA`, and not `lastB` | `M − 1` | `A1 / A2` | `B1 / B2` |

- **Applies to:** F050, F055 — rent, property tax, maintenance/sinking fund.
- **Source:** `TP-6`, `PD-8`; closes `DL-014`.
- **Input fields:** `[A]` (AMR-009), `[B]` and the monthly amount (AMR-011).
- **Derived fields:** per apportioned line — `[A]`, `[B]`, `X` (whole months), the first partial month as **numerator and denominator** (`Y` = `A1`/`A2`), the final partial month as **numerator and denominator** (`Z` = `B1`/`B2`), and the money result (legacy `RentApportion`, `PropTaxApportion`, `MaintenanceApportion`).
- **Implementation note:** This **replaces** the legacy formula entirely. Legacy computes `charge − (charge × elapsedDays / periodDays)` from a plain day count (`RentPeriodCalculate`, `PropTaxCalculate`, `MaintenanceAmtCalculate` in `f050.cmp`/`f055.cmp`); that is a different quantity and is not migrated. Actual calendar month lengths are used throughout, so leap years need no special case. The lawyer's table tabulates only a single year rollover (`MM[B] + 12 − MM[A]`); **assumption stated:** `M` generalises to `12 × (yyyy[B] − yyyy[A]) + MM[B] − MM[A]`, which reproduces all twelve tabulated rows. Store the numerators and denominators, not just their quotients, so either presentation form can be rendered without recomputation (`TA-5`). Money is rounded once, at the line item, to 2 dp half-up; the multipliers themselves are not rounded (`TA-3`).

### AMR-011 — Monthly amount and period end date per apportioned item

- **Rule:** Each apportioned item is entered as a charge plus its billing period; the monthly amount and the period end date `[B]` are derived. `monthly = periodCharge / monthsInPeriod`; `[B] = periodStart + monthsInPeriod months − 1 day`. Period enum `ONE | TWO | THREE | FOUR` = monthly | quarterly | half-yearly | annual = 1 | 3 | 6 | 12 months.
- **Applies to:** F050, F055; intake in `info`.
- **Source:** `f050.cmp` dialogs `RentPeriodCalculate`, `PropTaxCalculate`, `MaintenanceAmtCalculate`; unchanged by `TP-6`.
- **Input fields:** `Rent` + `RentPeriod` + `RentStartDate`; `PropTaxAV` + `PropTaxRate` + `PropTaxPeriod` + `PropTaxStartDate`; `MaintenanceFee` + `MaintenancePeriod` + `MaintenanceStartDate`.
- **Derived fields:** `MonthlyRent`, `MonthlyMaintenance`, `PropTax`, `PropTaxMonthly`, `RentEndDate`, `PropTaxEndDate`, `MaintenanceEndDate`.
- **Implementation note:** Property tax is the one item derived from a rate rather than entered as a charge: annual tax = `PropTaxAV × PropTaxRate / 100`, monthly = annual ÷ 12. The `*StartDate` fields are inputs and exist only in the F050/F055 libraries, **not** in `info` — shared intake must be extended to collect them. The `*EndDate` fields are derived and must be read-only. Canonicalise the period enum on migration: `info.docx` prints "six monthly" for rent and "six month" for maintenance for the same `THREE` code.

### AMR-012 — Tenancy deposit and post-completion rent are credited to the purchaser

- **Rule:** On a tenanted property the purchaser is credited with (a) the refundable tenancy/security deposit and (b) rent already received by the vendor for the post-completion period. Both reduce what the purchaser pays and what the vendor receives.
- **Applies to:** F050, F055; F010 cl. 14 wording preserved.
- **Source:** `TP-7`, `PD-8`.
- **Input fields:** `PropVacancy`, `TenantDeposit`, `Rent` + `RentPeriod` + `RentStartDate`, `TenantName`, `TenantAgreementDate`.
- **Derived fields:** `RentApportion` (per AMR-010).
- **Implementation note:** Sign convention differs by line and must not be unified: rent apportionment is a **credit** (`LESS`) in both accounts, while property tax and maintenance apportionments are **additions** (`ADD`). When `PropVacancy ≠ "Tenanted"`, both `TenantDeposit` and `RentApportion` are zero — legacy does this with `«SET … TO 0»` in the document body, which `process_template.py` does not implement at all; the migrated engine must zero inapplicable lines in the rule layer, not in the template.

### AMR-013 — GST: commercial property only, on the purchase price

- **Rule:** GST is included only for commercial property and is computed on the purchase price. Residential attracts none. The existing client workflow is retained: applicability follows `PropType = "Commercial"`.
- **Applies to:** F050, F055; F010/F011 GST clause wording preserved per AMR-002.
- **Source:** `TP-8`, `PD-8`, `TA-2`; closes `DL-004`, `DL-005`.
- **Input fields:** `PropType`, `PropPrice`, `GSTRate` — a validated numeric percentage entered by the fee earner, required when `PropType = "Commercial"`, with **no default** and no enumerated option list (`TA-2`).
- **Derived fields:** `GST` = `PropPrice × GSTRate / 100`.
- **Implementation note:** No first-principles applicability test and no vendor GST-registration test — the `PropType` gate is confirmed as the workflow. F050's `DEFAULT GSTRate TO "7"` is **not** migrated: an unattended interview must not silently produce a rate. F055's obsolete 3/4/5 option set and its `ELSE IF` ladder are not migrated either. The F010 body's staged GST wording (option money / deposit / balance) is clause text under AMR-002 and drives no completion-account arithmetic.

### AMR-014 — Redemption type is multi-select; CPF and loan can co-exist

- **Rule:** CPF refund and loan redemption are **not** alternatives. Both may apply in the same matter and both lines may print together.
- **Applies to:** F055; intake in `info`.
- **Source:** `TP-9`, `PD-8`; closes `DL-015` semantics.
- **Input fields:** `RdemptionType` (multi-select: CPF, Loan), `RedemptionType` (bank facility: Overdraft, Housing Loan), `BankVenName`, `CPFRefund`, `CPFIndividualRefund`, `RedemptionHousingLoanAmt`, `RedemptionOverdraftAmt`.
- **Derived fields:** `REDEMPTIONTOTALAMT` = `RedemptionHousingLoanAmt + RedemptionOverdraftAmt`; `CPFRefund` = sum of per-vendor `CPFIndividualRefund`.
- **Implementation note:** Every legacy `RdemptionType = "CPF"` / `= "Loan"` test becomes a **set-membership** test, not equality. F055's arithmetic already supports both (`CalculateCompTemp1` subtracts `CPFRefund` **and** `REDEMPTIONTOTALAMT` unconditionally), so this is a condition-semantics change, not an arithmetic one. `REDEMPTIONTOTALAMT` summing both facility amounts means the bank-facility field is effectively multi-select too. The two near-identical legacy names (`RdemptionType`, misspelled, and `RedemptionType`) mean different things and must be renamed to distinct unambiguous names (`DL-015`), keeping the legacy spellings as aliases because existing `.anx` files depend on them. `RdemptionType` belongs to no dialog in `info.cmp` and must become an explicitly asked, required field.

### AMR-015 — CPF and bank redemption amounts are entered, never calculated

- **Rule:** The system performs no CPF accrued-interest or redemption-figure calculation. Users enter the amounts from the CPF and lender documentation.
- **Applies to:** F055; intake in `info`.
- **Source:** `TP-10`, `PD-8`.
- **Input fields:** `CPFIndividualRefund` (per vendor), `CPFRefund`, `RedemptionHousingLoanAmt`, `RedemptionOverdraftAmt`, `RedemptionCertNo`, `CPFDischCertNo`.
- **Derived fields:** totals only, per AMR-014.
- **Implementation note:** Mark these as externally-sourced inputs so validation never tries to reconcile them against a loan balance. `info` accumulates per-vendor CPF refunds in the document body (`«SET CPFRefund TO 0»` before the vendor repeat, then `«SET CPFRefund TO (CPFRefund + CPFIndividualRefund)»` inside it); that accumulation moves into the rule layer as a sum over the vendor list, treating an unanswered per-vendor amount as zero.

### AMR-016 — Agent commission is triggered by AgentName

- **Rule:** `AgentName` alone is sufficient to insert the commission clause and to authorise deduction of commission from sale proceeds. No extra signed-authority flag is required — the firm confirms this with the vendor before the documents are generated.
- **Applies to:** F010, F011 (clause), F055 (deduction).
- **Source:** `TP-16`, `PD-8`.
- **Input fields:** `AgentName`, plus `AgentCommissionRate` or `AgentCommission`.
- **Derived fields:** `AgentCommission` = `AgentCommissionRate / 100 × PropPrice`.
- **Implementation note:** Keep both legacy triggers independently: `ANSWERED(AgentName)` gates the F010/F011 clause, `ANSWERED (AgentCommission)` gates the F055 deduction line — so a named agent with no commission amount yields a clause but no deduction, which is existing behaviour. Note the legacy `ANSWERED (…)` with a space before the parenthesis (F011, F055, `i-yf`); the condition parser must tolerate it.

### AMR-017 — Vendor and purchaser completion totals

- **Rule:** The two accounts are separate documents with separate totals and are never merged.
  - F050 (purchaser): `PurCompletionTotal = (PropPrice + GST − PROPDEPOSIT − TenantDeposit − RentApportion) + PropTaxApportion + MaintenanceApportion`.
  - F055 (vendor): `CompletionTotal = (PropPrice + GST − PROPDEPOSIT − CPFRefund − REDEMPTIONTOTALAMT − TenantDeposit − AgentCommission − RentApportion − VenSolBills) + PropTaxApportion + MaintenanceApportion + stakeholding release`.
- **Applies to:** F050, F055.
- **Source:** `f050.cmp`, `f055.cmp` computations; `TP-4` (stakeholding); `DL-012`.
- **Input fields:** as above plus `VenSolBills`.
- **Derived fields:** `PROPDEPOSIT`, `SALESLESSRENTETC` (F050), `CalculateCompTemp1` (F055), `PurCompletionTotal`, `CompletionTotal`.
- **Implementation note:** F055's `SalesLessRentEtc` and its copy of `PurCompletionTotal` are dead code (neither appears in `f055.docx`) and are **not** migrated. Do not carry the legacy casing collision `SALESLESSRENTETC` / `SalesLessRentEtc` into the model. GST is added on both sides — to what the purchaser pays and to what the vendor receives — which is the live legacy behaviour.

---

## Property, party and workflow rules

### AMR-018 — F010 and F011 are mutually exclusive workflows

- **Rule:** Exactly one Option document applies per matter. F010 = completed / TOP-issued property. F011 = property still under development (assignment of the developer sale-and-purchase agreement). Never both. They are not expected to share clauses or rules.
- **Applies to:** F010, F011; workflow selection.
- **Source:** `PD-3`, `TP-12`, `TP-13`, `PD-8`.
- **Input fields:** a workflow selector — property development status (completed/TOP vs under development).
- **Derived fields:** the applicable Option document.
- **Implementation note:** Ask the development-status question **first**; it selects the document and thereby the field set, the option list for `PropVacancy` (AMR-019) and the clause set. Divergences between the two documents are expected and are not reconciled (AMR-002). These templates are for **private** property only.

### AMR-019 — `PropVacancy` option sets are document-scoped

- **Rule:** F011 offers `No TOP | Vacant | Tenanted`; F010, F050, F055 and `info` offer `Vacant | Tenanted`. `No TOP` exists because F011 is the under-development workflow.
- **Applies to:** F010, F011, F050, F055, `info`.
- **Source:** `TP-12`, `PD-8`; closes `DL-019`.
- **Input fields:** `PropVacancy`.
- **Derived fields:** —
- **Implementation note:** Keep one field with a document-scoped option list rather than splitting occupancy from TOP status — the workflow selector (AMR-018) already carries the TOP distinction, and splitting would change F011's clause conditions, which reference `PropVacancy = "No TOP"` and `PropVacancy != "No TOP"` directly. `info` collects `PropDevType` (Under Construction / Title Issued) and is the natural home for the workflow selector. The engine must support `!=` and chained `«ELSE IF»`, both used by F011 and neither implemented by `process_template.py` (`DL-028`).

### AMR-020 — MCST status is asked explicitly

- **Rule:** Ask directly whether the property is subject to an MCST / strata management regime. That answer gates the MCST clauses and the maintenance apportionment.
- **Applies to:** F010, F011 (MCST clauses), F050, F055 (maintenance apportionment), `info` (MCST details).
- **Source:** `TP-15`, `PD-8`.
- **Input fields:** new explicit MCST flag; `PropFlatType`; `MCSTNo`, `MCSTAdd`, `MaintenanceFee`, `MaintenancePeriod`, `MaintenanceStartDate`.
- **Derived fields:** `MaintenanceApportion` (per AMR-010).
- **Implementation note:** `PropFlatType = "Flat"` stays as an intake fact and may pre-fill the MCST answer, but the explicit flag is the gate — replacing five occurrences of the `PropFlatType = "Flat"` condition in F010 plus the maintenance lines in F050/F055. Private property only, so no HDB variant is needed.

### AMR-021 — Party lists and number agreement

- **Rule:** Vendors and purchasers are variable-length lists. The party count drives the first-person and singular/plural wording in the document text exactly as the legacy templates do.
- **Applies to:** F010, F011, F055, F060, `info`.
- **Source:** `legacy/.../f010.docx`, `f011.docx`, `f060.docx`; AMR-002 (wording preserved); `DL-023`, `DL-024`, `DL-036`.
- **Input fields:** `VenName`, `VenAdd`, `VenType`, `VenIDType`, `VenID` (and purchaser equivalents), one entry per party.
- **Derived fields:** party counts (replacing `VenNumber`, `PurNumber`); joined name strings (`VENNAMECOMP` / `VENAMECOMP` / `PURNAMECOMP`, format `A, B and C`).
- **Implementation note:** Counts become derived list lengths, not inputs; `LIMIT VenNumber` and the `VENCLEANUPCOMP`/`PURCLEANUPCOMP` row-blanking computations then have nothing to do and are not migrated. Unify F010's `spreadsheetOnParent` and F011/F060/`info`'s `<hd:repeated/>` into one list model. Keep the legacy `«IF VenNumber = 1»I«ELSE»We«END IF»` wording (~19 occurrences in F010) driven by a single derived plural flag rather than repeating the conditional. F060 has **no** number agreement at all and says "our Property" unconditionally — that is preserved as-is under AMR-002.

### AMR-022 — F060 payment instructions stay blank

- **Rule:** F060 is generated from matter information, but the bank name, account holder, account number, cheque payee and collecting person are left blank for the vendor to complete manually. These are client instructions finalised outside the automation.
- **Applies to:** F060.
- **Source:** `TP-19`, `PD-8`.
- **Input fields:** `PropAdd`, `CompletionDateScheduled`, `VenName`, `VenAdd`, vendor list, `VenSolName`, `VenSolFirm`, `VenSolAdd`.
- **Derived fields:** joined vendor names.
- **Implementation note:** Both payment routes (bank transfer and cheque) continue to print with blanks; the vendor selects one by hand. Do not add an interview question to choose a route, and do not state the amount — F060 deliberately references no figure. The `Date:` line is likewise left blank.

---

### AMR-023 — F010 sale-price rendering (control-flow defect)

- **Rule:** The purchase price must render on **both** applicable paths — commercial and residential. This is a control-flow defect, not a wording question: F010's own sale-price sentence is emitted **unconditionally**, and only the GST sentence with its `(a)/(b)/(c)` timing schedule stays gated on `PropType = "Commercial"`.
- **Applies to:** F010.
- **Source:** `PD-1` (F010 is the sole Option source for completed property), project decision on control flow; closes `DL-030`.
- **Input fields:** `PropType`, `PropPrice`, `FurnitureIncluded`.
- **Derived fields:** —
- **Implementation note:** The emitted text is **F010's own string**, verbatim, including the inline `«IF FurnitureIncluded = "Yes"»` clause: *"The sale price shall be Singapore Dollars «PropPrice:Nine Dollars and Twelve Cents» ($«PropPrice:9,999.00») …"*. No wording is taken from `f010v2` and the clause is not otherwise rewritten. F010 currently contains that sentence **twice** inside the `«IF PropType = "Commercial"»` block — the same defect that left the block without an `«ELSE»`; the duplicate is dropped so the sentence renders once on either path. An equivalent implementation adds an `«ELSE»` branch carrying the same F010 sentence; output is identical, and the unconditional form is preferred only because it keeps one copy of the wording. F011 independently uses the unconditional-price / gated-GST shape, which corroborates that this is the client's own structure — it is not a reconciliation of the two documents (AMR-002, `PD-3`).

---

## Resolved implementation decisions

Each item below was previously listed as an open ambiguity (`A-1`…`A-6`). All are now closed by project
decision. `TA-n` items are **binding technical assumptions** carrying the same weight as the `AMR` rules;
they are recorded so the choice is visible and reversible, not so it can be reopened before implementation.

### TA-1 — One canonical, source-agnostic matter schema *(was A-1)*

**Decision:** a single matter-wide schema holds each factual concept once. Documents read **document-scoped
views** of it; there are no per-document answer sets and no copy-forward between documents.

Every field is defined independently of where its value comes from. A value may arrive from (a) the user
interview, (b) prefilled matter data, or (c) another system, and the schema is identical in all three cases.
Provenance is carried as metadata on the value, not as a different field or a different schema shape.

*Implementation note:* this is what the legacy set already implies — `info` collects the facts the F-documents
consume, and `POINTED TO CMP` is empty everywhere, so each `.cmp` duplicates the same concepts (`DL-022`). The
migration collapses those duplicates into one definition per concept and records each legacy name as an alias.
The F-documents' never-`«ASK»`ed dialogs (`Property Details`, `Vendor Details`, `Vendor Law Firm Details`, and
the F050/F055 calculation dialogs) become views and derivations over the shared schema rather than interview
steps, which also disposes of the reachability question at `DL-026`.

### TA-2 — GST rate is a validated numeric input *(was A-2)*

**Decision:** `GSTRate` is a validated numeric percentage (0–100, 2 dp), entered by the fee earner, **required
when `PropType = "Commercial"`** and absent otherwise. No default, no enumerated option list, no dated rate
table in this migration.

*Implementation note:* this is a field-representation decision only; the applicability rule and the base are
already settled by `TP-8` (AMR-013). The legacy option lists (F050 `[7]` + free text, F055 `[3][4][5]`) are not
migrated, and F050's `DEFAULT GSTRate TO "7"` is not migrated — an unattended interview must not silently
produce a rate. Because the rate is data rather than an enum, a future change of prevailing rate needs no
schema or template change. No tax-policy question is raised or implied.

### TA-3 — Rounding: once per money line, 2 dp, half-up *(was A-3)*

**Decision:** all intermediate arithmetic runs at full precision. Rounding happens **once**, where a value
becomes a money field: 2 decimal places, half-up. Statement totals are computed from the **rounded** line items
so that a printed completion account adds up as displayed. Apportionment multipliers (`X`, `Y`, `Z`) are never
rounded — they are stored exactly, as integer numerator/denominator pairs plus `X`.

*Implementation note:* legacy applies no rounding anywhere and carries full float precision into every printed
figure, so this is new behaviour by necessity rather than a change of rule. Use decimal arithmetic, not binary
floats, for money. The invariant worth asserting in evals is that each account's printed lines sum to its
printed total.

### TA-4 — Completion period preserves the entered side *(was A-4)*

**Decision:** closed by AMR-005. The canonical model always stores `OptionExerciseDate` and
`CompletionDateScheduled`. The entered side is preserved as entered: an entered period is stored in **weeks**,
an entered date is stored as a **date** with the exact elapsed duration derived in **days** for internal use.
A derived day count is never coerced into a weeks field and never rendered into a clause expecting weeks.
How the period is displayed is a per-document rendering decision.

### TA-5 — Apportionment period presentation is a rendering concern *(was A-5)*

**Decision:** the schema stores the underlying dates and the calculated components — `[A]`, `[B]`, whole months
`X`, first partial-month numerator and denominator, final partial-month numerator and denominator, and the
calculated amount. F050 and F055 each decide independently how to display them.

*Implementation note:* this removes the question from the data model entirely. F050's legacy phrasing
`(«…ApportionPeriodMonth» months «…ApportionPeriodDays» days)` and the fractional form
("1 month 14/31 + 29/30 days") are both renderable from the stored components with no recomputation, and F055
may continue to print no breakdown at all. The legacy `*ApportionPeriod`, `*ApportionPeriodMonth`,
`*ApportionPeriodDays` and `*TempDate` fields are superseded by the stored components and are not migrated.

### TA-6 — No dependency on a matter-management integration *(was A-6)*

**Decision:** the shared schema does not depend on any matter-management feed. Integration source is **outside
the scope of this migration**. Per `TA-1`, a value may later arrive from the user interview, from prefilled
matter data, or from another system without a schema change.

*Implementation note:* F010's 14 `mlTe_`/`mlDa_` fields and the `MLACTIONITCOMP` computation that `DEFAULT`s
`VenSolRef`, `VenName`, `SolicitorName`, `CompletionDateScheduled` and `OptionExerciseDate` from them are **not
migrated as fields**. The concepts they seed already exist in the shared schema; the defaulting layer becomes a
prefill capability described by value provenance (`TA-1`), so F011 having no such feed is not a difference that
needs handling (`DL-021`).

---

### TA-7 — `deposit.total_amount` is the contractual deposit

**Decision:** the deposit is the **contractual** amount. It may be entered directly or derived from
`sale.price_amount × deposit.percentage` — one field on both paths. `amount payable on exercise = deposit −
option fee` (AMR-006). **No separate "amount actually received" field is created.**

The migration assumes the contractual deposit is the figure the completion accounts use, unless the client later
introduces a distinct received-amount concept — which would be a new field and a new rule, not a
reinterpretation of this one.

*Implementation note:* closes the last open question at AMR-006/AMR-007. Legacy `PROPDEPOSIT` sums the option
fee and the exercise payment, which equals the contractual deposit whenever the purchaser pays the agreed sum;
the invariant `total = fee + payable_on_exercise` is asserted on both input paths rather than reconciled at
render time.

### TA-8 — Agent commission rate and amount are independent inputs

**Decision:** `agent.commission_rate_percent` and `agent.commission_amount` are separate fields, each an input.
Neither is derived from the other and neither overwrites the other when both are present. F010/F011 use the
**rate** in their existing commission clause; F055 uses the **amount** as the actual deduction, and an entered
amount is **authoritative** there.

`agent.commission_amount` is not automatically derived from the rate. Automatic derivation would require an
explicit canonical legacy computation, and there is none.

*Implementation note:* the `SET AgentCommission TO (AgentCommissionRate)/100 * (PropPrice)` line in F010/F011 is
a **dialog script, not a `<hd:computation>`**, and neither option-document body prints `AgentCommission` — both
print `«AgentCommissionRate»`. `f055.cmp`, the one library that prints the amount, defines no rate field at all.
So the legacy evidence supports two independent inputs, not a derivation. `agent.name` still gates the
F010/F011 clause and the presence of `agent.commission_amount` still gates the F055 line, independently
(AMR-016).

### TA-9 — Apportionment period validation guard

**Decision:** where a line's apportionment end date `[B]` falls before its start date `[A]`, the inputs are
**invalid**. Block the calculation and request correction of the period start date. Do **not** compute a negative
apportionment, do **not** silently return zero, and do **not** silently roll the billing period forward.

This is a technical validation guard around the approved apportionment method (AMR-010), not a change to the
method.

*Implementation note:* `[B]` is derived from a user-entered period start (AMR-011), so a stale or mistyped start
date is the realistic cause. Legacy produced a negative figure silently from its elapsed-share formula in the
same situation, which is precisely the failure this guard prevents. The check is reported as an input error, not
as a missing input.

### TA-10 — Party address cardinality

**Decision:** `vendors[].address` and `purchasers[].address` hold one address per party. A single entry may serve
every party. No separate common-address field is introduced.

*Implementation note:* legacy grays later addresses (`IF COUNTER > 1 GRAY VenAdd` in F011 and F060) and F010
prints a flattened join (`VENADDCOMP`). That is a rendering choice, not a cardinality rule, so the array shape is
preserved and each document renders what it needs (TA-5).

### TA-11 — Legacy fill-in date stubs render as open manual blanks

**Decision:** a hardcoded partial year in a fill-in date line is a **legacy rendering artefact, not substantive
legal wording.** The literal characters are **not** preserved. The year renders as an open manual-completion
blank, consistent with the day and month blanks beside it.

No year is inserted automatically. If document generation later needs to supply one, that requires an explicit
rule; absent such a rule the field stays blank for the signing party to complete.

*Implementation note:* the instance on record is F010's acceptance-copy line "Dated this ___ day of ___ **200 .**",
which cannot be completed correctly for any date after 1999. This is a technical rendering decision, not a
client or legal question — it changes no clause, no obligation and no figure, only the presentation of a blank
the purchaser fills in by hand. It sits with the other presentation decisions at `TA-5`, and applies to any
equivalent stub found in another document.

### TA-12 — F050's property-tax row stays unconditional; missing inputs block

**Decision:** F050's property-tax apportionment row is **preserved exactly as drafted — unconditional.** It always
prints, and its canonical inputs (`property.annual_value`, `property.tax_rate_percent`,
`property.tax_billing_period`, `property.tax_period_start_date`) are therefore **required** whenever F050 is
requested.

If any of them is missing, **block generation and report the missing fields.** Do not print a zero, do not print
a blank row, do not omit the row, and do not import F011's property-tax stakeholding branch or any other
"not yet assessed" wording into F050.

**Scope.** This defines faithful F050 behaviour *once F050 has been requested*. It does **not** decide whether a
particular matter should use F050 at all — document selection is a separate question and is untouched by this
record.

*Implementation note:* a technical validation assumption, not a legal or business question. It changes no
wording, no figure and no sign. It follows the standing discipline that a calculation never runs on partial data
and that missing required fields are reported together rather than defaulted (`AMR-010` missing-input handling,
and the blocking convention in `calculation-rules.md`). F055's treatment of the same concern is independent —
the two accounts may legitimately differ (`AMR-017`).

### TA-13 — F055 supports one mortgagee identity; differing mortgagees block

**Decision:** the canonical `loan_redemptions[]` model stays **repeatable and unchanged**. F055, however, carries
only **one** mortgagee identity in its wording and layout — a single row reading "Redemption of loan from
«BankVenName»" against one combined total.

So, for F055 generation:

- Multiple `loan_redemptions[]` entries are **permitted** when every populated entry names the **same**
  mortgagee. Their externally supplied amounts contribute to the shared redemption total per `CALC-017`.
- If populated entries identify **different** mortgagees, **block F055 generation** and report that F055's legacy
  document structure supports only one mortgagee identity.
- Do **not** choose the first mortgagee, concatenate names, silently omit a mortgagee, or redesign F055's
  wording or layout.

**Scope.** A technical document-capability validation, not a new legal or business rule. It constrains what F055
can faithfully present; it does **not** constrain the matter model, and no other document is affected.

*Implementation note:* `f055.cmp` defines a single `BankVenName`, and `REDEMPTIONTOTALAMT` sums the housing-loan
and overdraft amounts into one figure — the legacy design assumes one lender holding one or both facilities.
The canonical model follows `TP-9` in allowing multiple secured facilities, so the two can legitimately diverge;
blocking surfaces that divergence instead of misattributing a debt. The repeatable model is **not** narrowed to
fit this limitation (`AMR-014`, `AMR-015`).

---

## Precedence principle

Across the schema and the calculation layer, **an explicit user-entered value is preserved rather than
overwritten by a derived one.** The `*_input_side` markers (AMR-004, AMR-005, AMR-006), the independent agent
fields (TA-8) and the authoritative F055 commission amount are all instances of it. No calculation writes to an
input.

---

## Blocker assessment

**No ambiguity genuinely prevents creation of the shared matter schema.**

A genuine blocker would require that the same factual concept cannot be represented without choosing between
two materially different meanings. Applying that test:

| Former ambiguity | Nature | Blocker? |
|---|---|---|
| A-1 shared vs per-document answers | Architecture and input source | No — one concept, one definition; source is metadata (`TA-1`) |
| A-2 GST rate representation | Field type / input source | No — same concept (a percentage), represented as validated data (`TA-2`) |
| A-3 rounding and precision | Internal representation / presentation | No — same amount, rounded at a chosen boundary (`TA-3`) |
| A-4 completion period unit | Internal representation / rendering | No — both sides stored, no coercion between units (`TA-4`) |
| A-5 apportionment period display | Rendering | No — components stored once, rendered per document (`TA-5`) |
| A-6 matter prefill feed | Integration source, out of scope | No — provenance, not a schema variant (`TA-6`) |

Each was a question about **how** to represent, source, round or display a concept whose meaning is already
fixed by the approved rules. None is a case of one concept carrying two incompatible meanings.

The genuinely meaning-level conflicts that would have qualified were all closed earlier by explicit rule, not
deferred: the option-period day count (AMR-004), the completion-date anchor (AMR-005), whether the exercise
payment is net of the option fee (AMR-006), the apportionment boundary day (AMR-009), the apportionment method
(AMR-010), and CPF/loan exclusivity (AMR-014). Divergences between F010 and F011 are excluded by construction —
they are mutually exclusive workflows and may legitimately differ (AMR-002, AMR-018).

**The shared matter schema can be built from this document as it stands.**

### Downstream questions raised after the schema and calculation layers were drafted

Three further items surfaced while building those layers. All are closed, by the same test — none was a concept
carrying two incompatible meanings:

| Question | Nature | Blocker? |
|---|---|---|
| Accounts' deposit: contractual or actually received | Field semantics | No — contractual, one field, no received-amount concept (`TA-7`) |
| Agent commission with both rate and amount | Field precedence | No — independent inputs, entered amount authoritative for F055 (`TA-8`) |
| Apportionment where `[B] < [A]` | Input validation | No — invalid input, blocked with a correction request (`TA-9`) |

Plus two presentation choices: party addresses are per party, with no common-address field (`TA-10`); and legacy
fill-in date stubs render as open manual blanks rather than their literal characters (`TA-11`). Plus two
validation guards: F050's unconditional property-tax row blocks on missing inputs rather than printing a zero or
blank (`TA-12`); and F055 blocks when populated loan-redemption entries name different mortgagees, since its
layout carries only one mortgagee identity (`TA-13`).

**No ambiguity remains that prevents faithful migration of the schema or the calculation rules.**
