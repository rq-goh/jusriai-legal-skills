# F010 Builder Contract

Implementation contract for the completed-property Option to Purchase builder.

**Document:** F010 Option To Purchase  
**Document key:** `option-to-purchase`  
**Builder step:** Phase 7c / current project Phase 9  
**Builder strategy:** one explicit per-document builder. This is not a generic clause-template interpreter.

The accepted legal/content source remains [`document-spec.md`](document-spec.md). The companion
[`f010-block-manifest.json`](f010-block-manifest.json) is machine-readable audit and test data only. It must not
be used as an executable source of legal wording.

`f010v2` is out of scope. F011 is a mutually exclusive document family and no F011 wording may be imported.

---

## 1. New shared capability used by F010

F010 is the first production builder that requires a deliberate handwriting blank **inside** a continuous
paragraph line.

Phase 9 therefore extends the shared assembly model with `inline_manual_blank`.

It is permitted only inside `paragraph.runs` or `numbered_paragraph.runs`. It carries no matter value and has the
same hard no-autofill semantics as block-level `manual_blank`.

This is necessary for:

- the execution day and month at F010-X-01;
- signature-line blanks and corporate signatory blanks in F010-X-02 and F010-A-07;
- the cheque payee at F010-A-04;
- purchaser-solicitor name and address at F010-A-05;
- day, month and year at F010-A-06.

Using ordinary underscore text for these would lose the assembly distinction between intentional handwriting
space and generated legal wording. Using block-level `manual_blank` would incorrectly move same-line blanks
onto separate document blocks.

---

## 2. Applicability and hard document gate

The builder accepts only:

- `matter.workflow = option_completed`;
- `property.occupancy` equal to `vacant` or `tenanted`.

It must reject:

- `matter.workflow = option_under_development`;
- `property.occupancy = no_top`;
- any attempt to generate F010 and F011 for the same matter.

No F011 fallback or wording reconciliation is performed inside the builder.

---

## 3. Builder boundary

The builder receives a canonical matter after F010 validation, calculations and content conditions have
completed.

It may:

- consume the accepted F010 canonical values;
- consume all 20 F010 condition results and the two resolved F010 branch chains;
- consume CALC-001 to CALC-007 and CALC-023 to CALC-025 outputs as applicable;
- use CALC-018 only as the explicit statement that no commission amount is derived;
- construct two numbering definitions and instances;
- expand purchaser and vendor repeat blocks in source order;
- create explicit inline manual blanks;
- uppercase only the locations authorised by the specification;
- preserve F010's own wording, punctuation, spelling and deliberate defects;
- emit the acceptance copy as part of the same document.

It must not:

- use `f010v2`;
- use F011 wording;
- emit legacy test scaffolding or trailing placeholder tables;
- emit legacy ASK / computation-trigger / cleanup tokens;
- compute a commission amount;
- compute GST;
- print completion-account calculations;
- hardcode rendered clause numbers;
- populate any F010 manual-completion blank;
- repair the preserved `may` wording in F010-C-03;
- normalise `PuRCHASE OF Property AT :`;
- restore the obsolete literal `200 .` in the acceptance date.

---

## 4. Root document and section

The emitted root is fixed:

| Property | Value |
|---|---|
| `kind` | `document` |
| `document_key` | `option-to-purchase` |
| `title` | `F010 Option To Purchase` |
| `base_styles` | `legacy-f010-v1` |
| numbering definitions | exactly 2 |
| numbering instances | exactly 2 |
| sections | exactly 1 |

Exact section measurements:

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

There is **no header part**.

Footer text is exactly:

`F010 Option To Purchase`

---

## 5. Source blocks that do not become output

The following mapped source blocks produce no assembly content:

| Block | Treatment |
|---|---|
| F010-S-08 | excluded developer test scaffolding, D-1 |
| F010-S-09 | empty `i-hd.docx` insertion, no-op |
| F010-S-11 | ASK markers, no text |
| F010-S-13 | computation trigger markers, no text |
| F010-S-15 | row-cleanup computation markers, obsolete under variable-length lists |
| F010-T-01 | excluded unfinished table scaffolding |
| F010-T-02 | excluded unfinished conditional table scaffolding |
| F010-T-03 | excluded unfinished table scaffolding |

The builder must fail if any of the legacy strings associated with these blocks survive into printed runs.

---

## 6. Numbering contract

F010 uses two independent list instances.

### F010-NUM-MAIN

Definition `F010-NDEF-MAIN`, derived from legacy `numId 30`.

Level 0:

- start = 1;
- decimal;
- visible text `%1.`;
- number tab = 709 twips;
- left indent = 709;
- hanging indent = 567.

Level 1:

- start = 1;
- decimal;
- visible text `%1.%2.`;
- number tab = 927 twips;
- left indent = 792;
- hanging indent = 225.

