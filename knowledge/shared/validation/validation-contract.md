# Validation Contract

Documentation for [`validation.rules.json`](validation.rules.json) — the machine-readable form of
[`validation-rules.md`](validation-rules.md).

**Registry version:** `1.0.0`. **Rules:** 32 (20 shared, 12 document-specific). **Operators:** 10.

---

## 1. Purpose

`validation-rules.md` is the authoritative prose. `validation.rules.json` is its executable-by-construction
form: **authoritative for future runtime implementation**, so that a validation runner in any language can be
built from the registry alone, without re-reading the prose and without re-deciding anything.

It answers exactly one question, the same one the prose does: *may this document be generated from the current
matter data?* It does not decide which document to produce, and it never supplies a missing value.

**Where the two disagree, `validation-rules.md` wins.** `evals/validation/check-validation-consistency.ps1`
enforces the correspondence mechanically — 30 checks, zero tolerance.

### What the registry deliberately is not

- **Not an expression language.** Every condition is a typed node drawn from a closed 10-operator set. There is
  no arithmetic beyond one summation assertion, no string manipulation, no user-defined functions.
- **Not executable code.** No PowerShell, C#, Python or JavaScript appears anywhere in it, in any form,
  including as a string to be evaluated. A runner that calls `eval` on registry content is non-conforming.
- **Not a superset of the prose.** No rule, field or behaviour was invented. Every `id` traces to a heading in
  `validation-rules.md`; every `approved_rule_refs` entry was verified to exist in its source document.

---

## 2. Rule shape

Every rule carries these fifteen keys, all mandatory:

| Key | Meaning |
|---|---|
| `id` | `VAL-Snn` or `VAL-Dnn`, matching the prose heading |
| `name` | The rule's short name from the prose |
| `scope` | `SHARED` or `DOCUMENT_SPECIFIC` |
| `applies_to` | The documents it applies to. `SHARED` implies two or more; `DOCUMENT_SPECIFIC` implies exactly one |
| `phase` | The execution stage: `PRE_CALC`, `CALC_DEPENDENT`, `POST_CALC`, `ASSEMBLY_PRECHECK` or `ALL_PHASES` |
| `severity` | `blocking`, or `none` for the one inverted rule |
| `classification` | Exactly one coarse category; the counts reconcile to 32 (§8) |
| `enforcement` | The finer subdivision of `classification` |
| `trigger` | `{ description, gating_fields[], condition }` — when the rule is active |
| `assertions` | The typed checks. May be empty; see §8 |
| `field_dependencies` | **Documentation metadata only.** Canonical paths the rule's prose mentions. Never consulted at runtime — see §5 |
| `failure_category` | One of the engine §13 error-model categories, or `null` for the inverted rule |
| `user_message_purpose` | What a message must accomplish, taken from the prose |
| `source_refs` | Document-specification sections |
| `approved_rule_refs` | `AMR-`, `TA-`, `TP-`, `CALC-`, `DL-` identifiers |

Optional keys: `notes`, `declarative_gap` (§8), `source_order` (§4.2), `depends_on_calculations` and
`blocks_calculations` (§4.1), `prohibited_source_paths` (§5), `manual_blank_labels` (§5).

Rules are independent within a stage: every applicable rule is evaluated and every failure collected (§7).
Nothing in the runtime depends on the order they appear in.

---

## 3. Canonical paths

Every path in the registry is a **JSON serialization path** from `matter.schema.json`, never the conceptual
notation used in prose:

| Registry uses | Never |
|---|---|
| `vendors.entries[].name` | `vendors[].name` |
| `purchasers.entries` | `purchasers[]` |
| `cpf_refunds.entries[].amount` | `cpf_refunds[].amount` |
| `loan_redemptions.entries[].mortgagee_name` | `loan_redemptions[].mortgagee_name` |

See [`matter-schema-contract.md`](../schemas/matter-schema-contract.md) §5 for the full mapping. The
consistency checker resolves all 64 distinct referenced paths against the schema and fails on any that is not
addressable, so a typo cannot survive.

Two path forms address a repeat:

| Form | Meaning | Used by |
|---|---|---|
| `vendors.entries` | The array itself | `count_at_least` |
| `vendors.entries[].name` | A projection: that field across every entry | `all_exist`, `all_same` |

### The one non-matter namespace

