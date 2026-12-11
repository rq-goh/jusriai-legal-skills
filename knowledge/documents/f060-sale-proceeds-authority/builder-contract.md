# F060 Builder Contract

Implementation contract for the first production document builder.

**Document:** F060, Client's Authority for Payment of Sale Proceeds  
**Document key:** `sale-proceeds-authority`  
**Phase:** 6  
**Builder strategy:** one explicit per-document builder. This is not a generic document-definition interpreter.

The accepted source remains [`document-spec.md`](document-spec.md). The companion
[`f060-block-manifest.json`](f060-block-manifest.json) is machine-readable audit and test data only. It must
never be used as an executable legal-text template.

## 1. Builder boundary

The builder receives a canonical matter after relevant validation and calculation have completed. It emits one
fully resolved assembly document conforming to
[`assembly-model.json`](../../shared/generation/assembly-model.json).

The builder may read the seven accepted F060 input fields, read `vendors.names_joined` after CALC-024, format
the completion date using REN-006, uppercase only the two fields governed by REN-015, select the first vendor
address for F060-H-02 under TA-10, expand vendor signatures in source order, and construct the deliberate manual
blanks.

It must not calculate `vendors.names_joined` itself, calculate or print money, import F055 values, infer banking
instructions, create a route selector, add number agreement, add signature/witness/ID/date content, insert
`i-yf`, or alter client wording.

## 2. Required upstream state

Generation may enter the F060 builder only when F060 validation is complete, all seven automatic inputs are
present, `completion.scheduled_date` is present, CALC-024 has produced or preserved `vendors.names_joined`, the
condition registry still reports zero F060 content conditions, and at least one vendor entry exists.

CALC-003/CALC-004 are upstream ways of making `completion.scheduled_date` available. F060 consumes the final
canonical date and does not claim CALC-003/CALC-004 as output provenance.

## 3. Root document

The root is fixed:

| Property | Value |
|---|---|
| `kind` | `document` |
| `document_key` | `sale-proceeds-authority` |
| `title` | `F060 - Client's Authority for payment of sale proceeds` |
| `base_styles` | `legacy-f060-v1` |
| `required_styles` | `Normal`, `Heading2`, `Footer` |
| numbering | none |
| sections | exactly one |

`matter_ref` is audit metadata only and is never printed.

## 4. Section and footer

Exact source section measurements:

| Property | Twips |
|---|---:|
| page width | 11909 |
| page height | 16834 |
| top margin | 1440 |
| bottom margin | 1440 |
| left margin | 1728 |
| right margin | 1728 |

There is no header part.

The footer contains one `Footer`-style paragraph with this exact text:

`F060 – Letter of Authority to Vendors Solicitors (regarding payment of sale proceeds)`

The en-dash and missing apostrophe are preserved.

## 5. Top-level block order

Exactly 38 top-level blocks:

```text
F060-H-01
F060-H-02
F060-Z-01
F060-L-01
F060-Z-02
F060-L-03
F060-L-04
F060-Z-03
F060-L-06
F060-Z-04
F060-L-08
F060-Z-05
F060-S-01
F060-S-02
F060-Z-06
F060-B-01
F060-Z-07
F060-B-02
F060-Z-08
F060-P-01
F060-Z-09
F060-P-02
F060-Z-10
F060-P-03
F060-Z-11
F060-B-03
F060-Z-12
F060-B-04
F060-Z-13
F060-P-04
F060-Z-14
F060-B-05
F060-Z-15
F060-P-05
F060-Z-16
F060-B-06
F060-Z-17
F060-X-01
```

No content-condition wrapper appears anywhere.

## 6. Content blocks

**F060-H-01.** Print `vendors.names_joined`. Centre and bold it. Use the source paragraph borders:
top `thinThickSmallGap`, size 24, space 1, colour `auto`; bottom `thickThinSmallGap`, size 24, space 0, colour
`auto`. Trace CALC-024. Apply REN-016, REN-028 and REN-039.

**F060-H-02.** Print `vendors.entries[0].address`, preserving line breaks. Centre and bold it with the same
borders. Apply REN-020, REN-022, REN-024, REN-028 and REN-039.

**F060-L-01.** Emit a manual blank with label `Date: `, `blank_style = open_space`,
`prohibited_to_populate = false`. Never insert a date. Apply REN-012.

**F060-L-03.** Print `solicitors.vendor.firm` as entered, left aligned.

**F060-L-04.** Print `solicitors.vendor.address` as entered, preserving line breaks, left aligned.

**F060-L-06.** Print exactly `Attention To : ` followed by uppercase `solicitors.vendor.contact_name`.
Apply REN-015.

**F060-L-08.** Print exactly `Dear Sirs`.

**F060-S-01.** Print exactly `AUTHORISATION FOR PAYMENT OF SALE PROCEEDS FROM ` with the trailing space.
Bold.

**F060-S-02.** Print `SALE OF ` followed by uppercase `property.address`. Bold. Preserve address line breaks.

