# Canonical Matter Schema Contract

Documentation for [`matter.schema.json`](matter.schema.json) — the machine-readable form of
[`matter-schema.md`](matter-schema.md).

**Draft:** JSON Schema **2020-12**.
**Contract version:** `1.0.0`.

---

## 1. Purpose

`matter-schema.md` is the authoritative human-readable definition. `matter.schema.json` is its **structural
contract**: a machine-checkable statement of what a canonical matter *can* contain, so that malformed or legacy
data cannot silently enter the model.

| The JSON Schema answers | It does not answer |
|---|---|
| Is this a well-formed canonical matter? | Is this matter sufficient to generate F050? |
| Is `property.occupancy` one of the three approved values? | Is `no_top` permitted for *this* workflow? |
| Is `sale.price_amount` a number? | Is it required for the requested document? |
| Is a `vendors` entry structurally complete? | Do the parties satisfy `VAL-S09`? |

The second column belongs to [`validation-rules.md`](../validation/validation-rules.md).

**Where the two disagree, `matter-schema.md` wins.** The JSON file is generated understanding, not a second
source of truth. A mechanical consistency checker (`evals/schema/check-schema-consistency.ps1`) enforces this.

---

## 2. Canonical JSON structure

Twenty top-level groups plus `schema_version`:

```
schema_version   matter        property      vendors       purchasers
solicitors       sale          option        deposit       completion
gst              tenancy       mcst          redemption    cpf_refunds
loan_redemptions agent         stakeholder_monies          apportionments
completion_account             document_specific
```

Nine reusable `$defs`: `money`, `percent`, `date`, `text`, `billing_period`, `id_type`, `party_type`,
`nationality_status`, `apportionment_line`.

---

## 3. Structural validation versus business validation

The division is deliberate and load-bearing.

| Encoded in JSON Schema | Left to `validation-rules.md` |
|---|---|
| Types | Document-specific requiredness |
| Enum option sets | Conditional requiredness (`VAL-S02`, `VAL-S11` to `VAL-S14`) |
| Array shape and item structure | Cross-field rules (`VAL-S07` date ordering, `VAL-S08` deposit invariant) |
| Unknown-property rejection | Calculation prerequisites |
| Structural requiredness of an array **entry** | Capability limits (`VAL-D03` single mortgagee) |
| Numeric ranges intrinsic to a type | Arithmetic reconciliation (`VAL-S17`) |

**The schema does not use `if`/`then`/`else`.** Encoding the five documents' conditional validation as nested
JSON Schema logic was considered and rejected: it would duplicate 32 validation rules in a second, less
expressive language, and the two would drift. The schema describes the *shape of the container*; the validation
layer decides whether its *contents* suffice for a requested document.

### Requiredness: what the schema does require

Only `schema_version` at root. **No top-level group is structurally required**, because a partially collected
matter is still a valid canonical matter — the Skill builds one incrementally, and the engine's `validate_only`
mode operates on it.

Array **entries** are different. An entry that exists must be well-formed:

| Array | Required in each entry |
|---|---|
| `vendors.entries` | `name`, `party_type` |
| `purchasers.entries` | `name`, `party_type`, `id_type`, `id_number` |
| `property.titles` | `certificate_type`, `volume`, `folio`, `lot_no` |
| `cpf_refunds.entries` | `vendor_ref`, `applies`, `amount` |
| `loan_redemptions.entries` | `facility_type`, `amount`, `mortgagee_name` |
| `loan_redemptions.entries[].borrowers` | `name` |

**Rationale.** Whether the *array* must exist is a business question (F050 and F055 enumerate no parties at all).
Whether an entry someone has created is *coherent* is structural. A vendor entry with no name is malformed, not
incomplete.

---

## 4. Input versus derived

Every property carries `x-role`:

| Value | Meaning | Count |
|---|---|---|
| `input` | Supplied by a user or an upstream system | most |
| `derived` | Produced by a calculation; read-only | 24 |
| `input-or-derived` | One side of a bidirectional pair — which side is governed by the matching `*_input_side` marker (`TA-4`) | 5 |

The five `input-or-derived` properties are `option.period_days`, `option.expiry_date`, `deposit.percentage`,
`deposit.total_amount` and `completion.scheduled_date`.

