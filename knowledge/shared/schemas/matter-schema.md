# Shared Matter Schema

One canonical data model for a Singapore conveyancing matter, covering F010, F011, F050, F055, F060 and the
`info` intake sheet.

**Governed by** [`docs/approved-migration-rules.md`](../../../docs/approved-migration-rules.md). Rule IDs
(`AMR-nnn`, `TA-n`) in the last column of every table point back to it. Where this schema and the rules appear
to disagree, the rules win.

**Scope of this document:** field definitions only. No calculations are implemented (formulas live in the rules,
per `AMR-006`, `AMR-010`, `AMR-017`), no document generation, no wording. `f010v2` and `f050a` are out of scope
(`AMR-001`). `AMR-003` governs the calculation layer and has no field representation here. Nothing under `legacy/` is modified.

---

## Conventions

**Naming.** `snake_case` dotted paths. Neutral business names, never HotDocs variable names — every legacy name
is recorded in the `Legacy` column and in the mapping table at the end, so provenance is traceable without
leaking the legacy vocabulary into the model.

**Column meanings**

| Column | Values |
|---|---|
| `Type` | `string`, `text` (multi-line), `integer`, `decimal`, `money`, `percent`, `date`, `enum(…)`, `enum_set(…)` (multi-select), `boolean`, `array<object>`, `ref` |
| `Req` | `required` · `optional` · `conditional` (the triggering condition is stated in `Validation`) |
| `Rep` | repeatable — `y` if the field occurs once per element of its containing array, else `n` |
| `Src` | `input` (supplied) · `derived` (calculated). Derived rows name their source inputs after **From:** |
| `Docs` | documents that consume the field. `INFO` = the shared intake sheet |

**Inputs versus derived values.** Source inputs and calculated outputs are separate fields; no field is ever
both. A derived field is never written back over an input, and no input is silently overwritten by a
calculation — the bidirectional pairs are handled by an explicit `*_input_side` marker (`AMR-004`, `AMR-005`,
`AMR-006`, `TA-4`) rather than by inferring which side was answered at render time.

**Dates.** Every date is a `date` value, never a formatted string. Display patterns (`15 June 1990`,
`15th day of June, 1990`) are rendering concerns and are not stored (`TA-5`).

**Money and precision.** `money` is decimal, 2 dp. Full precision is kept through intermediate arithmetic;
rounding happens once, where a value becomes a money field, half-up (`TA-3`). `percent` is decimal, 2 dp.
Apportionment multipliers are stored as exact integer numerator/denominator pairs, never as rounded quotients.

**Value provenance.** Every `input` field carries provenance metadata — `interview`, `prefill` or
`external_system` — as an attribute of the value, not as a separate field or a different schema shape. The
schema is identical whichever source supplies it, and no field depends on a matter-management integration
existing (`TA-1`, `TA-6`).

**Multi-select.** `enum_set` fields are genuinely multi-valued. Both legacy multi-selects
(`RdemptionType`, `RedemptionType`) already carry `<hd:multipleSelection/>` in `info.cmp` and `f055.cmp`, so
this preserves legacy semantics rather than extending them (`AMR-014`).

**Workflow exclusivity.** F010 and F011 are mutually exclusive (`AMR-018`). Fields used by only one of them are
marked `Docs: F010` or `Docs: F011` and are **not** reconciled — a difference between the two is not a defect
(`AMR-002`).

**No wording.** No clause text, label, caption or option prompt is stored here. Enum values are business codes;
how a document renders them is document-specific.

---

## 1. `matter`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `matter.reference` | string | required | n | input | `VenSolRef` | F010, F011, INFO | The firm's file reference for the matter. The firm acts for the vendor, so the vendor-solicitors' file reference and the matter reference are one value — legacy `DEFAULT VenSolRef TO mlTe_MatterNo` seeds the same slot. | Non-empty. | AMR-021, TA-6 |
| `matter.workflow` | enum(`option_completed`, `option_under_development`) | required | n | input | `PropDevType` (`Title Issued` / `Under Construction`) | INFO | Selects the Option workflow, and thereby the document, its field set and its option lists. `option_completed` → F010; `option_under_development` → F011. | Must be answered before any Option field is collected. Exactly one value. | AMR-018, AMR-019 |

---

## 2. `property`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `property.address` | text | required | n | input | `PropAdd` | F010, F011, F050, F055, F060, INFO | The property address. Multi-line; line structure preserved as data. | Non-empty. | AMR-001 |
| `property.use_type` | enum(`residential`, `commercial`) | required | n | input | `PropType` | F010, F011, F050, F055, INFO | Whether the property is residential or commercial. Sole determinant of GST inclusion. | Exactly one value. | AMR-013 |
| `property.building_type` | enum(`landed`, `flat`) | required | n | input | `PropFlatType` | F010, F011, F050, F055, INFO | Landed or strata/flat. Private property only. Pre-fills `mcst.subject_to_mcst` but no longer gates the MCST clauses. | Exactly one value. | AMR-020 |
| `property.occupancy` | enum(`vacant`, `tenanted`, `no_top`) | required | n | input | `PropVacancy` | F010, F011, F050, F055, INFO | Possession status at completion. | Option list is document-scoped: `no_top` is valid **only** when `matter.workflow = option_under_development` (F011). F010, F050, F055 and INFO accept `vacant` / `tenanted` only. | AMR-019 |
| `property.tenure` | string | optional | n | input | `PropTenure` | INFO | Tenure (freehold, 99-year leasehold, …). Captured at intake; no in-scope document body prints it. | — | TA-1 |
| `property.area_sqm` | decimal | optional | n | input | `PropArea` | INFO | Floor/land area in square metres. Unit belongs to the field, not to the surrounding text. | > 0. | TA-1 |
| `property.tax_account_no` | string | optional | n | input | `PropTaxAcc` | INFO | IRAS property-tax account number. | — | AMR-011 |
| `property.annual_value` | money | conditional | n | input | `PropTaxAV` | F050, F055, INFO | IRAS Annual Value, the base for property tax. | Required when a property-tax apportionment line is produced. > 0. | AMR-011 |
| `property.tax_rate_percent` | percent | conditional | n | input | `PropTaxRate` | F050, F055, INFO | Property-tax rate per annum. | Required with `property.annual_value`. 0–100, 2 dp. Stored once — legacy renders it `9,999.00` in F050 and `09` in F055; that divergence is presentational. | AMR-011, TA-5 |
| `property.tax_billing_period` | enum(`monthly`, `quarterly`, `half_yearly`, `annual`) | conditional | n | input | `PropTaxPeriod` (`ONE`/`TWO`/`THREE`/`FOUR`) | F050, F055, INFO | Billing frequency of the property-tax charge. | Required when a property-tax apportionment is produced. | AMR-011 |
| `property.tax_period_start_date` | date | conditional | n | input | `PropTaxStartDate` | F050, F055 | First day of the billing period being apportioned. | Required when a property-tax apportionment is produced. Absent from `info` — intake must be extended. | AMR-011 |
| `property.titles[]` | array<object> | optional | n | input | repeated dialog `Property Title Details` | INFO | Title particulars, one entry per certificate of title. | Length ≥ 1 when `property.has_multiple_titles` is true. | AMR-021 |
| `property.titles[].certificate_type` | enum(`ct`, `ssct`, `sct`) | required | y | input | `PropCertType` | INFO | Certificate type. | — | TA-1 |
| `property.titles[].volume` | string | required | y | input | `PropCertVol` | INFO | Certificate volume. | — | TA-1 |
| `property.titles[].folio` | string | required | y | input | `PropCertFolio` | INFO | Certificate folio. | — | TA-1 |
| `property.titles[].lot_no` | string | required | y | input | `PropLot` | INFO | Lot number(s). | — | TA-1 |
| `property.titles[].mukim` | string | conditional | y | input | `PropMukim` | INFO | Mukim, where the land is described by mukim. | Exactly one of `mukim` / `town_subdivision` per entry. | TA-1 |
| `property.titles[].town_subdivision` | string | conditional | y | input | `PropTS` | INFO | Town Subdivision number, where the land is described by TS. | Exactly one of `mukim` / `town_subdivision` per entry. | TA-1 |
| `property.has_multiple_titles` | boolean | optional | n | input | `PropCTNoType` | INFO | Whether the property comprises more than one title certificate. | Legacy option order is `[No] [Yes]`, reversed relative to every other Yes/No field; as a boolean there is no default to get wrong. | AMR-021 |
| `property.title_count` | integer | optional | n | derived | `PropCTNumber` | INFO | Number of title certificates. **From:** `length(property.titles)`. | Not an input — legacy `LIMIT PropCTNumber` becomes a list length. | AMR-021 |

