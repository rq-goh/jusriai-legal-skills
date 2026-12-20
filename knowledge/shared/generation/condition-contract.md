# Document Condition Contract

Contract for [`condition-model.json`](condition-model.json), the renderer-independent condition model used to
decide which accepted document content applies to a canonical matter.

**Registry version:** `1.0.0`  
**Condition IDs:** 52  
**Branch chains:** 4  
**Operators:** 8  
**Executable canonical paths:** 17  
**Repeat-item conditions:** 4

This contract is intentionally small. It is **not** a replacement for HotDocs and it is not a general expression
language.

---

## 1. Position in the generation pipeline

```text
canonical matter
    ↓
schema validation
    ↓
document validation
    ↓
deterministic calculations
    ↓
DOCUMENT CONDITION EVALUATION   ← this contract
    ↓
repeat / inline resolution
    ↓
document assembly model
    ↓
renderer
```

The condition layer answers only:

> **Which already-approved document content applies to this already-valid matter?**

It does not decide whether the matter is valid, perform calculations, choose F010 versus F011, determine block
order, or render DOCX.

---

## 2. Sources of authority

Runtime behaviour comes from:

1. the accepted `document-spec.md` for F010, F011, F050, F055 or F060;
2. the typed canonical condition in `condition-model.json`;
3. canonical data types/enums in `matter.schema.json`;
4. declared derived-value producers in `calculation.rules.json`.

Legacy HotDocs expressions may appear in `legacy_condition` metadata for traceability only. They are never
parsed or executed at runtime.

F010v2 and F050a are outside this contract.

---

## 3. Inventory

| Document | Condition IDs | Branch chains | Repeat-item variants |
|---|---:|---:|---:|
| F010 | 20 | 2 | 2 |
| F011 | 17 | 2 | 2 |
| F050 | 6 | 0 | 0 |
| F055 | 9 | 0 | 0 |
| F060 | 0 | 0 | 0 |
| **Total** | **52** | **4** | **4** |

F060 is deliberately zero. Every F060 content block is unconditional. Its payment/banking blanks are intentional
manual output, not condition inputs.

---

## 4. Closed operator catalogue

Eight operators are required across the accepted document conditions and the accepted `VAL-S20` engine-capability invariant.

### `equals`

```json
{
  "op": "equals",
  "path": "property.use_type",
  "value": "commercial"
}
```

The matter value and literal must have the schema-declared type. Enum literals must be canonical values.

An unavailable operand is **ERROR**, not `FALSE`.

### `not_equals`

Used by F011-C-25:

```json
{
  "op": "not_equals",
  "path": "property.occupancy",
  "value": "no_top"
}
```

An unavailable operand is **ERROR**, not `TRUE`.

### `answered`

```json
{
  "op": "answered",
  "path": "agent.commission_amount"
}
```

`answered` is the only operator whose purpose is to test presence.

### `contains`

Used for the multi-select F055 redemption types:

```json
{
  "op": "contains",
  "path": "redemption.types",
  "value": "cpf"
}
```

The path must be a canonical array. The literal must match its canonical item type/enum. An absent array is
**ERROR**. A present empty array resolves `FALSE`.

### `greater_than`

Used by F050's document-specific month-count presentation:

```json
{
  "op": "greater_than",
  "path": "apportionments.property_tax.whole_months",
  "value": 0
}
```

Both operand and literal must be numeric/integer under the canonical schema. An unavailable derived operand is
`ERROR`.

F050 uses this only for the gated "`<N>` months" fragment in the property-tax and maintenance period text. F055
prints no month/day breakdown.

### `less_than`

Strict typed numeric `<`.

No current F010/F011/F050/F055/F060 content condition consumes it, but accepted `VAL-S20` explicitly requires
the document-condition evaluator to support `<`. It is therefore a **capability-only** operator and is exercised
by the Phase-4 harness rather than attached to invented document content.

### `or`

Logical OR over two or more typed sub-conditions.

No current document condition consumes it, but accepted `VAL-S20` explicitly requires OR capability. Version
1.0 evaluates every child and propagates any error; an early TRUE cannot hide unresolved data in a later child.

`or` is also capability-only. It does not justify inventing an OR condition in a document specification.

### `and`

```json
{
  "op": "and",
  "conditions": [
    {"op": "equals", "path": "property.building_type", "value": "landed"},
    {"op": "equals", "path": "property.use_type", "value": "residential"}
  ]
}
```

Two or more children are required. All children are structurally checked before runtime. Runtime evaluates every
child so an unresolved operand cannot be hidden by short-circuiting.

No other operator is permitted without first changing the accepted source model and updating the consistency
checks.

Six operators are consumed by current document conditions (`equals`, `not_equals`, `answered`, `contains`,
`and`, `greater_than`). Two (`less_than`, `or`) exist solely because accepted `VAL-S20` requires those engine
capabilities. The distinction is explicit in `condition-model.json` through `capability_only: true`.

