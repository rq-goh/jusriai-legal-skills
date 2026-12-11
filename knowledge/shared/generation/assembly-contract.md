# Assembly Contract

Implementation contract for [`assembly-model.json`](assembly-model.json), the machine-readable structural
form of [`document-assembly-model.md`](document-assembly-model.md).

**Registry version:** `1.0.0`. **Catalogue groups:** 11. **Kind-bearing assembly node types:** 19.
**Assembly validation checks:** 12 (`ASM-01` to `ASM-12`).

---

## 1. Purpose and boundary

The assembly layer receives a matter that has already passed the relevant validation, calculation and
document-content condition stages. It produces a **fully resolved, renderer-independent document tree**.

The assembly layer is allowed to:

- arrange already approved blocks in the document specification's order;
- expand repeats in canonical list order;
- carry final printed strings in `run.text`;
- record provenance in `trace`;
- express layout using the node types in `assembly-model.json`;
- construct deliberate `manual_blank` nodes;
- emit a renderer contract after all twelve assembly checks pass.

It must not:

- calculate a value;
- evaluate a validation rule;
- evaluate an unresolved content condition;
- author, paraphrase or normalise legal wording;
- look up a legacy HotDocs field;
- infer a missing value;
- populate a manual blank that the specification says remains manual;
- ask the renderer to make a document decision.

The document builders introduced in later phases own wording, block order and document-specific layout. The
shared assembly layer owns only the deterministic structure, validation and renderer handoff.

---

## 2. Source precedence

For Phase 5, the prose [`document-assembly-model.md`](document-assembly-model.md) remains the source definition
of the assembly concept. `assembly-model.json` is its machine-readable implementation contract.

Where they appear to disagree:

1. `docs/approved-migration-rules.md` and accepted technical assumptions win;
2. the accepted document specification wins for wording, block order and presentation;
3. `document-assembly-model.md` wins for assembly semantics;
4. `assembly-model.json` is corrected to match the above.

The consistency harness must report drift rather than silently choosing one side.

---

## 3. Two classes of object

### 3.1 Kind-bearing assembly nodes

Every node that participates in document structure carries:

```json
{
  "kind": "...",
  "trace": { "...": "..." },
  "order": 0
}
```

The 19 runtime node kinds are:

```text
document
section
header
footer
paragraph
run
numbered_paragraph
numbering_definition
numbering_instance
table
row
cell
signature_block
manual_blank
page_break
spacer
resolved_conditional
resolved_repeat
```

They correspond to the **eleven catalogue groups** in `document-assembly-model.md`. Some catalogue groups contain
more than one runtime kind, such as table → `table`, `row`, `cell`.

### 3.2 Nested value objects

Nested formatting/value objects do **not** carry `kind`, `trace` or `order`:

```text
trace
border
cell_borders
paragraph_borders
tab_stop
list_level
level_override
iteration
```

For paragraph borders, `space` belongs to the individual `border` edge. This is required for F060, whose top
and bottom borders use different `w:space` values. A renderer must not collapse those edge values into one
paragraph-wide spacing value.

This distinction removes an ambiguity in the earlier prose phrase "every assembly object". In this contract,
the common properties apply to **kind-bearing assembly nodes**, not to small value records.


### 3.3 Test-only root key

`synthetic-assembly` exists only so Phase 5 can exercise the generic assembly machinery before any real
document builder is implemented. Production generation must reject that document key. The five production keys
are the five accepted documents only.

---

## 4. Trace contract

Every kind-bearing node has one `trace` object.

For deterministic implementation, the following arrays are always present even when empty:

```json
{
  "document_id": "F060",
  "spec_block_id": "F060-P-01",
  "canonical_fields": [],
  "calculation_ids": [],
  "validation_ids": [],
  "rendering_primitive_ids": [],
  "wording_source": "document_spec"
}
```

Optional trace fields are omitted when not applicable:

```text
clause_or_row_id
fragment_id
condition_source
```

`trace` is internal audit metadata. It must never become printed content. It exists to explain where a block
came from, which canonical facts contributed, and which calculation, validation and rendering rules governed it.

`wording_source` has exactly three values:

| Value | Meaning |
|---|---|
| `document_spec` | Opaque wording copied from the selected accepted document specification |
| `shared_fragment` | Opaque wording copied from an approved shared fragment |
| `renderer_format` | Non-legal presentation text produced by a renderer-format primitive |

### 4.1 Concrete indexed trace paths

A trace may name a concrete member of a canonical collection when the document deliberately selects one item
outside a repeat. F060-H-02 is the first production example:

```text
vendors.entries[0].address
```

The canonical schema still defines that field as `vendors.entries[].address`.

