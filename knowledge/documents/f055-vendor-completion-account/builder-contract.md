# F055 Builder Contract

Implementation contract for the vendor completion-account builder.

**Document:** F055 Completion Account to Vendor Client  
**Document key:** `completion-account-vendor`  
**Phase:** 8  
**Builder strategy:** one explicit per-document builder. This is not a generic account-template interpreter.

The accepted legal/content source remains [`document-spec.md`](document-spec.md). The companion
[`f055-block-manifest.json`](f055-block-manifest.json) is machine-readable audit and test data only. It must not
be used as an executable source of legal wording.

`f050a` and `f010v2` remain out of scope. F055 is not derived from F050 and must not be harmonised with it.

---

## 1. Builder boundary

The builder receives a canonical matter after F055 validation, calculations and conditions have completed. It
emits one fully resolved assembly document conforming to the shared assembly model.

The builder may:

- consume the final canonical F055 inputs and derived values;
- consume the nine machine-resolved F055 condition results;
- use the first loan-redemption mortgagee name **only after** VAL-D03 and VAL-D04 have passed;
- preserve all 20 physical table rows;
- place deductions in column 2 and price/GST/subtotal/additions/add-back/final figures in column 3;
- preserve the one merged final-label cell;
- format dates, money and percentages using approved rendering primitives;
- preserve the authorised F055 deposit-label correction;
- preserve the source border anomalies because they are visible document characteristics;
- print the same CALC-021 total in both R-20 and F055-F-01.

The builder must not:

- calculate business figures itself;
- derive `agent.commission_amount` from a percentage;
- calculate, estimate or reconcile CPF/lender amounts from any balance;
- print individual CPF-refund entries;
- print individual loan-redemption entries;
- choose a mortgagee before the one-mortgagee validation has passed;
- suppress CPF because loan is selected, or suppress loan because CPF is selected;
- mutate `deposit.total_amount` when stakeholding is absent or present;
- print F050's month/day breakdown;
- print F050's property-tax monthly figure;
- reorder maintenance and property tax;
- use F050 wording for the GST, deposit, tenancy or maintenance rows;
- uppercase the property address;
- add a header part;
- migrate dead fields such as `SalesLessRentEtc` or F055's dead `PurCompletionTotal`;
- insert legacy `ASK`, `IF`, `ELSE`, `SET` or `END IF` tokens.

Missing, inconsistent or unsupported prerequisites are upstream generation failures. The builder does not repair
them.

---

## 2. Required upstream state

Generation may enter the F055 builder only after:

1. condition-first requiredness has completed;
2. F055 PRE_CALC validation is valid;
3. all applicable F055 calculation dependencies have completed;
4. CALC_DEPENDENT and POST_CALC validation is valid;
5. `completion.scheduled_date` and the shared `apportionments.start_date` are available;
6. all four property-tax inputs and the derived property-tax amount are available;
7. each selected redemption type has valid entries;
8. if loan is selected, VAL-D03 confirms every loan entry has the same mortgagee identity;
9. CALC-019 supplies `completion_account.vendor.proceeds_before_apportionments`;
10. CALC-021 supplies `completion_account.vendor.net_proceeds`;
11. VAL-D07 confirms the stakeholding branch and unmutated deposit;
12. the nine F055 condition results are available.

CALC-003 and CALC-004 are upstream ways of making the scheduled completion date available. F055 consumes the
final canonical date and does not claim those calculations as output provenance merely because they ran.

CALC-018 is a **no-derivation rule**. It must never appear as provenance for a computed commission figure.

---

## 3. Root document and section

The root is fixed:

| Property | Value |
|---|---|
| `kind` | `document` |
| `document_key` | `completion-account-vendor` |
| `title` | `Completion Account to Vendor Client` |
| `base_styles` | `legacy-f055-v1` |
| `required_styles` | `Title`, `Header`, `Heading2`, `Footer` |
| numbering | none |
| sections | exactly one |

`matter_ref` is audit metadata only and is never printed.

Exact source section measurements:

| Property | Twips |
|---|---:|
| page width | 11907 |
| page height | 16840 |
| top margin | 1152 |
| bottom margin | 1152 |
| left margin | 1440 |
| right margin | 1440 |
| header distance | 720 |
| footer distance | 720 |

F055 has **no header part**.

The footer is exactly:

`F055 - Completion Account to Vendor Client`

---

## 4. Top-level assembly order

The section contains exactly these seven top-level nodes:

```text
F055-H-01
F055-H-02
F055-H-03
F055-H-04
F055-T-01
F055-Z-POSTTABLE
F055-F-01
```

