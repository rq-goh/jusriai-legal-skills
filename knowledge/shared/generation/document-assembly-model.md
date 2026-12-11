# Document Assembly Model

The **fully resolved** intermediate representation produced by the generation engine and handed to a renderer.

**Position in the pipeline**

```
canonical matter + calculations + document specification
        │
        ▼
  GENERATION ENGINE  ── docs/document-generation-engine.md
        │
        ▼
  DOCUMENT ASSEMBLY MODEL  ── this file
        │
        ▼
  RENDERER CONTRACT  ── ../rendering/renderer-contract.md
        │
        ▼
      DOCX
```

The assembly model is the engine's **output**; the renderer contract is the renderer's **input**. They are
closely related by design — every assembly object maps to a contract node — but they are separate because the
assembly model additionally carries **traceability metadata** (§4) that the renderer neither needs nor sees.

**Governed by** [`docs/approved-migration-rules.md`](../../../docs/approved-migration-rules.md). Values come
from [`matter-schema.md`](../schemas/matter-schema.md), figures from
[`calculation-rules.md`](../calculations/calculation-rules.md), wording from the five accepted document
specifications, presentation from [`rendering-primitives.md`](../rendering/rendering-primitives.md).

**Machine-readable companion.** [`assembly-model.json`](assembly-model.json) is the Draft 2020-12 structural
contract introduced in Phase 5. [`assembly-contract.md`](assembly-contract.md) defines canonical serialisation,
the twelve assembly checks and renderer-contract emission. This prose remains the source definition of assembly
semantics.

---

## 1. The resolution guarantee

An assembly model is valid only if it is **completely resolved**. It must **not** contain:

| Prohibited | Why |
|---|---|
| `IF`, `ELSE`, `ELSE IF` | Conditions resolve in the engine (engine §5). A renderer that evaluates predicates can silently drop a branch — the legacy failure mode |
| `AND` / `OR` predicates | Same |
| Repeat directives | Repeats expand in the engine (engine §6) |
| HotDocs expressions of any kind | `«…»` tokens, format specs, `DAYS FROM`, `ZERO(…)`, `SET` — none survives |
| Legacy field names requiring interpretation | `PropAdd`, `VenNumber`, `PROPDEPOSIT` and the rest appear **only** inside traceability metadata, never as content |
| Unformatted values awaiting a format spec | Money, dates, percentages and joined names arrive as final strings |
| Absent decisions | No "renderer decides" placeholders |

A model containing any of these is an `ASSEMBLY_INCOMPLETE` error and must never reach a renderer.

**What it may contain:** the explicit structures catalogued at §3, and nothing else.

---

## 2. Common properties

Every **kind-bearing assembly node** carries these.

| Property | Type | Required | Meaning |
|---|---|---|---|
| `kind` | string | yes | Runtime node type from §3 |
| `trace` | `trace` object | yes | Traceability metadata (§4). **Internal only — never printed** |
| `order` | integer | yes | Position among siblings, assigned at construction. Ordering is explicit, never inferred from hash/map iteration |

Small nested value records such as borders, tab stops, list levels and repeat iterations are not assembly nodes
and therefore do not carry `kind`, `trace` or `order`. The machine-readable companion
[`assembly-model.json`](assembly-model.json) makes that distinction explicit.

Optional properties are **absent**, not null. A present-but-empty value is a deliberate statement (an empty
paragraph is a spacer); an absent one means "not applicable".

---

## 3. Object catalogue

### 3.1 `document`

**Purpose.** Root of one generated document.

| Property | Req | Type | Meaning |
|---|---|---|---|
| `document_key` | yes | string | `option-to-purchase`, `option-under-development`, `completion-account-purchaser`, `completion-account-vendor`, `sale-proceeds-authority` |
| `title` | yes | string | Renderer metadata title. Not printed unless a block prints it |
| `base_styles` | yes | string | Identifier of the renderer style set |
| `spec_version` | yes | string | Version of the document specification used |
| `matter_ref` | yes | string | Matter identity, for audit. Never printed merely because it is metadata |
| `required_styles` | yes | string[] | Style names the renderer must supply |
| `numbering_definitions` | no | `numbering_definition[]` | Present only for documents with numbered clauses |
| `numbering_instances` | no | `numbering_instance[]` | Present only with definitions |
| `sections` | yes | `section[]` | One or more, in order |

**Ordering.** Sections render in array order.
**Contract mapping.** → `document` (contract §3.1), with `numbering_definitions` / `numbering_instances`
mapping to contract §3.9 / §3.10.