**No formula appears in the JSON Schema.** Derived properties carry an `x-rule-refs` pointer to their
`CALC-nnn`; the arithmetic lives only in `calculation-rules.md`.

---

## 5. Arrays and repeats

### The `entries` wrapper — a JSON encoding decision

`matter-schema.md` writes a collection and its derived siblings as `vendors[]`, `vendors.count`,
`vendors.names_joined`. That notation is unambiguous in prose but **not expressible in JSON**: a key cannot be
both an array and an object with sibling properties.

Two paths therefore exist for each wrapped collection, and they must not be confused:

- **Conceptual canonical path** — the notation used in `matter-schema.md`, the specifications and the
  calculation and validation rules. It names the *concept*: `vendors[]`.
- **JSON serialization path** — the actual key sequence in a canonical matter document, and the only form that
  appears in `matter.schema.json`, in fixtures, and on the wire: `vendors.entries[]`.

**Implementations consume the serialization path. Prose refers to the conceptual path.**

#### Wrapped collections — full mapping

| Conceptual canonical path | JSON serialization path | Wrapped? |
|---|---|---|
| `vendors[]` | `vendors.entries[]` | **yes** |
| `vendors[].<field>` | `vendors.entries[].<field>` | **yes** |
| `vendors.count` | `vendors.count` | no — sibling, unchanged |
| `vendors.is_plural` | `vendors.is_plural` | no — sibling, unchanged |
| `vendors.names_joined` | `vendors.names_joined` | no — sibling, unchanged |
| `vendors.addresses_joined` | `vendors.addresses_joined` | no — sibling, unchanged |
| `purchasers[]` | `purchasers.entries[]` | **yes** |
| `purchasers[].<field>` | `purchasers.entries[].<field>` | **yes** |
| `purchasers.count` | `purchasers.count` | no — sibling, unchanged |
| `purchasers.is_plural` | `purchasers.is_plural` | no — sibling, unchanged |
| `purchasers.names_joined` | `purchasers.names_joined` | no — sibling, unchanged |
| `cpf_refunds[]` | `cpf_refunds.entries[]` | **yes** |
| `cpf_refunds[].<field>` | `cpf_refunds.entries[].<field>` | **yes** |
| `cpf_refunds.total_amount` | `cpf_refunds.total_amount` | no — sibling, unchanged |
| `cpf_refunds.discharge.*` | `cpf_refunds.discharge.*` | no — sibling, unchanged |
| `loan_redemptions[]` | `loan_redemptions.entries[]` | **yes** |
| `loan_redemptions[].<field>` | `loan_redemptions.entries[].<field>` | **yes** |
| `loan_redemptions.total_amount` | `loan_redemptions.total_amount` | no — sibling, unchanged |

#### Unwrapped collections

No derived siblings, so no wrapper is needed and none is added. Conceptual and serialization paths are
identical:

| Conceptual canonical path | JSON serialization path |
|---|---|
| `property.titles[]` | `property.titles[]` |
| `loan_redemptions[].borrowers[]` | `loan_redemptions.entries[].borrowers[]` *(outer wrap only)* |
| `redemption.types[]` | `redemption.types[]` |

Note the third row of the wrapped table and the second row here: nesting composes. The outer collection's
wrapper applies; the inner bare array does not gain one.

#### Rules

1. **The generation engine reads `vendors.entries[]`.** It must not derive a path from the markdown notation,
   infer a wrapper, or accept `vendors[]` as a JSON key. Field references inside document specifications are
   written conceptually and are resolved to serialization paths through this table, not by string manipulation.
2. **`entries` is reserved.** No canonical business field may be named `entries`; the name means "the members of
   this collection" and nothing else.
3. **A wrapper is added only when a collection acquires a derived sibling.** Adding one to an existing bare
   array changes the serialization path and is therefore a MAJOR version change (§12).
4. **This is an encoding decision, not a model change.** Every scalar canonical name is preserved exactly; only
   the array itself gains a containing key. Each wrapped array carries `x-canonical-path` in the schema
   recording its conceptual form, and `check-schema-consistency.ps1` normalises between the two so coverage is
   verified against the conceptual notation while the schema enforces the serialization shape.

