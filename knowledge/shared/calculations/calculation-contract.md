# Calculation Contract

Documentation for [`calculation.rules.json`](calculation.rules.json) — the machine-readable form of
[`calculation-rules.md`](calculation-rules.md).

**Registry version:** `1.0.0`. **Calculations:** 25. **Algorithm families:** 17. **Steps:** 39.
**Graph:** 25 nodes, 27 edges, acyclic, maximum dependency depth 5.

---

## 1. Purpose

`calculation-rules.md` is the authoritative prose. `calculation.rules.json` is its executable-by-construction
form: **authoritative for future runtime implementation**, so a calculation engine in any language can be built
from the registry alone.

**Where the two disagree, `calculation-rules.md` wins.** `evals/calculations/check-calculation-consistency.ps1`
enforces the correspondence mechanically — 25 checks, zero tolerance.

### What the registry deliberately is not

- **Not an expression language.** Every step names one algorithm from a closed 17-family catalogue and supplies
  typed parameters. There are no formula strings.
- **Not executable code.** No PowerShell, C#, Python or JavaScript appears in it in any form. A checker asserts
  the file contains no `Invoke-Expression`, no `function`, no `=>`, no `lambda`, no `eval(`.
- **Not a superset of the prose.** No calculation was invented. Every `id` traces to a heading in
  `calculation-rules.md`; every `approved_rule_refs` entry was verified to exist.

---

## 2. Rule shape

| Key | Meaning |
|---|---|
| `id` | `CALC-nnn`, matching the prose heading |
| `name`, `category` | The rule's name and family |
| `applies_to` | Documents and `info`, from the prose "Applies to" row |
| `inputs`, `outputs` | Canonical serialization paths |
| `depends_on` | Producer calculations (§5) |
| `validation_dependencies` | VAL IDs that govern the same data |
| `missing_input_behaviour` | `block`, `block_line`, `zero` or `none` |
| `rounding`, `override` | From the prose rows of the same name |
| `steps` | The typed work (§3) |
| `source_refs`, `approved_rule_refs`, `notes` | Traceability |

Optional: `output_selector` (§6), `statement_sign` (§8), `gated_by_validation` (§7),
`forbidden_derivations` (§9).

---

## 3. Steps and algorithms

A rule is a list of **steps**. Each step names one algorithm, supplies parameters, declares its outputs as a
map from the algorithm's named results to canonical paths, and may carry a `when` gate and an `else_value`.

```json
{
  "id": "CALC-013.s1",
  "algorithm": "apportionment_amount",
  "params": { "monthly_amount": "tenancy.monthly_rent_amount", "whole_months": "…" },
  "outputs": { "value": "apportionments.rent.amount" },
  "when": { "path": "property.occupancy", "equals": "tenanted" },
  "else_value": 0,
  "rounding": "money_2dp_half_up",
  "overwrite_policy": "preserve_entered"
}
```

`when` is a single typed equality, not an expression. A gated-off line uses `else_value: 0`, which is where the
legacy template-side `«SET … TO 0»` went.

### The 17 families

| Family | Used by |
|---|---|
| `date_add_days` | CALC-001, CALC-003, CALC-009 |
| `date_diff_days` | CALC-002, CALC-004 |
| `date_add_months_minus_day` | CALC-010 |
| `percent_of` | CALC-005, CALC-008, CALC-011 |
| `ratio_percent` | CALC-007 |
| `divide_by_billing_period` | CALC-011 |
| `signed_sum` | CALC-006, CALC-007, CALC-019, CALC-021, CALC-022 |
| `collection_sum` | CALC-016, CALC-017 |
| `copy` | CALC-008, CALC-020 |
| `predicate_equals` | CALC-008 |
| `apportionment_decomposition` | CALC-012 |
| `apportionment_amount` | CALC-013, CALC-014, CALC-015 |
| `collection_count` | CALC-023 |
| `collection_count_at_least` | CALC-023 |
| `join_names` | CALC-024 |
| `flatten_lines` | CALC-025 |
| `no_derivation` | CALC-018 |