`request.document` — the document being validated. Declared under `context_namespaces` in the registry, it is
**generation-request context and is never stored on the matter**. It is the only path outside
`matter.schema.json` that any rule may reference.

### Calculated values

There is no separate calculated-output namespace. Calculated values live on the canonical matter itself, in
properties annotated `x-role: derived` in `matter.schema.json`. `POST_CALC` rules reference those paths; a
`PRE_CALC` rule may not, unless it declares the dependency (§4.1) — a constraint the consistency checker
enforces by cross-referencing `x-role`.

---

## 4. Execution stages

| Stage | Engine step | Runs against | Rules |
|---|---|---|---|
| `PRE_CALC` | 4–6 | Canonical matter input only | 20 |
| `CALC_DEPENDENT` | 7 (interleaved) | Matter plus the specific calculations it declares | 2 |
| `POST_CALC` | 8 | Matter plus the completed calculation graph | 3 |
| `ASSEMBLY_PRECHECK` | 17 | The assembly model | 5 |
| `ALL_PHASES` | — | Not tied to one step | 2 |

**A `PRE_CALC` rule may not assert on an `x-role: derived` path** — the consistency checker enforces this
absolutely, with no exemption. A rule that needs a calculated operand belongs in `CALC_DEPENDENT` and must say
which calculation produces it.

**No stage is moved earlier to simplify a runner.** Running a check before its operands exist is vacuous;
omitting it would let an account that does not add up reach a client.

`ALL_PHASES` covers `validation-rules.md` §4 step 7, "Throughout": `VAL-S04` (answer freshness) and
`VAL-S20` (condition-grammar capability). Neither is a data assertion (§8).

### 4.1 The `CALC_DEPENDENT` stage

Two rules sit between "before calculation" and "after calculation", and neither position is correct:

| Rule | `depends_on_calculations` | `blocks_calculations` |
|---|---|---|
| `VAL-S08` deposit invariant | `CALC-006` — produces `deposit.amount_payable_on_exercise` | none; a failure blocks generation outright |
| `VAL-S15` `[B] >= [A]` guard | `CALC-009` `[A]`, `CALC-010` `[B]` | **`CALC-012`** |

`validation-rules.md` §4 places both at step 4 (Consistency), which is pre-calculation, but both assert over
`x-role: derived` values that do not exist yet. Running them there is vacuous.

**Deferring them to `POST_CALC` would also be wrong**, and specifically wrong for `VAL-S15`. `CALC-012`'s own
Preconditions row states that `[B] < [A]` blocks the calculation. By the time the whole graph has run,
`CALC-012` and the apportionment amounts downstream of it have already been computed from inputs the guard
exists to reject. A generic after-all-calculations stage destroys the guard's purpose.

So the model is a **dependency-driven schedule**, not a third fixed position:

1. ordinary prerequisite validation (`PRE_CALC`);
2. execute every calculation whose prerequisites are satisfied;
3. evaluate every `CALC_DEPENDENT` rule whose declared dependencies are now available;
4. on failure, block the calculations named in `blocks_calculations`, and everything downstream;
5. otherwise continue the graph, returning to 2;
6. `POST_CALC` reconciliation once the graph completes;
7. `ASSEMBLY_PRECHECK` at step 17.

**A deferred rule is not a passed rule.** Until its dependencies are available it is reported as *deferred*,
and it still blocks whatever it gates — the graph must not run past an unevaluated gate. The result object
carries `deferred` and `blocked_calculations` alongside `failures` for exactly this reason.

This is why the engine error model classifies `VAL-S15` as `CALCULATION_BLOCKED` rather than
`VALIDATION_FAILED`. **No calculation formula is restated in the registry** — only the dependency edges.

### 4.2 Source ordering is preserved separately

Each rule keeps `source_order`, its step number in `validation-rules.md` §4 (1 Selection … 7 Throughout), and
the registry keeps the `source_order_steps` map. **`source_order` is provenance, not execution order.** Rules
within a stage are independent: every applicable rule is evaluated and every failure collected. Nothing in the
runtime reads `source_order`.

### 4.3 The POST_CALC set is fixed

`VAL-S17`, `VAL-D07` and `VAL-D08`, exactly as `validation-rules.md` §4 step 5 and engine pipeline step 8
specify. The consistency checker asserts both directions: those three are `POST_CALC`, and nothing else is.
Fixture `f055-precalc-ignores-postcalc-values.json` proves the separation from the other side — a matter
carrying no calculated values passes `PRE_CALC` and `CALC_DEPENDENT`, and fails `POST_CALC`.