**F060-B-01.** Print exactly:
`We refer to the completion of the sale of our Property scheduled to take place on ` +
REN-006(`completion.scheduled_date`) + `.`

REN-006 uses `15 June 1990` form. Fixed plural `We` / `our` is preserved for a sole vendor.

**F060-B-02.** Print exactly:
`We hereby instruct and authorise you to pay the balance of the sale proceeds into the following bank account -`

**F060-B-03.** Print exactly `OR` using `Heading2`. Both routes always print.

**F060-B-04.** Print exactly:
`We hereby instruct and authorise the payment of the balance sale proceeds by cheque made payable to -`

**F060-B-05.** Print exactly:
`And the person authorised to collect the cheque from your office is – `

The en-dash and trailing space are preserved.

**F060-B-06.** Print exactly `Thank You,`. Do not insert `i-yf`.

## 7. Spacer blocks

There are 17 spacer nodes. F060-Z-01 and F060-Z-16 each represent two empty paragraphs. Every other F060-Z
block represents one. Do not collapse them. Apply REN-031.

## 8. Five prohibited payment blanks

These are `manual_blank` nodes with `blank_style = underscore_run`,
`prohibited_to_populate = true`, and REN-014.

| Block | Label | `_` length |
|---|---|---:|
| F060-P-01 | `Name of Bank: ` | 57 |
| F060-P-02 | `Name of Account Holder: ` | 48 |
| F060-P-03 | `Bank Account No: ` | 54 |
| F060-P-04 | `Name on Cheque: ` | 53 |
| F060-P-05 | `Name of Person Collecting Cheque: ` | 40 |

These lengths are measured from the canonical F060 DOCX.

Any attempt to bind a non-empty value to one of these five nodes must raise `SPEC_MAPPING_ERROR` before assembly
handoff. The `prohibited_sources` arrays are audit evidence, not a whitelist. The prohibition is absolute.

The shared assembly model records these exact five IDs in `hard_prohibited_manual_blank_ids`. F060-L-01 is
separately recorded in `allowed_unbound_manual_blank_ids`, because the open `Date: ` line is intentional but is
not a payment/banking population guard.

## 9. Eight manual-completion items

The accepted count of eight is conceptual:

| Item | Assembly representation |
|---|---|
| letter date | open-space `manual_blank` |
| bank name | prohibited `manual_blank` |
| account holder | prohibited `manual_blank` |
| bank account number | prohibited `manual_blank` |
| cheque payee | prohibited `manual_blank` |
| collecting person | prohibited `manual_blank` |
| route choice | literal `OR` paragraph, not a bound field |
| vendor signatures | wet-signature space in the repeat |

So F060 has six `manual_blank` nodes, five of which are prohibited to populate.

## 10. Signature repeat

F060-X-01 is one `resolved_repeat` over `vendors.entries`.

For every vendor, in source order, create one `signature_block` with:

```text
form = paragraphs
signer_index = iteration.index
signer_role = vendor
signing_space_lines = 3
signature_rule = false
```

Print only the vendor's name, as entered. Add no ruled line, witness, NRIC/passport, label or date.
Use REN-023 and REN-025.

## 11. Concrete indexed trace path exposed by F060

F060-H-02 is the first production block that consumes one specific array member outside a repeat.

Its trace is:

`vendors.entries[0].address`

For schema/type/role checks, the assembly validator normalises that to:

`vendors.entries[].address`

For value resolution, index 0 is used exactly. An out-of-range index is `INPUT_MISSING`.

Wildcard paths remain repeat-scoped. `vendors.entries[].name` is valid within F060-X-01 but remains invalid in a
global block.

This changes trace precision only. It does not change the canonical JSON schema.

## 12. Builder-specific safety invariants

F060 generation must fail before renderer handoff if:

1. the 38 top-level block IDs/order differ;
2. any content condition appears;
3. a table or numbering node appears;
4. a money-bearing canonical field appears in trace;
5. any calculation other than CALC-024 appears in output trace;
6. any F055 completion-account value appears;
7. a prohibited payment blank is bound;
8. a planted bank/payment source value appears in printed text;
9. F060-H-02 does not use vendor index 0;
10. signature repeat count/order differs from `vendors.entries`;
11. footer text changes;
12. a HotDocs token or executable legacy field survives.

Shared ASM-01 to ASM-12 remain authoritative in addition to these F060-specific guards.

## 13. Golden scenarios

Phase 6 has exactly three assembly goldens:

1. single vendor;
2. multiple vendors;
3. manual-blanks/leakage trap using a deliberately rich matter carrying redemption, CPF, agent and F055 values.

The goldens compare canonical assembly JSON. Legal text, punctuation, spacing, repeat expansion, manual blanks,
trace IDs and rendering primitive references are exact.

## 14. Reference implementation

The local PowerShell code under `evals/documents/f060-sale-proceeds-authority/` is a reference harness only. It
does not choose the production language.

A future jusriAI implementation may use another language, but it must reproduce these goldens and failure
semantics exactly.