**Every family is required by at least one accepted rule, and every declared family is used** — the checker
fails on either violation. Where several rules share arithmetic they share one parameterised family:
`date_add_days` covers a day count (multiplier 1), a week count (multiplier 7) and a literal `+1 day`;
`percent_of` covers the deposit, GST and the annual-to-monthly property-tax step (`divide_by: 12`);
`signed_sum` covers every account total, with the signs declared per term.

**Signs are declared, never inferred.** F050's and F055's term lists are written out separately in full. The
checker cannot catch a sign copied between documents, so each was transcribed from its own section of
`calculation-rules.md` and each is asserted by a full-complexity fixture.

---

## 4. Calculation status and data availability

These are two different questions, and conflating them is the single easiest way to break the graph.

### CALCULATION STATUS — what happened to a rule

| Status | Meaning |
|---|---|
| `SUCCEEDED` | The rule ran and produced its outputs, or is a declared no-op |
| `SKIPPED_NOT_REQUIRED` | Every step's gate was closed. **The rule was not needed on this branch.** Not a failure |
| `DEFERRED` | A `CALC_DEPENDENT` validation gate has not been evaluated. Not passed, not failed |
| `BLOCKED` | A required input was unanswered, a dependency was unsatisfied, or a gate failed |
| `FAILED` | Reserved for a registry error; the engine returns a single fail-closed result rather than a per-rule status |

### DATA AVAILABILITY — how a value came to exist

| Availability | Meaning |
|---|---|
| `DERIVED_BY_CALCULATION` | A calculation in this run produced it |
| `AUTHORITATIVE_INPUT_PRESENT` | It was already present before any calculation ran, and the accepted input-side rules say the entered value stands |
| `MISSING` | Not present |

A value produced by an earlier calculation and then re-confirmed by a later one stays
`DERIVED_BY_CALCULATION`; being re-confirmed does not make it an input.

**These are language-neutral.** The reference harness reports both, but nothing about them is specific to it.

---

## 5. Dependency satisfaction

> **A declared producer dependency is satisfied when EITHER the producer calculation successfully produced the
> value, OR the output path already contains an authoritative entered value that the accepted input-side rules
> say must be preserved.**
>
> **"Producer skipped because its branch is inactive" is NOT the same as "dependency failed."**

This is not a convenience. Two accepted bidirectional pairs make the naive reading wrong:

### A. The deposit amount input path

```
PERCENTAGE INPUT                          AMOUNT INPUT
  sale.price_amount + deposit.percentage    entered deposit.total_amount
        ↓ CALC-005                                ↓ CALC-005 SKIPPED_NOT_REQUIRED
  deposit.total_amount                      deposit.total_amount  (authoritative)
        ↓ CALC-006                                ↓ CALC-006  ← must still run
  deposit.amount_payable_on_exercise        deposit.amount_payable_on_exercise
        ↓ CALC-007                                ↓ CALC-007
  representation, total preserved           deposit.percentage derived, total NOT overwritten
```

On the amount path `CALC-005` never runs. `CALC-006` declares `depends_on: ["CALC-005"]`, but its dependency is
satisfied by the entered `deposit.total_amount`, so it must **not** block. `CALC-007` then derives the reverse
percentage and, because its `overwrite_policy` is `preserve_entered`, leaves the entered total alone.

**This is also why CALC-006 and CALC-007 are not circular.** `CALC-006` depends on `CALC-005`, `CALC-007`
depends on `CALC-006`, and `CALC-007`'s write of `deposit.total_amount` never overwrites an existing value. The
graph is acyclic and the execution order is fixed.

### B. The completion date input path