`F055-Z-POSTTABLE` represents the real blank source paragraph between the table and the closing sentence.

---

## 5. Heading and closing blocks

### F055-H-01

Print exactly:

`COMPLETION ACCOUNT RELATING TO SALE OF`

Use style `Title`.

### F055-H-02

The legacy `ASK Property Details` marker emits no text. Preserve the source paragraph as an empty paragraph.
Do not print the marker.

### F055-H-03

Print `property.address` exactly as supplied.

Do **not** uppercase it.

### F055-H-04

One deliberate blank paragraph.

### F055-Z-POSTTABLE

One deliberate blank paragraph immediately after the table.

### F055-F-01

Print exactly:

`The total amount payable to the Vendor on Completion is $` +
standard-money(`completion_account.vendor.net_proceeds`)

The value comes from CALC-021.

The legacy closing occurrence was unformatted. Approved treatment D-4 requires the same standard two-decimal
money rendering used by the table total.

R-20 and F055-F-01 must therefore render the same canonical value and the same two-decimal numeric string.

---

## 6. Table geometry

There is exactly one table.

| Property | Value |
|---|---|
| assembly ID | `F055-T-01` |
| physical rows | 20 |
| columns | 3 |
| grid widths | 4518 / 2340 / 2385 twips |
| Word width mode | auto |
| Word layout | fixed |
| deduction column | 2 |
| running/addition column | 3 |

Only physical row 20 merges columns 1-2 with `grid_span = 2`.

The two amount columns are load-bearing and must never be collapsed.

Use explicit cell borders so renderer conflict rules cannot alter the intended appearance. The effective visible
exceptions are:

1. R-12 C3 bottom: rule above the subtotal;
2. R-13 C2 right: preserved short vertical segment;
3. R-14 C3 top: rule below the subtotal;
4. R-19 C3 bottom: rule above the completion total;
5. R-20 spanned C1 right: preserved short vertical segment.

There is **no rule beneath the F055 completion total**.

Use single border, size 4, space 0, colour `auto` for those visible edges. Every other cell edge is explicitly
`nil`.

Decimal tabs at 5040 and 7020 must be preserved. Other source tabs may be retained where needed for faithful
alignment.

---

## 7. Stable physical rows and conditions

F055 always contains all 20 physical table rows.

Nine rows have conditional printable content:

| Row | Condition |
|---|---|
| R-03 GST | `COND-F055-001` |
| R-06 CPF | `COND-F055-002` |
| R-07 loan | `COND-F055-003` |
| R-08 tenancy deposit | `COND-F055-004` |
| R-09 rent apportionment | `COND-F055-005` |
| R-10 agent commission | `COND-F055-006` |
| R-11 solicitor bills | `COND-F055-007` |
| R-16 maintenance | `COND-F055-008` |
| R-18 stakeholding release | `COND-F055-009` |

A false condition keeps the physical row and cells but emits `resolved_conditional` wrappers with
`outcome = omitted`.

The builder consumes condition results. It does not re-evaluate the condition expression itself.

`COND-F055-006` and `COND-F055-007` use ANSWERED semantics. Numeric `0` is answered and therefore prints a
zero-valued row.

There are no F055 branch chains.

---

## 8. Account rows

### F055-R-01 - Sale Price

- label: `Sale Price`;
- opening figure;
- amount in column 3;
- source: `sale.price_amount`;
- source prefix: `$` with no following space;
- the legacy `ASK Contract Details` marker emits nothing.

### F055-R-02 - blank row

All three cells are blank.

### F055-R-03 - GST

Condition: `COND-F055-001`.

Print exactly:

`ADD GST payable on Sale of Commercial Property`

`ADD` within the label is bold.

This is F055 wording. Do not import F050's `GST payable on Commercial Property$` text.

Amount:

- column 3;
- `gst.amount`;
- CALC-008;
- prefix `$` with no following space.

When the condition is false, the physical row remains with omitted conditional content.

### F055-R-04 - LESS

Print exactly `LESS` in column 1 using the source section-marker treatment. It is not bold.

### F055-R-05 - Deposit

This is the **only authorised wording change** in F055.

Print exactly:

`Deposit (Option fee + fee paid on exercise of option)`

Do not restore the legacy wording and do not use F050's wording.

Amount:

- column 2;
- `deposit.total_amount`;
- deduction;
- CALC-007;
- prefix `$` with no following space.

The full contractual deposit prints regardless of the stakeholding branch.

### F055-R-06 - CPF refund

Condition: `COND-F055-002`.

Print exactly:

`Refund to CPF Account`

Amount:

- column 2;
- `cpf_refunds.total_amount`;
- CALC-016;
- deduction;
- prefix `$` with no following space.

