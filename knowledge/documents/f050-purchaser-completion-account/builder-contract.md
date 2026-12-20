# F050 Builder Contract

Implementation contract for the purchaser completion-account builder.

**Document:** F050 Completion Account to Purchaser  
**Document key:** `completion-account-purchaser`  
**Phase:** 7  
**Builder strategy:** one explicit per-document builder. This is not a generic account-template interpreter.

The accepted legal/content source remains [`document-spec.md`](document-spec.md). The companion
[`f050-block-manifest.json`](f050-block-manifest.json) is machine-readable audit and test data only. It must not
be used as an executable source of legal wording.

`f050a` is out of scope and must never be used as fallback evidence.

---

## 1. Builder boundary

The builder receives a canonical matter after F050 validation, calculations and conditions have completed. It
emits one fully resolved assembly document conforming to the shared assembly model.

The builder may:

- read only the canonical fields needed by F050;
- consume already-derived F050 values from CALC-007 to CALC-015 and CALC-022;
- use the six accepted F050 condition results;
- format dates, money and percentages using the approved rendering primitives;
- preserve the 12 physical legacy table rows;
- place deductions in column 2 and running figures/additions in column 3;
- merge columns 1-2 on physical rows 10-12;
- preserve the exact authored visible rules, styles, tab stops, empty header and footer.

The builder must not:

- derive business figures itself;
- import F055 row logic, labels, signs or formatting;
- use CPF, loan-redemption, agent, solicitor-bills or stakeholding values;
- turn F050's rent apportionment into an addition;
- gate property tax;
- gate maintenance on `property.building_type`;
- uppercase the property-address heading;
- remove the stray `$` at the end of the GST label;
- insert HotDocs `ASK`, `IF`, `SET`, `END IF` or other executable legacy tokens.

A missing required or derived prerequisite is an upstream generation failure, not a reason for the builder to
invent a value.

---

## 2. Required upstream state

Generation may enter the F050 builder only after:

1. F050 baseline and conditional requiredness have completed.
2. PRE_CALC, CALC_DEPENDENT and POST_CALC validation required for the selected matter is valid.
3. the relevant F050 calculation closure has completed.
4. `completion.scheduled_date` is available.
5. the property-tax line has complete inputs and derived outputs.
6. every active tenancy or MCST line has complete inputs and derived outputs.
7. CALC-022 has produced the purchaser subtotal and final balance.
8. the six F050 condition results are available where applicable.

The builder consumes final canonical values. It does not claim upstream CALC-003/CALC-004 provenance merely
because those calculations may have produced `completion.scheduled_date`.

---

## 3. Root document and section

The emitted root is fixed:

| Property | Value |
|---|---|
| `kind` | `document` |
| `document_key` | `completion-account-purchaser` |
| `title` | `F050 - Completion Account to Purchaser` |
| `base_styles` | `legacy-f050-v1` |
| `required_styles` | `Title`, `Header`, `Heading2`, `Heading3`, `Heading4`, `Footer` |
| numbering | none |
| sections | exactly one |

`matter_ref` is audit metadata only and is not printed.

Exact source section measurements:

| Property | Twips |
|---|---:|
| page width | 11907 |
| page height | 16840 |
| top margin | 1440 |
| bottom margin | 1440 |
| left margin | 1440 |
| right margin | 1440 |
| header distance | 720 |
| footer distance | 720 |

The section contains an **empty header part** and a footer whose exact text is:

`F050 - Completion Account to Purchaser`

---

## 4. Top-level assembly order

The section contains six top-level assembly nodes:

```text
F050-H-01
F050-H-02
F050-H-03
F050-H-04
F050-T-01
F050-Z-TRAILING
```

`F050-T-01` contains the 12 physical table rows. Logical item IDs remain the accepted F050-R IDs. Physical row
7 contains both F050-R-07a and F050-R-07b.

No content follows the table except one trailing empty paragraph represented as `F050-Z-TRAILING`.

---

## 5. Heading blocks

### F050-H-01

Print exactly:

`COMPLETION ACCOUNT RELATING TO SALE OF`

Use the `Title` style.

### F050-H-02

The legacy `ASK Property Details` marker emits no text. Preserve the source paragraph as an empty `Title`-style
paragraph. Do not copy any marker text into the assembly.

### F050-H-03

Print `property.address` exactly as supplied using the `Title` style.

Do **not** uppercase it. F050 deliberately differs from the option documents.

### F050-H-04

One deliberate empty paragraph.

---

## 6. Table geometry

There is exactly one table.

| Property | Value |
|---|---|
| assembly ID | `F050-T-01` |
| physical rows | 12 |
| columns | 3 |
| grid widths | 4428 / 2430 / 2385 twips |
| Word table width | auto |
| Word table layout | fixed |
| deduction column | 2 |
| running/addition column | 3 |

Rows 10, 11 and 12 merge columns 1-2 with `grid_span = 2`.

The two money columns are structural. Never collapse them.

The table-level border definition is single, size 4, space 0, colour `auto`. Per-cell border objects suppress
almost every edge. The only visible horizontal rules are:

- between physical rows 7 and 8;
- between physical rows 11 and 12;
- below physical row 12.

Represent those visible edges explicitly in the cell border objects rather than relying on renderer-specific
border conflict behaviour.

Use REN-033, REN-034, REN-035, REN-037 and REN-038.

---

## 7. Conditional physical rows

F050 has a stable 12-row physical table. Conditional content does **not** remove a physical row.

This applies to:

- physical row 3, F050-R-03, GST;
- physical row 7, F050-R-07a and F050-R-07b, tenancy;
- physical row 11, F050-R-11, maintenance.

For these rows the table row and cells always exist. Conditional cell content is represented using
`resolved_conditional` audit wrappers. When the condition is false, the wrapper has `outcome = omitted`, so the
row remains structurally present but prints no conditional label/amount.

This preserves the legacy layout and the document specification's statements that the GST/tenancy/maintenance
row is empty when inapplicable.

The builder consumes already-resolved condition results. It never re-parses the legacy condition text.

---

## 8. Inline month fragments

F050-R-10 and F050-R-11 contain an inline condition:

```text
<N> months 
```

It is included only when the corresponding `whole_months > 0`.

Use:

- `INL-F050-001` for property tax;
- `INL-F050-002` for maintenance, only after `COND-F050-004` includes the maintenance row.

These are **inline variants**, not block-level conditions. Resolve them before creating the paragraph runs:

```text
prefix run
optional "<N> months " run
days-and-rate suffix run
```

Do not insert a block-level `resolved_conditional` between runs. The optional run, when present, traces the
relevant inline condition ID through `trace.condition_source`.

The days value is:

`first_partial_numerator + final_partial_numerator`

This is presentation of CALC-012 outputs, not a new business calculation.

---

## 9. Account rows

### F050-R-01 - Sale Price

- label: `Sale Price`;
- opening figure;
- amount in column 3;
- source: `sale.price_amount`;
- money format REN-001 + literal `$` under REN-004;
- the legacy `ASK Contract Details` marker prints nothing.

### F050-R-02 - blank row

All three cells are blank.

### F050-R-03 - GST

Condition: `COND-F050-001`.

Printed label exactly:

`ADD GST payable on Commercial Property$`

The `ADD` at the start of this label is bold. The stray `$` at the end of the label is preserved.

Amount:

- column 3;
- `gst.amount`;
- CALC-008;
- money format with a separate leading `$`.

When the condition is false, the physical row remains but the conditional label and amount are omitted.

### F050-R-04 - LESS marker

Print exactly `LESS` in column 1.

It is not bold.

### F050-R-05 - Deposit

Printed label exactly:

`Deposit Paid (Option Fee + Amount paid on exercise of Option)`

Do not substitute F055 wording.

Amount:

- column 2;
- `deposit.total_amount`;
- deduction;
- CALC-007;
- literal `$ ` followed by money formatted to two decimals.

### F050-R-06 - blank row

All three cells are blank.

### Physical row 7 - two tenancy items

Both are gated by the canonical tenanted answer, but each logical item retains its own condition ID.

**F050-R-07a**

Label:

`Transfer of Tenancy Deposit`

Amount:

- column 2;
- `tenancy.security_deposit_amount`;
- deduction.

**F050-R-07b**

Label:

`Apportionment of Rental from <A> to <B> @ $<monthly rent> per month`

Where:

- `<A>` = `apportionments.start_date`;
- `<B>` = `apportionments.rent.end_date`;
- monthly rent = `tenancy.monthly_rent_amount`;
- amount = `apportionments.rent.amount`;
- dates use REN-006;
- monthly and apportioned amounts use REN-001;
- amount is a deduction in column 2.

F050-R-07b prints no month/day decomposition.

### F050-R-08 - subtotal

No label.

Column 3 prints only:

`$ <completion_account.purchaser.price_less_credits>`

Use CALC-022. A horizontal rule appears above this subtotal.

### F050-R-09 - ADD marker

Print exactly `ADD` in column 1.

It is not bold.

### F050-R-10 - property tax

This row is **always present and always populated** after successful validation.

The label is:

`Apportionment of Property Tax`

followed by the period/rate line:

`from <A> to <B> (<optional N months ><M> days) @  <rate> % pa on IRAS Annual Value of $<AV> (at $<monthly> per month)`

Preserve the two spaces after `@` as authored.

Values:

- `<A>` = `apportionments.start_date`;
- `<B>` = `apportionments.property_tax.end_date`;
- `<N>` = `apportionments.property_tax.whole_months`, conditional on INL-F050-001;
- `<M>` = first partial numerator + final partial numerator;
- `<rate>` = `property.tax_rate_percent`, rendered to two decimals;
- `<AV>` = `property.annual_value`, money rendering;
- `<monthly>` = `apportionments.property_tax.monthly_amount`, rendered using the standard F050 money pattern;
- amount = `apportionments.property_tax.amount`, column 3.

The label cell spans columns 1-2.

### F050-R-11 - maintenance

Condition: `COND-F050-004`.

The label is:

`Apportionment of Maintenance Fees (including Sinking Fund)`

followed by:

`from <A> to <B> (<optional N months ><M> days) @ $<monthly> per month`

Use INL-F050-002 for the optional months fragment.

Values:

- `<A>` = `apportionments.start_date`;
- `<B>` = `apportionments.maintenance.end_date`;
- `<N>` = `apportionments.maintenance.whole_months`;
- `<M>` = first partial numerator + final partial numerator;
- monthly = `mcst.monthly_maintenance_amount`;
- amount = `apportionments.maintenance.amount`, column 3.

The label cell spans columns 1-2.

If `mcst.subject_to_mcst` is false, the physical row remains but the conditional content is omitted.

### F050-R-12 - final balance

Label exactly:

`Balance payable by Purchaser on Completion`

The label is regular weight.

Amount:

- column 3;
- `completion_account.purchaser.balance_payable`;
- CALC-022;
- bold money figure;
- horizontal rule above and below the row.

---

## 10. Signs and reconciliation

The builder must not derive these values, but it must enforce that its printed row mapping matches the accepted
account direction.

Subtotal composition:

| Item | Sign |
|---|---:|
| sale price | + |
| GST | + |
| deposit | - |
| tenancy security deposit | - |
| rent apportionment | - |

Final composition:

| Item | Sign |
|---|---:|
| subtotal | + |
| property-tax apportionment | + |
| maintenance apportionment | + |

The rent apportionment is a **deduction** in F050.

Before handoff, the builder-specific checks must confirm that the printed rounded rows reconcile to the supplied
CALC-022 subtotal and final balance. The builder does not repair a mismatch.

---

## 11. Formatting

### Money

All printed money values use REN-001 and REN-004:

- thousands separator;
- exactly two decimals;
- literal `$` in document text, separate from the value.

`apportionments.property_tax.monthly_amount`, despite the missing legacy format spec, uses the same standard
money rendering under TA-5 and TA-3.

### Dates

Use REN-006: `15 June 1990`.

### Property-tax percentage

Use F050's REN-005 variant: two decimal places.

### Alignment and tab stops

- labels left aligned;
- deduction amounts right aligned in column 2;
- running figures/additions right aligned in column 3;
- preserve decimal tab alignment, including positions 5040 and 7020;
- preserve the authored centre tab stops where present.

Use REN-036.

### Emphasis

Only these account-specific emphases are mandatory:

- `ADD` inside the GST label is bold;
- the final F050-R-12 amount is bold.

The standalone `LESS` and `ADD` section markers are not bold.

---

## 12. F050 safety invariants

Generation must fail before renderer handoff if any of these is false:

1. there is not exactly one table;
2. the table does not contain exactly 12 physical rows;
3. the three column widths differ from 4428 / 2430 / 2385;
4. deductions are not in column 2;
5. price, GST, subtotal, property tax, maintenance and final balance are not in column 3;
6. rows 10-12 do not merge columns 1-2;
7. property tax is omitted or condition-gated;
8. maintenance is gated by anything other than `mcst.subject_to_mcst`;
9. rent apportionment is treated as an addition;
10. the four block conditions or two inline conditions differ from the machine condition model;
11. any CPF, loan-redemption, agent, solicitor-bills or stakeholding value appears in output trace or printed text;
12. any vendor-account calculation CALC-016 to CALC-021 appears in output trace;
13. subtotal/final printed rows do not reconcile to CALC-022;
14. the stray `$` in the GST label is removed;
15. F055 wording is substituted for F050 wording;
16. property address is uppercased;
17. a HotDocs marker survives;
18. the empty header or exact footer is lost.

Shared ASM-01 to ASM-12 remain authoritative in addition to these F050-specific checks.

---

## 13. Golden scenarios

Phase 7 uses five independent assembly goldens:

1. **residential-vacant-no-mcst**  
   Proves GST/tenancy/maintenance content is omitted while the 12 physical rows remain.

2. **commercial-vacant**  
   Proves the commercial GST row, preserved stray `$`, and purchaser subtotal.

3. **tenanted**  
   Proves both tenancy deductions share physical row 7 and rent remains a deduction.

4. **mcst-month-breakdown**  
   Proves maintenance, property-tax month/day presentation and both `whole_months > 0` inline gates.

5. **full-complexity-leakage-trap**  
   Activates commercial + tenancy + MCST while deliberately carrying CPF, loan, agent, solicitor-bills and
   stakeholding data. None of the vendor-account values may leak into F050.

Golden comparison is canonical assembly JSON after the independent golden objects are canonicalised using the
shared assembly serializer.

---

## 14. Reference implementation boundary

The PowerShell implementation to be placed under
`evals/documents/f050-purchaser-completion-account/` is a local reference harness only.

It exists to prove:

- exact F050 row order and layout;
- conditional cell-content resolution;
- F050-specific signs;
- date, money, percentage and month/day presentation;
- table border/merge/tab behaviour at assembly level;
- reconciliation and leakage guards;
- deterministic agreement with five independent goldens.

It does not choose the production implementation language for jusriAI.
