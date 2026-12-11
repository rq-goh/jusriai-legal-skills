# Shared Fragments

Candidate reusable content, assessed conservatively. **The default is document-specific.** A fragment is
extracted only where the wording is identical *and* the sharing is intentional, or where it is a genuine shared
legacy component.

**Governing principle.** `AMR-002` makes client wording authoritative and per-document; `AMR-018` makes F010 and
F011 mutually exclusive workflows that may legitimately differ. Extraction creates a coupling: an edit to a
shared fragment silently changes every consumer. Where that coupling is not clearly wanted, **duplication is the
safer engineering choice**, and this file says so explicitly rather than quietly generalising.

**Classification**

| Class | Meaning |
|---|---|
| **A. SHARED** | Extract as one definition with multiple consumers |
| **B. KEEP DOCUMENT-SPECIFIC** | Do not extract. Wording stays owned by its document, even where it is currently identical |
| **C. RENDERING PRIMITIVE** | Not legal text at all — a formatting behaviour, defined in [`rendering-primitives.md`](../rendering/rendering-primitives.md) |

**Evidence method.** Every "identical" claim below was verified by extracting the tag-stripped body text of the
canonical DOCX files and comparing the clause strings directly, not by reading the specifications.

---

## A. SHARED — extract

Two fragments qualify.

### FRAG-001 — Corporate execution wording

| | |
|---|---|
| **Name** | Corporate signatory block sentence |
| **Used by** | F010 (vendor block, purchaser block), F011 (vendor block, purchaser block) — **four occurrences, two per document** |
| **Source** | `f010.docx` and `f011.docx`, execution and acceptance-copy signature tables |
| **Exact purpose** | The `company` branch of the execution block: the sentence naming an authorised signatory who executes on the company's behalf |
| **Text** | `SIGNED By ______________________ who is duly authorized to enter into this agreement on behalf of ` followed by the party name |
| **Canonical fields** | `vendors[].party_type` / `purchasers[].party_type` (branch selector); `vendors[].name` / `purchasers[].name` (the company name) |
| **Conditions** | Rendered when `party_type = company`; the `individual` branch prints `Name:` instead |
| **Repeat behaviour** | Once per party, inside the party repeat |
| **Rendering** | Party name uppercase (`LIKE THIS`). The `______` is a manual signatory blank (REN-013). Preceded in both documents by a bare `Name:` cell (§B-06) |
| **Extract?** | **Yes** |

**Why this one qualifies.** It is reused **within a single document** — twice in F010 and twice in F011 — so
extraction pays off even before considering cross-document sharing. Verified byte-identical at all four sites.
And `TP-17` explicitly approved it as fixed wording: *"Keep the current wording, as it has been approved by the
conveyancing law firm."* That is an instruction to treat it as a stable approved block, which is exactly what a
shared fragment is.

**Constraint.** The fragment covers the sentence only. The surrounding signature-table structure is **not**
shared — F010's purchaser block labels the identification line `NRIC / Passport No` while its vendor block and
both F011 blocks use `NRIC / Passport No:` with a colon. That divergence is preserved (§B-06).

### FRAG-002 — Correspondence sign-off block (`i-yf`)

| | |
|---|---|
| **Name** | "Yours faithfully" sign-off with enclosure and copy lines |
| **Used by** | **No document in the migration scope.** Zero current consumers |
| **Source** | `legacy/shared-components/i-yf/docx/i-yf.docx` — a genuine shared legacy component |
| **Exact purpose** | The standard closing block for outgoing correspondence: valediction, signing lawyer, an `enc` marker when enclosures exist, and a `cc.` line |
| **Canonical fields** | None in the current schema. Its `AuthorType`, `ENCL2` and `CC` fields belong to a future correspondence layer, not to the matter model |
| **Conditions** | `ANSWERED(ENCL2)` and `ENCL2 ≠ "No"` for the enclosure marker; `ANSWERED(CC)` for the copy line |
| **Repeat behaviour** | None |
| **Rendering** | Blank-line spacing between valediction and signature is load-bearing — it is the signing gap |
| **Extract?** | **Yes, as a reserved shared component — but do not wire it into any of the five documents** |

**Why it is listed.** It is the one artefact in `legacy/` that was *designed* to be shared: a standalone
component with its own register entry, intended for insertion into correspondence templates. Recording it keeps
that intent visible.

