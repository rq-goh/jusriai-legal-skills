# F060 — Client's Authority for Payment of Sale Proceeds: Document Specification

Specification for generating **F060 Letter of Authority to Vendor's Solicitors (regarding payment of sale
proceeds)** from the canonical matter model.

**Governed by** [`docs/approved-migration-rules.md`](../../../docs/approved-migration-rules.md).
Facts come from [`matter-schema.md`](../../shared/schemas/matter-schema.md); derivations come from
[`calculation-rules.md`](../../shared/calculations/calculation-rules.md) and are **referenced, never restated**.

**Source of truth:** `legacy/document-families/f060-sale-proceeds-authority/docx/f060.docx` and its paired
`cmp/f060.cmp`. `f010v2` and `f050a` are out of scope (`AMR-001`). F060's wording, structure and layout are
**its own** and are preserved in substance (`AMR-002`). Nothing under `legacy/` is modified. No DOCX is generated
by this document.

**The payment and banking details are deliberately blank.** F060 is a letter the vendor signs and completes by
hand. Its bank name, account holder, account number, cheque payee and collecting person are **client
instructions supplied outside the automation** and must **never** be populated from matter data, from F055, or
from any other source (`AMR-022`, `TP-19`). See §12 and §22.

**Identifiers.** `F060-H-nn` sender banner, `F060-L-nn` letter framing, `F060-S-nn` subject, `F060-B-nn` body,
`F060-P-nn` payment blanks, `F060-Z-nn` spacers, `F060-X-nn` execution. IDs run in source order.

---

## 1. Document purpose

A letter **from the vendor to the vendor's own solicitors**, instructing them how to pay out the balance of the
sale proceeds after completion — either by transfer into a named bank account, **or** by cheque to a named
payee collected by a named person.

It is **correspondence, not a legal instrument**: no operative clauses, no conditions, no arithmetic, no
recitals and no witnessing. It states **no amount**. The figure being authorised is whatever the completion
account produces; F060 never quotes it.

## 2. When F060 is generated