For schema addressability, type and role checks, the assembly layer normalises numeric indices to `[]`. For
value resolution, it uses the concrete index exactly. An out-of-range index is an `INPUT_MISSING` failure.

Wildcard paths remain repeat-scoped. `vendors.entries[].name` is valid inside a resolved repeat over
`vendors.entries`; the same wildcard path outside compatible repeat context remains invalid under ASM-08.

Concrete indexed paths are trace bindings only. They do not create new canonical schema fields and are not
calculation output definitions.

---

## 5. Ordering

`order` is explicit on every kind-bearing node.

Within any sibling collection, orders must be:

```text
0, 1, 2, ... n-1
```

with no duplicate, gap or negative value.

The engine may store the children in that same array order, but it must not rely on incidental object or hash
iteration. Canonical serialisation verifies and preserves the explicit order.

For a repeat, `iteration.index` is also zero-based and must be exactly:

```text
0, 1, 2, ... number_of_source_entries-1
```

The source list is never sorted by the assembly layer.

---

## 6. Fully resolved means fully resolved

A valid assembly contains no executable logic.

Allowed audit metadata:

```json
{
  "kind": "resolved_conditional",
  "condition_source": "property.use_type = commercial",
  "outcome": "included",
  "blocks": [...]
}
```

Not allowed:

```json
{"if": "..."}
{"when": "..."}
{"op": "equals"}
{"condition": {...}}
{"repeat": "vendors.entries"}
```

`condition_source` and `collection_source` are **non-executable audit strings**. The evaluator and repeat
expander have already done the work.

A `resolved_conditional` with `outcome = omitted` carries no `blocks` property. An included wrapper carries
`blocks`, even when the accepted result is intentionally empty.

A `resolved_repeat` carries only expanded `iterations`. It never carries a loop body awaiting execution.

---

## 7. Repeat-item context

`resolved_repeat.collection_source` uses the canonical **JSON serialisation path**, for example:

```text
vendors.entries
purchasers.entries
cpf_refunds.entries
loan_redemptions.entries
```

Conceptual prose such as `vendors[]` is not executable input to the assembly validator.

When a trace uses a wildcard path such as:

```text
vendors.entries[].name
```

the nearest containing `resolved_repeat` supplies the current `iteration.index`. The validator resolves that
trace path against the corresponding source entry.

A wildcard trace outside a compatible repeat context is `ASSEMBLY_INCOMPLETE`.

---

## 8. Numbering

Visible clause numbers are never stored in `run.text`.

A `numbered_paragraph` names:

```json
{
  "numbering_instance_id": "clauses-main",
  "numbering_level": 0
}
```

The validator requires:

1. the instance ID exists exactly once;
2. that instance names an existing definition;
3. the requested level exists in that definition;
4. every level override names an existing level;
5. definition IDs, instance IDs and level numbers are unique within their scopes.

The contract emitter converts a `numbered_paragraph` into renderer kind `paragraph` with:

```json
"numbering": {
  "instance_id": "clauses-main",
  "level": 0
}
```

The renderer generates the visible number.

---

## 9. Manual blanks

A manual blank is document content, not missing data.

Example:

```json
{
  "kind": "manual_blank",
  "label": "Name of Bank: ",
  "blank_style": "underscore_run",
  "length": 40,
  "prohibited_to_populate": true,
  "prohibited_sources": [
    "completion_account.vendor.net_proceeds"
  ]
}
```

### 9.1 Inline manual blanks

F010 introduces manual-completion blanks inside an otherwise continuous sentence or table-cell paragraph.
Represent these as `inline_manual_blank` objects inside `paragraph.runs` or `numbered_paragraph.runs`.

They have the same `blank_style`, `length`, `prohibited_to_populate`, `prohibited_sources` and `reason`
semantics as block-level `manual_blank`, but they have no `label`: surrounding wording remains ordinary `run`
nodes before and after the blank. This prevents the renderer from moving a day/month/year blank or a cheque
payee blank onto a separate line.

Rules:

- `underscore_run` requires an authored positive `length`;
- `open_space` and `none` do not need a length;
- every blank explicitly states `prohibited_to_populate`;
- when that flag is true, `prohibited_sources` must be a non-empty canonical-path list;
- no property exists for a populated blank value;
- a builder that tries to bind a value to a prohibited blank fails with `SPEC_MAPPING_ERROR`.

`prohibited_sources` is engine safety metadata. The contract emitter removes it before renderer handoff because
the renderer receives no value to populate. `prohibited_to_populate` itself remains in the renderer contract as
the final hard guard.

---

## 10. Structural validation

`assembly-model.json` is a JSON Schema Draft 2020-12 schema. A compliant validator should be used where
available.