Every emitted top-level F010 term from C-01 through C-23 uses the same level-0 instance, except that omitted
conditional clauses contribute no numbered paragraph.

The six requisition sub-items under F010-C-06 use level 1 of the same instance.

Clause numbers are never stored in wording and never hardcoded.

### F010-NUM-GST

Definition `F010-NDEF-GST`, derived from legacy `numId 32`.

Level 0:

- lower-letter;
- start = 3;
- visible text `(%1)`;
- number tab = 1444;
- left indent = 1444;
- hanging indent = 735.

Only the third GST schedule item uses this list. The first two items are literal `(a)` and `(b)` text. The
numbered third item therefore renders `(c)`.

This is deliberate and must not be "fixed".

---

## 7. AMR-023 sale-price control-flow fix

F010-C-01 is assembled as **one numbered clause**.

The sale-price sentence:

- is always present;
- is printed exactly once;
- uses F010's own wording;
- retains the inline furniture condition.

For commercial property only, append the GST wording and its `(a)`, `(b)`, `(c)` schedule inside the same
logical clause block.

For non-commercial property, only the unconditional sale-price sentence prints.

The duplicate sale-price sentence from the defective legacy commercial branch is never emitted.

No GST amount or GST rate is calculated or printed.

---

## 8. Conditions

The machine condition registry contains exactly 20 F010 conditions:

- four block/global conditions;
- fourteen other global inline variants;
- two repeat-item party-type variants.

Two branch chains are also consumed:

- `CHAIN-F010-C-04`, fixed completion date versus `N weeks from exercise`;
- `CHAIN-F010-C-12`, vacant-possession clause versus tenanted clause.

### Conditional numbered clauses

These clauses exist only when their accepted condition is true:

- F010-C-08, `COND-F010-002`, MCST;
- F010-C-09, `COND-F010-003`, landed **AND** residential;
- F010-C-16, `COND-F010-004`, agent name answered.

F010-C-12 always contributes exactly one numbered clause, chosen by its branch chain.

F010-C-01 always contributes one numbered clause. `COND-F010-001` controls only its commercial GST content,
not the existence of the sale-price clause.

---

## 9. Repeats and indexed values

### F010-S-04 purchaser recital

Emit one single-cell table per `purchasers.entries` item, preserving order.

Each table prints:

`<NAME UPPERCASE> (<ID TYPE> No. <ID NUMBER UPPERCASE>)`

### F010-S-05 purchaser address

Print the first purchaser's address from:

`purchasers.entries[0].address`

The concrete index is intentional. Schema/type validation normalises it to
`purchasers.entries[].address`.

### F010-X-02 vendor signatures

Emit one `signature_block` per vendor, source order.

Use repeat-item condition `INL-F010-015` to choose the individual or company execution wording.

### F010-A-07 purchaser signatures

Emit one `signature_block` per purchaser, source order.

Use repeat-item condition `INL-F010-016`.

### Joined party values

Do not reimplement join grammar inside the builder:

- F010-S-03 consumes `purchasers.names_joined`, CALC-024;
- F010-S-12 consumes `vendors.names_joined`, CALC-024;
- F010-S-12 consumes `vendors.addresses_joined`, CALC-025.

---

## 10. Signature tables

### Vendor, F010-X-02

Source grid: `4354 / 4673` twips.

Three rows, two columns.

Preserve:

- witness signature line length 23;
- vendor signature line length 22;
- left-cell bare `Name:`;
- the duplicated `Name:` in the individual right-cell branch;
- corporate wording exactly as approved;
- corporate signatory blank;
- vendor name uppercase;
- `NRIC / Passport No:` label including the colon;
- identity value left manually blank.

### Purchaser, F010-A-07

Source grid: `4361 / 4252` twips.

Three rows, two columns.

Preserve the same structure, except:

- right signature label is `Signature of Purchaser`;
- the final label is `NRIC / Passport No` **without a colon**.

That punctuation difference is intentional.

---

## 11. Execution and acceptance manual blanks

All manual blanks are intentional completed-form content, not missing input.

### F010-X-01

Keep this as one paragraph line.

The source has:

- 15 authored spaces for the execution day;
- 17 authored spaces for the execution month.

Represent each as a separate `inline_manual_blank` with `blank_style = open_space`.

### F010-A-04

Cheque payee: underscore blank, length 25.

The amount immediately before it is `deposit.amount_payable_on_exercise`, CALC-006, using standard two-decimal
money rendering under approved treatment D-3.

### F010-A-05

Keep both blanks on the same paragraph line:

- purchaser-solicitor name: 13 underscores;
- purchaser-solicitor address: 46 underscores.

Do not use `solicitors.purchaser.firm` even if the canonical matter happens to contain it. F010 deliberately
leaves these spaces manual.

### F010-A-06