### 3.2 `section`

**Purpose.** A page-layout region owning its own header and footer.

| Property | Req | Type | Meaning |
|---|---|---|---|
| `page_width`, `page_height` | yes | twips | |
| `margin_*` | yes | twips | Four margins |
| `header` | no | `header_footer` | **Absent means no header part** — not an empty one |
| `footer` | no | `header_footer` | |
| `blocks` | yes | `block[]` | Ordered content |

**Ordering.** Blocks render in array order; the engine assigns that order from the specification's block table.
**Contract mapping.** → `section` (§3.2).

**Note.** The header/footer distinction is load-bearing: F011 has a paginating header, F050 an empty header
part, and F010, F055 and F060 none.

`header` and `footer` are kind-bearing child nodes. Each carries the common `trace` and `order`, plus
`blocks[]` and `is_empty`. `is_empty = true` means the part deliberately exists with zero blocks; absence of the
property on the section means there is **no part**.

### 3.3 `paragraph`

**Purpose.** A block of text with paragraph-level formatting.

| Property | Req | Type | Meaning |
|---|---|---|---|
| `runs` | yes | `run[]` | May be empty — an empty paragraph is a deliberate spacer |
| `style` | no | string | Named style, e.g. `Title` |
| `alignment` | no | enum | `left` / `right` / `center` / `justify` |
| `indent_left`, `indent_right`, `indent_first_line` | no | twips | |
| `space_before`, `space_after` | no | twips | |
| `tab_stops` | no | `tab_stop[]` | |
| `borders` | no | `paragraph_borders` | Distinct from cell borders; each edge carries its own optional `space` |
| `keep_with_next`, `keep_together` | no | boolean | |

**Ordering.** Runs render in array order, concatenated without separator.
**Contract mapping.** → `paragraph` (§3.5).

### 3.4 `run`

**Purpose.** The unit of character formatting. Text is always a run list, never a bare string — the source
documents bold individual words mid-sentence.

| Property | Req | Type | Meaning |
|---|---|---|---|
| `text` | yes | string | **Final printed text.** Emitted verbatim; no normalisation (§5) |
| `bold`, `italic`, `underline` | no | boolean | |
| `break_before` | no | enum | `line` / `page` |
| `tab_before` | no | boolean | Emits a real tab character, for decimal alignment |
| `preserve_verbatim` | no | boolean | Marks legacy spelling or punctuation that must never be corrected |

**Contract mapping.** → `run` (§3.6).

### 3.5 `numbered_paragraph`

**Purpose.** A paragraph participating in automatic numbering. Distinguished from `paragraph` because the
number is **generated by the renderer**, never carried as text.

| Property | Req | Type | Meaning |
|---|---|---|---|
| *(all `paragraph` properties)* | | | |
| `numbering_instance_id` | yes | string | Which instance |
| `numbering_level` | yes | integer | 0-based |

**Prohibited.** A literal clause number in `run.text`. The engine must never precompute "7.1" — conditional
clauses shift the sequence, so numbers are the renderer's to generate.

**Contract mapping.** → `paragraph` with `numbering` (§3.5, §3.11).

### 3.6 `numbering_definition` and `numbering_instance`

**Purpose.** Declare list shapes and their start values.

Both are kind-bearing nodes carrying the common `trace` and `order`.

`numbering_definition`: `definition_id`, `levels[]` — each level carrying `level`, `format`, `text_pattern`,
`start_at`, `indent`, `hanging_indent`, `alignment`.

`numbering_instance`: `instance_id`, `definition_id`, `level_overrides[]` — each `{ level, start_at }`.

**Why instances are separate.** F011 needs one definition and three instances with different start values to
produce clauses 1–7, sub-items 7.1–7.6, then 8–26. `level_overrides` is the mechanism, not sugar.

**Contract mapping.** → §3.9, §3.10, §3.12.

### 3.7 `table`, `row`, `cell`

**Purpose.** The completion accounts and the party/signature tables.

`table`: `column_widths[]` (twips, **required**), `layout` (`fixed` / `auto`), `default_borders`, `rows[]`.

`row`: `cells[]`, optional `height`, `is_header`.

`cell`: `width`, `grid_span` (default 1), `vertical_merge`, `borders` (**all four edges stated explicitly**),
`vertical_alignment`, `blocks[]`.

**Ordering.** Rows in array order; cells left to right. Merged-away cells are **absent** from the row, with
`grid_span` on the surviving cell.

**Explicit borders are mandatory.** Both accounts declare table-level borders then override nearly every edge
to `nil`, leaving three or four visible rules. An omitted edge would inherit the table default and over-draw.