The PowerShell 5.1 reference harness is not presented as a complete Draft 2020-12 implementation. It performs
the subset needed by this model plus the semantic checks below, and labels itself accordingly.

Structural validation includes:

- allowed node kinds only;
- required properties;
- no unknown properties;
- no `null` optional properties;
- strict JSON types, with no string/number/boolean coercion;
- enum membership;
- minimum array cardinalities;
- explicit four-edge cell borders;
- `manual_blank` conditional requirements;
- `resolved_conditional` included/omitted shape;
- root `document.order = 0`.

A structural failure contributes to `ASM-01`.

---

## 11. The twelve semantic assembly checks

The machine-readable list lives in `assembly-model.json` as `x-validation-checks`.

### ASM-01 — fully resolved structure

Every included node must satisfy the structural contract. Sibling `order` values must be contiguous and unique.
Optional values are absent, not null.

Failure: `ASSEMBLY_INCOMPLETE`.

### ASM-02 — no unresolved conditions

Before runtime evaluation, the model/fixture is statically inspected for executable condition keys or trees.
The following concepts must never survive into an assembly node:

```text
if
else
else_if
when
predicate
expression
op
conditions
branches
```

The exact audit fields `condition_source` and `outcome` on `resolved_conditional` are allowed because they carry
no executable logic.

Do **not** scan ordinary legal `run.text` for English words such as "and", "or" or "if". Those words can be
legitimate client wording. The prohibition concerns executable structure.

Failure: `ASSEMBLY_INCOMPLETE`.

### ASM-03 — no unresolved legacy fields

Reject:

- `«... »` / `«...»` HotDocs tokens in printed content;
- any legacy HotDocs field alias outside trace/audit metadata;
- a legacy field used where a canonical path is required.

Legacy names may remain in trace evidence supplied by migration tooling, but never as executable paths or
printed merge tokens.

Failure: `SPEC_MAPPING_ERROR`.

### ASM-04 — input trace availability

For every included node, each `trace.canonical_fields` path whose schema role is input must resolve in the
canonical matter.

A wildcard repeat path resolves using §7.

An absent required input trace is not converted to an empty string.

Failure: `INPUT_MISSING`.

### ASM-05 — derived trace availability

For every included node, each derived canonical path named in trace must exist after the calculation layer.

For every `trace.calculation_ids` entry:

- the CALC ID must exist;
- at least one consumed derived path must be producible by that calculation, unless the accepted calculation is
  the explicit no-derivation `CALC-018`;
- a missing derived value is not repaired by assembly.

Failure: `CALCULATION_BLOCKED`.

### ASM-06 — manual blanks explicit

Manual blanks use `kind = manual_blank` when they occupy a document block and `kind = inline_manual_blank` when the blank must stay inside a paragraph line. Both forms use the same prohibition semantics from §9.

A deliberate manual blank is valid output and is never reported as `INPUT_MISSING`.

Failure: `ASSEMBLY_INCOMPLETE`.

### ASM-07 — block order matches the accepted specification

The assembly validator receives a **builder-supplied order manifest**. Phase 5 uses synthetic order manifests;
later builder phases generate them from the accepted document specification.

The validator compares the flattened sequence of included `trace.spec_block_id` values to that expected
manifest. Repeat copies may repeat the same block ID in iteration order where the manifest says so.

The assembly layer does not parse Markdown at runtime.

Failure: `ASSEMBLY_INCOMPLETE`.

### ASM-08 — repeat expansion complete

For each `resolved_repeat`:

- `collection_source` must resolve to a canonical array;
- iteration count equals source-entry count;
- indices are exactly `0..n-1`;
- iterations are in list order;
- no unexpanded repeat directive exists in an iteration.

Failure: `ASSEMBLY_INCOMPLETE`.

### ASM-09 — numbering references resolve

Apply all requirements in §8.

Failure: `SPEC_MAPPING_ERROR`.

### ASM-10 — printed money is traced

A node is treated as money-bearing when its trace contains one of the money presentation primitives used by the
assembly model, including:

```text
REN-001
REN-002
REN-003
REN-004
REN-009
```

Such a node must name at least one canonical field in trace.

If the money field is derived, its producing `CALC-nnn` provenance must also be present. An externally supplied
money value may have no calculation provenance.

Failure: `ASSEMBLY_INCOMPLETE`.

### ASM-11 — no trace text leakage

Trace metadata is never copied into `run.text` merely because it is trace metadata.

The validator compares leak-sensitive trace strings such as:

```text
spec block IDs
canonical paths
CALC IDs
VAL IDs
REN IDs
fragment IDs
condition-source audit strings
```

against all printed runs. A direct trace-token leak fails.