---

## 5. Required fields: three distinct things

The brief's three classes map onto three different mechanisms, and conflating any two of them produces the
wrong user experience.

### A. Structurally malformed canonical matter → JSON Schema

A date written `27/08/2026`, money written `"$1,000.00"`, a legacy field name, an unknown property, an object
where an array belongs. These never reach the validation layer: `matter.schema.json` rejects them, with the
Phase 1 fixtures in `evals/schema/invalid/` as evidence.

**The registry assumes structurally valid input.** No rule re-checks a type, a format or an enum membership
that the schema already enforces. `VAL-S10` is the apparent exception and is not one: it checks that occupancy
is in *this document's* option list, which is narrower than the schema's three-value enum and cannot be
expressed schema-side.

### B. Structurally valid but missing information → this registry

**The complete missing-input set for a generation request is:**

```
document_requirements[Fxxx] baseline that is absent
  +  paths named by conditional assertions that actually failed
  =  the complete missing-input set
```

Nothing else contributes. In particular **`field_dependencies` contributes nothing**.

#### Baseline: `document_requirements`

The registry carries a per-document baseline derived mechanically from each accepted specification's
required-fields table, so **the runtime never parses Markdown to discover what a document needs**:

| Document | Unconditional | Either-of groups | Explicitly not required | Manual blanks |
|---|---|---|---|---|
| F010 | 22 | 1 | 5 | — |
| F011 | 24 | 1 | 5 | — |
| F050 | 12 | — | 7 | — |
| F055 | 14 | — | 4 | — |
| F060 | 7 | — | 1 | 8 |

Each entry carries `path`, `role` (`input`, `input-or-derived` or `derived`), `used_by` and, where the spec
names one, `alternatives`. An `either_of` group holds the two sides of a bidirectional pair with the
`selected_by` marker that chooses between them — F010's and F011's `option.period_days` / `option.expiry_date`.

A baseline entry with role `derived` means **must be available**, not **ask the user**: `deposit.amount_payable_on_exercise`
is required by F010 but produced by `CALC-006`.

`not_required` records what each specification explicitly excludes, with the reason — F010 needs no
`vendors.entries[].id_type` because its signature block prints a literal label with a blank.

The consistency checker parses each specification's table and asserts **set equality** with the registry, that
no spec-conditional field has leaked into a baseline, that baseline and `not_required` are disjoint, and that
every `role` matches the schema's `x-role`.

#### Why `required_fields` was renamed

The rule-level property is now **`field_dependencies`**, and it is formally **non-executable documentation
metadata**. The runner does not read it, and no implementation may use it to decide what to ask for.

It was a union of every path a rule's prose mentions, and several of those unions are not requirement sets:

| Rule | Lists | But |
|---|---|---|
| `VAL-S19` | `agent.commission_amount` | **F055 must never request it.** Its absence is valid and suppresses the deduction row; absent and zero are not equivalent |
| `VAL-S05` | `option.exercise_date`, `completion.period_weeks` | Upstream alternatives, not simultaneous requirements |
| `VAL-S09` | vendor and purchaser fields | Different subsets per document |
| `VAL-S12`, `VAL-S13` | gate plus branch fields | Only required when the gate is true, and `VAL-S13`'s set differs by document |
| `VAL-D04` | CPF and loan fields | Only those for the selected redemption types |

Requiredness comes from the baseline and from **per-assertion `paths`**, which are precise by construction: an
assertion only reports paths when that specific assertion failed, under its own `when` guard. A regression test
asserts that a complete F010 matter reports nothing missing despite 52 documented field dependencies across the
registry, and that F055 never requests `agent.commission_amount`.

`gst.rate_percent` absent on a commercial property. `mcst.maintenance_fee_amount` absent when the MCST answer
is true. All four property-tax inputs absent from F050. These are `INPUT_MISSING` failures, reported together
(§7), each naming its canonical path.

### C. Intentional manual output blank → neither

**F060's payment and banking blanks are correct output, not missing input.** Bank name, account holder, account
number, cheque payee, collecting person, letter date, route selection and signatures are all expected to be
blank on a generated F060.

Three mechanisms keep this true, and all three are verified:

1. **Nothing in `matter.schema.json` can hold them.** There is no canonical field for a bank account number, so
   no rule can require one.