```
PERIOD INPUT                              DATE INPUT
  option.exercise_date + period_weeks       entered completion.scheduled_date
        ↓ CALC-003                                ↓ CALC-003 SKIPPED_NOT_REQUIRED
  completion.scheduled_date                 completion.scheduled_date  (authoritative)
        ↓ CALC-009                                ↓ CALC-004 → completion.elapsed_days
  apportionments.start_date                       ↓ CALC-009  ← must still run
                                            apportionments.start_date
```

`CALC-009` declares `depends_on: ["CALC-003"]`. On the date path `CALC-003` is skipped and `CALC-009` proceeds
from the entered date. No artificial `CALC-003` dependency failure occurs.

The consistency checker asserts this is structurally possible: for each conditional pair the consumed path must
have `x-role: input-or-derived`, and the producer must have no ungated step — a producer that can never be
skipped could never be satisfied this way.

---

## 6. Controlled alternative producers

`deposit.total_amount` is the only path with two producers: `CALC-005` on the percentage path and `CALC-007` on
the amount path. Each declares an `output_selector` naming `deposit.input_side` and its own value, and the
checker rejects any other multi-producer path, or two producers whose selectors are not mutually exclusive.

---

## 7. Validation interleaving

**No validation condition is restated here.** `validation.rules.json` owns them. This registry mirrors only the
graph boundary, under `validation_gates`, so the scheduler can cooperate:

| Gate | Eligible after | Blocks | On failure |
|---|---|---|---|
| `VAL-S08` | `CALC-006` | — | stop generation |
| `VAL-S15` | `CALC-009`, `CALC-010` | **`CALC-012`** | block downstream |

The checker asserts this mirror matches `validation.rules.json`'s own `depends_on_calculations` and
`blocks_calculations` exactly, so the two cannot drift.

**An unevaluated gate is not a passed gate.** If `VAL-S15` has not been evaluated, `CALC-012` is `DEFERRED` and
everything downstream of it is blocked. `CALC-012`'s own Preconditions row is why the gate must sit *before* it
rather than after the whole graph: by the end of the graph the apportionment amounts would already have been
computed from a period the guard exists to reject.

---

## 8. Money and dates

**Money is decimal.** Binary floating point is never used for a monetary value. Four distinct concerns:

| Concern | Rule |
|---|---|
| Intermediate precision | Full decimal precision. `CALC-011`'s monthly amounts are `full_precision` and are never rounded before `CALC-013`–`CALC-015` consume them |
| Line-item rounding | Once, at the money boundary: 2 dp, half-up (`TA-3`) |
| Account totals | Computed from the **rounded** line items, so a printed account adds up as displayed |
| Apportionment multipliers | **Never rounded.** Exact integer numerator/denominator pairs |

`apportionment_amount` puts the fractions over a common denominator and performs a single division last, so no
intermediate rounding can creep in.

Two fixtures make this falsifiable rather than asserted: `m01` computes `1005 × 0.1 / 100 = 1.005`, which
decimal rounds half-up to **1.01** and binary floating point gives **1.00**; `m02` computes
`370/12 × 135/31 = 134.274…` → **134.27**, where rounding the monthly amount early would give **134.26**.

**Dates are date-only.** No time, no timezone. `AddMonths` clamps to the last valid day, so leap years need no
special case. Legacy `DAYS FROM(a, b)` means `b − a`; the reversed-argument defect at `CALC-004`, and its
writing of a day count into a weeks field, are not migrated.

---

## 9. Externally supplied values

Four values are inputs and **no calculation produces them** — asserted mechanically:

- `cpf_refunds.entries[].amount` and `loan_redemptions.entries[].amount`. `CALC-016` and `CALC-017` only
  **sum** them. CPF accrued interest is never computed; redemption figures come from the lender's statement.
- `agent.commission_amount` and `agent.commission_rate_percent`.

### CALC-018 is an explicit no-derivation rule

It is classified `no_derivation`: zero inputs, zero outputs, and one step whose algorithm writes nothing. It
exists to record a derivation that is deliberately **not** migrated — the legacy dialog's
`SET AgentCommission TO (AgentCommissionRate)/100 * (PropPrice)`, which is a dialog script rather than a
computation, and which neither Option document prints.