Only the total prints. Individual `cpf_refunds.entries[]` never print.

### F055-R-07 - loan redemption

Condition: `COND-F055-003`.

Print:

`Redemption of loan from ` + `loan_redemptions.entries[0].mortgagee_name`

Using index 0 is legal **only after**:

- VAL-D04 proves at least one loan entry and complete mortgagee names;
- VAL-D03 proves all populated entries use the same mortgagee.

For schema/type checking, normalise the concrete trace to
`loan_redemptions.entries[].mortgagee_name`.

Never concatenate mortgagees, pick one when they differ, omit one, or redesign the row.

Amount:

- column 2;
- `loan_redemptions.total_amount`;
- CALC-017;
- deduction;
- prefix `$` with no following space.

Only the combined total prints. Individual facility amounts never print.

CPF and loan may coexist. R-06 and R-07 are independent conditions and can both be included.

### F055-R-08 - tenancy security deposit

Condition: `COND-F055-004`.

Print exactly:

`Transfer of Rental Deposit to Purchaser`

Amount:

- column 2;
- `tenancy.security_deposit_amount`;
- deduction;
- prefix `$` with no following space.

Do not replace `Rental Deposit` with F050's `Tenancy Deposit`.

### F055-R-09 - rent apportionment

Condition: `COND-F055-005`.

The printable label has two logical lines:

`Apportionment of Rent from`

then:

`<A> to <B> @ <monthly rent> per month`

where:

- `<A>` = `apportionments.start_date`, not the completion date;
- `<B>` = `apportionments.rent.end_date`;
- monthly rent = `tenancy.monthly_rent_amount`.

Dates use REN-006.

The monthly rent uses standard two-decimal money-number formatting but **no `$` prefix**.

F055 prints no month/day decomposition.

Amount:

- column 2;
- `apportionments.rent.amount`;
- CALC-013 with CALC-009 to CALC-012 upstream;
- deduction;
- prefix `$` with no following space.

### F055-R-10 - Housing Agent commission

Condition: `COND-F055-006`, presence of `agent.commission_amount`.

Print the source wording with the right single quotation mark:

`Housing Agent’s Commission`

Amount:

- column 2;
- `agent.commission_amount`;
- manual input;
- deduction;
- prefix `$` with no following space.

The builder must never derive the amount from `agent.commission_rate_percent`.

### F055-R-11 - Solicitor bills

Condition: `COND-F055-007`, presence of `completion.vendor_solicitor_bills_amount`.

Print the source wording with the right single quotation mark:

`Solicitor’s Bills (acting for Vendor in sale, CPF refund, redemption of loan, if applicable)`

Amount:

- column 2;
- `completion.vendor_solicitor_bills_amount`;
- manual input;
- deduction;
- prefix `$` with no following space.

### F055-R-12 - spacer / rule

Blank physical row.

Only C3 bottom has the visible single border, forming the rule above the subtotal.

### F055-R-13 - subtotal

No label.

Column 3 prints:

`$ ` + standard-money(`completion_account.vendor.proceeds_before_apportionments`)

Use CALC-019.

The numeric amount is bold.

Preserve the short right-edge border on column 2.

### F055-R-14 - spacer / rule

Blank physical row.

Only C3 top has the visible single border, forming the rule below the subtotal.

### F055-R-15 - ADD

Print exactly `ADD` in column 1. It is not bold.

### F055-R-16 - maintenance apportionment

Condition: `COND-F055-008`.

Print:

`Apportionment of Maintenance Charges (including Sinking Fund) from <A> to <B> @ $<monthly> per month`

where:

- `<A>` = `apportionments.start_date`;
- `<B>` = `apportionments.maintenance.end_date`;
- monthly = `mcst.monthly_maintenance_amount`.

Dates use REN-006.

Approved treatment D-2 requires the monthly maintenance figure to use the standard two-decimal money format.

F055 prints **no month/day decomposition**.

Amount:

- column 3;
- `apportionments.maintenance.amount`;
- CALC-015 with CALC-009 to CALC-012 upstream;
- addition;
- source-style prefix `$ `.

Maintenance appears **before** property tax.

### F055-R-17 - property-tax apportionment

Always populated after successful validation.

Use two printable logical lines:

`Apportionment of Property Tax`

then:

`from <A> to <B> @ <rate> % pa on IRAS Annual Value of $<AV>`

where:

- `<A>` = `apportionments.start_date`;
- `<B>` = `apportionments.property_tax.end_date`;
- rate = `property.tax_rate_percent`;
- AV = `property.annual_value`.

Dates use REN-006.