**Why it is not used.** No document inserts it — verified: `«INSERT»` appears in `f010.docx` only, and its target
is `i-hd`. F060, the only letter in scope, has its own `Thank You,` sign-off. Whether F060 *should* use `i-yf` is
a product question (`DL-032`), not an implementation gap, and changing it would alter client wording.

**Redaction.** `i-yf.cmp` embeds staff names and direct-dial numbers for the originating firm and a third-party
firm. **None of that may reach a migrated artefact.** Only the sign-off structure is reusable; the personnel
lookup is firm reference data.

---

## B. KEEP DOCUMENT-SPECIFIC — do not extract

### B-01 — The five byte-identical F010 / F011 clauses

**Verified identical** in the canonical DOCX bodies:

| Clause | F010 | F011 |
|---|---|---|
| Conditions of Sale 1999 incorporated | C-02 | C-02 |
| Title free from encumbrances | C-03 | C-03 |
| Stamp duty borne by each party | C-18 | C-21 |
| Withholding-tax deduction for a non-resident vendor (15%) | C-19 | C-22 |
| Purchaser's acceptance sentence | A-03 | A-03 |

| | |
|---|---|
| **Canonical fields** | None for the first four — they are pure clause text. The acceptance sentence uses `purchasers.names_joined`, `purchasers[].address`, `purchasers.is_plural` |
| **Conditions** | All unconditional in both documents |
| **Repeat behaviour** | None |
| **Extract?** | **No** |

**Why not, despite being identical.** Three reasons, in order of weight:

1. **The documents are mutually exclusive and may legitimately diverge** (`AMR-018`). They already do, on the
   neighbouring clauses: F010's non-merger clause says "the Transfer of the Property", F011's says "the Deed of
   Assignment"; F010's delivery timing is "at least 14 days before completion", F011's is "on completion";
   F010's withholding refund is "without any deduction", F011's is "taking into account". Identical-today
   clauses sit **between** clauses that already differ.
2. **Extraction creates a silent coupling that `AMR-002` warns against.** If the client amends F011's stamp-duty
   clause, a shared fragment either changes F010 too — a wording change nobody approved — or must be un-shared
   under time pressure.
3. **The benefit is small.** Two consumers that never appear in the same output. There is no rendering advantage
   and no risk of drift *within* a document.

**What is recorded instead.** These five are flagged here as **verified-identical**. If a future change is meant
to apply to both, it must be made in both specs deliberately. Harmonising them silently — in either direction —
is prohibited.

### B-02 — Requisition clause and its sub-items

Superficially parallel (F010-C-06 with six sub-items; F011-C-07 with six sub-items) but **materially different**:
F011's sub-item 5 adds "and which has not been incorporated in the current development", and its fourth
sub-item is shorter and differently scoped. **Not extracted.** Do not merge on the strength of the shared
"PROVIDED ALWAYS" lead-in.

### B-03 — GST clause in the Option documents

Both documents carry a GST schedule with literal `(a)`/`(b)` lines and an auto-numbered `(c)`, but the
**structures differ**: F010 gates the sale-price sentence and the GST block together (the defect corrected by
`AMR-023`), while F011 leaves the price unconditional and gates only the GST schedule. **Not extracted** — the
control-flow shapes are not the same thing.

### B-04 — Completion-account row labels

Every row label in F050 and F055 stays with its document. Verified differences on the same concept:

| Concept | F050 | F055 |
|---|---|---|
| Deposit | `Deposit Paid (Option Fee + Amount paid on exercise of Option)` | `Deposit (Option fee + fee paid on exercise of option)` *(corrected, `AMR-007`)* |
| Tenancy deposit | `Transfer of Tenancy Deposit` | `Transfer of Rental Deposit to Purchaser` |
| Maintenance | `Apportionment of Maintenance Fees (including Sinking Fund)` | `Apportionment of Maintenance Charges (including Sinking Fund)` |
| GST | `ADD GST payable on Commercial Property$` *(stray `$` preserved)* | `ADD GST payable on Sale of Commercial Property` |

**Not extracted.** These are the clearest case in the set: same concept, four different strings, each
authoritative for its document (`AMR-017`).

### B-05 — Acceptance-copy block as a whole

