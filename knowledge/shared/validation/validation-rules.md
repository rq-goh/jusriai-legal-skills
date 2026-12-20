# Validation Rules

Consolidated pre-generation validation for the five migrated documents, extracted from the accepted document
specifications and the approved migration rules.

**Governed by** [`docs/approved-migration-rules.md`](../../../docs/approved-migration-rules.md). Field names are
those of [`matter-schema.md`](../schemas/matter-schema.md); calculation references point to
[`calculation-rules.md`](../calculations/calculation-rules.md). This file **consolidates**; it does not invent.
Every rule below traces to a document-spec section or an approved rule, and **no new legal validation is
introduced**.

**Scope.** Validation answers one question: *may this document be generated from the current matter data?* It
does not decide which document to produce (see the architecture note on document selection), and it never
supplies a missing value.

**Two classes**

| Class | Meaning |
|---|---|
| `VAL-Snn` | **Shared** — the same rule applies to two or more documents with the same meaning |
| `VAL-Dnn` | **Document-specific** — applies to one document, usually because of a capability limit or a scope exclusion in that document |

A rule is shared only where the *meaning* is the same, not merely where the wording of two specs resembles the
other. Where two documents check a superficially similar thing for different reasons, the rules are kept apart.

**Universal failure behaviour.** Unless a rule says otherwise: **block generation, report every failure in one
response, name the offending field or condition, and supply nothing.** No value is invented, inferred,
defaulted or carried over. This is the operating discipline inherited from the legacy skill and it overrides any
convenience default.

---

## 1. Shared validation rules

### VAL-S01 — Workflow exclusivity: F010 XOR F011

| | |
|---|---|
| **Name** | Option workflow is exclusive |
| **Applies to** | F010, F011 |
| **Trigger** | Any request to generate an Option document |
| **Required fields** | `matter.workflow` |
| **Condition** | `matter.workflow = option_completed` → F010 only. `matter.workflow = option_under_development` → F011 only. **Never both for one matter** |
| **Failure** | Block. If the requested document contradicts `matter.workflow`, stop and state which document the workflow selects |
| **Message purpose** | Tell the user the two Option documents are mutually exclusive and which one their matter indicates |
| **Source** | F010 §2–§3; F011 §2–§3 |
| **Rule** | `AMR-018` |
| **Class** | Shared |

If `matter.workflow` is unanswered, generation stops **before any other field is collected** — the workflow
determines the field set, the option lists and the clause set.

### VAL-S02 — Conditions are evaluated before requiredness

| | |
|---|---|
| **Name** | Condition-first evaluation |
| **Applies to** | F010, F011, F050, F055, F060 |
| **Trigger** | Start of every validation pass |
| **Required fields** | The gating fields of each document (`property.use_type`, `property.occupancy`, `mcst.subject_to_mcst`, `redemption.types`, `stakeholder_monies.held_by_vendor_solicitors`, presence gates) |
| **Condition** | All inclusion conditions are resolved **first**; only fields required by the surviving blocks are then treated as required |
| **Failure** | A gating field that is itself unanswered blocks, because requiredness cannot be determined |
| **Message purpose** | Distinguish "we cannot yet tell what you need" from "you are missing X" |
| **Source** | All five specs, Validation §; legacy skill discipline |
| **Rule** | `AMR-002` (conditional behaviour preserved) |
| **Class** | Shared |

F060 is a degenerate case: it has no conditions at all, so every required field is required unconditionally.

### VAL-S03 — Required fields complete, reported together

| | |
|---|---|
| **Name** | Completeness with single-response reporting |
| **Applies to** | all five |
| **Trigger** | After VAL-S02 |
| **Required fields** | Each document's required set, per its spec §3/§4 |
| **Condition** | Every field required by a surviving block is answered |
| **Failure** | Block; list **all** missing fields in one response, never one at a time |
| **Message purpose** | Let the user gather everything in a single pass |
| **Source** | F010 §17.3; F011 §24.3; F050 §21.1; F055 §25.1; F060 §20.1 |
| **Rule** | `AMR-002`; calculation-rules missing-input convention |
| **Class** | Shared |

### VAL-S04 — Answer freshness