**Contract mapping.** → §3.13, §3.14, §3.15, §3.16.

### 3.8 `signature_block`

**Purpose.** Execution blocks, modelled explicitly because layout is load-bearing and takes two shapes.

| Property | Req | Type | Meaning |
|---|---|---|---|
| `form` | yes | enum | `table` (F010, F011) / `paragraphs` (F060) |
| `signer_index` | yes | integer | Position within the expanded repeat |
| `signer_role` | yes | enum | `vendor` / `purchaser` |
| `signing_space_lines` | no | integer | Blank paragraphs reserved for the wet signature |
| `signature_rule` | yes | boolean | Whether a ruled line is drawn. **False for F060** |
| `keep_together` | no | boolean | |
| `blocks` | yes | `block[]` | Fully resolved content, including the resolved execution branch |

**Contract mapping.** → `signature_block` (§3.19).

### 3.9 `manual_blank`

**Purpose.** A deliberate blank. **Not** a missing value (§6).

| Property | Req | Type | Meaning |
|---|---|---|---|
| `label` | yes | string | Printed label, e.g. `Name of Bank: ` |
| `blank_style` | yes | enum | `underscore_run` / `open_space` / `none` |
| `length` | no | integer | Characters, at the **authored** length |
| `prohibited_to_populate` | yes | boolean | True for F060's payment blanks |
| `prohibited_sources` | no | string[] | Canonical fields that must never fill it |
| `reason` | no | string | e.g. "client payment instruction, completed manually" |

**Contract mapping.** → `manual_blank` (§3.20).

### 3.9.1 `inline_manual_blank`

**Purpose.** A deliberate handwriting blank that must remain inside a paragraph line.

It is valid only inside the `runs` array of `paragraph` or `numbered_paragraph`. It has no `label`; surrounding
wording is represented by ordinary run nodes. `blank_style`, `length`, `prohibited_to_populate`,
`prohibited_sources` and `reason` have the same meanings as block-level `manual_blank`.

This distinction is required by F010's execution date, cheque payee, purchaser-solicitor and acceptance-date
lines. Modelling those as block-level blanks would lose their authored same-line relationship.

**Contract mapping.** → renderer `inline_manual_blank` (§3.20.1).


### 3.10 `page_break` and `spacer`

`page_break`: `kind` only — an explicit break between blocks.
`spacer`: `count` — number of empty paragraphs, distinguishing deliberate vertical rhythm from incidental gaps.

**Contract mapping.** → §3.21, §3.23.

### 3.11 Resolved audit wrappers

Optional, transparent containers preserving *why* content is present. A renderer ignores them.