The core acceptance sentence is identical (§B-01), but the surrounding block is not: F011 ends the cheque
sentence with a full stop where F010 does not, and the two documents use different underscore-run lengths on the
solicitor line. **Not extracted** — extracting the sentence alone while duplicating its neighbours would
fragment the block for negligible gain.

### B-06 — Signature-table structure

F010 and F011 use the same cell sequence (witness signature, party signature, `Name:`, branch, identification
label), but the identification label differs: F010's purchaser block omits the colon. F060's signature block is
different again — no ruled line, no labels, no witness. **Not extracted** as text; the *shape* is a rendering
primitive (REN-020). Only the corporate sentence inside it is shared (FRAG-001).

### B-07 — Property definition and subject headings

`(hereinafter called "the Property")` appears cleanly in F011-S-07; in F010 the equivalent is entangled with the
excluded test scaffolding (`AMR-001`). The acceptance-copy heading `PuRCHASE OF Property AT :` — mixed
capitalisation and all — appears in both, but so does the whole acceptance block (§B-05). **Not extracted.**

### B-08 — F060 authority wording

Unique to F060; no other document instructs a payee. **Not extracted** — no second consumer exists.

---

## C. RENDERING PRIMITIVES — not legal fragments

These recur across documents but carry no legal wording. They are defined in
[`rendering-primitives.md`](../rendering/rendering-primitives.md) and are listed here so they are not mistaken
for shared clauses.

| Candidate | Why it is not a fragment | Primitive |
|---|---|---|
| Party recital line — `«PurName» («PurIDType» No. «PurID»)` | Identical in F010-S-04 and F011-S-03, but it is a party-identification **format**, not clause text | REN-018 |
| Number agreement — I/We, me/us, my/our, Purchaser/Purchasers | A grammatical transformation driven by a derived flag, not a clause. F060 has none at all and that absence is preserved | REN-016 |
| Joined party names — `A, B and C` | A string-join behaviour (CALC-024), not wording | REN-015 |
| Money as words then figures | A dual-rendering convention applied to every money field | REN-001 to REN-004 |
| Date rendering, prose and long form | Formatting of a stored date | REN-006, REN-007 |
| Manual writing blanks — underscore runs | Layout, not text | REN-012, REN-013 |
| Address rendering, inline and flattened | `VENADDCOMP` is a string transformation (CALC-025) | REN-021 to REN-023 |
| `LESS` / `ADD` section markers | Two-character layout markers in the account tables | REN-030 |
| Uppercase party and property names | The legacy `LIKE THIS` format | REN-014 |

---

## D. Shared legacy components — disposition

| Component | Disposition |
|---|---|
| **`info`** | **Not a fragment.** Verified to contain **no legal clause wording at all** — pure labels and fields. It is the origin of the shared matter schema, already absorbed into `matter-schema.md`. Its printed label/value summary sheet is a separate future deliverable, not a fragment |
| **`i-hd`** | **Nothing to share.** Its DOCX body is empty — one empty paragraph and section properties. The single `«INSERT "i-hd.docx"»` in F010 is a **no-op**, confirmed as the only `INSERT` in the entire canonical set. Its `Author`/`Secretary`/`CC`/`ENCL` fields belong to a future correspondence layer, and its hardcoded staff names and DIDs must be redacted |
| **`i-yf`** | **FRAG-002** — a genuine shared component with zero current consumers |

---

## E. Summary

| Class | Count | Items |
|---|---|---|
| **A. SHARED** | **2** | FRAG-001 corporate execution wording; FRAG-002 `i-yf` sign-off (reserved, unused) |
| **B. KEEP DOCUMENT-SPECIFIC** | **8** | B-01 (five identical clauses, treated as one decision), B-02 requisitions, B-03 GST clause, B-04 account row labels, B-05 acceptance block, B-06 signature structure, B-07 property definition and headings, B-08 F060 authority wording |
| **C. RENDERING PRIMITIVE** | **9** | Listed above; defined in `rendering-primitives.md` |

**One fragment is actually wired into the five documents** (FRAG-001). That is the honest result of applying the
conservative test, and it is the right outcome: the documents in this set are largely *not* built from shared
legal text. They are separate instruments that happen to describe overlapping facts — and the overlap lives in
the **matter schema** and the **calculation rules**, which is where sharing belongs.