Approved treatment D-3 renders the rate to **two decimal places**.

F055 prints:

- no month/day breakdown;
- no `apportionments.property_tax.monthly_amount`.

Amount:

- column 3;
- `apportionments.property_tax.amount`;
- CALC-014 with CALC-009 to CALC-012 upstream;
- addition;
- source-style prefix `$ `.

### F055-R-18 - stakeholding add-back

Condition: `COND-F055-009`.

Print exactly:

`Release of Option Monies held in Stakeholding`

Amount:

- column 3;
- `stakeholder_monies.release_amount`;
- CALC-020;
- positive add-back;
- prefix `$` with no following space.

When included, it must appear exactly once and equal `deposit.amount_payable_on_exercise`.

The deposit row still prints the full `deposit.total_amount`.

When excluded, the row remains physically present with omitted printable content and the release remains zero.
The builder must never mutate the deposit.

### F055-R-19 - spacer / rule

Blank physical row.

Only C3 bottom has the visible single border, forming the rule above the completion total.

### F055-R-20 - completion total

The label cell spans columns 1-2.

Print exactly:

`COMPLETION TOTAL`

The label is right aligned and bold.

Column 3 prints:

`$ ` + standard-money(`completion_account.vendor.net_proceeds`)

Use CALC-021. The amount is bold.

Preserve the short right-edge border on the spanned label cell.

There is no rule beneath the final total.

---

## 9. Signs and reconciliation

The builder does not compute these values, but its row mapping must preserve the accepted directions.

Subtotal composition:

| Item | Sign |
|---|---:|
| sale price | + |
| GST | + |
| deposit | - |
| CPF refund | - |
| loan redemption | - |
| tenancy security deposit | - |
| rent apportionment | - |
| agent commission | - |
| solicitor bills | - |

Final composition:

| Item | Sign |
|---|---:|
| subtotal | + |
| maintenance apportionment | + |
| property-tax apportionment | + |
| stakeholding release | + |

Before handoff:

1. the printed/active rows must reconcile to `completion_account.vendor.proceeds_before_apportionments`;
2. the subtotal plus maintenance, property tax and stakeholding release must reconcile to
   `completion_account.vendor.net_proceeds`;
3. R-20 and F055-F-01 must render the same total value;
4. all arithmetic checks use decimal money values and the approved two-decimal line rounding.

The builder does not repair a mismatch.

---

## 10. Redemption invariants

F055 exposes three important constraints.

### CPF and loan coexist

`redemption.types` is a set.

`COND-F055-002` and `COND-F055-003` are independent. Both rows print when both selections exist.

### External amount provenance

The builder consumes only:

- `cpf_refunds.total_amount` from CALC-016;
- `loan_redemptions.total_amount` from CALC-017.

CALC-016 and CALC-017 sum supplied entries. The builder never derives any individual CPF or lender amount.

### One mortgagee identity

If loan is selected:

- at least one entry must exist;
- every entry needs a mortgagee name;
- every populated mortgagee name must be identical.

Only then may R-07 read `loan_redemptions.entries[0].mortgagee_name`.

A different-mortgagee matter must fail with the established `DOCUMENT_CAPABILITY_EXCEEDED` validation
semantics before the builder.

---

## 11. Stakeholding invariants

The stakeholding branch is not a deposit alternative.

The full contractual deposit is always deducted in R-05.

If stakeholding is true:

- CALC-020 produces `stakeholder_monies.release_amount`;
- the release equals `deposit.amount_payable_on_exercise`;
- R-18 adds it back once.

If stakeholding is false:

- the release is zero;
- R-18 prints nothing;
- R-05 remains the full contractual deposit.

This is the central guard against the legacy `OptionExerciseAmt` mutation defect.

---

## 12. F055 presentation exclusions

F055 deliberately differs from F050.

The builder must not print:

- `apportionments.property_tax.monthly_amount`;
- property-tax whole-month or partial-day decomposition;
- maintenance whole-month or partial-day decomposition;
- F050's `(N months M days)` text;
- F050's GST wording;
- F050's deposit wording;
- F050's `Tenancy Deposit` wording;
- F050's `Maintenance Fees` wording.

Maintenance must remain before property tax.

The shared assembly-model F055 prohibition list remains authoritative in addition to these builder-specific
checks.

---

## 13. Formatting

### Money

All account money values use REN-001 and REN-004 with two decimals.

Preserve the source prefix spacing by row:

| Row | Prefix |
|---|---|
| R-01 | `$` |
| R-03 | `$` |
| R-05 | `$` |
| R-06 | `$` |
| R-07 | `$` |
| R-08 | `$` |
| R-09 amount | `$` |
| R-10 | `$` |
| R-11 | `$` |
| R-13 | `$ ` |
| R-16 amount | `$ ` |
| R-17 amount | `$ ` |
| R-18 | `$` |
| R-20 | `$ ` |
| F055-F-01 | `$` |

R-09's **monthly rent inside the label has no currency symbol**.

R-16's monthly maintenance inside the label does carry `$`.

### Dates

Use REN-006: `15 June 1990`.

All three apportionment labels use `apportionments.start_date`, the approved completion-plus-one-day boundary.

### Percentage

R-17 uses the approved two-decimal percentage rendering, not the defective legacy `09` integer pattern.

### Emphasis

- `ADD` within the GST label is bold;
- R-13 subtotal amount is bold;
- R-20 label and amount are bold;
- standalone R-04 `LESS` and R-15 `ADD` are not bold.

### Punctuation

The source uses U+2019 RIGHT SINGLE QUOTATION MARK in:

- `Housing Agent’s Commission`;
- `Solicitor’s Bills ...`.

A PowerShell 5.1 reference implementation should construct U+2019 with `[char]0x2019` rather than embedding a
non-ASCII executable literal in a UTF-8-without-BOM `.ps1` file.

---

## 14. F055 safety invariants

Generation must fail before renderer handoff if any of these is false:

1. there is not exactly one table;
2. the table does not contain exactly 20 physical rows;
3. the grid widths differ from 4518 / 2340 / 2385;
4. row 20 does not use a 2+1 cell geometry with `grid_span = 2`;
5. any deduction row is placed outside column 2;
6. price, GST, subtotal, maintenance, property tax, stakeholding release or final total is placed outside column 3;
7. CPF and loan are treated as mutually exclusive;
8. individual CPF or loan entries are printed;
9. R-07 uses a mortgagee without VAL-D03/VAL-D04 having established one valid shared identity;
10. `agent.commission_amount` is derived from a rate;
11. the full contractual deposit is mutated by the stakeholding branch;
12. the stakeholding release is printed more than once;
13. maintenance is gated by `property.building_type` rather than `mcst.subject_to_mcst`;
14. property tax is omitted or condition-gated;
15. any F050-only month/day or monthly-property-tax presentation appears;
16. maintenance is moved after property tax;
17. the authorised F055 deposit wording is changed;
18. the GST, rental-deposit or maintenance labels are harmonised to F050;
19. the subtotal does not reconcile to CALC-019;
20. the final balance does not reconcile to CALC-021;
21. R-20 and F055-F-01 do not render the same total;
22. the source border anomalies are lost;
23. a rule is added beneath the final total;
24. a header part is added;
25. the footer changes;
26. a HotDocs marker or dead F055 field survives.

Shared ASM-01 through ASM-12 remain authoritative.

---

## 15. Golden and fail-closed scenarios

Phase 8 uses eight independent valid assembly goldens:

1. **baseline-no-redemption**  
   Residential, vacant, no CPF/loan, no optional deductions, no MCST, no stakeholding.

2. **commercial-gst**  
   Proves F055's commercial GST label and GST addition.

3. **cpf-only**  
   Proves the single CPF-total deduction row.

4. **loan-multiple-same-mortgagee**  
   Proves several facilities can contribute to one combined loan row when the mortgagee is identical.

5. **cpf-and-loan-coexist**  
   Proves both redemption rows print and both deductions contribute to CALC-019.

6. **tenanted**  
   Proves rental deposit and rent apportionment are both deductions and R-09 carries no `$` on its monthly rate.

7. **mcst-and-stakeholding**  
   Proves maintenance before property tax and the exercise-money add-back exactly once without mutating deposit.

8. **full-complexity**  
   Activates commercial + CPF + loan + tenancy + agent + solicitor bills + MCST + stakeholding and proves both
   CALC-019 and CALC-021 reconciliation.

Fail-closed tests additionally cover:

- different mortgagees;
- selected redemption type with missing data;
- stakeholding release mismatch;
- missing property-tax input;
- subtotal mismatch;
- final mismatch.

---

## 16. Reference implementation boundary

The PowerShell implementation to be placed under
`evals/documents/f055-vendor-completion-account/` is a local reference harness only.

It exists to prove:

- exact F055 row order and geometry;
- independent redemption conditions;
- document-specific signs;
- one-mortgagee enforcement;
- external CPF/lender amount handling;
- stakeholding add-back integrity;
- source border anomalies;
- F055-specific formatting and exclusions;
- subtotal/final reconciliation;
- equality of the two printed final-total occurrences;
- deterministic agreement with independent goldens.

It does not choose the production implementation language for jusriAI.