**Note.** `property.titles[]` and `property.tenure` / `property.area_sqm` are consumed by no F-document in
scope; they are intake facts for documents outside this repository. They are modelled so the intake sheet
remains representable, not because a template needs them.

---

## 3. `vendors[]`

Repeatable. Every field below is `Rep: y` — one value per vendor.

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `vendors[]` | array<object> | required | n | input | repeated/spreadsheet dialog `Vendor Details` | F010, F011, F055, F060, INFO | The vendors, in the order they appear in the documents. | Length ≥ 1. | AMR-021 |
| `vendors[].name` | string | required | y | input | `VenName` | F010, F011, F060, INFO | Vendor's full name. | Non-empty. | AMR-021 |
| `vendors[].address` | text | conditional | y | input | `VenAdd` | F011, F060, INFO | Vendor's address. | One address per vendor. Legacy captures the first vendor's address only (`IF COUNTER > 1 GRAY VenAdd` in F011/F060); a single entry may serve all vendors, and the graying is a rendering choice, not a cardinality rule (`TA-10`). | AMR-021, TA-5 |
| `vendors[].party_type` | enum(`individual`, `company`) | required | y | input | `VenType` | F010, F011, INFO | Individual or company. Selects the execution block. | Exactly one value. | AMR-002 |
| `vendors[].id_type` | enum(`nric`, `fin`, `passport`, `rcb`) | conditional | y | input | `VenIDType` | INFO | Identification type. | Required when `vendors[].id_number` is present. `rcb` when `party_type = company`. Defined in `f010.cmp` but printed by no in-scope document body. | AMR-021 |
| `vendors[].id_number` | string | optional | y | input | `VenID` | INFO | NRIC / FIN / passport / RCB number. | — | AMR-021 |
| `vendors[].nationality_status` | enum(`singapore`, `non_singapore`) | optional | y | input | `VenNatType` | INFO | Singapore or non-Singapore. Recorded as a fact; it does **not** by itself trigger any clause. | The withholding-tax clause keeps its own legacy wording and trigger (`AMR-002`) — do not repurpose this field as that gate. | AMR-002 |
| `vendors[].nationality` | string | optional | y | input | `VenNat` | INFO | Nationality or place of incorporation. | — | TA-1 |
| `vendors[].file_reference` | string | optional | y | input | `VenRef` | INFO | Vendor's own file reference. | — | TA-1 |
| `vendors.count` | integer | required | n | derived | `VenNumber` | F010, F011, F060, INFO | **From:** `length(vendors)`. Drives number agreement in the document wording. | Not an input. Legacy `LIMIT VenNumber` and the `VENCLEANUPCOMP` row-blanking computation have no counterpart. | AMR-021 |
| `vendors.is_plural` | boolean | required | n | derived | `IF VenNumber = 1` / `> 1` | F010, F011 | **From:** `vendors.count > 1`. Single flag replacing ~19 repeated conditionals in F010. | Not an input. | AMR-021 |
| `vendors.names_joined` | string | required | n | derived | `VENNAMECOMP`, `VENAMECOMP` | F010, F011, F060 | **From:** `vendors[].name`. Names joined for recitals. | Not an input. Join style is presentational. Two legacy spellings, one concept. | AMR-021, TA-5 |
| `vendors.addresses_joined` | string | optional | n | derived | `VENADDCOMP` | F010 | **From:** `vendors[].address`. Address flattened to a single line. | Not an input. F010 only. | AMR-021, TA-5 |

---

## 4. `purchasers[]`

Repeatable. Structure deliberately mirrors `vendors[]`; the two are separate arrays, never one party list with a
role flag, because the documents treat them asymmetrically.

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `purchasers[]` | array<object> | required | n | input | dialog `Purchaser Details` | F010, F011, INFO | The purchasers, in document order. | Length ≥ 1. | AMR-021 |
| `purchasers[].name` | string | required | y | input | `PurName` | F010, F011, INFO | Purchaser's full name. | Non-empty. | AMR-021 |
| `purchasers[].address` | text | conditional | y | input | `PurAdd` | F010, F011, INFO | Purchaser's address. | Legacy captures the first purchaser's address only in F011. | AMR-021 |
| `purchasers[].party_type` | enum(`individual`, `company`) | required | y | input | `PurType` | F010, F011, INFO | Individual or company. Selects the execution block; legacy also forces `id_type = rcb` for a company. | Exactly one value. | AMR-002 |
| `purchasers[].id_type` | enum(`nric`, `fin`, `passport`, `rcb`) | required | y | input | `PurIDType` | F010, F011, INFO | Identification type. Printed in the party recital. | `rcb` when `party_type = company`. | AMR-021 |
| `purchasers[].id_number` | string | required | y | input | `PurID` | F010, F011, INFO | Identification number. Printed in the party recital. | Non-empty. | AMR-021 |
| `purchasers[].nationality_status` | enum(`singapore`, `non_singapore`) | optional | y | input | `PurNatType` | INFO | Singapore or non-Singapore. | Recorded as a fact. The Residential Property Act warranty keeps its legacy trigger (`property.building_type = landed` AND `property.use_type = residential`) — do not substitute this field for it. | AMR-002 |
| `purchasers[].nationality` | string | optional | y | input | `PurNat` | INFO | Nationality or place of incorporation. | — | TA-1 |
| `purchasers[].file_reference` | string | optional | y | input | `PurRef` | INFO | Purchaser's own file reference. | — | TA-1 |
| `purchasers.count` | integer | required | n | derived | `PurNumber` | F010, F011, INFO | **From:** `length(purchasers)`. | Not an input. | AMR-021 |
| `purchasers.is_plural` | boolean | required | n | derived | `IF PurNumber > 1` | F010, F011 | **From:** `purchasers.count > 1`. Drives "Purchaser"/"Purchasers" and "together". | Not an input. | AMR-021 |
| `purchasers.names_joined` | string | required | n | derived | `PURNAMECOMP`, `«REPEAT Purchaser Details:A, B, & C»` | F010, F011 | **From:** `purchasers[].name`. | Not an input. F010 additionally uses a join-format repeat; both are the same concept rendered differently. | AMR-021, TA-5 |

---

## 5. `solicitors`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `solicitors.vendor.firm` | string | required | n | input | `VenSolFirm` | F010, F011, F060, INFO | Firm acting for the vendor. | Non-empty. | AMR-022 |
| `solicitors.vendor.address` | text | required | n | input | `VenSolAdd` | F010, F011, F060, INFO | Firm's address. | Non-empty. | AMR-022 |
| `solicitors.vendor.contact_name` | string | conditional | n | input | `VenSolName` | F060, INFO | Named solicitor at the vendor's firm. | Required for F060, which addresses the letter to them. | AMR-022 |
| `solicitors.purchaser.firm` | string | optional | n | input | `PurSolFirm` | INFO | Firm acting for the purchaser. Defined in `f010.cmp`/`f011.cmp` but printed by neither body — the Option documents leave the purchaser's solicitor as a manual blank. | — | AMR-002 |
| `solicitors.purchaser.address` | text | optional | n | input | `PurSolAdd` | INFO | Firm's address. | — | TA-1 |
| `solicitors.purchaser.contact_name` | string | optional | n | input | `PurSolName` | INFO | Named solicitor at the purchaser's firm. | — | TA-1 |
| `solicitors.purchaser.file_reference` | string | optional | n | input | `PurSolRef` | INFO | Purchaser's solicitors' file reference. | — | TA-1 |

**Note.** Solicitors acting on the CPF refund and on the redemption are separate roles and live with the
transaction they belong to — `cpf_refunds.discharge.solicitor_*` (§12) and `loan_redemptions[].solicitor_*`
(§13) — not here.

---

## 6. `option`