Render one continuous acceptance-date line with three independent inline manual blanks:

- day;
- month;
- year.

Do not emit the legacy literal `200 .`. Do not infer the current year.

### Signature blocks

Signature, corporate signatory and identity blanks are likewise explicit inline manual blanks. They are never
auto-filled from canonical ID fields.

---

## 12. Money, numbers and dates

### Words-then-figures money

Use REN-002/REN-003/REN-004 for:

- option money at F010-S-12;
- sale price at F010-C-01;
- option money again at F010-C-10.

Both renderings must consume the same canonical money path.

### Option period

At F010-S-14 and F010-C-13:

`<UPPERCASE WORDS> (<integer>) days`

Both forms consume the same `option.period_days`.

### Percentages

- deposit percentage: integer form at S-14 and C-10;
- agent commission rate: two-digit integer form at C-16.

### Dates

Canonical dates remain dates. Prose dates are formatted only at rendering.

The tenancy agreement date and fixed completion date use prose date rendering.

---

## 13. Acceptance copy

The acceptance copy is part of the same output document.

Before F010-A-01, preserve the six source blank paragraphs following the vendor repeat as
`F010-Z-ACCEPTANCE-LEAD`.

Then emit, in order:

1. F010-A-01 `ACCEPTANCE COPY`;
2. F010-A-02 mixed-case property subject line;
3. F010-A-03 purchaser acceptance wording;
4. F010-A-04 cheque/deposit-balance sentence and manual payee blank;
5. F010-A-05 manual purchaser-solicitor blanks;
6. F010-A-06 manual acceptance date;
7. F010-A-07 repeated purchaser signatures.

The acceptance copy is never split into a second generated document.

---

## 14. F010-specific safety invariants

Generation must fail before renderer handoff if any of these is false:

1. `document_key` is not `option-to-purchase`;
2. F010 is used outside `option_completed`;
3. any `no_top` matter reaches the builder;
4. F010 and F011 are selected together;
5. the sale-price sentence is absent or appears more than once;
6. commercial GST wording appears for residential property;
7. a GST amount is calculated or printed;
8. main clause numbering is hardcoded into legal text;
9. F010-C-06's six sub-items do not share level 1 of the main numbering instance;
10. the GST third item does not use a list starting at 3;
11. a conditional clause leaves a numbering gap when omitted;
12. a purchaser/vendor repeat count differs from its canonical collection length;
13. repeat-item company wording is resolved outside repeat context;
14. `vendors[].id_number` is printed in the vendor signature block;
15. purchaser ID from S-04 is incorrectly reused to fill A-07's manual identity blank;
16. purchaser solicitor canonical fields populate A-05;
17. execution or acceptance date blanks are auto-filled;
18. the literal `200 .` survives;
19. a manual inline blank is converted into ordinary generated underscore text;
20. commission amount is calculated or printed;
21. any completion-account CALC-008 to CALC-022 output appears, except the explicit no-derivation CALC-018 rule;
22. F010 test scaffolding or trailing placeholder tables survive;
23. wording is imported from F011 or f010v2;
24. placeholder highlight/shading/colour survives;
25. footer text or page setup changes.

Shared ASM-01 through ASM-12 remain authoritative.

---

## 15. Six independent golden scenarios

Phase 9 uses six F010 goldens:

1. **baseline-residential-vacant-single**  
   Single individual vendor/purchaser, residential, vacant, no MCST, no agent, period-based completion.

2. **commercial-furniture**  
   Proves unconditional sale price, one commercial GST schedule, furniture variant and `(c)` start-at-3
   numbering.

3. **flat-mcst-multiple-parties-stakeholding**  
   Proves multiple-party agreement variants, purchaser recital repeats, MCST clause, nominee/stakeholder inline
   variants and numbering shift.

4. **landed-residential-agent**  
   Proves compound `AND` clause, agent clause, agent rate only, no commission derivation.

5. **tenanted-fixed-completion**  
   Proves the tenancy branch and the fixed completion-date branch.

6. **corporate-multiple-parties-full-leakage-trap**  
   Exercises company execution branches, both signature repeat families, acceptance copy, all inline manual
   blanks and a fully populated matter carrying F011/completion-account values that must not leak.

The golden suite must compare canonical assembly JSON byte-for-byte after independent semantic construction.

---

## 16. Reference implementation boundary

The Phase 9 PowerShell builder is a local reference harness only.

It exists to prove:

- automatic numbering and numbering shifts;
- one `(c)` list with start offset 3;
- resolved block and inline conditions;
- repeat-item conditions;
- table/repeat order;
- acceptance-copy structure;
- inline manual blanks;
- AMR-023;
- exclusion of scaffolding and foreign-document values;
- deterministic equality with six independent goldens.

PowerShell remains a test harness and is not selected as the production implementation language.