### Repeat inventory

| Array | Items | Note |
|---|---|---|
| `vendors.entries` | object | Render repeat |
| `purchasers.entries` | object | Render repeat |
| `property.titles` | object | Intake only; no document in scope consumes it |
| `cpf_refunds.entries` | object | **Aggregation-only** — only the total is printed |
| `loan_redemptions.entries` | object | **Aggregation-only** |
| `loan_redemptions.entries[].borrowers` | object | Nested; intake only |
| `redemption.types` | string | **Not a repeat** — an `enum_set` value list |

The render-repeat versus aggregation-only distinction is a generation concern
([engine §6.1](../../../docs/document-generation-engine.md)); the schema only guarantees the shape.

---

## 6. Null versus absent

**Prefer absent. Do not write `null` for an unanswered value.**

| State | Meaning | Encoding |
|---|---|---|
| **Absent** | Not answered, or not applicable | Property omitted |
| **Zero** | A real amount of nothing | `0` — **materially different from absent** |
| **`false`** | A real negative answer | `false` — **materially different from absent** |
| **Empty string** | Almost always a mistake | Avoid; use absence |
| **`null`** | Not used anywhere in this contract | No property permits it |

**No property in `matter.schema.json` accepts `null`.** If a future field genuinely needs a tri-state, it must
be added deliberately with `"type": ["string", "null"]` and documented here.

### Why the distinctions matter

They are load-bearing in the migrated logic, not stylistic:

- **`agent.commission_amount` absent → the F055 deduction row does not print. Zero → the row prints showing
  0.00.** The specifications state this explicitly: absent and zero are not equivalent.
- **`completion.vendor_solicitor_bills_amount`** behaves the same way.
- **`mcst.subject_to_mcst` absent** means "we have not asked yet" and blocks requiredness determination;
  **`false`** means "asked, and there is no MCST" and closes the gate cleanly.
- **`redemption.types` absent** differs from `[]`: the first is unanswered, the second is an explicit "neither".

---

## 7. Enums

**Twenty enum-typed properties**, every option set taken verbatim from `matter-schema.md` and mechanically
verified against it. No value is inferred from general knowledge.

| Property | Options |
|---|---|
| `matter.workflow` | `option_completed`, `option_under_development` |
| `property.use_type` | `residential`, `commercial` |
| `property.building_type` | `landed`, `flat` |
| `property.occupancy` | `vacant`, `tenanted`, `no_top` |
| `property.titles[].certificate_type` | `ct`, `ssct`, `sct` |
| `*_billing_period` ×3 | `monthly`, `quarterly`, `half_yearly`, `annual` |
| `*.party_type` ×2 | `individual`, `company` |
| `*.id_type` ×3 | `nric`, `fin`, `passport`, `rcb` |
| `*.nationality_status` ×2 | `singapore`, `non_singapore` |
| `option.period_input_side` | `period`, `expiry_date` |
| `deposit.input_side` | `percentage`, `amount` |
| `completion.period_input_side` | `period`, `date` |
| `redemption.types` *(enum_set)* | `cpf`, `loan` |
| `loan_redemptions.entries[].facility_type` | `housing_loan`, `overdraft` |

**`enum_set` encoding.** `redemption.types` is an array of enum strings with `uniqueItems: true`. Both values
may be present simultaneously — CPF and loan are **not** alternatives (`AMR-014`). Modelling this as a single
enum would silently reintroduce the exclusivity the migration removed.

**Document-scoped option sets are not encoded.** `property.occupancy` permits `no_top` structurally; that it is
valid only under `option_under_development` is `VAL-S10`'s job.

---

## 8. Dates

**ISO 8601 calendar date, `YYYY-MM-DD`.** Enforced by both `format: date` and an explicit `pattern`, since
`format` is annotation-only in some validators.

**Never store display wording** — not `"27th August 2026"`, not `"27/08/2026"`, not `"15 June 1990"`. Those are
rendering outputs (REN-006, REN-007), produced downstream from the stored date.

No time component, no timezone: these are calendar dates in Singapore conveyancing practice, and adding a time
would create false precision and timezone bugs.