| | |
|---|---|
| **Name** | No stale or carried-over answers |
| **Applies to** | all five |
| **Trigger** | Every generation request |
| **Required fields** | — |
| **Condition** | Only answers from the current conversation, or a freshly supplied matter record, are used. No stale workspace file, no cached state, no answers from another matter |
| **Failure** | Block; state that answers must be re-supplied or the matter record refreshed |
| **Message purpose** | Prevent a document being produced from another matter's data |
| **Source** | All five specs, Validation §; `legacy/implementation/old-skill/SKILL.md` |
| **Rule** | — (operating discipline carried forward) |
| **Class** | Shared |

### VAL-S05 — Completion date known

| | |
|---|---|
| **Name** | Scheduled completion date available |
| **Applies to** | F050, F055, F060 (consumers); F010, F011 (producers) |
| **Trigger** | Any document printing or deriving from the completion date |
| **Required fields** | `completion.scheduled_date`; upstream `option.exercise_date` and one of `completion.period_weeks` / the entered date |
| **Condition** | `completion.scheduled_date` is resolved via CALC-003 or CALC-004 before generation |
| **Failure** | Block. For the accounts this also blocks every apportionment, since all three start dates derive from it |
| **Message purpose** | Identify the completion date as the blocking dependency, not the apportionment inputs |
| **Source** | F050 §21.2; F055 §25.2; F060 §20.3 |
| **Rule** | `AMR-005` |
| **Class** | Shared |

### VAL-S06 — Bidirectional input-side markers set

| | |
|---|---|
| **Name** | Entered side declared for every either/or pair |
| **Applies to** | F010, F011 |
| **Trigger** | Option, deposit or completion figures are needed |
| **Required fields** | `option.period_input_side`, `deposit.input_side`, `completion.period_input_side`, plus the entered side of each pair |
| **Condition** | Each marker is set and the side it names is answered |
| **Failure** | Block; name the pair whose input side is undeclared |
| **Message purpose** | Prevent the engine guessing which side the user supplied |
| **Source** | F010 §17.8; F011 §24.9 |
| **Rule** | `AMR-004`, `AMR-005`, `AMR-006`, `TA-4` |
| **Class** | Shared |

### VAL-S07 — Date ordering

| | |
|---|---|
| **Name** | Chronology of option and completion dates |
| **Applies to** | F010, F011 |
| **Trigger** | Option or completion dates present |
| **Required fields** | `option.date`, `option.expiry_date`, `option.exercise_date`, `completion.scheduled_date` |
| **Condition** | `option.expiry_date ≥ option.date`; `completion.scheduled_date ≥ option.exercise_date` |
| **Failure** | Block; name the pair that is out of order |
| **Message purpose** | Catch transposed or mistyped dates before they propagate into every downstream figure |
| **Source** | F010 §17.9; F011 §24.10 |
| **Rule** | `AMR-004`, `AMR-005` |
| **Class** | Shared |

### VAL-S08 — Deposit invariant

| | |
|---|---|
| **Name** | Deposit components reconcile |
| **Applies to** | F010, F011 (assert); F050, F055 (consume) |
| **Trigger** | Any deposit figure is printed |
| **Required fields** | `deposit.total_amount`, `option.fee_amount`, `deposit.amount_payable_on_exercise` |
| **Condition** | `deposit.total_amount = option.fee_amount + deposit.amount_payable_on_exercise`, on **both** input paths |
| **Failure** | Block; report the three figures and the discrepancy |
| **Message purpose** | Surface an inconsistent deposit before it reaches a completion account |
| **Source** | F010 §17.10; F011 §24.11; CALC-007 |
| **Rule** | `AMR-006`, `AMR-007`, `TA-7` |
| **Class** | Shared |

The deposit is the **contractual** amount throughout; there is no "amount actually received" concept (`TA-7`).

#### Approved deposit validation amendment — 18 December 2026

Development approval: Step 29D.4.
Implementation authorisation: Step 29D.6.
Final legal acceptance remains pending.

- VAL-S08.a1 remains unchanged: the contractual deposit must equal
  the option fee plus the amount payable on exercise.
- VAL-S08.a2: the amount payable on exercise must be non-negative.
- A negative exercise fee blocks document generation. Report the
  inconsistency and request review of the supplied amounts.
- Never replace a negative amount with zero or automatically adjust
  the option fee or contractual deposit.