| Test | Value |
|---|---|
| Stage | At or shortly before completion, once the scheduled completion date is known |
| Author | The vendor (the firm's client), addressed to the firm |
| Depends on | `completion.scheduled_date` from the option workflow (CALC-003 or CALC-004) |
| Follows | F055 in practice — F055 computes the balance, F060 directs where it goes. **The link is sequential, not data-level:** F060 references no figure from F055 and must not import one |
| Output state | **Not execution-ready on generation.** The vendor completes the payment details and signs by hand |

## 3. Required canonical matter fields

Every field F060 populates automatically. There are seven.

| Canonical field | Used by |
|---|---|
| `vendors[].name` | F060-H-01 (joined) and F060-X-01 (per vendor) |
| `vendors[].address` | F060-H-02 |
| `property.address` | F060-S-02 |
| `completion.scheduled_date` | F060-B-01 |
| `solicitors.vendor.firm` | F060-L-03 |
| `solicitors.vendor.address` | F060-L-04 |
| `solicitors.vendor.contact_name` | F060-L-06 |

All seven are required: F060 has no conditional content, so every one prints on every copy.

## 4. Conditional matter fields

**None.** F060 contains **no `«IF»` directive anywhere** — not one conditional in the entire document. Every
block prints on every copy, including both payment routes (§12).

## 5. Derived fields

| Derived field | Calculation | Printed at |
|---|---|---|
| `vendors.names_joined` | CALC-024 | F060-H-01 |

`vendors.count` is used only to bound the signature repeat and is **not printed**. F060 derives nothing else —
no amount, no date arithmetic, no apportionment.

## 6. Calculation IDs referenced

| Calculation | Used for | Produces an F060 figure? |
|---|---|---|
| CALC-024 | Joined vendor names | Yes — F060-H-01 |
| CALC-003 / CALC-004 | Supply `completion.scheduled_date` | Upstream only |

**No other calculation is used, and none is created for F060.** In particular CALC-016 to CALC-022 — the
completion-account calculations, including `completion_account.vendor.net_proceeds` — are **not** referenced.
F060 states no amount, so there is nothing for them to feed.

## 7. Exact document structure from the legacy DOCX

**No tables.** F060 is a linear sequence of 45 paragraphs. Runs of consecutive empty paragraphs are grouped
below as single spacer blocks; the count of empty paragraphs in each is given, because the vertical spacing is
part of the letter's layout.

| # | ID | Source ¶ | Block |
|---|---|---|---|
| 1 | F060-H-01 | 1 | Sender — joined vendor names (bordered banner) |
| 2 | F060-H-02 | 2 | Sender — vendor address (bordered banner) |
| 3 | F060-Z-01 | 3–4 | Spacer (2) |
| 4 | F060-L-01 | 5 | `Date:` line |
| 5 | F060-Z-02 | 6 | Spacer (1) |
| 6 | F060-L-03 | 7 | Addressee — vendor's solicitors' firm |
| 7 | F060-L-04 | 8 | Addressee — firm's address |
| 8 | F060-Z-03 | 9 | Spacer (1) |
| 9 | F060-L-06 | 10 | `Attention To :` named solicitor |
| 10 | F060-Z-04 | 11 | Spacer (1) |
| 11 | F060-L-08 | 12 | Salutation `Dear Sirs` |
| 12 | F060-Z-05 | 13 | Spacer (1) |
| 13 | F060-S-01 | 14 | Subject line 1 |
| 14 | F060-S-02 | 15 | Subject line 2 — property address |
| 15 | F060-Z-06 | 16 | Spacer (1) |
| 16 | F060-B-01 | 17 | Reference to the scheduled completion |
| 17 | F060-Z-07 | 18 | Spacer (1) |
| 18 | F060-B-02 | 19 | **Authority — bank transfer** |
| 19 | F060-Z-08 | 20 | Spacer (1) |
| 20 | F060-P-01 | 21 | Blank — Name of Bank |
| 21 | F060-Z-09 | 22 | Spacer (1) |
| 22 | F060-P-02 | 23 | Blank — Name of Account Holder |
| 23 | F060-Z-10 | 24 | Spacer (1) |
| 24 | F060-P-03 | 25 | Blank — Bank Account No |
| 25 | F060-Z-11 | 26 | Spacer (1) |
| 26 | F060-B-03 | 27 | **`OR`** — the alternative marker |
| 27 | F060-Z-12 | 28 | Spacer (1) |
| 28 | F060-B-04 | 29 | **Authority — cheque** |
| 29 | F060-Z-13 | 30 | Spacer (1) |
| 30 | F060-P-04 | 31 | Blank — Name on Cheque |
| 31 | F060-Z-14 | 32 | Spacer (1) |
| 32 | F060-B-05 | 33 | Sentence introducing the collecting person |
| 33 | F060-Z-15 | 34 | Spacer (1) |
| 34 | F060-P-05 | 35 | Blank — Name of Person Collecting Cheque |
| 35 | F060-Z-16 | 36–37 | Spacer (2) |
| 36 | F060-B-06 | 38 | Sign-off `Thank You,` |
| 37 | F060-Z-17 | 39 | Spacer (1) |
| 38 | F060-X-01 | 40–45 | Vendor signature block, repeated |

**38 blocks**, of which 17 are spacers.

## 8. Every document block

Columns: **ID** · **Source** · **Purpose** · **Condition** · **Canonical fields** · **Legacy fields** · **Calc**
· **Repeat** · **Rendering notes**.

Every block is unconditional — F060 has no `«IF»` anywhere — so the Condition column reads `always` throughout
and is stated once here rather than repeated.

| ID | Source | Purpose | Canonical fields | Legacy fields | Calc | Repeat | Rendering notes |
|---|---|---|---|---|---|---|---|
| F060-H-01 | ¶1 | Sender identification — all vendors, joined | `vendors[].name` | `VENAMECOMP` | CALC-024 | no *(derived join)* | **Centred and bold**, inside a decorative paragraph border: `thinThickSmallGap` above, `thickThinSmallGap` below. Forms a letterhead-style banner with F060-H-02 |
| F060-H-02 | ¶2 | Sender address | `vendors[].address` | `VenAdd` | — | no | **Centred and bold**, same bordered banner. Prints **one** address — the first vendor's (§10, `TA-10`) |
| F060-Z-01 | ¶3–4 | Vertical spacing | — | — | — | no | Two empty justified paragraphs |
| F060-L-01 | ¶5 | Date of the letter | — | — | — | no | Prints the literal `Date: ` with **nothing after it** — no field, no underscores. A manual blank (§12, §15) |
| F060-Z-02 | ¶6 | Spacing | — | — | — | no | One empty paragraph |
| F060-L-03 | ¶7 | Addressee firm | `solicitors.vendor.firm` | `VenSolFirm` | — | no | Left-aligned, plain |
| F060-L-04 | ¶8 | Addressee address | `solicitors.vendor.address` | `VenSolAdd` | — | no | Left-aligned, plain |
| F060-Z-03 | ¶9 | Spacing | — | — | — | no | One empty paragraph |
| F060-L-06 | ¶10 | Names the handling solicitor | `solicitors.vendor.contact_name` | `VenSolName` | — | no | Literal `Attention To : ` then the name. CMP `defFormat` is `LIKE THIS`, so the name prints **uppercase**; `unansweredText` is a single space, so an unanswered name prints a space rather than a placeholder |
| F060-Z-04 | ¶11 | Spacing | — | — | — | no | One empty paragraph |
| F060-L-08 | ¶12 | Salutation | — | — | — | no | `Dear Sirs` — fixed, not adapted to the named solicitor |
| F060-Z-05 | ¶13 | Spacing | — | — | — | no | One empty paragraph |
| F060-S-01 | ¶14 | Subject, line 1 | — | — | — | no | `AUTHORISATION FOR PAYMENT OF SALE PROCEEDS FROM ` — **bold**, with a trailing space, running on to F060-S-02 |
| F060-S-02 | ¶15 | Subject, line 2 | `property.address` | `PropAdd` | — | no | `SALE OF «PropAdd»` — **bold**. Body token is bare `«PropAdd»`, but the CMP `defFormat` is `LIKE THIS`, so the address prints **uppercase** |
| F060-Z-06 | ¶16 | Spacing | — | — | — | no | One empty paragraph |
| F060-B-01 | ¶17 | Refers to the completion the authority relates to | `completion.scheduled_date` | `CompletionDateScheduled` | CALC-003 / CALC-004 *(upstream)* | no | "We refer to the completion of the sale of **our** Property scheduled to take place on «date»." Fixed first-person plural — no number agreement (§13, §19 D-1) |
| F060-Z-07 | ¶18 | Spacing | — | — | — | no | One empty paragraph |
| F060-B-02 | ¶19 | **Authority to pay by bank transfer** | — | — | — | no | "We hereby instruct and authorise you to pay the balance of the sale proceeds into the following bank account -". States no amount |
| F060-Z-08 | ¶20 | Spacing | — | — | — | no | One empty paragraph |
| F060-P-01 | ¶21 | Blank — bank name | **none** | — | — | no | `Name of Bank: ` followed by a run of underscores. **Never populated** (§12) |
| F060-Z-09 | ¶22 | Spacing | — | — | — | no | One empty paragraph |
| F060-P-02 | ¶23 | Blank — account holder | **none** | — | — | no | `Name of Account Holder: ` plus underscores. **Never populated** |
| F060-Z-10 | ¶24 | Spacing | — | — | — | no | One empty paragraph |
| F060-P-03 | ¶25 | Blank — account number | **none** | — | — | no | `Bank Account No: ` plus underscores. **Never populated** |
| F060-Z-11 | ¶26 | Spacing | — | — | — | no | One empty paragraph |
| F060-B-03 | ¶27 | Marks the alternative route | — | — | — | no | `OR` — `Heading 2` paragraph style. **Both routes always print**; the vendor selects one by hand (§12) |
| F060-Z-12 | ¶28 | Spacing | — | — | — | no | One empty paragraph |
| F060-B-04 | ¶29 | **Authority to pay by cheque** | — | — | — | no | "We hereby instruct and authorise the payment of the balance sale proceeds by cheque made payable to -". States no amount |
| F060-Z-13 | ¶30 | Spacing | — | — | — | no | One empty paragraph |
| F060-P-04 | ¶31 | Blank — cheque payee | **none** | — | — | no | `Name on Cheque: ` plus underscores. **Never populated** |
| F060-Z-14 | ¶32 | Spacing | — | — | — | no | One empty paragraph |
| F060-B-05 | ¶33 | Introduces the collecting person | — | — | — | no | "And the person authorised to collect the cheque from your office is – " (en-dash, trailing space) |
| F060-Z-15 | ¶34 | Spacing | — | — | — | no | One empty paragraph |
| F060-P-05 | ¶35 | Blank — collecting person | **none** | — | — | no | `Name of Person Collecting Cheque: ` plus underscores. **Never populated** |
| F060-Z-16 | ¶36–37 | Spacing | — | — | — | no | Two empty paragraphs |
| F060-B-06 | ¶38 | Sign-off | — | — | — | no | `Thank You,` — F060's own sign-off. It does **not** insert the shared `i-yf` "Yours faithfully" block (§17) |
| F060-Z-17 | ¶39 | Spacing | — | — | — | no | One empty paragraph |
| F060-X-01 | ¶40–45 | **Vendor signature block** | `vendors[].name` | `VenName`, `«REPEAT Vendor Details»` | — | **yes** — once per vendor | Three empty paragraphs of signing space, then the vendor's name. **No ruled signature line, no witness, no NRIC label, no date** (§14) |

---

## 9. Matter and property identification

What F060 actually prints to identify the transaction — verified against `f060.docx` and `f060.cmp`.

| Identifier | Printed? | Where | Field |
|---|---|---|---|
| Property address | **Yes** | F060-S-02, in the subject line | `property.address` |
| Scheduled completion date | **Yes** | F060-B-01 | `completion.scheduled_date` |
| Vendor names | **Yes** | F060-H-01 (joined) and F060-X-01 (per vendor) | `vendors[].name` |
| Vendor address | **Yes** | F060-H-02 | `vendors[].address` |
| Vendor's solicitors' firm, address, contact | **Yes** | F060-L-03, L-04, L-06 | `solicitors.vendor.*` |
| **Matter reference** | **No** | — | `f060.cmp` defines no `VenSolRef` and the body prints none |
| **Purchaser identity** | **No** | — | Not defined, not printed |
| **Sale price or any amount** | **No** | — | Not defined, not printed |
| **Option or exercise dates** | **No** | — | Not defined, not printed |

**F060 prints no matter reference.** Do not add one: `matter.reference` exists in the schema but F060's library
has no field for it and its body has no slot. Adding a reference line would be new content, not migration.

The only transaction identifiers on the letter are the property address and the completion date.

## 10. Vendor-name behaviour

Determined from F060 itself, not from F010, F011 or F055.

| Where | Behaviour |
|---|---|
| F060-H-01 sender banner | **All vendors, joined into one string** by `VENAMECOMP`, format `A, B and C` (CALC-024). One line, centred, bold |
| F060-X-01 signature block | **One block per vendor**, via `«REPEAT Vendor Details»` — each vendor gets their own signing space and printed name (§14) |
| F060-H-02 sender address | **One address only** — the first vendor's |
| Authority text (F060-B-01 to B-05) | **No vendor name appears.** The body uses "we"/"our" throughout and never names a party |

**The address.** `VENAMECOMP` iterates the vendor list, but `«VenAdd»` at F060-H-02 sits **outside** any repeat,
so the letter has exactly one sender-address slot. The legacy `Vendor Details` dialog script
`IF COUNTER > 1 GRAY VenAdd` confirms the design: only the first vendor's address was ever captured. Under the
canonical model the array holds one address per vendor and a single entry may serve them all — the graying is a
rendering choice, not a cardinality rule (`TA-10`). F060 therefore renders `vendors[0].address`.

**Legacy note.** `VENAMECOMP` is spelled with one `N`, unlike `VENNAMECOMP` in F010 and F011. Same concept, one
canonical derivation (`vendors.names_joined`); the misspelling is carried as an alias only.

## 11. Authority wording, in order

The client's wording, mapped in sequence. All of it is preserved in substance (`AMR-002`).

| Order | Block | Wording |
|---|---|---|
| 1 | F060-S-01 / S-02 | `AUTHORISATION FOR PAYMENT OF SALE PROCEEDS FROM SALE OF «PropAdd»` |
| 2 | F060-B-01 | `We refer to the completion of the sale of our Property scheduled to take place on «CompletionDateScheduled».` |
| 3 | F060-B-02 | `We hereby instruct and authorise you to pay the balance of the sale proceeds into the following bank account -` |
| 4 | F060-P-01 → P-03 | Bank name, account holder, account number — blanks |
| 5 | F060-B-03 | `OR` |
| 6 | F060-B-04 | `We hereby instruct and authorise the payment of the balance sale proceeds by cheque made payable to -` |
| 7 | F060-P-04 | Name on cheque — blank |
| 8 | F060-B-05 | `And the person authorised to collect the cheque from your office is – ` |
| 9 | F060-P-05 | Name of person collecting — blank |
| 10 | F060-B-06 | `Thank You,` |

Both authority paragraphs are framed as instructions **to the solicitors** and neither quantifies the sum: each
says "the balance of the sale proceeds" / "the balance sale proceeds". That phrasing is the reason no amount
field exists, and it is preserved exactly. Note the inconsistency between "the balance **of the** sale proceeds"
(B-02) and "the balance sale proceeds" (B-04) — both preserved as written.

## 12. Payment and banking blanks

**Every one of these is deliberately blank at generation time.** They are client instructions the vendor supplies
to the firm outside the automation (`AMR-022`, `TP-19`).

| Blank | Printed label | Source | Manual-completion behaviour | Shared or repeated | Blank at generation? | Fields that MUST NOT populate it |
|---|---|---|---|---|---|---|
| Bank name | `Name of Bank: ` + underscores | ¶21 | Vendor writes the bank's name | **Shared** — one per letter, never repeated per vendor | **Yes, always** | Any `loan_redemptions[].mortgagee_name`, `BankVenName`, or any bank field on the matter |
| Account holder | `Name of Account Holder: ` + underscores | ¶23 | Vendor writes the account holder's name | Shared | **Yes, always** | `vendors[].name`, `vendors.names_joined` — the account holder is **not** assumed to be the vendor |
| Bank account number | `Bank Account No: ` + underscores | ¶25 | Vendor writes the account number | Shared | **Yes, always** | Any account or reference field, including `loan_redemptions[].mortgagee_rcb_no` and `loan_redemptions[].mortgagee_file_reference` |
| Cheque payee | `Name on Cheque: ` + underscores | ¶31 | Vendor writes the payee | Shared | **Yes, always** | `vendors[].name`, `vendors.names_joined` |
| Person collecting the cheque | `Name of Person Collecting Cheque: ` + underscores | ¶35 | Vendor writes the collector's name | Shared | **Yes, always** | Any party or solicitor name |
| Payment amount | *(no label — no slot exists)* | — | Not requested by the document | n/a | n/a — **the letter has no amount field at all** | `completion_account.vendor.net_proceeds` and every other F055 figure |
| Payment allocation / split | *(no label — no slot exists)* | — | Not requested by the document | n/a | n/a — **no split mechanism exists** | Nothing may be inferred; per-vendor allocation is not a concept in F060 |
| Other beneficiary details | *(none exist)* | — | — | n/a | n/a | — |
| Letter date | `Date: ` with nothing after it | ¶5 | Vendor or firm dates the letter by hand | Shared | **Yes, always** | No date field — not the generation date, not `completion.scheduled_date` |
| Route selection | The literal `OR` between the two paragraphs | ¶27 | Vendor selects one route by hand | Shared | **Both routes always print** | No selector field is created |

**Checked and confirmed absent:** F060 contains **no** payment-amount field, **no** allocation or split
mechanism, and **no** beneficiary details beyond the five blanks above. It is not merely that they are left
blank — the document has no slot for them.

**Do not create canonical fields to fill any of these.** They are intentional output behaviour, not missing
implementation, and adding schema fields for them would invent banking automation the client has explicitly
placed outside the system.

## 13. Multiple-vendor behaviour

Determined from F060's own body and CMP.

| Question | Answer |
|---|---|
| Do all vendors appear in the authority text? | **No.** The body never names a vendor. It says "we" and "our" throughout |
| Do all vendors appear anywhere? | **Yes** — joined in the sender banner (F060-H-01) and individually in the signature blocks (F060-X-01) |
| Do signatures repeat? | **Yes** — one signature block per vendor |
| Do the payment blanks repeat? | **No.** All five are **shared**: one bank account, one payee, one collector for the letter as a whole. They sit outside the repeat |
| Does each vendor get a separate authority block? | **No.** There is a single authority, given jointly, with the vendors signing it individually |
| How is singular/plural handled? | **It is not.** F060 has no `«IF VenNumber = 1»` conditional anywhere. "We", "our" and "us" are fixed, so a sole vendor reads "our Property" and "We hereby instruct" (§19 D-1) |

`VenNumber` exists in `f060.cmp` solely to bound the repeat (`LIMIT VenNumber`); it is never printed and never
tested. It becomes the list length (`AMR-021`).

## 14. Signature and execution structure

**One execution block, repeated once per vendor** (F060-X-01, ¶40–45).

| Element | Present? | Detail |
|---|---|---|
| Signer | Yes | Each vendor, in `vendors[]` order |
| Repeat behaviour | Yes | `«REPEAT Vendor Details»` … `«END REPEAT»`, bounded in legacy by `LIMIT VenNumber`, now by list length |
| Signature line | **No ruled line** | Three empty paragraphs provide the signing space. No underscores, no paragraph border — verified: F060 has paragraph borders only on the sender banner |
| Printed name | Yes | `«VenName»` beneath the signing space. **No `LIKE THIS` format** — the name prints as entered, not uppercased, unlike F010/F011 |
| Identification fields | **None** | No NRIC, no passport number, no label |
| Date blank | **None** in the signature block | The only date on the letter is the `Date:` line at the top (F060-L-01) |
| Witness fields | **None** | F060 requires no witness |
| Table / layout | **No table** | The block is plain paragraphs, unlike the signature tables in F010, F011 and the account documents |

This is the simplest execution block in the document set, and it is preserved as such — no labels, lines or
witness rows are added.

## 15. Manual completion inventory

Three categories, exhaustively.

### A. Automatically populated from canonical matter data — 7 fields

| Field | Block |
|---|---|
| `vendors[].name` | F060-H-01 (joined), F060-X-01 (per vendor) |
| `vendors[].address` | F060-H-02 (first entry) |
| `property.address` | F060-S-02 |
| `completion.scheduled_date` | F060-B-01 |
| `solicitors.vendor.firm` | F060-L-03 |
| `solicitors.vendor.address` | F060-L-04 |
| `solicitors.vendor.contact_name` | F060-L-06 |

### B. Derived automatically — 1 field

| Field | Calculation | Block |
|---|---|---|
| `vendors.names_joined` | CALC-024 | F060-H-01 |

### C. Intentionally left blank for manual completion — 8 items

| Item | Block |
|---|---|
| Letter date | F060-L-01 |
| Name of Bank | F060-P-01 |
| Name of Account Holder | F060-P-02 |
| Bank Account No | F060-P-03 |
| Name on Cheque | F060-P-04 |
| Name of Person Collecting Cheque | F060-P-05 |
| Choice between the transfer and cheque routes | F060-B-03 (`OR`) |
| Vendor signature (one per vendor) | F060-X-01 |

**Category C is intentional output behaviour.** A generated F060 with these blank is **correct and complete**,
not a partial result. Generation must never be blocked, warned about, or reported as incomplete on account of
them (§20).

## 16. ASK / interview dependencies

F060 is unusual: **its body contains no `«ASK»` directive at all.**

| Location | Reference |
|---|---|
| `f060.cmp`, computation `VENAMECOMP` | `ASK VenNo` — **the only `ASK` inside a computation anywhere in the legacy set** |

The full computation is:

```
""
ASK VenNo
REPEAT Vendor Details
FORMAT "A, B and C"
RESULT + "«VenName»"
END REPEAT
```

So the vendor count was asked as a side effect of building the joined name string. That mechanism is not
migrated: `vendors.names_joined` is derived from the list (CALC-024) and the count is the list length.

**Dialogs defined but never asked:** `Property Details`, `Vendor Details`, `Vendor Solicitor Details`. Every
value F060 prints therefore arrived from outside this template's interview — consistent with the shared matter
record being the source (`TA-1`).

## 17. INSERT / shared-component dependencies

| Dependency | Status |
|---|---|
| `«INSERT …»` | **None.** F060 inserts no document |
| `i-yf` (shared "Yours faithfully" sign-off) | **Not used.** F060 has its own `Thank You,` sign-off at F060-B-06. `i-yf` has no consumer anywhere in the repository; whether F060 *should* have used it is a product question outside this specification (`DL-032`) |
| `i-hd` | Not referenced |
| `info` shared component | **Data-level only** — no template link. Every field F060 uses is present in `info` |

## 18. Tables and layout

**No tables.** The entire document is paragraphs.

**Sender banner (F060-H-01, F060-H-02).** The distinguishing layout feature: both paragraphs are **centred**,
**bold**, and carry decorative paragraph borders — `thinThickSmallGap` above and `thickThinSmallGap` below —
forming a boxed letterhead-style block at the top of the page. These are the **only** paragraph borders in the
document, and they must be reproduced.

**Alignment.** The banner is centred. The letter framing, body and sign-off are justified (`both`). The five
payment-blank paragraphs and the `OR` marker carry no explicit alignment and inherit the default.

**Emphasis.** Bold appears in exactly two places: the sender banner (F060-H-01, F060-H-02) and the two subject
lines (F060-S-01, F060-S-02). Nothing is underlined, and nothing is italic. `OR` takes its weight from the
`Heading 2` paragraph style rather than direct bold.

**Writing lines.** The five payment blanks use **runs of literal underscore characters** after each label — not
tabs, not tab leaders, not borders. Their lengths differ slightly, and the label plus underscores together fill
roughly one line. Reproduce them as authored; do not substitute tab leaders or form fields.

**Signature space.** Three empty paragraphs per vendor, with no ruled line (§14).

**Spacing.** Seventeen spacer blocks carry the letter's vertical rhythm (§7). Most are single empty paragraphs;
F060-Z-01 and F060-Z-16 are two, giving extra separation before the date line and before the sign-off. The
spacing is part of the layout and is preserved.

**Page.** No header part. Footer on every page:
`F060 – Letter of Authority to Vendors Solicitors (regarding payment of sale proceeds)` — note the en-dash and
the missing apostrophe in "Vendors" (§19 D-3). No page-break behaviour is defined: F060 is a one-page letter,
and the vendor signature repeat is the only element that can extend it.

**Placeholder styling** (run-level highlight, shading, colour) must be stripped. A single `«Token»` may be split
across runs; substitution operates on the logical token.

## 19. Known technical defects and approved treatment

Defects **within F060 itself**. Differences from other documents are not listed.

| ID | Defect | Treatment | Basis |
|---|---|---|---|
| D-1 | **No singular/plural handling.** "our Property", "We hereby instruct", "our" throughout, with no `VenNumber` conditional — a sole vendor's letter reads in the plural | **Preserve exactly.** F060 has no number agreement; none is added. The other documents' `«IF VenNumber = 1»` pattern is **not** imported | `AMR-002`, `AMR-021` |
| D-2 | **`Date:` has no field and no underscores** — nothing visually marks where to write | **Preserve.** It stays a manual blank; no date field is created and no generation date is inserted | `AMR-022`, `TA-11` |
| D-3 | Footer reads "**Vendors** Solicitors" — missing apostrophe — and uses an en-dash | Preserve verbatim | `AMR-002` |
| D-4 | **Title mismatch:** the CMP title is "F060 - Client's Authority for payment of sale proceeds" while the footer is "Letter of Authority to Vendors Solicitors (regarding payment of sale proceeds)" | Both describe the same document. Use the CMP title as the document name and keep the footer text verbatim as printed content | `AMR-002` |
| D-5 | `VENAMECOMP` is spelled with one `N`, against `VENNAMECOMP` elsewhere | Same concept, one canonical derivation. The misspelling is an alias only | `AMR-021`, `DL-017` |
| D-6 | `ASK VenNo` sits **inside a computation** — the only such case in the legacy set | Not migrated; the count is the list length | `AMR-021`, `TA-1` |
| D-7 | `VenNumber` is defined and limited but never printed or tested | Becomes the list length; no input field | `AMR-021` |
| D-8 | Both payment routes always print, with both sets of blanks empty | **Preserve — this is deliberate.** The vendor selects a route by hand. No interview question and no selector field are added | `AMR-022`, `TP-19` |
| D-9 | The signature block has **no ruled line, no name label, no NRIC and no witness** | Preserve exactly. No labels or lines are added | `AMR-002` |
| D-10 | Inconsistent phrasing between "the balance **of the** sale proceeds" (¶19) and "the balance sale proceeds" (¶29) | Preserve both verbatim | `AMR-002` |

## 20. Validation before generation

Validation covers **only** the seven automatically populated fields. It must **never** require, warn about, or
block on the manual payment and banking blanks.

**Completeness**
1. All seven fields at §3 are answered: `vendors[].name`, `vendors[].address`, `property.address`,
   `completion.scheduled_date`, `solicitors.vendor.firm`, `solicitors.vendor.address`,
   `solicitors.vendor.contact_name`. Report any missing ones together.
2. `vendors[]` has at least one entry with a name — the signature repeat and the joined banner both need it.
3. `completion.scheduled_date` is known (CALC-003 or CALC-004 upstream).

**Explicitly NOT validated**
4. The bank name, account holder, account number, cheque payee, collecting person, letter date, route selection
   and signatures are **expected to be blank**. Their absence is never an error, never a warning, and never a
   reason to withhold the document (§15 C).
5. No check compares F060 against F055, and no F055 figure is required.

**Prohibited behaviour**
6. Generation must not populate, pre-fill or suggest any payment or banking value, from any source (§22).
7. Generation must not derive or print an amount. F060 has no amount slot.

**Freshness**
8. Only answers from the current conversation or a freshly supplied matter record are used.

## 21. Legacy field → canonical field mapping for F060

Every component in `f060.cmp`. `—` means not migrated.

| Legacy (F060) | Canonical |
|---|---|
| `VenName` | `vendors[].name` |
| `VenAdd` | `vendors[].address` |
| `VenNumber` | `vendors.count` (derived list length) |
| `VENAMECOMP` | `vendors.names_joined` (derived, CALC-024) |
| `PropAdd` | `property.address` |
| `CompletionDateScheduled` | `completion.scheduled_date` |
| `VenSolFirm` | `solicitors.vendor.firm` |
| `VenSolAdd` | `solicitors.vendor.address` |
| `VenSolName` | `solicitors.vendor.contact_name` |

Nine components, no more. F060 defines **no** purchaser fields, no amounts, no dates other than the completion
date, and **no banking fields whatsoever** — the payment blanks are literal text in the body, not fields.

## 22. Explicit non-population mapping

Every payment or banking blank that the automated system must leave untouched. **None of these is a legacy
field** — each is literal label text followed by underscores, so there is nothing in the template to bind. The
table exists to make the prohibition explicit and auditable.

| Printed blank | Meaning | Why it stays manual | Prohibited automatic source |
|---|---|---|---|
| `Name of Bank: ______` | The bank receiving the sale proceeds | A client payment instruction, given to the firm outside the system (`TP-19`) | `loan_redemptions[].mortgagee_name` / legacy `BankVenName` — that is the **redemption** lender, a different party with a different role |
| `Name of Account Holder: ______` | Who holds the receiving account | As above. The holder is not assumed to be the vendor, and may be a third party | `vendors[].name`, `vendors.names_joined` |
| `Bank Account No: ______` | The receiving account number | As above. Account numbers are never held in the matter model | `loan_redemptions[].mortgagee_rcb_no`, `loan_redemptions[].mortgagee_file_reference`, or any other reference field |
| `Name on Cheque: ______` | The cheque payee | As above | `vendors[].name`, `vendors.names_joined` |
| `Name of Person Collecting Cheque: ______` | Who may collect the cheque | As above; an authorisation the vendor gives by hand | Any party, solicitor or personnel name |
| *(no amount blank exists)* | The sum being paid out | F060 deliberately states no amount; the authority is over "the balance of the sale proceeds" however it computes | **`completion_account.vendor.net_proceeds`** and every other F055 figure. The F055 → F060 link is sequential, not data-level |
| *(no allocation blank exists)* | Any split between vendors or accounts | F060 provides a single joint authority with no split mechanism | Nothing may be inferred from `vendors[]`, CPF entries or redemption entries |
| `Date: ` | The date of the letter | Dated by hand when signed | The generation date, `completion.scheduled_date`, or any other date |
| The `OR` between the two routes | Which payment route applies | Both print; the vendor chooses by hand | No selector field is created |

**Rule.** If a value would appear in one of these positions, it is wrong by construction — regardless of how
confidently it could be inferred. Do not create canonical fields to populate them, and do not treat their
emptiness as a defect (`AMR-022`).

---

## 23. Implementation ambiguities

**F060 has zero unresolved implementation ambiguities.**

| Question raised | Resolution |
|---|---|
| Which vendor's address prints in the sender banner when the array holds several | **Resolved by `TA-10`.** The array holds one address per vendor and a single entry may serve all; the legacy `IF COUNTER > 1 GRAY VenAdd` shows only one was ever captured. F060 renders the first entry (§10) |
| Whether the `Date:` line should become a field | **Resolved.** It stays a manual blank — no field is created and no date is inserted (§19 D-2, `AMR-022`) |
| Whether both payment routes should print | **Resolved.** Both print; the vendor selects by hand. Deliberate design, not a defect (§19 D-8, `TP-19`) |
| Whether the sole-vendor plural wording should be corrected | **Resolved.** Preserved exactly; no number agreement is added (§19 D-1, `AMR-002`) |
| Whether F060 should state the amount from F055 | **Resolved.** No — F060 has no amount slot and the link is sequential, not data-level (§22) |
| Whether F060 should use the shared `i-yf` sign-off | **Resolved for this specification.** F060 has its own `Thank You,`; that is what is migrated. Whether the firm would prefer the shared block is a product question, not an implementation gap (§17, `DL-032`) |

The structural pattern that produced open items in F050 and F055 — a repeatable canonical field meeting a single
legacy slot — occurs here only for the sender address, and `TA-10` already settles it.