---

## 9. Money

**Canonical money is a JSON number.** Never a formatted string: not `"$1,000.00"`, not `"1,000.00"`.

| Aspect | Rule |
|---|---|
| Type | `number` |
| Precision | Two decimal places at presentation boundaries, per **`TA-3`** — rounded once, half-up, where a value becomes a money field |
| Rounding | **This contract introduces no rounding rule.** `TA-3` and `calculation-rules.md` govern |
| Intermediates | Full precision; only the presentation boundary rounds |
| Implementation | **Use a decimal type internally, never binary floating point.** JSON has no decimal type, so the contract cannot enforce this — it is a binding requirement on implementations |
| Formatting | Downstream. Words-and-figures pairs, thousands separators and `$` placement are rendering primitives REN-001 to REN-004 |

`percent` is likewise a number, constrained `0 ≤ x ≤ 100`.

---

## 10. Legacy alias policy

**Legacy HotDocs names are never canonical JSON property names.** `PropPrice` is not a valid key; the canonical
path is `sale.price_amount`. This is mechanically enforced: the consistency checker fails if any property name
contains an uppercase character, and invalid fixture `01` proves a legacy key is rejected.

Legacy names appear **only** in the non-validating `x-legacy-fields` annotation — 68 aliases, every one verified
to appear in `matter-schema.md`'s mapping tables.

```json
"price_amount": { "$ref": "#/$defs/money", "x-role": "input", "x-legacy-fields": ["PropPrice"] }
```

This preserves provenance for traceability and for reading legacy `.anx` data, without letting the legacy
vocabulary into the model.

### Annotation keywords

| Keyword | Purpose |
|---|---|
| `x-role` | `input` / `derived` / `input-or-derived` |
| `x-legacy-fields` | Legacy HotDocs aliases |
| `x-documents` | Documents consuming the field |
| `x-rule-refs` | `AMR-`, `TA-`, `CALC-`, `VAL-` references |
| `x-repeatable` | Marks a repeat array |
| `x-canonical-path` | The `matter-schema.md` notation where JSON differs (§5) |
| `x-canonical-type` | `money`, `percent`, `date`, `text`, `enum_set` |
| `x-description-source` | Provenance of the whole file |

**Runtime correctness must not depend on any `x-` keyword.** They are documentation. A validator that ignores
them entirely still enforces the contract correctly.

---

## 11. `additionalProperties` and `document_specific`

**`additionalProperties: false` on every canonical object.** A misspelling, a legacy name or an invented field
is rejected rather than silently absorbed — the failure mode this contract exists to prevent.

### `document_specific`

Also closed. It defines **one** key:

```
document_specific.f011.developer_name
document_specific.f011.developer_agreement_date
document_specific.f011.property_tax_stakeholding_amount
```