2. **`VAL-D10` declares them explicitly**, as `manual_blank_labels` — deliberately *labels*, not paths, because
   they have no canonical path. It has `severity: none`, no assertions and `failure_category: null`. It is the
   only rule in the registry that can never fail.
3. **The consistency checker asserts no label appears in any rule's `field_dependencies`**, in any document.

`VAL-D11` separately prohibits *populating* these positions from canonical data
(`prohibited_source_paths`) — a different rule with a different failure category. `prohibited_source_paths` is
never `field_dependencies`, and the checker asserts no rule both requires and prohibits the same path.

---

## 6. The error contract

Every failure is capable of answering "what should the Skill ask the user next?". A bare `VAL-D05 failed` is
non-conforming.

```json
{
  "validation_id": "VAL-S12",
  "assertion_id":  "VAL-S12.a1",
  "category":      "INPUT_MISSING",
  "document":      "F050",
  "phase":         "PRE_CALC",
  "paths":         ["mcst.maintenance_fee_amount"],
  "message":       "The maintenance fee amount is required for the completion account.",
  "gated_rule":    null,
  "source": {
    "rule":               "VAL-S12",
    "source_refs":        ["F050 §14, §21.6", "F055 §18, §25.8", "F010 §5", "F011 §5"],
    "approved_rule_refs": ["AMR-020"]
  }
}
```

| Field | Guarantee |
|---|---|
| `validation_id` | Always present, except on a registry error where it is `null` |
| `assertion_id` | The specific assertion, so two failures of one rule stay distinguishable |
| `category` | One of the seven engine §13 categories |
| `document` | The affected document |
| `paths` | **At least one canonical path.** This is what lets the Skill ask the right factual question |
| `message` | Written from the rule's `user_message_purpose`; states the fact needed, not the rule that failed |
| `gated_rule` | On an unresolved-gate failure, the rule whose applicability could not be determined |
| `source` | Trace back to the specification sections and approved rules |

**Messages never name a value the system could supply.** They name the fact required and, where the prose says
so, what must not be substituted — "7%, 9% and any legacy value are never substituted".

---

## 7. The result model

Language-neutral. Not coupled to PowerShell, and not coupled to any production language, which is not yet
chosen.

```json
{
  "valid":    false,
  "document": "F055",
  "phase":    "CALC_DEPENDENT",
  "failures": [ { "validation_id": "…", "category": "…", "paths": ["…"], "message": "…" } ],
  "deferred": [ { "validation_id": "VAL-S15", "awaiting": ["CALC-010"], "blocks_calculations": ["CALC-012"] } ],
  "blocked_calculations": ["CALC-012"]
}
```

- `valid` is `true` if and only if `failures` is empty.
- `document` and `phase` are the inputs the result was produced for. **A result is only meaningful for one
  document in one stage**; there is no combined result.
- `failures` is ordered but its order carries no meaning. Consumers must not depend on it.
- `deferred` lists `CALC_DEPENDENT` rules whose declared calculations are not yet available. **Deferred is
  neither passed nor failed.**
- `blocked_calculations` is the union of what failed *and* deferred rules gate. The calculation graph must not
  run past any of them.

The missing-input query is a separate call returning its own shape, because a missing input is a question to
ask rather than a rule that failed:

```json
{
  "document": "F050",
  "phase":    "PRE_CALC",
  "complete": false,
  "missing": [
    { "path": "property.annual_value", "role": "input", "origin": "baseline",    "validation_id": null,      "message": "…" },
    { "path": "gst.rate_percent",      "role": "input", "origin": "conditional", "validation_id": "VAL-S11", "message": "…" }
  ]
}
```

`origin` distinguishes the two sources of §5. Both are returned together, in one call.

### List-all-missing

**Every applicable failure for the phase is returned in one result.** Never one at a time; never stop at the
first. This is `VAL-S03`, and it is the reason the model is a list rather than a single error.

Three qualifications, all proven by fixture:

1. **Gating conditions are evaluated first.** Each rule declares `trigger.gating_fields`. Those are checked
   before the rule's own assertions.
2. **An inactive branch never contributes.** If a gate resolves false, the rule contributes nothing —
   `f050-no-mcst.json` passes with no maintenance fields present, because `mcst.subject_to_mcst: false` is a
   real answer that closes the branch. `false` and absent are not the same thing.