---

## 5. TRUE, FALSE and ERROR

A condition has exactly three externally visible outcomes:

| Status | Meaning |
|---|---|
| `TRUE` | the approved conditional content applies |
| `FALSE` | the approved conditional content does not apply |
| `ERROR` | the condition could not be resolved safely |

`ERROR` is never silently converted to `FALSE`.

Examples of errors:

- unknown canonical path;
- missing non-`answered` operand;
- malformed condition tree;
- wrong matter value type;
- wrong literal type;
- invalid enum literal;
- missing required derived value;
- repeat-item condition invoked without an item context.

This prevents the legacy failure mode where unsupported or unresolved condition syntax silently dropped content.

---

## 6. Strict canonical typing

Condition evaluation does not perform user-input normalisation.

The following are distinct and are not coerced:

```text
true        ≠ "true"
10          ≠ "10"
commercial  ≠ Commercial
```

Examples:

```text
property.use_type == true
→ ERROR

mcst.subject_to_mcst == "true"
→ ERROR

agent.commission_amount == "10"
→ ERROR

property.use_type == "Commercial"
→ ERROR
```

Canonical normalisation happens before matter data reaches this layer.

---

## 7. ANSWERED semantics

`ANSWERED` means:

> the canonical property exists, is not JSON `null`, is not an empty string, and its present value has the
> schema-declared type.

It is **presence**, not truthiness.

Therefore:

| Value | ANSWERED |
|---|---|
| `0` | TRUE |
| `0.00` | TRUE |
| `false` | TRUE |
| `"Example Agent"` | TRUE |
| absent property | FALSE |
| `null` | FALSE |
| `""` | FALSE |

A present value with the wrong canonical type is `ERROR`, not answered.

### Collection paths

No accepted Phase-4 condition uses `ANSWERED` on a collection. Registry version 1.0 therefore defines **no**
collection-`ANSWERED` semantics.

An `answered` node pointed at an array is rejected by the model loader. If a future accepted document genuinely
needs that operation, the source requirement, contract and evaluator must be extended explicitly rather than
guessing whether an empty array counts as answered.

---

## 8. Global conditions

Most conditions are `evaluation_scope: "global"`.

They consume ordinary matter-level paths such as:

```text
property.use_type
property.occupancy
mcst.subject_to_mcst
vendors.is_plural
```

A global condition may not consume a wildcard repeat-item path.

---

## 9. Repeat-item conditions

Four accepted inline variants occur inside repeated signature blocks:

- F010 vendor signature;
- F010 purchaser signature;
- F011 vendor signature;
- F011 purchaser signature.

The accepted specs state that each repeated block changes wording according to that item's `party_type`.

These conditions use:

```json
{
  "evaluation_scope": "repeat_item",
  "repeat_collection": "vendors.entries",
  "expression": {
    "op": "equals",
    "path": "vendors.entries[].party_type",
    "value": "company"
  }
}
```

The evaluator is invoked with an explicit item index.

Example:

```text
vendors.entries[0].party_type = individual → FALSE
vendors.entries[1].party_type = company    → TRUE
```

A repeat-item condition without an index is `ERROR`.

This is not repeat expansion itself. The repeat engine owns iteration; the condition evaluator only resolves the
variant for the item supplied by the repeat engine.

---

## 10. Number agreement

Number-agreement conditions consume the derived flags:

```text
vendors.is_plural
purchasers.is_plural
```

They never recount the arrays.

Those flags are produced by `CALC-023`. The condition model records:

```json
"derived_dependencies": ["CALC-023"]
```

If the flag is unavailable after CALC-023 should have run, condition evaluation returns `ERROR`. It does not
silently choose singular wording.

F010-C-04 also contains number agreement in addition to its completion-date branch; both controls are represented
separately.

---

## 11. Parent-gated inline variants

An inline condition may sit inside a block that has its own inclusion condition.

Current example:

```text
F050-R-11 maintenance row
    parent: COND-F050-004  (mcst.subject_to_mcst)
    child:  INL-F050-002   (maintenance whole_months > 0)
```

The child is evaluated only after the parent block is included. When there is no MCST, CALC-012 legitimately
does not produce a maintenance decomposition and the child must not be evaluated merely to produce an error.

`parent_condition_id` records this dependency without merging the two predicates.

## 12. Derived-value dependency rule

A condition declares a calculation dependency **only when the condition expression itself reads a derived path**.

A calculation is not a condition dependency merely because the block displays a calculated value.

The consistency checker requires exact agreement between:

```text
derived expression paths
↔
derived_dependencies
↔
calculation.rules.json producers
```

Current derived-dependent conditions use only `CALC-023`.

---

## 13. Branch chains

Branch chains model ordered `IF / ELSE IF / ELSE` behaviour separately from ordinary boolean conditions.