**No `f010`, `f050`, `f055` or `f060` key exists**, because those documents define no document-specific fields —
established in their specifications and confirmed by `matter-schema.md` §20.2 ("F010 defines no business concept
absent from F011"). Adding empty placeholder objects would invent structure; omitting them and closing
`additionalProperties` is both stricter and more honest.

When a future document introduces a genuinely document-specific field, add its key deliberately, with a schema
version bump if the meaning of anything existing changes (§12).

**`document_specific` is not a dumping ground.** A field belongs there only when it is meaningful to exactly one
document and has no shared analogue.

---

## 12. Versioning

A single top-level `schema_version` string, semantic `MAJOR.MINOR.PATCH`. Current: **`1.0.0`**.

| Change | Version | Handling |
|---|---|---|
| **Additive optional field** | MINOR | Backward compatible. Older data validates unchanged |
| **New enum option** | MINOR | Older data validates; consumers must handle the new value |
| **Renamed field** | MAJOR | Old name retained in `x-legacy-fields` of the new one. Document the rename here |
| **Changed meaning of an existing field** | **MAJOR — always** | The most dangerous change: data looks valid and means something else. **Requires an explicit version change**, never a silent redefinition |
| **Retired field** | MAJOR | Remove from `properties`; record in a deprecations list here with the version that removed it |
| **Tightened constraint** | MAJOR if it invalidates previously valid data; MINOR otherwise | |

No migration framework is defined, and none should be invented before there is data to migrate. Consumers read
`schema_version` and refuse data whose MAJOR version they do not understand.

---

## 13. Validation status

The first seven checks below were recorded as verified during the schema-contract preparation. **Phase 9 Gate B** subsequently verified Draft 2020-12 processing with Ajv, as recorded in `PHASE9-SESSION-CHECKPOINT.txt` on **17 November 2026**.

| Check | Status |
|---|---|
| JSON well-formedness | **VERIFIED** — all 13 files parse |
| Field coverage against `matter-schema.md` | **VERIFIED** — 140 canonical paths, none missing, none unbased |
| Enum option sets | **VERIFIED** — all 20 match exactly |
| Array structure | **VERIFIED** — 6 object arrays, plus `redemption.types` as a string enum_set |
| No legacy name as a canonical property | **VERIFIED** |
| `x-legacy-fields` traceability | **VERIFIED** — 68 aliases, all documented |
| Fixture behaviour, subset keywords | **VERIFIED** — 4 valid accepted, 8 invalid rejected for the intended reason |
| **Draft 2020-12 validation with Ajv (Phase 9 Gate B)** | **PASSED, as recorded 17 November 2026** — meta-schema validation and schema compilation passed; all 4 valid fixtures were accepted, all 8 invalid fixtures rejected; 4 calendar-date controls passed |

**Verification environment recorded in the checkpoint:** Node.js 26.13.1, npm 11.20.0, Ajv 8.20.0 and `ajv-formats` 3.0.1. The checkpoint reports a successful compliant-validator run; this document update does **not** itself rerun the tests. Passing the listed checks is not proof that every possible Draft 2020-12 feature has been exercised.

`evals/schema/validate-fixtures.ps1` remains a **subset validator** implementing `type`, `enum`,
`required`, `additionalProperties`, `properties`, `items`, `$ref`, `pattern`, `minimum`, `maximum`,
`exclusiveMinimum` and `uniqueItems`. It must **not** be described as providing Draft 2020-12 validation. The separate Ajv Gate B verification is the evidence for that result.

**Before deployment into a new environment**, rerun the schema and fixtures using a compliant Draft 2020-12 validator and retain the results. Confirm that the schema compiles, all four valid fixtures pass, all eight invalid fixtures fail for their intended reasons, and calendar-date controls pass. This deployment check does not change the recorded Gate B status.

### Fixture layout

**Fixture `.json` files are pure canonical matter JSON.** They contain no test-only properties, so a compliant
validator can be pointed at them directly with **no preprocessing**:

```
ajv validate --spec=draft2020 -s matter.schema.json -d "evals/schema/valid/*.json"
ajv validate --spec=draft2020 -s matter.schema.json -d "evals/schema/invalid/*.json"   # every one must fail
```

Test metadata lives in a paired sidecar, never in the fixture body:

```
evals/schema/invalid/02-wrong-date-format.json        <- pure canonical matter JSON, validated
evals/schema/invalid/02-wrong-date-format.meta.json   <- test metadata, NOT validated
```

Sidecar shape:

| Key | Present on | Meaning |
|---|---|---|
| `name` | all | Human-readable fixture title |
| `fixture` | all | Filename of the fixture it describes; must match |
| `expected` | all | `valid` or `invalid`; must match the containing directory |
| `purpose` | all | What the fixture is for |
| `expected_failure` | invalid only | The specific structural reason the fixture must be rejected |
| `covers` | valid (optional) | Structures the fixture exercises |
| `data` | valid | Synthetic-data attestation |

**When enumerating fixtures, match `*.json` and exclude `*.meta.json`.** A tool that globs `*.json` naively
will try to validate the sidecars as matter documents; they will fail, correctly but uselessly.

Three guards in `validate-fixtures.ps1` keep this from regressing, each verified by negative control:

1. Any property beginning with `_`, at any depth in a fixture body, fails that fixture.
2. A fixture with no sidecar, or whose sidecar disagrees on `fixture` or `expected`, or whose invalid-fixture
   sidecar has no `expected_failure`, fails.
3. A `.meta.json` with no matching fixture fails as an orphan.