`resolved_conditional`: `condition_source` (the spec's condition text, traceability only), `outcome`
(`included` / `omitted`), `blocks[]` when included.

`resolved_repeat`: `collection_source` using the canonical JSON path (e.g. `vendors.entries`), `iterations[]` each with `index` and `blocks[]`.

**These carry no executable logic.** They record a decision already taken.

---

## 4. Traceability

Every kind-bearing assembly node carries a `trace` sufficient to answer: **"why is this text in the document?"**

| Field | Type | Present when |
|---|---|---|
| `document_id` | string | always — e.g. `F010` |
| `spec_block_id` | string | always — e.g. `F010-C-16`, `F050-R-08`, `F055-R-18`, `F060-P-01` |
| `clause_or_row_id` | string | for numbered clauses and account rows |
| `fragment_id` | string | when wording came from a shared fragment — currently only `FRAG-001` |
| `canonical_fields` | string[] | every field whose value contributed |
| `calculation_ids` | string[] | every `CALC-nnn` that produced a value |
| `validation_ids` | string[] | validation rules governing this block |
| `rendering_primitive_ids` | string[] | e.g. `REN-003`, `REN-030` |
| `condition_source` | string | the condition that included this block |
| `wording_source` | enum | `document_spec` / `shared_fragment` / `renderer_format` |

For the Phase 5 machine contract, `canonical_fields`, `calculation_ids`, `validation_ids` and
`rendering_primitive_ids` are always present as arrays, using `[]` when none apply. This makes trace
serialisation deterministic. `clause_or_row_id`, `fragment_id` and `condition_source` remain optional and are
absent when not applicable.

`canonical_fields` normally uses schema paths such as `property.address` or repeat-scoped wildcard paths such
as `vendors.entries[].name`. When a document deliberately selects one concrete item outside a repeat, the trace
may use an indexed binding such as `vendors.entries[0].address`. Schema/type/role checks normalise numeric
indices to `[]`; value resolution honours the concrete index. F060-H-02 is the first production use.

**Internal only. `trace` must never print.** The renderer contract has no corresponding field; the engine strips
or ignores it at handoff. An assembly validator asserts that no trace value appears in any `run.text`.

**Worked example.** For F055's stakeholding add-back row:

```
trace:
  document_id: F055
  spec_block_id: F055-R-18
  clause_or_row_id: R-18
  canonical_fields: [stakeholder_monies.held_by_vendor_solicitors,
                     deposit.amount_payable_on_exercise]
  calculation_ids: [CALC-020]
  validation_ids: [VAL-D07]
  rendering_primitive_ids: [REN-001, REN-037]
  condition_source: "stakeholder_monies.held_by_vendor_solicitors"
  wording_source: document_spec
```

That answers the question completely: the row is present because stakeholding applies; its figure came from
CALC-020; VAL-D07 guarantees it appears exactly once and the deposit row is unmutated.

---

## 5. Text fidelity

Binding on the engine when it constructs `run.text`:

1. **Wording is copied, never composed.** It comes from the document specification or an approved shared
   fragment (engine §9). The engine never paraphrases, summarises, modernises or "improves".
2. **No normalisation.** No spell-check, no smart-quote conversion, no whitespace tidying, no punctuation
   correction. F011's curly quotes stay curly; F050's stray `$` in the GST label stays.
3. **Leading and trailing spaces are significant.**
4. **Underscore runs are literal text** at the authored length.
5. `preserve_verbatim` marks known legacy spelling and punctuation — "investigate or **may** any requisition",
   "Comptroller of **income** Tax", `PuRCHASE OF Property AT :`, F060's "Vendors Solicitors".

---

## 6. Manual blanks versus missing input

The distinction the model exists to make explicit:

| | Missing required input | Manual blank |
|---|---|---|
| Meaning | A value the document needs and does not have | A field deliberately left empty for handwriting |
| Object | none — generation is blocked | `manual_blank` |
| Effect | `INPUT_MISSING`, generation stops | Correct, complete output |
| Example | `sale.price_amount` absent from F050 | F060's `Name of Bank: ______` |
| Validation | Reported by VAL-S03 | Explicitly **excluded** from completeness by VAL-D10 |

A generated F060 with all its payment blanks empty is **complete and correct**. Treating those as gaps would
invert the client's instruction that they are completed by hand (`AMR-022`).

---

## 7. Contract mapping summary

| Assembly object | Renderer contract node |
|---|---|
| `document` | §3.1 `document` |
| `section` | §3.2 `section` |
| `paragraph` | §3.5 `paragraph` |
| `run` | §3.6 `run` |
| `numbered_paragraph` | §3.5 + §3.11 `numbering_ref` |
| `numbering_definition` / `numbering_instance` | §3.9 / §3.10 |
| `table` / `row` / `cell` | §3.13 / §3.14 / §3.15 |
| cell merge and borders | §3.16 |
| `paragraph.borders` | §3.17 `paragraph_borders` |
| `tab_stop` | §3.18 |
| `signature_block` | §3.19 |
| `manual_blank` | §3.20 |
| `page_break`, keep flags | §3.21 |
| `spacer` | §3.23 |
| `resolved_conditional`, `resolved_repeat` | §3.7, §3.8 (transparent) |
| `trace` | **no mapping — stripped at handoff** |

Every kind-bearing assembly node maps to a contract node. The reverse does not hold: renderer style
requirements (§3.22) are populated from `document.base_styles` and `document.required_styles`, and the contract
has no equivalent of `trace`.

---

## 8. Machine-readable Phase 5 implementation

`assembly-model.json` represents the eleven catalogue groups above as **19 kind-bearing runtime node types**:

```text
document
section, header, footer
paragraph
run
numbered_paragraph
numbering_definition, numbering_instance
table, row, cell
signature_block
manual_blank, inline_manual_blank
page_break, spacer
resolved_conditional, resolved_repeat
```

The count is not a contradiction: the prose catalogue groups related structures together, while the runtime
needs a distinct `kind` for each structural node.

The JSON schema also records, as non-schema `x-*` metadata:

- the twelve `ASM-01` to `ASM-12` assembly checks from the generation engine;
- canonical serialisation rules for golden comparisons;
- document-specific prohibited-data rules;
- the deterministic mapping to `renderer-contract.md`.

Those implementation semantics are specified in [`assembly-contract.md`](assembly-contract.md). No legal wording
is stored in either machine-readable file.