`forbidden_derivations` names both directions and the reason. Three tests defend it: the checker asserts
CALC-018 has no output and that neither agent field has any producer; a fixture supplies a rate of 2.00% on a
price of 500,000.00 with an entered amount of **7,500.00**, so that any derivation would visibly produce
10,000.00 instead; and a `forbidden_values` assertion fails the fixture if 10,000.00 ever appears.

**Mortgagee identity is not a calculation concern.** `VAL-D03` owns it.

---

## 10. No silent overwrite

Every step declares `overwrite_policy: "preserve_entered"`. Before writing, the engine checks whether the path
already holds a value. If it does:

- the entered value **stands**;
- provenance records `preserved_entered: true` and whether the computed value agreed;
- a disagreement is reported as a **conflict**, not resolved by overwriting.

Fixture `i04` supplies an option date of 2026-08-01 with a 14-day period — deriving 2026-08-15 — alongside an
entered expiry of 2026-08-20. The entered date stands, the derived date is not written, and the conflict is
reported.

---

## 11. The result model

Language-neutral. Not coupled to PowerShell, and not coupled to any production language, which is not yet
chosen.

```
ok, document, error
status[calculation_id]        → SUCCEEDED | SKIPPED_NOT_REQUIRED | DEFERRED | BLOCKED
data_availability[path]       → DERIVED_BY_CALCULATION | AUTHORITATIVE_INPUT_PRESENT | MISSING
succeeded[]                   outputs_written[]
skipped[]                     step_skipped[]
deferred[]                    blocked[]
missing_prerequisites[]       conflicts[]
validation_gate_failures[]    trace[]
```

Each `trace` entry carries `calculation_id`, `step_id`, `algorithm`, the `inputs` consumed, the `output_path`,
`preserved_entered`, and both the stored and computed values. **This is what `VAL-S18` and `TA-1` will consume**
to prove every printed amount traces to a named input or a `CALC-nnn`.

---

## 12. Changing the registry

| Change | Requires |
|---|---|
| New calculation | A new rule in `calculation-rules.md` first. **The registry never leads the prose** |
| Changed formula | Re-verify against the prose; the checker cannot catch a faithful-looking but wrong parameter |
| New algorithm family | An accepted rule that needs it, or the declared-but-unused check fails |
| New dependency | The graph must stay acyclic; the checker recomputes the topological order |
| New multi-producer path | An `output_selector` on every producer, mutually exclusive |
| Changed validation gate | Amend `validation.rules.json` first; the mirror is compared for equality |

Run all three Phase 3 scripts after any change:

```
evals/calculations/check-calculation-consistency.ps1    25 checks
evals/calculations/run-calculation-fixtures.ps1         61 checks
```

### The harness boundary

`calculation-runner.ps1` is a **local reference engine**. PowerShell is not the chosen production
implementation language and no production decision follows from it. It dispatches generically by algorithm
kind, contains no switch on any individual CALC ID, evaluates no arbitrary string, and fails closed on an
unknown algorithm, an unaddressable path, a dependency cycle, a duplicate ID, an uncontrolled duplicate
producer, a malformed parameter, an unevaluated gate or a forbidden overwrite.

---

## 13. Known limit of the typed model

One place where the accepted prose does not fully determine behaviour:

**`CALC-025` with more than one vendor.** The rule states only "replace each line break in the address with
`, `", and its example shows a single address, but the output `vendors.addresses_joined` is plural and the
legacy `VENADDCOMP` is a `REPEAT`. The `flatten_lines` algorithm therefore flattens each entry and joins
consecutive entries with the same `", "`, which reproduces the documented example exactly for one vendor and
follows the legacy repeat for more. **This is an inference, not a stated rule**, and is flagged rather than
silently settled. F010 is the only consumer; if multi-vendor F010 recitals matter, the prose should say so
explicitly.