- An exercise fee of exactly zero requires review and confirmation,
  rather than automatic rejection. Non-standard contractual
  arrangements may exist. Final treatment is pending lawyer confirmation.
- A positive exercise fee passes this additional constraint, subject
  to all other applicable validation requirements.
- The constraint applies on both deposit input paths and across
  F010, F011, F050 and F055.

The zero-value confirmation workflow is a separate implementation
requirement. The non-negative assertion alone does not implement it.

### VAL-S09 — Party lists populated and typed

| | |
|---|---|
| **Name** | Parties present with an execution type |
| **Applies to** | F010, F011 (vendors and purchasers); F060 (vendors) |
| **Trigger** | Any party recital, joined name or signature block |
| **Required fields** | `vendors[]`, `purchasers[]` as the document uses them; `.name`; `.party_type` where an execution block prints |
| **Condition** | Each list the document uses has ≥ 1 entry with a name. For F010 and F011, `party_type` is answered for **every** party |
| **Failure** | Block; name the list and the entry index |
| **Message purpose** | The execution block cannot be rendered without knowing individual vs company |
| **Source** | F010 §17.4–17.5; F011 §24.5–24.6; F060 §20.2 |
| **Rule** | `AMR-021`, `AMR-002` |
| **Class** | Shared |

F055 uses **no** party fields and is out of scope for this rule.

### VAL-S10 — Occupancy value valid for the document

| | |
|---|---|
| **Name** | Occupancy within the document's option list |
| **Applies to** | F010, F011, F050, F055 |
| **Trigger** | Any occupancy-gated block |
| **Required fields** | `property.occupancy` |
| **Condition** | F011 accepts `no_top`, `vacant`, `tenanted`. F010, F050 and F055 accept `vacant` or `tenanted` only |
| **Failure** | Block. For F010, `no_top` additionally indicates the wrong document (VAL-S01). For F011, an unrecognised value must block because its three-way `«ELSE IF»` chain has **no default branch** |
| **Message purpose** | Prevent a document rendering an empty or wrong possession clause |
| **Source** | F010 §17.2; F011 §24.2 and §23 D-1; F050 §4; F055 §4 |
| **Rule** | `AMR-019` |
| **Class** | Shared |

### VAL-S11 — Commercial property requires a GST rate

| | |
|---|---|
| **Name** | GST prerequisites |
| **Applies to** | F050, F055 |
| **Trigger** | `property.use_type = commercial` |
| **Required fields** | `property.use_type`, `sale.price_amount`, `gst.rate_percent` |
| **Condition** | When and only when the property is commercial, `gst.rate_percent` is answered. **No default rate** |
| **Failure** | Block; state that the prevailing rate must be supplied. Never substitute 7%, 9% or any legacy value |
| **Message purpose** | An unattended interview must not silently produce a rate |
| **Source** | F050 §10, §21.4; F055 §25.4 |
| **Rule** | `AMR-013`, `TA-2` |
| **Class** | Shared |

F010 and F011 are **out of scope**: they state "the prevailing rate" as wording only and print no rate or figure.

### VAL-S12 — MCST prerequisites

| | |
|---|---|
| **Name** | Maintenance apportionment inputs |
| **Applies to** | F050, F055 (amounts); F010, F011 (clause gate only) |
| **Trigger** | `mcst.subject_to_mcst` is true |
| **Required fields** | `mcst.subject_to_mcst`; and for the accounts, `mcst.maintenance_fee_amount`, `mcst.maintenance_billing_period`, `mcst.maintenance_period_start_date` |
| **Condition** | The explicit MCST answer is present. If true, the accounts additionally require all three maintenance inputs |
| **Failure** | Block; name the missing maintenance inputs |
| **Message purpose** | Distinguish "is there an MCST?" from "we need the maintenance figures" |
| **Source** | F050 §14, §21.6; F055 §18, §25.8; F010 §5; F011 §5 |
| **Rule** | `AMR-020` |
| **Class** | Shared |

`mcst.subject_to_mcst` is asked **explicitly**; the legacy `PropFlatType = "Flat"` inference is not the gate.
`property.building_type` may pre-fill the question but never substitutes for it.

### VAL-S13 — Tenancy prerequisites