This check does not prohibit a client-authored word merely because a similar English word appears in metadata.

Failure: `ASSEMBLY_INCOMPLETE`.

### ASM-12 — no document-prohibited data

`assembly-model.json` carries the machine-readable prohibition catalogue. The selected document is checked
against:

- foreign-document trace IDs;
- prohibited canonical path prefixes, exact paths or forbidden canonical values;
- prohibited calculation provenance;
- document-wide type rules such as F060's ban on printed money;
- later, builder-specific block-order restrictions.

Important examples:

- F050 never receives CPF, loan-redemption, agent, solicitor-bill or stakeholding rows;
- F055 never prints F050's property-tax monthly figure or month/day decomposition;
- F060 carries no money-bearing trace at all and no populated payment/banking value; `CALC-024` is the only
  allowed calculation provenance;
- F010 carries no F011 developer/assignment content;
- F011 carries no F010-only `vendors.addresses_joined` content.

Failure: `DOCUMENT_CAPABILITY_EXCEEDED`.

---

## 12. Canonical serialisation

Golden comparisons use canonical assembly JSON, not DOCX bytes.

Rules:

1. UTF-8, no BOM.
2. LF newline.
3. Two-space indentation.
4. Arrays remain in document/source order.
5. Object properties use the schema-defined order first; any remaining map keys are lexicographic.
6. No optional `null`.
7. JSON number formatting is invariant-culture.
8. No timestamp, random value or environment-dependent field is permitted.
9. A final LF is written.

Canonical serialisation is a **comparison representation**. It does not change semantic values.

Two serialisations of the same in-memory assembly must be byte-identical.

---

## 13. Renderer contract emission

Contract emission happens only after all twelve checks pass.

The emitter is deterministic and side-effect free.

### 13.1 Removed assembly-only fields

Everywhere:

```text
trace
order
```

At the document root:

```text
spec_version
matter_ref
```

are moved into non-printing `metadata`.

On `manual_blank`:

```text
prohibited_sources
```

is removed because it is engine-only safety provenance.

On `signature_block`:

```text
signer_role
```

is removed. It is assembly-side repeat/audit context; the renderer needs `signer_index`, layout form and the
fully resolved blocks, not the legal party role.

### 13.2 Renderer IDs

Before trace is discarded, `trace.spec_block_id` is copied to renderer property `id` on node kinds for which
`renderer-contract.md` permits an ID. It remains non-printing and preserves correlation after trace removal.

### 13.3 Numbered paragraphs

Assembly:

```json
{
  "kind": "numbered_paragraph",
  "numbering_instance_id": "clauses-main",
  "numbering_level": 0
}
```

becomes:

```json
{
  "kind": "paragraph",
  "numbering": {
    "instance_id": "clauses-main",
    "level": 0
  }
}
```

### 13.4 Root document

The renderer root receives directly:

```text
kind
document_key
title
base_styles
required_styles
numbering_definitions, when present
numbering_instances, when present
sections
```

and receives:

```json
"metadata": {
  "spec_version": "...",
  "generation_contract_version": "1.0.0",
  "matter_ref": "..."
}
```

`required_styles`, numbering definitions and numbering instances are explicit root properties of the renderer
contract. The Phase 5 update to `renderer-contract.md` makes this previously implicit requirement explicit.

### 13.5 Transparent audit wrappers

`resolved_conditional` and `resolved_repeat` may remain in the renderer payload as transparent audit wrappers,
as allowed by `renderer-contract.md`. They contain no predicate and no loop directive.

A renderer is free to flatten those wrappers internally, but it must not re-evaluate anything.

---

## 14. Contract emitter prohibitions

The emitter must not:

- format a money/date/percentage value;
- inspect matter data to decide content;
- execute a calculation;
- execute a content condition;
- expand a repeat;
- substitute a missing value;
- create legal wording;
- populate a manual blank;
- repair an invalid assembly.

If the assembly is invalid, no renderer payload is emitted.

---

## 15. Phase 5 completion target

Phase 5 is complete when the reference harness proves all of the following without any document builder:

1. a hand-constructed synthetic assembly validates;
2. canonical serialisation of that model is byte-stable across repeated runs;
3. a serialise → parse → serialise round trip is byte-identical;
4. the renderer contract emitter removes all `trace` and `order` fields;
5. no trace value becomes printed text;
6. all numbering references resolve;
7. repeat expansion is checked against canonical matter order;
8. all twelve assembly checks have at least one failing negative fixture;
9. the emitted contract contains no executable condition or repeat directive;
10. Phases 1 to 4 remain green.

Phase 5 deliberately contains **no F060 builder and no legal document wording** beyond synthetic fixture text.
F060 begins in Phase 6.