Result shape:

```json
{
  "chain_id": "CHAIN-F011-C-10",
  "status": "RESOLVED",
  "selected_branch": "F011-C-10.vacant",
  "evaluated_conditions": []
}
```

### First TRUE wins

Branches are evaluated in declared order.

```text
branch 1 TRUE
→ branch 1 selected
→ no later branch selected
```

### ELSE

An ELSE branch is selected only after all earlier branches evaluated cleanly to `FALSE`.

### Error

An error in an earlier branch aborts the whole chain:

```text
branch 1 ERROR
→ chain ERROR
→ no selected branch
```

The evaluator never skips the broken branch and falls through.

### No ELSE

F011-C-10 intentionally has no ELSE branch. It may resolve with no selected branch only when every branch
condition evaluated cleanly to `FALSE`.

An absent or wrong-typed `property.occupancy` is `ERROR`, not a clean no-match.

Validation normally prevents that state from reaching document generation.

---

## 14. F011 special requirements

F011 contains the two legacy constructs that previously exposed parser limitations:

### `!=`

F011-C-25 is represented directly by `not_equals`.

No text rewriting or legacy-expression parsing is required.

### Chained ELSE IF

F011-C-10 is an ordered three-branch chain:

1. `no_top`
2. `vacant`
3. `tenanted`

It has no invented default branch.

---

## 15. Inline condition reuse

One condition ID represents one approved predicate for one document-spec block. A block may use that predicate at
several inline positions.

Examples:

- F010-C-15 has seven number-agreement occurrences but one predicate;
- F010-C-06 uses the same `property.building_type = flat` predicate at several inline positions;
- the document builder may apply the same resolved condition result wherever the spec says that predicate is used.

The registry therefore models **semantic predicates**, not every physical field-code occurrence.

---

## 16. Result objects

### Single condition

```json
{
  "condition_id": "COND-F055-006",
  "status": "TRUE",
  "repeat_index": null,
  "paths_consumed": ["agent.commission_amount"],
  "trace": [],
  "error": null
}
```

### Repeat-item condition

```json
{
  "condition_id": "INL-F010-015",
  "status": "TRUE",
  "repeat_index": 1,
  "paths_consumed": ["vendors.entries[].party_type"],
  "trace": [],
  "error": null
}
```

### Branch chain

```json
{
  "chain_id": "CHAIN-F011-C-10",
  "status": "RESOLVED",
  "selected_branch": "F011-C-10.tenanted",
  "evaluated_conditions": [],
  "trace": [],
  "error": null
}
```

Errors use `status: "ERROR"` and never hide the cause in a null branch result.

---

## 17. Runtime does not parse Markdown or HotDocs conditions

The runtime consumes only:

```text
condition-model.json
matter.schema.json
calculation.rules.json
canonical matter JSON
```

The five accepted Markdown document specifications are read by the **build-time consistency checker** to verify
that every approved conditional control is mapped.

Legacy strings are trace metadata only.

---

## 18. Mechanical consistency requirements

`check-condition-consistency.ps1` verifies:

- all IDs unique;
- all operators declared and used;
- all executable paths canonical;
- literal types match schema types;
- enum literals use canonical values;
- `paths_consumed` equals the executable tree paths;
- repeat-item scopes are valid;
- derived dependencies exactly match derived paths and calculation producers;
- branch chains are well formed;
- every condition-controlled accepted spec block is mapped;
- signature-table `party_type` branches are included even though they are documented in rendering notes;
- F010-C-04's separate number-agreement predicate is represented;
- F011 `!=` is represented;
- F011-C-10 is represented as an ordered three-way chain;
- F060 has zero condition objects;
- no legacy field name is executable;
- document inventory counts reconcile.

---

## 19. Reference test harness

The Phase-4 PowerShell files are local reference tests only:

```text
evals/conditions/condition-runner.ps1
evals/conditions/check-condition-consistency.ps1
evals/conditions/run-condition-fixtures.ps1
```

They deliberately use no arbitrary expression evaluation and contain no per-condition business-code switch.

The production implementation may use a different language but must reproduce this contract.

---

## 20. Failure policy

The condition layer fails closed.

It must not:

- treat an unknown operator as false;
- coerce wrong value types;
- accept non-canonical enum casing;
- treat zero/false as unanswered;
- fall through an ELSE IF chain after an error;
- choose an ELSE branch because its preceding operand was unavailable;
- guess a repeat item;
- recompute a derived value;
- parse a legacy HotDocs condition string.

---

## 21. Phase-4 boundary

After this layer succeeds, the generation engine has:

```text
validated canonical matter
+ deterministic calculated values
+ TRUE/FALSE condition results
+ resolved branch selections
+ per-item inline variant results
```

Phase 5 can then construct the document assembly model without rediscovering conditional business logic.