| | |
|---|---|
| **Name** | Tenanted-property inputs |
| **Applies to** | F010, F011, F050, F055 — **with document-scoped field sets** |
| **Trigger** | `property.occupancy = tenanted` |
| **Required fields** | **Option documents:** `tenancy.tenant_name`, `tenancy.agreement_date`. **Accounts:** `tenancy.security_deposit_amount`, `tenancy.rent_amount`, `tenancy.rent_billing_period`, `tenancy.rent_period_start_date` |
| **Condition** | The field set required by the requesting document is answered |
| **Failure** | Block; name the missing fields for that document only |
| **Message purpose** | Avoid demanding account figures for an Option document, or tenant identity for an account |
| **Source** | F010 §5, §17.7; F011 §5, §24.8; F050 §21.5; F055 §25.7 |
| **Rule** | `AMR-012` |
| **Class** | Shared *(one trigger, two field sets)* |

The Option documents name the tenant and the agreement date but print **no** figure; the accounts print figures
but **no** tenant identity. Do not merge the field sets.

### VAL-S14 — Property-tax inputs present

| | |
|---|---|
| **Name** | Property-tax apportionment inputs |
| **Applies to** | F050, F055 |
| **Trigger** | Always — the property-tax row is **ungated** in both accounts |
| **Required fields** | `property.annual_value`, `property.tax_rate_percent`, `property.tax_billing_period`, `property.tax_period_start_date` |
| **Condition** | All four answered |
| **Failure** | **Block with a missing-field report.** Never print a zero, never print a blank row, never omit the row |
| **Message purpose** | State that the property-tax line is unconditional in this document and needs all four inputs |
| **Source** | F050 §15, §21.3; F055 §19, §25.3 |
| **Rule** | `TA-12` (recorded for F050; the same treatment applies to F055's equally ungated row) |
| **Class** | Shared |

`property.tax_period_start_date` does not exist in `info` and must be added to intake (`AMR-011`).

### VAL-S15 — Apportionment period validity

| | |
|---|---|
| **Name** | `[B] ≥ [A]` guard |
| **Applies to** | F050, F055 — every apportioned line |
| **Trigger** | Any apportionment is computed |
| **Required fields** | `apportionments.start_date` `[A]`, the line's `end_date` `[B]` |
| **Condition** | For each line, `[B] ≥ [A]` |
| **Failure** | **Invalid input.** Block and request correction of the period start date. Never emit a negative apportionment, never silently substitute zero, never silently roll the billing period forward |
| **Message purpose** | Name the line and its period start date as the thing to fix |
| **Source** | F050 §21.7; F055 §25.16; CALC-012 |
| **Rule** | `TA-9` |
| **Class** | Shared |

Reported as an **input error**, not a missing input — the data is present but inconsistent.

### VAL-S16 — One shared apportionment start date

| | |
|---|---|
| **Name** | Single boundary across lines and accounts |
| **Applies to** | F050, F055 |
| **Trigger** | Any apportionment |
| **Required fields** | `completion.scheduled_date` |
| **Condition** | Every apportioned line in **both** accounts uses one value, `completion.scheduled_date + 1 day` |
| **Failure** | Block if any line resolves a different start date |
| **Message purpose** | Guarantee the two accounts reconcile by construction |
| **Source** | F050 §12, §21.8; F055 §17, §25.15 |
| **Rule** | `AMR-009`, CALC-009 |
| **Class** | Shared |

### VAL-S17 — Arithmetic reconciliation of the printed statement

| | |
|---|---|
| **Name** | Printed rows tie to printed totals |
| **Applies to** | F050, F055 |
| **Trigger** | Before output |
| **Required fields** | Every printed line amount and total |
| **Condition** | The printed rows sum to the printed subtotal, and the subtotal plus the printed additions (and, in F055, the add-back) sums to the printed final total — computed from the **rounded** line items |
| **Failure** | Block; report the rows, the expected total and the difference |
| **Message purpose** | A completion account that does not add up must never leave the system |
| **Source** | F050 §16, §21.9; F055 §20, §25.17 |
| **Rule** | `TA-3`, `AMR-017` |
| **Class** | Shared |

### VAL-S18 — Provenance of every printed amount

| | |
|---|---|
| **Name** | No untraceable figure |
| **Applies to** | F050, F055 (amounts); all five (fields) |
| **Trigger** | Before output |
| **Required fields** | — |
| **Condition** | Every printed amount traces to a named canonical input or a calculation ID in the document's row table. No figure arrives by any other route |
| **Failure** | Block; name the unattributed value |
| **Message purpose** | Prevent a model-improvised or inferred number reaching a legal document |
| **Source** | F050 §21.10; F055 §25.19 |
| **Rule** | `AMR-017`, `TA-1` |
| **Class** | Shared |

### VAL-S19 — Agent commission gating

| | |
|---|---|
| **Name** | Agent fields gate independently |
| **Applies to** | F010, F011 (clause); F055 (deduction) |
| **Trigger** | Agent data present |
| **Required fields** | `agent.name`, `agent.commission_rate_percent` (option documents); `agent.commission_amount` (F055) |
| **Condition** | **Option documents:** if `agent.name` is answered, `agent.commission_rate_percent` must be answered — the clause prints the rate. **F055:** the *presence* of `agent.commission_amount` gates the deduction row; absent and zero are not equivalent |
| **Failure** | Block on a named agent with no rate (option documents). No failure in F055 for an absent amount — the row simply does not print |
| **Message purpose** | Distinguish a missing rate from a deliberate absence of commission |
| **Source** | F010 §17.6; F011 §24.7; F055 §14, §9 |
| **Rule** | `AMR-016`, `TA-8` |
| **Class** | Shared *(one concept, two document behaviours)* |

`agent.commission_amount` is **never derived** from `agent.commission_rate_percent`, and neither field
overwrites the other (`TA-8`).

### VAL-S20 — Condition-grammar capability and fail-fast

| | |
|---|---|
| **Name** | Unsupported condition aborts |
| **Applies to** | all five — **binding on F011**, which is the only document using `«ELSE IF»` and `!=` |
| **Trigger** | Any conditional block is evaluated |
| **Required fields** | — |
| **Condition** | The engine supports `=`, `!=`, `<`, `>`, `ANSWERED(…)` **with or without a space before the parenthesis**, `AND`, `OR`, and chained `«ELSE IF»`. An unparsed condition **aborts with a report** |
| **Failure** | Block. An unrecognised condition is **never** treated as false |
| **Message purpose** | The legacy Python silently dropped unsupported branches; that failure mode must not survive |
| **Source** | F011 §24.13, §23 D-10; F010 §10.2 (AND); F055 §24 D-13 |
| **Rule** | `DL-028`, `AMR-002` |
| **Class** | Shared |

---

## 2. Document-specific validation rules

### F011

### VAL-D01 — Developer fields required

| | |
|---|---|
| **Name** | Original Agreement particulars |
| **Applies to** | F011 |
| **Trigger** | Always |
| **Required fields** | `document_specific.f011.developer_name`, `document_specific.f011.developer_agreement_date` |
| **Condition** | Both answered |
| **Failure** | Block; state that the assignment clause is the operative provision and names both |
| **Message purpose** | Without them F011 has no subject matter |
| **Source** | F011 §4, §13, §24.4 |
| **Rule** | `AMR-018` |
| **Class** | Document-specific |

### F050

### VAL-D02 — Purchaser-account scope exclusion

| | |
|---|---|
| **Name** | No vendor-side rows in F050 |
| **Applies to** | F050 |
| **Trigger** | Before output |
| **Required fields** | — |
| **Condition** | No CPF refund, loan redemption, agent commission, solicitor's bills or stakeholding release appears in the output, **even when those fields are populated on the matter for F055** |
| **Failure** | Block; name the leaked row |
| **Message purpose** | The purchaser must never see the vendor's deductions |
| **Source** | F050 §1, §21.11 |
| **Rule** | `AMR-017`, `DL-003` |
| **Class** | Document-specific |

### F055

### VAL-D03 — Single mortgagee identity

| | |
|---|---|
| **Name** | One mortgagee per F055 |
| **Applies to** | F055 |
| **Trigger** | `redemption.types` contains `loan` |
| **Required fields** | `loan_redemptions[].mortgagee_name` on every populated entry |
| **Condition** | All populated entries name the **same** mortgagee |
| **Failure** | **Block.** Report that F055's legacy document structure supports only one mortgagee identity. Never choose the first, concatenate names, omit one, or redesign the row |
| **Message purpose** | Prevent misattributing a debt to the wrong lender |
| **Source** | F055 §13, §25.12, §27 |
| **Rule** | `TA-13` |
| **Class** | Document-specific — a **document-capability limit**, not a data rule. The canonical `loan_redemptions[]` model stays repeatable |

### VAL-D04 — Redemption entries exist when selected

| | |
|---|---|
| **Name** | Selected redemption types have data |
| **Applies to** | F055 |
| **Trigger** | `redemption.types` is answered |
| **Required fields** | `cpf_refunds[]`, `loan_redemptions[]` |
| **Condition** | If `cpf` is selected, ≥ 1 CPF entry with an amount. If `loan` is selected, ≥ 1 loan entry with an amount **and** a mortgagee name |
| **Failure** | Block; name the selected type with no entries |
| **Message purpose** | A selected type with no data would print an empty deduction row |
| **Source** | F055 §25.5–25.6 |
| **Rule** | `AMR-014` |
| **Class** | Document-specific |

### VAL-D05 — CPF and loan coexistence

| | |
|---|---|
| **Name** | CPF and loan are not alternatives |
| **Applies to** | F055 |
| **Trigger** | `redemption.types` resolved |
| **Required fields** | `redemption.types` |
| **Condition** | `redemption.types` may hold **both** values. Both rows print and both totals are deducted. Neither may be suppressed because the other is present |
| **Failure** | Block if the engine renders these as mutually exclusive |
| **Message purpose** | Guard against the legacy equality test being reintroduced |
| **Source** | F055 §12, §13, §25.10 |
| **Rule** | `AMR-014` |
| **Class** | Document-specific *(F055 is the only document with these rows)* |

### VAL-D06 — Externally supplied redemption amounts

| | |
|---|---|
| **Name** | CPF and lender figures are inputs |
| **Applies to** | F055 |
| **Trigger** | Any CPF or redemption amount |
| **Required fields** | `cpf_refunds[].amount`, `loan_redemptions[].amount` |
| **Condition** | No amount is computed, estimated, or reconciled against any balance. No CPF accrued interest is calculated |
| **Failure** | Block if any such figure is derived rather than supplied |
| **Message purpose** | These come from the CPF Board and the lender, never from the system |
| **Source** | F055 §5, §12, §13, §25.11 |
| **Rule** | `AMR-015` |
| **Class** | Document-specific |

### VAL-D07 — Stakeholding integrity, both branches

| | |
|---|---|
| **Name** | Add-back exactly once, deposit unmutated |
| **Applies to** | F055 |
| **Trigger** | Always |
| **Required fields** | `stakeholder_monies.held_by_vendor_solicitors`, `deposit.amount_payable_on_exercise`, `deposit.total_amount` |
| **Condition** | **With stakeholding:** the release appears exactly once, equals `deposit.amount_payable_on_exercise`, and the deposit row still shows the **full** contractual deposit. **Without:** the release is zero and the deposit row is unaffected |
| **Failure** | Block; report which branch failed and the two figures |
| **Message purpose** | The legacy field reuse could understate the deposit depending on evaluation order; this guard makes that impossible |
| **Source** | F055 §15, §25.13–25.14 |
| **Rule** | `AMR-008`, CALC-020 |
| **Class** | Document-specific |

### VAL-D08 — Both printed totals agree

| | |
|---|---|
| **Name** | Table total equals the restated total |
| **Applies to** | F055 |
| **Trigger** | Before output |
| **Required fields** | `completion_account.vendor.net_proceeds` |
| **Condition** | The figure at row R-20 and the figure in the closing sentence are identical, and both use the standard money format |
| **Failure** | Block |
| **Message purpose** | F055 prints its total twice; legacy formatted only one of them |
| **Source** | F055 §20, §24 D-4, §25.18 |
| **Rule** | `TA-5`, `TA-3` |
| **Class** | Document-specific |

### VAL-D09 — Vendor-account scope exclusion

| | |
|---|---|
| **Name** | No F050 presentation in F055 |
| **Applies to** | F055 |
| **Trigger** | Before output |
| **Required fields** | — |
| **Condition** | No month/day apportionment breakdown, no property-tax monthly figure, and no reordering of maintenance and property tax |
| **Failure** | Block |
| **Message purpose** | Prevent well-meaning harmonisation with F050 |
| **Source** | F055 §17, §25.20 |
| **Rule** | `AMR-017` |
| **Class** | Document-specific |

### F060

### VAL-D10 — Manual blanks are NOT missing fields

| | |
|---|---|
| **Name** | Blank payment details are correct output |
| **Applies to** | F060 |
| **Trigger** | Every F060 generation |
| **Required fields** | — |
| **Condition** | The bank name, account holder, account number, cheque payee, collecting person, letter date, route selection and signatures are **expected to be blank** |
| **Failure** | **None.** Their absence is never an error, never a warning, and never a reason to withhold the document. A generated F060 with these blank is **complete and correct** |
| **Message purpose** | Prevent the completeness check treating deliberate blanks as gaps |
| **Source** | F060 §12, §15 C, §20.4 |
| **Rule** | `AMR-022`, `TP-19` |
| **Class** | Document-specific — the only **inverted** rule in this file |

### VAL-D11 — Prohibited population of payment details

| | |
|---|---|
| **Name** | Never populate banking values |
| **Applies to** | F060 |
| **Trigger** | Before output |
| **Required fields** | — |
| **Condition** | No payment or banking value is populated, pre-filled or suggested from any source. Specifically prohibited: `loan_redemptions[].mortgagee_name` → bank name; `vendors[].name` / `vendors.names_joined` → account holder or cheque payee; any reference field → account number; any date → the letter date |
| **Failure** | Block; name the field that would have been written |
| **Message purpose** | A value in these positions is wrong by construction, however confidently it could be inferred |
| **Source** | F060 §12, §22, §20.6 |
| **Rule** | `AMR-022` |
| **Class** | Document-specific |

### VAL-D12 — No amount in F060

| | |
|---|---|
| **Name** | F060 states no figure |
| **Applies to** | F060 |
| **Trigger** | Before output |
| **Required fields** | — |
| **Condition** | No amount is derived or printed. `completion_account.vendor.net_proceeds` and every other F055 figure are prohibited. The F055 → F060 link is sequential, not data-level |
| **Failure** | Block |
| **Message purpose** | F060 has no amount slot; inserting one would be new content |
| **Source** | F060 §6, §22, §20.7 |
| **Rule** | `AMR-022` |
| **Class** | Document-specific |

---

## 3. Coverage map

| Required by the brief | Rule |
|---|---|
| F010 XOR F011 | VAL-S01 |
| Required fields before generation | VAL-S03 |
| Conditional required fields | VAL-S02, VAL-S11, VAL-S12, VAL-S13 |
| Calculation prerequisites | VAL-S05, VAL-S06, VAL-S07, VAL-S08, VAL-S14 |
| Invalid apportionment period `[B] < [A]` | VAL-S15 |
| Missing F050 property-tax inputs | VAL-S14 (with `TA-12`) |
| F055 multiple mortgagee limitation | VAL-D03 |
| CPF and Loan coexistence | VAL-D05 |
| Commercial GST prerequisites | VAL-S11 |
| MCST prerequisites | VAL-S12 |
| Tenancy prerequisites | VAL-S13 |
| F060 manual blanks not treated as missing | VAL-D10 |
| Document-specific capability limitations | VAL-D03 (mortgagee), VAL-S20 (condition grammar), VAL-D02 / VAL-D09 (scope exclusions) |

**Totals: 20 shared rules, 12 document-specific rules.**

## 4. Execution order

1. **Selection and applicability** — VAL-S01, VAL-S10
2. **Condition resolution** — VAL-S02
3. **Completeness** — VAL-S03, VAL-S09, VAL-S11 to VAL-S14, VAL-D01, VAL-D04
4. **Consistency** — VAL-S06, VAL-S07, VAL-S08, VAL-S15, VAL-S16, VAL-D03, VAL-D05, VAL-D06
5. **Calculation** — then post-calculation checks VAL-S17, VAL-D07, VAL-D08
6. **Pre-output** — VAL-S18, VAL-D02, VAL-D09, VAL-D11, VAL-D12
7. **Throughout** — VAL-S04, VAL-S20

VAL-D10 is not a step: it is a **standing exclusion** applied to the completeness check for F060.