3. **An unresolved gate is reported as such, once.** If a gating field is itself unanswered, requiredness cannot
   be determined. The result is a single `CONDITION_UNRESOLVED` failure naming the gate and, in `gated_rule`,
   the rule it gates — **not** a cascade of missing-field errors from a branch that might not even apply.
   `f010-unresolved-occupancy-gate.json` proves this: occupancy absent yields one gate failure and zero tenancy
   failures.

The rule that owns unresolved-gate reporting is `VAL-S02`. **A conforming runner finds it by its declared
`enforcement: "evaluation_order"`, never by hard-coding the ID.**

---

## 8. Classification: all 32 rules accounted for

Every rule carries exactly one coarse `classification`. The counts are produced mechanically by the
consistency checker and reconcile to the full rule total:

| Classification | Count | Rules |
|---|---|---|
| `FULL_DATA_ASSERTION` | 16 | S01, S05, S06, S07, S08, S09, S10, S11, S12, S13, S14, S15, S19, D01, D03, D04 |
| `PARTIAL_DATA_ASSERTION` | 3 | S17, D07, D08 |
| `ASSEMBLY_PRECHECK` | 5 | S18, D02, D09, D11, D12 |
| `ENGINE_INVARIANT` | 4 | S16, S20, D05, D06 |
| `EVALUATION_ORDER` | 1 | S02 |
| `AGGREGATE_REPORTING` | 1 | S03 |
| `OPERATING_DISCIPLINE` | 1 | S04 |
| `STANDING_EXCLUSION` | 1 | D10 |
| **Total** | **32** | |

Derived from the same data:

- **19 rules assert something** — 16 fully, 3 partially.
- **13 rules carry no assertion at all.** Twelve of those (S02, S03, S04, S16, S18, S20, D02, D05, D06, D09,
  D11, D12) each carry a `declarative_gap`; the thirteenth is `VAL-D10`, the standing exclusion, which is not a
  gap because it is inverted and can never fail.

`classification` is the coarse view; the finer `enforcement` field subdivides it — `ENGINE_INVARIANT` covers
`structural_invariant` (S16), `engine_capability` (S20), `engine_invariant` (D05) and `provenance_check` (D06).
Both are checked: a rule classified `FULL_DATA_ASSERTION` with no assertions fails the checker, as does a
non-asserting classification that carries assertions.

### Why 13 rules assert nothing

`validation-rules.md` is not solely a set of input checks. Those rules constrain engine behaviour, session
discipline or document output rather than matter data.

**Every such rule is still in the registry**, with full metadata, an `enforcement` kind naming what sort of
thing it is, and a `declarative_gap` stating in prose exactly what is not asserted and where it is enforced
instead. None is silently dropped, and none is given special-case code.

| `enforcement` | Rules | Why not a data assertion |
|---|---|---|
| `evaluation_order` | `VAL-S02` | An ordering property. Realised by the runner via `trigger.gating_fields` on every rule — registry-driven, not hard-coded |
| `aggregate_reporting` | `VAL-S03` | A reporting property. The concrete field sets now come from `document_requirements` (baseline) and from failed assertions (conditional) — see §5 |
| `operating_discipline` | `VAL-S04` | Answer freshness is a session and provenance property. A matter document carries no evidence of when its values arrived |
| `structural_invariant` | `VAL-S16` | The canonical model holds exactly one `apportionments.start_date`. "Every line uses one value" cannot fail |
| `engine_capability` | `VAL-S20` | A capability requirement on the document-condition evaluator (`=`, `!=`, `<`, `>`, `ANSWERED`, `AND`, `OR`, chained `ELSE IF`), not a check on data |
| `engine_invariant` | `VAL-D05` | CPF and loan coexistence is already guaranteed by the `enum_set`. No matter document can violate it |
| `provenance_check` | `VAL-D06` | Distinguishing a supplied figure from a computed one needs `TA-1` per-value provenance, which the canonical JSON does not carry |
| `assembly_precheck` | `VAL-S18`, `VAL-D02`, `VAL-D09`, `VAL-D11`, `VAL-D12` | Output-scope exclusions and prohibitions. They constrain the assembly model, which has no canonical-matter counterpart. Enforced as engine §12 |
| `standing_exclusion` | `VAL-D10` | Inverted: it removes fields from consideration and can never fail |
| `data_assertion_partial` | `VAL-S17`, `VAL-D07`, `VAL-D08` | Partly asserted; see below |