Common to both Option workflows unless `Docs` says otherwise. The Option document itself is selected by
`matter.workflow`, and the two documents are not reconciled (`AMR-018`).

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `option.date` | date | required | n | input | `OptionDate` | F010, F011, INFO | Date of the Option. Anchor for the option period. | Required before expiry or period can be derived. | AMR-004 |
| `option.period_input_side` | enum(`period`, `expiry_date`) | required | n | input | `ANSWERED(OptionPeriodTemp)` / `ANSWERED(OptionExpiryDateTemp)` | F010, F011, INFO | Which side of the period/expiry pair the user supplied. Stored explicitly rather than inferred at render time. | Exactly one value. | AMR-004, TA-4 |
| `option.period_days` | integer | conditional | n | input \| derived | `OptionPeriod`, `OptionPeriodTemp` | F010, F011, INFO | Length of the option period in days. Input when `period_input_side = period`; otherwise **From:** `option.expiry_date − option.date`. | > 0. Exclusive day count — no `+1` (F010's legacy `+1` is not migrated). | AMR-004 |
| `option.expiry_date` | date | conditional | n | derived \| input | `OptionExpiryDate`, `OptionExpiryDateTemp` | F010, F011, INFO | Last day for exercise. Input when `period_input_side = expiry_date`; otherwise **From:** `option.date + option.period_days`. | Must be ≥ `option.date`. Round-trips losslessly with `period_days`. | AMR-004 |
| `option.exercise_date` | date | conditional | n | input | `OptionExerciseDate`, `mlDa_ExerciseOption_1` | F010, F011, INFO | Date the Option was actually exercised. The anchor for completion. | Required once the Option is exercised and before any completion date or apportionment is derived. Should fall on or before `option.expiry_date`. | AMR-005 |
| `option.fee_amount` | money | required | n | input | `OptionAmt` | F010, F011, F050, F055, INFO | The Option fee / booking fee, paid on grant. Forms part of the deposit. | ≥ 0. | AMR-006, AMR-007 |
| `option.nominee_permitted` | boolean | required | n | input | `NomineeType` | F010, F011 | Whether the purchaser may nominate. Gates the "and/or nominee" wording in both Option documents. | — | AMR-002 |
| `option.furniture_included` | boolean | required | n | input | `FurnitureIncluded` | F010, F011 | Whether furniture and fixtures listed in an annexed inventory are included in the sale price. | — | AMR-002 |

**Note.** `option.nominee_permitted` and `option.furniture_included` are elections used by **both** F010 and
F011, so they are shared option fields rather than `document_specific`. What each document *says* about them
differs and stays with that document.

---

## 7. `deposit`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `deposit.input_side` | enum(`percentage`, `amount`) | required | n | input | `ANSWERED(OptionPercentageTemp)` / `ANSWERED(OptionExerciseAmtTemp)` | F010, F011, INFO | Which side of the deposit pair the user supplied. | Exactly one value. | AMR-006, TA-4 |
| `deposit.percentage` | percent | conditional | n | input \| derived | `OptionPercentage`, `OptionPercentageTemp` | F010, F011, INFO | Deposit as a percentage of the purchase price. Input when `input_side = percentage`; otherwise **From:** `deposit.total_amount`, `sale.price_amount`. | 0–100, 2 dp. | AMR-006 |
| `deposit.total_amount` | money | conditional | n | derived \| input | `PROPDEPOSIT` | F010, F011, F050, F055 | The **contractual** deposit. Input when `input_side = amount`; otherwise **From:** `sale.price_amount`, `deposit.percentage`. The completion accounts use this figure; there is no separate "amount actually received" concept (`TA-7`). | ≥ `option.fee_amount`. Equals `option.fee_amount + deposit.amount_payable_on_exercise` — assert as an invariant. | AMR-006, AMR-007 |
| `deposit.amount_payable_on_exercise` | money | required | n | derived | `OptionExerciseAmt`, `OptionExerciseAmtTemp` | F010, F011, F050, F055, INFO | Amount payable on exercising the Option. **From:** `deposit.total_amount`, `option.fee_amount`. | ≥ 0. Net of the Option fee on both input paths. | AMR-006 |

**Note.** Legacy has no field for a user-entered gross deposit *amount* — only `OptionExerciseAmtTemp`, the net
figure — so `deposit.total_amount` is a new input on the `amount` path. Legacy `PROPDEPOSIT` is a derived total
in F050/F055 and maps to the same canonical field, which is consistent because the two are arithmetically
identical (`AMR-006`).

---

## 8. `completion`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `completion.period_input_side` | enum(`period`, `date`) | required | n | input | `ANSWERED(CompletionPeriodTemp)` / `ANSWERED(CompletionDateScheduledTemp)` | F010, F011, INFO | Which side of the completion pair the user supplied. | Exactly one value. | AMR-005, TA-4 |
| `completion.period_weeks` | integer | conditional | n | input | `CompletionPeriod`, `CompletionPeriodTemp` | F010, F011, INFO | Completion period in **weeks** from the exercise date, as entered. | Present only when `period_input_side = period`. > 0. A derived day count is never written here. | AMR-005, TA-4 |
| `completion.scheduled_date` | date | required | n | derived \| input | `CompletionDateScheduled`, `CompletionDateScheduledTemp`, `mlDa_CompletionDate_1` | F010, F011, F050, F055, F060, INFO | The scheduled completion date. Always stored. Input when `period_input_side = date`; otherwise **From:** `option.exercise_date`, `completion.period_weeks`. | Must be ≥ `option.exercise_date`. Anchored on the exercise date, never on `option.expiry_date`. | AMR-005 |
| `completion.elapsed_days` | integer | conditional | n | derived | — (no legacy field) | internal only | Exact elapsed duration from exercise to completion, for internal use. **From:** `option.exercise_date`, `completion.scheduled_date`. | Present only when `period_input_side = date`. Never rendered into a clause expressed in weeks. | AMR-005, TA-4 |
| `completion.vendor_solicitor_bills_amount` | money | optional | n | input | `VenSolBills` | F055 | The firm's own bills deducted from sale proceeds (sale, CPF refund, redemption). | ≥ 0. Absent means the line is not produced — its presence is the legacy gate, so absent and zero are not equivalent. | AMR-016, AMR-017 |

---

## 9. `sale`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `sale.price_amount` | money | required | n | input | `PropPrice` | F010, F011, F050, F055, INFO | The purchase price, exclusive of GST. Base for the deposit, GST and both completion accounts. | > 0. Must render on both the residential and commercial paths of F010. | AMR-023, AMR-006 |

---

## 10. `gst`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `gst.applicable` | boolean | required | n | derived | `IF PropType = "Commercial"` | F050, F055 | Whether GST is included. **From:** `property.use_type`. True for `commercial`, false for `residential`. | Not an input — applicability is not separately answerable, per the confirmed workflow. | AMR-013 |
| `gst.rate_percent` | percent | conditional | n | input | `GSTRate` | F050, F055 | Prevailing GST rate applied to the purchase price. | Required when `gst.applicable` is true, absent otherwise. 0–100, 2 dp. **No default** and no enumerated option list — legacy `[7]`, `[7][9]`, `[3][4][5]` sets and `DEFAULT GSTRate TO "7"` are not migrated. | AMR-013, TA-2 |
| `gst.base_amount` | money | conditional | n | derived | `PropPrice` (as used by `GSTCalculate`) | F050, F055 | The amount GST is charged on. **From:** `sale.price_amount`. | Named separately from the price so a future instruction to exclude a component needs no document change. | AMR-013 |
| `gst.amount` | money | conditional | n | derived | `GST` | F050, F055 | GST payable. **From:** `gst.base_amount`, `gst.rate_percent`. | Zero when `gst.applicable` is false — legacy achieves this with `«SET GST TO 0»` in the document body; here it is a rule-layer value. | AMR-013, AMR-012 |

**Note.** F010's staged GST wording (on the option money, on the deposit, on the balance) is clause text under
`AMR-002` and drives no arithmetic. No staging fields are modelled.

---

## 11. `tenancy`

Present only when `property.occupancy = tenanted`. Legacy models a single tenancy; that is preserved.

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `tenancy.tenant_name` | string | conditional | n | input | `TenantName` | F010, F011, INFO | Tenant's name. | Required when `property.occupancy = tenanted`. | AMR-012 |
| `tenancy.tenant_address` | text | optional | n | input | `TenantAdd` | INFO | Tenant's address. Defined in `f010.cmp` but printed by no in-scope body. | — | TA-1 |
| `tenancy.agreement_date` | date | conditional | n | input | `TenantAgreementDate` | F010, F011 | Date of the tenancy agreement. | Required when `property.occupancy = tenanted`. | AMR-012 |
| `tenancy.security_deposit_amount` | money | conditional | n | input | `TenantDeposit` | F050, F055, INFO | Refundable security deposit held by the vendor, transferred to the purchaser at completion. | Required when `property.occupancy = tenanted`. ≥ 0. Zero when not tenanted. | AMR-012 |
| `tenancy.rent_amount` | money | conditional | n | input | `Rent` | F050, F055, INFO | Rent charged for one billing period — **not** necessarily a monthly figure. | Required when `property.occupancy = tenanted`. > 0. | AMR-011, AMR-012 |
| `tenancy.rent_billing_period` | enum(`monthly`, `quarterly`, `half_yearly`, `annual`) | conditional | n | input | `RentPeriod` (`ONE`…`FOUR`) | F050, F055, INFO | Billing frequency of the rent. | Required with `tenancy.rent_amount`. Canonical enum replaces legacy "six monthly" / "six month" label drift. | AMR-011 |
| `tenancy.rent_period_start_date` | date | conditional | n | input | `RentStartDate` | F050, F055 | First day of the rent billing period being apportioned. | Required when a rent apportionment is produced. Absent from `info` — intake must be extended. | AMR-011 |
| `tenancy.monthly_rent_amount` | money | conditional | n | derived | `MonthlyRent` | F050, F055 | Rent expressed per month. **From:** `tenancy.rent_amount`, `tenancy.rent_billing_period`. | Not an input. | AMR-011 |
| `tenancy.rent_period_end_date` | date | conditional | n | derived | `RentEndDate` | F050, F055 | Last day of the billing period. **From:** `tenancy.rent_period_start_date`, `tenancy.rent_billing_period`. | Not an input — read-only. | AMR-011 |

---

## 12. `mcst`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `mcst.subject_to_mcst` | boolean | required | n | input | — (new; replaces `IF PropFlatType = "Flat"` as the gate) | F010, F011, F050, F055, INFO | Whether the property is subject to an MCST / strata management regime. Asked explicitly. Gates the MCST clauses in the Option documents and the maintenance apportionment in both accounts. | Required. May be pre-filled from `property.building_type = flat` but must be explicitly confirmed. | AMR-020 |
| `mcst.registration_no` | string | conditional | n | input | `MCSTNo` | INFO | MCST plan/registration number. | Required when `mcst.subject_to_mcst` is true. | AMR-020 |
| `mcst.address` | text | optional | n | input | `MCSTAdd` | INFO | MCST's address. | — | AMR-020 |
| `mcst.maintenance_fee_amount` | money | conditional | n | input | `MaintenanceFee` | F050, F055, INFO | Maintenance and sinking-fund charge for one billing period — not necessarily monthly. | Required when a maintenance apportionment is produced. > 0. | AMR-011 |
| `mcst.maintenance_billing_period` | enum(`monthly`, `quarterly`, `half_yearly`, `annual`) | conditional | n | input | `MaintenancePeriod` (`ONE`…`FOUR`) | F050, F055, INFO | Billing frequency of the maintenance charge. | Required with `mcst.maintenance_fee_amount`. | AMR-011 |
| `mcst.maintenance_period_start_date` | date | conditional | n | input | `MaintenanceStartDate` | F050, F055 | First day of the billing period being apportioned. | Required when a maintenance apportionment is produced. Absent from `info` — intake must be extended. | AMR-011 |
| `mcst.monthly_maintenance_amount` | money | conditional | n | derived | `MonthlyMaintenance` | F050, F055 | Maintenance expressed per month. **From:** `mcst.maintenance_fee_amount`, `mcst.maintenance_billing_period`. | Not an input. Stored once — legacy formats it in F050 and leaves it unformatted in F055; presentational. | AMR-011, TA-5 |
| `mcst.maintenance_period_end_date` | date | conditional | n | derived | `MaintenanceEndDate` | F050, F055 | Last day of the billing period. **From:** `mcst.maintenance_period_start_date`, `mcst.maintenance_billing_period`. | Not an input — read-only. | AMR-011 |

---

## 13. `redemption` — the gate for CPF and loan

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `redemption.types` | enum_set(`cpf`, `loan`) | conditional | n | input | `RdemptionType` (already `<hd:multipleSelection/>`) | F055, INFO | What must be redeemed or refunded out of the sale proceeds. **Multi-select** — `cpf` and `loan` may both be selected for the same matter. | Required for F055 and the intake sheet. Zero, one or both values. Every legacy `RdemptionType = "CPF"` / `= "Loan"` test becomes set membership, not equality. Legacy defines it in no dialog; it must be explicitly asked. | AMR-014 |

---

## 14. `cpf_refunds[]`

Repeatable — one entry per vendor with a CPF refund. Amounts are externally supplied and never calculated.

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `cpf_refunds[]` | array<object> | conditional | n | input | `CPFVenType` + `CPFIndividualRefund` in the repeated `Vendor Details` dialog | INFO | CPF refunds, one per vendor requiring one. | Required (length ≥ 1) when `redemption.types` contains `cpf`; empty otherwise. | AMR-014, AMR-015 |
| `cpf_refunds[].vendor_ref` | ref → `vendors[]` | required | y | input | position in the vendor repeat | INFO | Which vendor the refund belongs to. Explicit reference rather than positional coupling. | Must resolve to an existing `vendors[]` element. At most one entry per vendor. | AMR-021 |
| `cpf_refunds[].applies` | boolean | required | y | input | `CPFVenType` | INFO | Whether this vendor has a CPF refund. | Legacy prints the refund line for every vendor regardless of this answer; here an entry exists only where it applies. | AMR-014 |
| `cpf_refunds[].amount` | money | required | y | input | `CPFIndividualRefund` | INFO | Refund due to this vendor's CPF account, **as stated by the CPF Board**. | ≥ 0. **Externally supplied — never calculated.** No accrued-interest computation. | AMR-015 |
| `cpf_refunds.total_amount` | money | conditional | n | derived | `CPFRefund` | F055, INFO | **From:** `sum(cpf_refunds[].amount)`. Deducted from vendor proceeds. | Not an input. An unanswered per-vendor amount counts as zero. Replaces the legacy body-level `«SET CPFRefund TO …»` accumulator. | AMR-015 |
| `cpf_refunds.discharge.charge_no` | string | conditional | n | input | `CPFDischCertNo` | INFO | The CPF charge(s) to be discharged, by charge number. Free text — legacy prompt states all charge numbers where there is more than one. | Required when `redemption.types` contains `cpf`. | AMR-015 |
| `cpf_refunds.discharge.cpf_file_reference` | string | optional | n | input | `CPFVenRef` | INFO | CPF Board's reference. | — | TA-1 |
| `cpf_refunds.discharge.solicitor_firm` | string | optional | n | input | `CPFVenFirm` | INFO | Firm acting on the CPF discharge. | — | TA-1 |
| `cpf_refunds.discharge.solicitor_address` | text | optional | n | input | `CPFVenFirmAdd` | INFO | Its address. | — | TA-1 |
| `cpf_refunds.discharge.solicitor_name` | string | optional | n | input | `CPFVenSolName` | INFO | Named solicitor. | — | TA-1 |
| `cpf_refunds.discharge.solicitor_reference` | string | optional | n | input | `CPFVenSolRef` | INFO | Their file reference. | — | TA-1 |

---

## 15. `loan_redemptions[]`

Repeatable — one entry per secured facility. Coexists with `cpf_refunds[]`; the two are not alternatives.

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `loan_redemptions[]` | array<object> | conditional | n | input | `RedemptionType` (`<hd:multipleSelection/>`) + `RedemptionHousingLoanAmt` / `RedemptionOverdraftAmt` | F055, INFO | Secured facilities to be redeemed out of the proceeds. | Required (length ≥ 1) when `redemption.types` contains `loan`; empty otherwise. | AMR-014 |
| `loan_redemptions[].facility_type` | enum(`housing_loan`, `overdraft`) | required | y | input | `RedemptionType` | F055, INFO | Type of facility. Legacy is a multi-select on one record; here multiplicity is carried by the array, so each entry names one facility. | Exactly one value per entry. Both types may appear across entries — legacy `REDEMPTIONTOTALAMT` already sums both. | AMR-014 |
| `loan_redemptions[].amount` | money | required | y | input | `RedemptionHousingLoanAmt`, `RedemptionOverdraftAmt` | F055, INFO | Redemption figure, **as stated by the lender**. | ≥ 0. **Externally supplied — never calculated or estimated.** | AMR-015 |
| `loan_redemptions[].mortgage_instrument_no` | string | optional | y | input | `RedemptionCertNo` | INFO | The instrument of mortgage to be discharged, by instrument number. Free text — legacy prompt states all instrument numbers where there is more than one. | — | AMR-015 |
| `loan_redemptions[].mortgagee_name` | string | required | y | input | `BankVenName` | F055, INFO | Name of the mortgagee/lender. Printed on the F055 redemption line. | Non-empty when the entry exists. | AMR-014 |
| `loan_redemptions[].mortgagee_address` | text | optional | y | input | `BankVenAdd` | INFO | Mortgagee's address. | — | TA-1 |
| `loan_redemptions[].mortgagee_rcb_no` | string | optional | y | input | `BankVenID` | INFO | The mortgagee's RCB (company registration) number. | — | TA-1 |
| `loan_redemptions[].mortgagee_file_reference` | string | optional | y | input | `BankVenRef` | INFO | The mortgagee's own file reference for the facility. | — | TA-1 |
| `loan_redemptions[].solicitor_firm` | string | optional | y | input | `BankVenFirm` | INFO | Firm acting for the mortgagee. | — | TA-1 |
| `loan_redemptions[].solicitor_address` | text | optional | y | input | `BankVenFirmAdd` | INFO | Its address. | — | TA-1 |
| `loan_redemptions[].solicitor_name` | string | optional | y | input | `BankVenSolName` | INFO | Named solicitor. | — | TA-1 |
| `loan_redemptions[].solicitor_reference` | string | optional | y | input | `BankVenSolRef` | INFO | Their file reference. | — | TA-1 |
| `loan_redemptions[].has_third_party_borrower` | boolean | optional | y | input | `BankVenBorrowerType` | INFO | Whether a third-party borrower is involved. | Legacy gate is `BankVenBorrowerType = "Yes" AND RdemptionType = "Loan"` — a compound condition the rule engine must support. | AMR-002, AMR-014 |
| `loan_redemptions[].borrowers[]` | array<object> | conditional | y | input | nested dialog `Borrower Details` | INFO | Third-party borrowers. | Length ≥ 1 when `has_third_party_borrower` is true. | AMR-021 |
| `loan_redemptions[].borrowers[].name` | string | required | y | input | `BankVenBorrower` | INFO | Borrower's name. | — | TA-1 |
| `loan_redemptions[].borrowers[].address` | text | optional | y | input | `BankVenBorrowerAdd` | INFO | Borrower's address. | — | TA-1 |
| `loan_redemptions[].borrowers[].id_type` | enum(`nric`, `fin`, `passport`, `rcb`) | optional | y | input | `BankVenBorrowerIDType` | INFO | Identification type. | — | TA-1 |
| `loan_redemptions[].borrowers[].id_number` | string | optional | y | input | `BankVenBorrowerID` | INFO | Identification number. | — | TA-1 |
| `loan_redemptions.total_amount` | money | conditional | n | derived | `REDEMPTIONTOTALAMT` | F055 | **From:** `sum(loan_redemptions[].amount)`. Deducted from vendor proceeds. | Not an input. Unanswered entry amounts count as zero. | AMR-014 |

---

## 16. `agent`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `agent.name` | string | optional | n | input | `AgentName` | F010, F011 | Housing agent's name. Its presence alone triggers the commission clause and the authority to deduct commission from proceeds. | Presence is the gate — absent and empty are equivalent, and no separate authorisation flag is modelled. | AMR-016 |
| `agent.commission_rate_percent` | percent | optional | n | input | `AgentCommissionRate` | F010, F011 | Commission rate stated in the F010/F011 commission clause. An input in its own right; it does not compute `agent.commission_amount` (`TA-8`). | 0–100, 2 dp. | AMR-016 |
| `agent.commission_amount` | money | optional | n | input | `AgentCommission` | F055 | Commission deducted from vendor proceeds, entered directly. **Never derived** from `agent.commission_rate_percent` and never overwritten by it (`TA-8`). | ≥ 0. Presence gates the F055 deduction line independently of `agent.name` — a named agent with no amount yields a clause but no deduction, which is existing behaviour. Absent and zero are not equivalent. For F055 an entered value is authoritative. | AMR-016, TA-8 |

---

## 17. `stakeholder_monies`

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `stakeholder_monies.held_by_vendor_solicitors` | boolean | required | n | input | `OptionStakeholdingType` | F010, F011, F055 | Whether the monies paid on exercise are held by the vendor's solicitors as stakeholders pending completion. | Required for both Option documents and F055. | AMR-008 |
| `stakeholder_monies.release_amount` | money | conditional | n | derived | `OptionExerciseAmt` as reused on the F055 release line | F055 | Stakeheld monies released to the vendor at completion. **From:** `deposit.amount_payable_on_exercise`. | Present when `held_by_vendor_solicitors` is true; zero otherwise. **Its own field** — it must never write to or zero `deposit.amount_payable_on_exercise`, which legacy does via `«SET OptionExerciseAmt TO 0»`, making the deposit line order-dependent. | AMR-008 |

**Note.** Adding this back to the vendor's total is not double counting: the stakeheld sum is the vendor's money
and part of the deposit (`AMR-008`).

---

## 18. `apportionments`

Three instances of one shape. Each apportions a charge over the period from the day after completion to the end
of the current billing period.

| Instance | Source inputs | Sign in F050 | Sign in F055 | Gated by |
|---|---|---|---|---|
| `apportionments.property_tax` | `property.annual_value`, `property.tax_rate_percent`, `property.tax_billing_period`, `property.tax_period_start_date` | ADD | ADD | always produced |
| `apportionments.rent` | `tenancy.rent_amount`, `tenancy.rent_billing_period`, `tenancy.rent_period_start_date` | LESS (credit) | LESS (credit) | `property.occupancy = tenanted` |
| `apportionments.maintenance` | `mcst.maintenance_fee_amount`, `mcst.maintenance_billing_period`, `mcst.maintenance_period_start_date` | ADD | ADD | `mcst.subject_to_mcst` |

Shape, identical for all three instances (`*` = instance name):

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `apportionments.start_date` | date | required | n | derived | `«CompletionDateScheduled + 1 DAYS»` | F050, F055 | Boundary `[A]` — the day after completion. **From:** `completion.scheduled_date`. | Not an input. One shared value feeding **every** line in **both** accounts, so the two reconcile by construction. Legacy F055 omits the `+ 1 DAYS`; corrected. | AMR-009 |
| `*.end_date` | date | required | n | derived | `PropTaxEndDate`, `RentEndDate`, `MaintenanceEndDate` | F050, F055 | Boundary `[B]` — last day of the billing period. **From:** the instance's period start date and billing period. | Not an input. Must be ≥ `apportionments.start_date`; `[B] < [A]` is invalid input and blocks the line with a correction request, never a negative or silently zeroed figure (`TA-9`). | AMR-010, AMR-011 |
| `*.monthly_amount` | money | required | n | derived | `PropTaxMonthly`, `MonthlyRent`, `MonthlyMaintenance` | F050, F055 | The charge expressed per month. **From:** the instance's charge and billing period; for property tax, from `property.annual_value` and `property.tax_rate_percent`. | Not an input. | AMR-011 |
| `*.whole_months` | integer | required | n | derived | — (replaces `*ApportionPeriodMonth`) | F050, F055 | Component `X` — whole months in the apportioned period. **From:** `start_date`, `end_date`. | Not an input. ≥ 0. | AMR-010, TA-5 |
| `*.first_partial_numerator` | integer | required | n | derived | — (replaces `*ApportionPeriodDays`) | F050, F055 | Numerator of component `Y` — days counted in the start month. **From:** `start_date`. | Not an input. Stored as an integer, never as a rounded quotient. | AMR-010, TA-3 |
| `*.first_partial_denominator` | integer | required | n | derived | — | F050, F055 | Denominator of `Y` — days in the start month. **From:** `start_date`. | Not an input. > 0. | AMR-010, TA-3 |
| `*.final_partial_numerator` | integer | required | n | derived | — | F050, F055 | Numerator of component `Z` — days counted in the end month. **From:** `end_date`. | Not an input. | AMR-010, TA-3 |
| `*.final_partial_denominator` | integer | required | n | derived | — | F050, F055 | Denominator of `Z` — days in the end month. **From:** `end_date`. | Not an input. > 0. | AMR-010, TA-3 |
| `*.amount` | money | required | n | derived | `PropTaxApportion`, `RentApportion`, `MaintenanceApportion` | F050, F055 | The apportioned sum. **From:** `monthly_amount`, `whole_months`, and both partial-month pairs. | Not an input. Rounded once, here, 2 dp half-up. Zero when the instance's gate is false. | AMR-010, TA-3 |

**Notes.** The legacy `*ApportionPeriod`, `*ApportionPeriodMonth`, `*ApportionPeriodDays` and `*TempDate` fields
are superseded by these components and are not migrated (`TA-5`). Whole months and both partial-month
numerator/denominator pairs are stored so either presentation form — F050's "N months N days" phrasing or the
fractional form — renders without recomputation, and so F055 may continue to print no breakdown at all.
Rendering is document-specific (`TA-5`).

---

## 19. `completion_account` — derived statement outputs

Derived only. No formulas here; each row names its source inputs (`AMR-017`).

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `completion_account.purchaser.price_less_credits` | money | required | n | derived | `SALESLESSRENTETC` | F050 | Subtotal before apportionments. **From:** `sale.price_amount`, `gst.amount`, `deposit.total_amount`, `tenancy.security_deposit_amount`, `apportionments.rent.amount`. | Not an input. | AMR-017 |
| `completion_account.purchaser.balance_payable` | money | required | n | derived | `PurCompletionTotal` | F050 | Balance payable by the purchaser on completion. **From:** `…price_less_credits`, `apportionments.property_tax.amount`, `apportionments.maintenance.amount`. | Not an input. Must equal the sum of the printed lines (`TA-3`). | AMR-017 |
| `completion_account.vendor.proceeds_before_apportionments` | money | required | n | derived | `CalculateCompTemp1` | F055 | Vendor subtotal. **From:** `sale.price_amount`, `gst.amount`, `deposit.total_amount`, `cpf_refunds.total_amount`, `loan_redemptions.total_amount`, `tenancy.security_deposit_amount`, `agent.commission_amount`, `apportionments.rent.amount`, `completion.vendor_solicitor_bills_amount`. | Not an input. | AMR-017 |
| `completion_account.vendor.net_proceeds` | money | required | n | derived | `CompletionTotal` | F055 | Total payable to the vendor on completion. **From:** `…proceeds_before_apportionments`, `apportionments.property_tax.amount`, `apportionments.maintenance.amount`, `stakeholder_monies.release_amount`. | Not an input. Must equal the sum of the printed lines (`TA-3`). | AMR-008, AMR-017 |

**Note.** Legacy F055 also defines `SalesLessRentEtc` and its own `PurCompletionTotal`; both are dead code —
neither appears in `f055.docx` — and neither is migrated. The legacy casing collision
`SALESLESSRENTETC` / `SalesLessRentEtc` does not survive into the model (`AMR-017`).

---

## 20. `document_specific`

Concepts belonging to one document only. They stay document-scoped: F010 and F011 are mutually exclusive
workflows and are not reconciled (`AMR-018`).

### 20.1 `document_specific.f011` — property under development

| Canonical name | Type | Req | Rep | Src | Legacy | Docs | Meaning / From | Validation | Rule |
|---|---|---|---|---|---|---|---|---|---|
| `document_specific.f011.developer_name` | string | required | n | input | `DevName` | F011 | Developer party to the original sale-and-purchase agreement being assigned. | Required when `matter.workflow = option_under_development`. Central to the assignment clause. | AMR-018 |
| `document_specific.f011.developer_agreement_date` | date | required | n | input | `DevSaleAgreementDate` | F011 | Date of the original agreement with the developer. | Required when `matter.workflow = option_under_development`. | AMR-018 |
| `document_specific.f011.property_tax_stakeholding_amount` | money | optional | n | input | `PropTaxDeduction` | F011 | Sum withheld in stakeholding pending IRAS property-tax assessment. | ≥ 0. Presence is the legacy gate (`ANSWERED(PropTaxDeduction)`) — absent and zero are not equivalent. | AMR-018 |

### 20.2 `document_specific.f010`

F010 defines no business concept absent from F011. Its only distinct items are a derived presentation value
(`vendors.addresses_joined`, §3) and excluded debris (§22). This asymmetry is expected and is not corrected.

---

## 21. F060 payment instructions — deliberately **not** schema fields

F060 is generated from matter information, but its payment details are left blank for the vendor to complete by
hand. They are client instructions finalised outside the automation, so they are **not** modelled as populated
fields (`AMR-022`).

| Manual blank in `f060.docx` | Status | Why |
|---|---|---|
| Bank name | manual blank | Vendor's payment instruction, supplied to the firm outside the system. |
| Account holder name | manual blank | As above. |
| Account number | manual blank | As above. |
| Cheque payee | manual blank | As above. |
| Person collecting the cheque | manual blank | As above. |
| Letter `Date:` line | manual blank | Left blank in the legacy letter, with no field behind it. |
| Choice of route (transfer **or** cheque) | manual blank | Both paragraphs always print; the vendor selects one by hand. No interview question, no enum. |

**Do not** add fields for these, and do not derive the amount being authorised — F060 deliberately states no
figure. Nothing in `completion_account` (§19) feeds it.

---

## 22. Excluded legacy fields

Defined in `legacy/` but not migrated. Listed so their absence is visibly deliberate.

| Legacy field(s) | Reason for exclusion | Rule |
|---|---|---|
| `PropAddress`, `propame` | Referenced only inside F010's developer test block (`«IF OptionAmt > 5000»` … `test`). Debris. | AMR-001 |
| `PropertyAddress`, `Text1` | Defined in `f010.cmp`, referenced by no document body. Debris. | AMR-001 |
| `mlTe_ClientName`, `mlTe_Department`, `mlTe_MatterDesc`, `mlTe_MatterNo`, `mlTe_RespPerson`, `mlDa_CompletionDate_1`, `mlDa_ExerciseOption_1`, `mlDa_LodgeCaveat_1`, `mlDa_MortgageCompleted_1`, `mlDa_NoticeOfLoanDrawdown_1`, `mlDa_ReturnOfTitleDeeds_1`, `mlDa_SendNoticeOfRedemption_1`, `mlDa_StampingOfTransfer_1`, `MLACTIONITCOMP` | Matter-link feed — 13 fields (5 `mlTe_`, 8 `mlDa_`). Not migrated **as fields**; the concepts they seeded already exist canonically, and prefill is expressed as value provenance. The six `mlDa_` dates with no canonical counterpart (caveat, mortgage completion, loan drawdown, return of title deeds, notice of redemption, stamping) are workflow milestones that no in-scope document prints. | TA-1, TA-6 |
| `CompletionDate`, `CompletionDateActual` | Defined in `f010.cmp`/`f011.cmp`; seeded only by the matter-link `DEFAULT` and printed by no body. `completion.scheduled_date` is the canonical completion date. | TA-6 |
| `SolicitorName` | Defined in `f010.cmp`, seeded by the matter-link `DEFAULT`, printed by no body. No canonical counterpart — no in-scope document names a responsible fee earner. | TA-6 |
| `VenNumber`, `PurNumber`, `PropCTNumber` | Party/title counts become derived list lengths. Legacy `LIMIT` has no counterpart. | AMR-021 |
| `VENCLEANUPCOMP`, `PURCLEANUPCOMP` | Blanked spreadsheet rows beyond the stated count. Meaningless once parties are a variable-length list. | AMR-021 |
| `RentApportionPeriod`, `PropTaxApportionPeriod`, `MaintenanceApportionPeriod`, `PropTaxApportionPeriodMonth`, `PropTaxApportionPeriodDays`, `MaintenanceApportionPeriodMonth`, `MaintenanceApportionPeriodDays`, `PropTaxTempDate`, `MaintenanceTempDate` | Superseded by the stored apportionment components (§18). The legacy day counts measure a different quantity from the legacy displayed breakdown. | AMR-010, TA-5 |
| `SalesLessRentEtc`, `PurCompletionTotal` (the F055 copies) | Dead code — neither appears in `f055.docx`. `SalesLessRentEtc` also omits GST, contradicting the live F055 total. | AMR-017 |
| `BankVenSolPC` | "Solicitor's Practising Certificate" — in no dialog, printed nowhere, no consumer. | TA-1 |
| `GSTRate` option lists (`[7]`, `[3][4][5]`), `DEFAULT GSTRate TO "7"` | The rate becomes a validated numeric input with no default. | TA-2, AMR-013 |
| `PROPTAXAMT` | An `info`-only computation duplicating the annual property-tax calculation now held once in `apportionments.property_tax.monthly_amount`'s derivation. | AMR-011, AMR-022 |
| `i-hd` / `i-yf` fields (`Author`, `AuthorType`, `AuthorDID`, `Secretary*`, `ENCL*`, `CC`, `OREF$`, `YREF$`, `RE1$`–`RE3$`, `FAX*$`, `YourSalutation`, `TKSPSolNameType`, `PurSolStaff*`, `PurBankSolName`) | Correspondence-layer fields, out of scope for the matter schema. The hardcoded staff names and direct-dial numbers embedded in those binary component files are personal data and must not be carried into any migrated artefact. | — |

---

## 23. Legacy field → canonical field mapping

Complete for the six in-scope component libraries. `—` means excluded (§22).

### Parties

| Legacy | Canonical |
|---|---|
| `VenName` | `vendors[].name` |
| `VenAdd` | `vendors[].address` |
| `VenType` | `vendors[].party_type` |
| `VenIDType` | `vendors[].id_type` |
| `VenID` | `vendors[].id_number` |
| `VenNatType` | `vendors[].nationality_status` |
| `VenNat` | `vendors[].nationality` |
| `VenRef` | `vendors[].file_reference` |
| `VenNumber` | `vendors.count` (derived) |
| `VENNAMECOMP`, `VENAMECOMP` | `vendors.names_joined` (derived) |
| `VENADDCOMP` | `vendors.addresses_joined` (derived, F010) |
| `PurName` | `purchasers[].name` |
| `PurAdd` | `purchasers[].address` |
| `PurType` | `purchasers[].party_type` |
| `PurIDType` | `purchasers[].id_type` |
| `PurID` | `purchasers[].id_number` |
| `PurNatType` | `purchasers[].nationality_status` |
| `PurNat` | `purchasers[].nationality` |
| `PurRef` | `purchasers[].file_reference` |
| `PurNumber` | `purchasers.count` (derived) |
| `PURNAMECOMP` | `purchasers.names_joined` (derived) |

### Solicitors

| Legacy | Canonical |
|---|---|
| `VenSolFirm` | `solicitors.vendor.firm` |
| `VenSolAdd` | `solicitors.vendor.address` |
| `VenSolName` | `solicitors.vendor.contact_name` |
| `VenSolRef` | `matter.reference` |
| `PurSolFirm` | `solicitors.purchaser.firm` |
| `PurSolAdd` | `solicitors.purchaser.address` |
| `PurSolName` | `solicitors.purchaser.contact_name` |
| `PurSolRef` | `solicitors.purchaser.file_reference` |

### Property

| Legacy | Canonical |
|---|---|
| `PropAdd` | `property.address` |
| `PropType` | `property.use_type` |
| `PropFlatType` | `property.building_type` |
| `PropVacancy` | `property.occupancy` (`No TOP` → `no_top`, F011 only) |
| `PropDevType` | `matter.workflow` |
| `PropTenure` | `property.tenure` |
| `PropArea` | `property.area_sqm` |
| `PropCertType` | `property.titles[].certificate_type` |
| `PropCertVol` | `property.titles[].volume` |
| `PropCertFolio` | `property.titles[].folio` |
| `PropLot` | `property.titles[].lot_no` |
| `PropMukim` | `property.titles[].mukim` |
| `PropTS` | `property.titles[].town_subdivision` |
| `PropCTNoType` | `property.has_multiple_titles` |
| `PropCTNumber` | `property.title_count` (derived) |
| `PropTaxAcc` | `property.tax_account_no` |
| `PropTaxAV` | `property.annual_value` |
| `PropTaxRate` | `property.tax_rate_percent` |
| `PropTaxPeriod` | `property.tax_billing_period` |
| `PropTaxStartDate` | `property.tax_period_start_date` |
| `PropAddress`, `propame`, `PropertyAddress` | — |

### Sale, option, deposit, completion

| Legacy | Canonical |
|---|---|
| `PropPrice` | `sale.price_amount` |
| `OptionDate` | `option.date` |
| `OptionPeriod`, `OptionPeriodTemp` | `option.period_days` (+ `option.period_input_side`) |
| `OptionExpiryDate`, `OptionExpiryDateTemp` | `option.expiry_date` (+ `option.period_input_side`) |
| `OPTIONPERIOD` | derivation behind `option.period_days` / `option.expiry_date` |
| `OptionExerciseDate` | `option.exercise_date` |
| `OptionAmt` | `option.fee_amount` |
| `NomineeType` | `option.nominee_permitted` |
| `FurnitureIncluded` | `option.furniture_included` |
| `OptionPercentage`, `OptionPercentageTemp` | `deposit.percentage` (+ `deposit.input_side`) |
| `OptionExerciseAmt`, `OptionExerciseAmtTemp` | `deposit.amount_payable_on_exercise` |
| `OPTIONEXERCISEAMT` | derivation behind `deposit.amount_payable_on_exercise` |
| `PROPDEPOSIT` | `deposit.total_amount` |
| `CompletionPeriod`, `CompletionPeriodTemp` | `completion.period_weeks` (+ `completion.period_input_side`) |
| `CompletionDateScheduled`, `CompletionDateScheduledTemp` | `completion.scheduled_date` |
| `COMPLETIONPERIOD`, `COMPLETIONDATE` | derivations behind `completion.scheduled_date` / `completion.elapsed_days` |
| `VenSolBills` | `completion.vendor_solicitor_bills_amount` |
| `CompletionDate`, `CompletionDateActual` | — |

### GST

| Legacy | Canonical |
|---|---|
| `GSTRate` | `gst.rate_percent` (numeric input; option lists dropped) |
| `GST` | `gst.amount` |
| `IF PropType = "Commercial"` (GST gate) | `gst.applicable` (derived) |

### Tenancy and MCST

| Legacy | Canonical |
|---|---|
| `TenantName` | `tenancy.tenant_name` |
| `TenantAdd` | `tenancy.tenant_address` |
| `TenantAgreementDate` | `tenancy.agreement_date` |
| `TenantDeposit` | `tenancy.security_deposit_amount` |
| `Rent` | `tenancy.rent_amount` |
| `RentPeriod` | `tenancy.rent_billing_period` |
| `RentStartDate` | `tenancy.rent_period_start_date` |
| `RentEndDate` | `tenancy.rent_period_end_date` (derived) |
| `MonthlyRent` | `tenancy.monthly_rent_amount` (derived) |
| `MCSTNo` | `mcst.registration_no` |
| `MCSTAdd` | `mcst.address` |
| `MaintenanceFee` | `mcst.maintenance_fee_amount` |
| `MaintenancePeriod` | `mcst.maintenance_billing_period` |
| `MaintenanceStartDate` | `mcst.maintenance_period_start_date` |
| `MaintenanceEndDate` | `mcst.maintenance_period_end_date` (derived) |
| `MonthlyMaintenance` | `mcst.monthly_maintenance_amount` (derived) |
| `IF PropFlatType = "Flat"` (MCST gate) | `mcst.subject_to_mcst` (new explicit input) |

### CPF and redemption

| Legacy | Canonical |
|---|---|
| `RdemptionType` | `redemption.types` (`enum_set`) |
| `CPFVenType` | `cpf_refunds[].applies` |
| `CPFIndividualRefund` | `cpf_refunds[].amount` |
| `CPFRefund` | `cpf_refunds.total_amount` (derived) |
| `CPFDischCertNo` | `cpf_refunds.discharge.charge_no` |
| `CPFVenRef` | `cpf_refunds.discharge.cpf_file_reference` |
| `CPFVenFirm` | `cpf_refunds.discharge.solicitor_firm` |
| `CPFVenFirmAdd` | `cpf_refunds.discharge.solicitor_address` |
| `CPFVenSolName` | `cpf_refunds.discharge.solicitor_name` |
| `CPFVenSolRef` | `cpf_refunds.discharge.solicitor_reference` |
| `RedemptionType` | `loan_redemptions[].facility_type` |
| `RedemptionHousingLoanAmt`, `RedemptionOverdraftAmt` | `loan_redemptions[].amount` (one entry each) |
| `REDEMPTIONTOTALAMT` | `loan_redemptions.total_amount` (derived) |
| `RedemptionCertNo` | `loan_redemptions[].mortgage_instrument_no` |
| `BankVenName` | `loan_redemptions[].mortgagee_name` |
| `BankVenAdd` | `loan_redemptions[].mortgagee_address` |
| `BankVenID` | `loan_redemptions[].mortgagee_rcb_no` |
| `BankVenRef` | `loan_redemptions[].mortgagee_file_reference` |
| `BankVenFirm` | `loan_redemptions[].solicitor_firm` |
| `BankVenFirmAdd` | `loan_redemptions[].solicitor_address` |
| `BankVenSolName` | `loan_redemptions[].solicitor_name` |
| `BankVenSolRef` | `loan_redemptions[].solicitor_reference` |
| `BankVenBorrowerType` | `loan_redemptions[].has_third_party_borrower` |
| `BankVenBorrower` | `loan_redemptions[].borrowers[].name` |
| `BankVenBorrowerAdd` | `loan_redemptions[].borrowers[].address` |
| `BankVenBorrowerIDType` | `loan_redemptions[].borrowers[].id_type` |
| `BankVenBorrowerID` | `loan_redemptions[].borrowers[].id_number` |
| `BankVenSolPC` | — |

### Agent, stakeholding, apportionments, totals

| Legacy | Canonical |
|---|---|
| `AgentName` | `agent.name` |
| `AgentCommissionRate` | `agent.commission_rate_percent` |
| `AgentCommission` | `agent.commission_amount` |
| `OptionStakeholdingType` | `stakeholder_monies.held_by_vendor_solicitors` |
| `OptionExerciseAmt` (on the F055 release line) | `stakeholder_monies.release_amount` (own field) |
| `PropTax`, `PropTaxMonthly` | `apportionments.property_tax.monthly_amount` (derived) |
| `PropTaxEndDate` | `apportionments.property_tax.end_date` (derived) |
| `PropTaxApportion` | `apportionments.property_tax.amount` |
| `RentApportion` | `apportionments.rent.amount` |
| `MaintenanceApportion` | `apportionments.maintenance.amount` |
| `«CompletionDateScheduled + 1 DAYS»` | `apportionments.start_date` (derived) |
| `SALESLESSRENTETC` | `completion_account.purchaser.price_less_credits` |
| `PurCompletionTotal` (F050) | `completion_account.purchaser.balance_payable` |
| `CalculateCompTemp1` | `completion_account.vendor.proceeds_before_apportionments` |
| `CompletionTotal` | `completion_account.vendor.net_proceeds` |
| `PropTaxDeduction` | `document_specific.f011.property_tax_stakeholding_amount` |
| `DevName` | `document_specific.f011.developer_name` |
| `DevSaleAgreementDate` | `document_specific.f011.developer_agreement_date` |

---

## 24. F010-only fields

F010 (completed / TOP-issued property) defines **no business concept that F011 lacks**. Its only distinct
entries are one derived presentation value and excluded debris. The asymmetry is expected and is not corrected
(`AMR-018`).

| Canonical name | Src | Legacy | Note |
|---|---|---|---|
| `vendors.addresses_joined` | derived | `VENADDCOMP` | F010 prints the vendors' address as a single flattened line; F011 prints `vendors[].address` inside the party repeat instead. Same underlying data, different rendering. |

Also F010-specific, and **not** part of the schema:

| Item | Status |
|---|---|
| `vendors[].id_type`, `vendors[].id_number` | Defined in `f010.cmp` but printed by no F010 body; F011 does not define them at all. Canonically owned by the intake sheet. |
| Matter-link prefill (`mlTe_*`, `mlDa_*`, `MLACTIONITCOMP`) | F010 only; F011 has no such feed. Excluded as fields (§22) — prefill is value provenance, so the difference needs no handling. |
| `PropAddress`, `propame`, `PropertyAddress`, `Text1` | Excluded debris (§22). |
| `«INSERT "i-hd.docx"»` | Document assembly, not data. The inserted body is empty. |

---

## 25. F011-only fields

F011 (property still under development, effected as an assignment of the developer sale-and-purchase agreement).

| Canonical name | Type | Src | Legacy | Note |
|---|---|---|---|---|
| `document_specific.f011.developer_name` | string | input | `DevName` | Party to the original agreement being assigned. |
| `document_specific.f011.developer_agreement_date` | date | input | `DevSaleAgreementDate` | Date of that agreement. |
| `document_specific.f011.property_tax_stakeholding_amount` | money | input | `PropTaxDeduction` | Sum withheld pending IRAS assessment. Presence is the gate. |
| `property.occupancy = no_top` | enum value | input | `PropVacancy = "No TOP"` | Valid **only** in the under-development workflow. Not a defect in F010's shorter option list. |

F011 also uses `vendors[].address` and `purchasers[].address` directly in its party repeats, where F010 uses the
joined form. Same fields, different rendering.

---

## 26. Completion-account-only fields

Used by F050 and/or F055 and by neither Option document.

| Canonical name | Src | Documents |
|---|---|---|
| `gst.applicable`, `gst.rate_percent`, `gst.base_amount`, `gst.amount` | derived / input | F050, F055 |
| `property.annual_value`, `property.tax_rate_percent`, `property.tax_billing_period`, `property.tax_period_start_date` | input | F050, F055 |
| `tenancy.security_deposit_amount`, `tenancy.rent_amount`, `tenancy.rent_billing_period`, `tenancy.rent_period_start_date` | input | F050, F055 |
| `tenancy.monthly_rent_amount`, `tenancy.rent_period_end_date` | derived | F050, F055 |
| `mcst.maintenance_fee_amount`, `mcst.maintenance_billing_period`, `mcst.maintenance_period_start_date` | input | F050, F055 |
| `mcst.monthly_maintenance_amount`, `mcst.maintenance_period_end_date` | derived | F050, F055 |
| `apportionments.*` (all instances, all components) | derived | F050, F055 |
| `completion_account.purchaser.*` | derived | F050 |
| `completion_account.vendor.*` | derived | F055 |
| `completion.vendor_solicitor_bills_amount` | input | F055 |
| `redemption.types` | input | F055 |
| `cpf_refunds.total_amount` | derived | F055 (the per-vendor `cpf_refunds[]` entries and `cpf_refunds.discharge.*` are intake-only — F055 consumes only the total) |
| `loan_redemptions[]`, `loan_redemptions.total_amount` | input / derived | F055 |
| `agent.commission_amount` | input | F055 |
| `stakeholder_monies.release_amount` | derived | F055 |
| `deposit.total_amount` | derived / input | F050, F055 (and the Option documents — see §7) |

F050 uses none of the CPF, redemption, agent-commission, solicitor-bills or stakeholding fields: it is the
purchaser-facing statement and carries no vendor deductions.

---

## 27. Fields shared across the full matter lifecycle

Used from intake through to the Option, both completion accounts and the payment authority. These are the fields
where a single canonical definition matters most — a divergence here would surface as two documents disagreeing
about the same matter.

| Canonical name | Documents |
|---|---|
| `matter.reference` | F010/F011, INFO |
| `matter.workflow` | F010/F011, INFO |
| `property.address` | F010/F011, F050, F055, F060, INFO |
| `property.use_type` | F010/F011, F050, F055, INFO |
| `property.building_type` | F010/F011, F050, F055, INFO |
| `property.occupancy` | F010/F011, F050, F055, INFO |
| `sale.price_amount` | F010/F011, F050, F055, INFO |
| `option.fee_amount` | F010/F011, F050, F055, INFO |
| `deposit.total_amount` | F010/F011, F050, F055 |
| `deposit.amount_payable_on_exercise` | F010/F011, F050, F055, INFO |
| `option.exercise_date` | F010/F011, INFO (anchors every completion date) |
| `completion.scheduled_date` | F010/F011, F050, F055, F060, INFO |
| `vendors[]`, `vendors.count`, `vendors.names_joined` | F010/F011, F060, INFO |
| `purchasers[]`, `purchasers.count`, `purchasers.names_joined` | F010/F011, INFO |
| `solicitors.vendor.firm`, `solicitors.vendor.address` | F010/F011, F060, INFO |
| `mcst.subject_to_mcst` | F010/F011, F050, F055, INFO |
| `stakeholder_monies.held_by_vendor_solicitors` | F010/F011, F055 |
| `tenancy.tenant_name` | F010/F011, INFO |

**Cross-document invariants worth asserting once the calculation layer exists**

- `deposit.total_amount = option.fee_amount + deposit.amount_payable_on_exercise` (`AMR-006`, `AMR-007`).
- `apportionments.start_date` is one value shared by both accounts, so F050 and F055 cannot disagree about the
  apportionment boundary (`AMR-009`).
- `property.tax_billing_period` affects only `apportionments.property_tax.end_date`, never the monthly amount:
  the legacy period-scaled charge divided by the same period yields `annual ÷ 12` either way, so both
  formulations agree (`AMR-011`).

---

## 28. Field-semantic decisions

Every field-semantic question raised during schema review is now closed. Each decision below is binding; the
`TA` records in [`docs/approved-migration-rules.md`](../../../docs/approved-migration-rules.md) carry the
rationale. **None remains open.**

**S-1 (closed) — `deposit.total_amount` is the contractual deposit.** Entered directly or derived from
`sale.price_amount × deposit.percentage`; the same field either way. The completion accounts use this figure. No
"amount actually received" field is created. If the client later distinguishes a received amount, that is a new
field and a new rule. See `TA-7`.

**S-2 (closed) — `agent.commission_rate_percent` and `agent.commission_amount` are independent inputs.** Neither
is derived from the other and neither overwrites the other. F010/F011 use the rate in their commission clause;
F055 uses the amount as the deduction, and an entered amount is authoritative. See `TA-8`.

**S-3 (closed) — `vendors[].address` holds one address per vendor.** A single entry may serve every vendor. The
legacy graying of later addresses (`IF COUNTER > 1 GRAY VenAdd` in F011 and F060) is a rendering choice, not a
cardinality rule, so no `vendors.common_address` field is introduced. Same treatment for
`purchasers[].address`. See `TA-10`.

**S-4 (closed) — `tenancy` is singular.** Legacy models exactly one tenancy, one security deposit and one rent
stream, and that is preserved. Should multiple tenancies arise, `tenancy` becomes `tenancies[]` and
`apportionments.rent` becomes one instance per tenancy — a future change, not an open question.

**S-5 (closed) — `cpf_refunds[].applies` is retained.** Legacy `CPFVenType` is an explicit per-vendor answer, so
the flag is kept and validated as true for every stored entry. Entry existence and the flag must agree.

**Apportionment validation.** Where a line's `[B]` falls before `[A]`, the inputs are invalid: the line is
blocked and correction requested. No negative figure, no silent zero, no silent roll-forward. See `TA-9` and
CALC-012 in [`calculation-rules.md`](../calculations/calculation-rules.md).

**Precedence principle.** Across the model, an explicit user-entered value is preserved rather than overwritten
by a derived one. The `*_input_side` markers, the independent agent fields and the authoritative F055 commission
amount are all instances of this.