### The three partial rules

- **`VAL-S17`** — the totals the tie-out compares against are asserted present. The tie-out itself is a
  summation over the assembled document's printed rows; restating it here would re-implement `CALC-019` to
  `CALC-022` in a second language.
- **`VAL-D07`** — both amount relationships are asserted, on both branches. "The release appears exactly once"
  is a count over document rows.
- **`VAL-D08`** — the figure is asserted present. Both printed occurrences resolve from one canonical path so
  they cannot diverge in value; what remains is that both are rendered in the standard money format.

**This inventory is the honest boundary of Phase 2, not a backlog of shortcuts.** Each gap names the mechanism
that does enforce it. The consistency checker requires every non-asserting rule to carry a `declarative_gap`,
so a rule cannot become silently inert.

---

## 9. Operators

Ten, closed. **Every one is required by a current accepted rule, and every one is used** — the consistency
checker fails on an operator that is declared but unused, as well as on one used but not declared.

| Operator | Shape | Required by |
|---|---|---|
| `exists` | `path` | 15 rules |
| `equals` | `path` + exactly one of `value` / `other_path` | `VAL-S01`, `S06`, `S11`, `S12`, `S13`, `S17`, `D07` |
| `in` | `path` + `values[]` | `VAL-S09`, `S10`, `S12`, `S13`, `S19` |
| `contains` | `path` + `value` | `VAL-D03`, `D04` — the `redemption.types` enum_set only |
| `count_at_least` | `path` + `value` | `VAL-S09`, `D04` |
| `all_exist` | repeat projection | `VAL-S09`, `D03`, `D04` |
| `all_same` | repeat projection | `VAL-D03` |
| `greater_than_or_equal` | `path` + `other_path` / `value` | `VAL-S07`, `S15` |
| `equals_sum` | `path` + `of[]` | `VAL-S08` |
| `and` | `conditions[]`, two or more | `VAL-S07`, `S10`, `S19` |

Deliberately absent, because no accepted rule needs them: `not_exists`, `not_equals`, `not_in`,
`greater_than`, `less_than`, `less_than_or_equal`, `or`, `not`. Branching that would otherwise need `or` is
expressed by giving each assertion its own `when` guard, which also produces a better failure message — the
message can name the branch that failed.

**Adding an operator requires a rule that needs it.** An operator added speculatively will fail the
declared-but-unused check.

### Semantics

| Operator | Edge-case behaviour |
|---|---|
| `exists` | Absent and JSON `null` are both "does not exist". `false` and `0` **do** exist |
| `equals` | Booleans compare as booleans; a string never equals a number |
| `count_at_least` | An absent array counts as zero |
| `all_exist` | Vacuously true on an absent or empty array. Pair with `count_at_least` where a minimum is also required — `VAL-D04` does exactly this |
| `all_same` | Vacuously true for fewer than two present values. Absent values are skipped, not treated as a distinct value |
| `greater_than_or_equal` | ISO `YYYY-MM-DD` dates compare correctly as ordinal strings. Numbers compare as decimals |
| `equals_sum` | Compared at two decimal places, half-up, per `TA-3`. It **asserts**; it never stores a computed value |

### `when` versus `trigger`

Both gate an evaluation, and the difference is not cosmetic:

- **`trigger.condition`** decides whether the *rule* applies to this matter. A false trigger means the rule
  contributes nothing at all.
- **`when`** decides whether a *single assertion within an active rule* applies. It is how one rule carries two
  document-scoped field sets — `VAL-S13`'s six assertions split three ways by `request.document`, so an Option
  document is never asked for rent figures and an account is never asked for tenant identity.

---

## 10. Document scope

`applies_to` is explicit on every rule. The consistency checker asserts every entry is one of `F010`, `F011`,
`F050`, `F055`, `F060`; that a `DOCUMENT_SPECIFIC` rule names exactly one document; and that a `SHARED` rule
names at least two.

**Scope is enforced at evaluation, not by convention.** `f055-different-mortgagees.json` run as F050 produces
no `VAL-D03` failure — asserted as a behavioural proof, because a document-capability limit that leaked across
documents would block valid generation.

### F010/F011 mutual exclusion

Represented on `VAL-S01` exactly as `AMR-018` states, and nowhere else:

| `request.document` | Required `matter.workflow` |
|---|---|
| `F010` | `option_completed` |
| `F011` | `option_under_development` |

Two assertions, each `when`-guarded on `request.document`. The consistency checker asserts this structure
specifically.

**No automatic document selection is inferred from this.** The registry validates a document that has already
been requested; it never chooses one. That `matter.workflow` would be sufficient to pick between F010 and F011
is true and deliberately unused — document selection is engine §10, outside this layer.

---

## 11. Fixtures and the reference harness

```
evals/validation/valid/     26 fixtures, each expected to produce no failures
evals/validation/invalid/   22 fixtures, each expected to fail for named rules
evals/validation/*.meta.json   sidecars: name, fixture, document, phase, expected,
                               expected_rules, available_calculations, purpose
```

`available_calculations` is **synthetic calculated state** for `CALC_DEPENDENT` fixtures: the list of CALC IDs
whose outputs are treated as present. It exists so the schedule can be tested without implementing a single
formula, which Phase 2 does not do.

**Fixture `.json` files are pure canonical matter JSON**, following the Phase 1 convention: no test-only
properties, so the schema validator can also be pointed at them. Metadata lives in the paired
`<fixture>.meta.json` sidecar. When enumerating fixtures, match `*.json` and exclude `*.meta.json`.

An invalid fixture's sidecar names the exact VAL IDs that must fire, and the harness compares the fired set for
**equality**. A fixture that fails for the right reason plus a spurious extra reason fails the suite.

### The harness boundary

`run-validation-fixtures.ps1` and `validation-runner.ps1` are a **local reference test harness**. PowerShell is
not the chosen production implementation language and no production decision follows from them. Their purpose
is to demonstrate that the registry's semantics are complete and unambiguous enough to execute.

The runner is constrained to match what a conforming implementation must do:

| Must | Must not |
|---|---|
| Evaluate only the declared operator set | Execute arbitrary strings, or use `Invoke-Expression` |
| Return the §7 result shape | Hard-code any individual VAL ID |
| List all applicable failures for a phase | Hold validation logic outside the registry |
| Fail closed on an unknown operator, an unaddressable path or a malformed rule | Treat an unrecognised condition as false |

Behaviour that varies by rule is selected by **declared registry fields** — `enforcement`, `phase`, `severity`
— never by rule identity. The single place a specific rule is needed at runtime, the owner of unresolved-gate
reporting, is found by `enforcement: "evaluation_order"`.

### Failing closed, proven

Seven negative controls corrupt a **copy** of the registry (written to the temp directory, never the
repository) and require rejection: unknown operator, unaddressable path, malformed rule, duplicated validation
ID, unknown phase, unknown document scope, and an evaluation-time unaddressable path. Each must be rejected
*for the right reason* — the control asserts on the error text, so a rejection by accident does not pass.

**An unaddressable path is a registry error, not a missing field.** The runner distinguishes them using
`matter.schema.json`: a path that exists in the schema but has no value is "unanswered"; a path that does not
exist in the schema at all is a defect in the registry and fails closed. This is what makes "malformed or
unknown validation path fails safely" a real guarantee rather than a silent pass.

---

## 12. Changing the registry

| Change | Requires |
|---|---|
| New validation rule | A new rule in `validation-rules.md` first. **The registry never leads the prose** |
| Changed assertion | Re-verify against the prose; the consistency checker will not catch a faithful-looking but wrong assertion |
| New operator | An accepted rule that needs it, or the declared-but-unused check fails |
| Moving a rule between stages | An amendment to `validation-rules.md` §4 and engine §1. The POST_CALC set is asserted in both directions |
| Changed baseline requirement | An amendment to the document specification's required-fields table first. The checker compares by set equality and will fail otherwise |
| New calculation dependency | Declare `depends_on_calculations` and move the rule to `CALC_DEPENDENT`; a dependency on any other stage fails the checker |
| New document | Add to `document_scopes` **and** `document_requirements`; every existing rule's `applies_to` must be reconsidered explicitly, not defaulted |

Run both scripts after any change. Both must report zero failures:

```
evals/validation/check-validation-consistency.ps1     30 checks
evals/validation/run-validation-fixtures.ps1          83 checks
```

**The registry never leads its sources.** `validation-rules.md` owns the rules; the five document
specifications own the baselines; `calculation-rules.md` owns the calculations. This file records how they are
encoded, not what they say.
