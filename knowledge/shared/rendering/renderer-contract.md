# Renderer Contract

The **renderer-independent** intermediate model a document generator supplies to a DOCX renderer.

**Purpose.** To isolate every backend decision behind one boundary. A document specification, calculation rule
or validation rule must never reference a renderer API; swapping the backend must require changes only in the
renderer adapter.

**Companion files:** [`rendering-primitives.md`](rendering-primitives.md) defines *what* each behaviour must
look like; this file defines *how it is expressed* to a renderer.
[`renderer-evaluation.md`](../../../docs/renderer-evaluation.md) records the backend assessment.

---

## 1. Principles

**Fully resolved.** The contract contains no predicates, no expressions, no field references and no data
lookups. Every condition has been evaluated, every repeat expanded, every value formatted into its final
string. The renderer makes no decisions.

**No legal wording lives here.** This file defines structure only. Clause text originates in the document
specifications and shared fragments and travels through the contract as opaque strings the renderer must
reproduce byte-for-byte.

**Declarative.** The contract describes the document that should exist, not the steps to build it. Two renderers
consuming the same contract must produce equivalent documents.

**Deterministic.** No timestamps, no randomness, no ambient state. The same contract yields the same output.

**Traceable.** Any node carrying a value from the matter model may carry a `source` annotation naming the
canonical field or `CALC-nnn` that produced it. Renderers ignore it; validators and evals use it.

**Explicit over inferred.** Where the source documents are specific — a border edge, a list start offset, an
underscore-run length — the contract states it. A renderer must never infer a default that the source specified.

**Phase 5 handoff.** [`../generation/assembly-contract.md`](../generation/assembly-contract.md) defines the
deterministic emitter from the internal assembly model to this payload. The emitter strips assembly-only
`trace`/`order` metadata and never evaluates conditions, calculations or repeats.

---

## 2. Type conventions

- Measurements in **twips** (1/1440 inch), matching OOXML and the measurements recorded in the specifications.
- Every node has a `kind`; optional properties are absent rather than null.
- `id` is optional and free-form, used to correlate a node with a spec block (`F050-R-08`) for traceability.

---

## 3. Node reference

### 3.1 `document`

The root.

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"document"` | |
| `document_key` | string | e.g. `completion-account-purchaser` |
| `title` | string | Document name for metadata. Not printed unless a block prints it |
| `base_styles` | string | Identifier of the style set the renderer must provide (§3.22) |
| `required_styles` | string[] | Every named style used by the payload; the renderer must provide all of them (§3.22) |
| `numbering_definitions` | `numbering_definition[]` \| absent | Definitions used by numbered paragraphs (§3.9, §3.12) |
| `numbering_instances` | `numbering_instance[]` \| absent | Instances and start overrides (§3.10) |
| `sections` | `section[]` | One or more |
| `metadata` | object | Optional, non-printing: spec version, generation contract version, matter reference |

No content sits outside a section. Numbering definitions and instances live at the document root; a base style
set may provide the underlying Word styles, but it must not be relied on to carry document-specific numbering
state that the contract has not declared.

### 3.2 `section`

A page-layout region owning its own header and footer.

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"section"` | |
| `page_width`, `page_height` | twips | e.g. A4 = 11907 × 16840 |
| `margin_top/bottom/left/right` | twips | |
| `header` | `header_footer` \| absent | **Absent means no header part.** Not an empty one |
| `footer` | `header_footer` \| absent | |
| `blocks` | `block[]` | Ordered content |

The header/footer distinction is load-bearing: of the five documents, one has a paginating header, one has an
empty header part, and three have none.

### 3.3 `header_footer`

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"header"` \| `"footer"` | |
| `blocks` | `block[]` | Usually a single paragraph |
| `is_empty` | boolean | True where the part exists but carries no content |

### 3.4 `block`

Any of: `paragraph`, `table`, `signature_block`, `page_break`, `spacer`.

### 3.5 `paragraph`

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"paragraph"` | |
| `id` | string | Optional spec block ID |
| `style` | string | Named style, e.g. `Title`, `Heading2`, `Normal` |
| `alignment` | `left` \| `right` \| `center` \| `justify` | Absent = inherit |
| `runs` | `(run | inline_manual_blank)[]` | Ordered |
| `numbering` | `numbering_ref` | §3.11 |
| `indent_left`, `indent_right`, `indent_first_line` | twips | |
| `space_before`, `space_after` | twips | |
| `tab_stops` | `tab_stop[]` | §3.18 |
| `borders` | `paragraph_borders` | §3.17 |
| `keep_with_next` | boolean | §3.21 |
| `keep_together` | boolean | §3.21 |

### 3.6 `run`

The unit of character formatting. A paragraph's text is always a run list, never a bare string — the source
documents bold individual words inside sentences.

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"run"` | |
| `text` | string | **Emitted verbatim.** No normalisation of any kind (§4) |
| `bold`, `italic`, `underline` | boolean | Absent = inherit |
| `break_before` | `line` \| `page` \| absent | |
| `tab_before` | boolean | Emit a real tab before the run; used with declared tab stops |
| `source` | string | Optional provenance |
| `preserve_verbatim` | boolean | Marks text carrying legacy spelling or punctuation (REN-050) |

`text` may contain `\n` for a soft line break where the renderer supports it; multi-line addresses use this.

### 3.7 `conditional_block`

**Not a runtime construct.** Conditions are resolved before the contract is built (REN-042 to REN-047). This
node exists only as an optional *audit* wrapper.

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"resolved_conditional"` | |
| `condition_source` | string | The spec condition, for traceability only — e.g. `property.use_type = commercial` |
| `outcome` | `included` \| `omitted` | |
| `blocks` | `block[]` | Present only when `outcome = included` |

A renderer treats it as a transparent container. **A contract must never contain an unevaluated predicate**; a
renderer encountering one must abort (§5).

### 3.8 `repeat_block`

Also an audit wrapper — repeats are expanded before rendering.

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"resolved_repeat"` | |
| `collection_source` | string | e.g. `vendors[]`, traceability only |
| `iterations` | `iteration[]` | Each with `index` and `blocks[]` |

Expanding upstream means the renderer needs no loop construct and cannot mis-order a list.

### 3.9 `numbering_definition`

Document-level. Declared once, referenced by paragraphs. **This is the most intricate part of the contract, and
the part most likely to differ between backends.**

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"numbering_definition"` | |
| `definition_id` | string | Contract-local, e.g. `clauses-main` |
| `levels` | `list_level[]` | Index 0 upward |

### 3.10 `numbering_instance`

A definition may be instantiated more than once, with different start values.

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"numbering_instance"` | |
| `instance_id` | string | e.g. `clauses-continued` |
| `definition_id` | string | The definition it instantiates |
| `level_overrides` | `{ level: int, start_at: int }[]` | **Per-level start offsets** |

Two definitions and three instances with explicit start offsets are required to reproduce F011's clause
sequence. `level_overrides` is not optional sugar — it is the mechanism.

### 3.11 `numbering_ref`

Attaches a paragraph to a numbering instance.

| Property | Type | Meaning |
|---|---|---|
| `instance_id` | string | |
| `level` | int | 0-based |

The renderer generates the visible number. **The contract never carries a literal clause number**, because
conditional clauses shift the sequence.

### 3.12 `list_level`

| Property | Type | Meaning |
|---|---|---|
| `level` | int | 0-based |
| `format` | `decimal` \| `lower_letter` \| `upper_letter` \| `lower_roman` \| `bullet` | |
| `text_pattern` | string | OOXML-style, e.g. `%1.`, `%1.%2`, `(%1)` |
| `start_at` | int | Definition default; may be overridden per instance |
| `indent`, `hanging_indent` | twips | |
| `alignment` | `left` \| `right` | |

`text_pattern` must be carried literally: `%1.` and `%1` differ, and that difference is preserved in F011.

### 3.13 `table`

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"table"` | |
| `id` | string | Optional |
| `column_widths` | twips[] | One entry per grid column. **Required** |
| `layout` | `fixed` \| `auto` | `fixed` where widths must be honoured |
| `default_borders` | `border_set` \| absent | Table-level default, usually overridden per cell |
| `rows` | `row[]` | |

### 3.14 `row`

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"row"` | |
| `id` | string | Optional, e.g. `F055-R-13` |
| `cells` | `cell[]` | |
| `height` | twips | Optional |
| `is_header` | boolean | Repeat across pages |

### 3.15 `cell`

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"cell"` | |
| `width` | twips | |
| `grid_span` | int | Columns spanned; default 1 (§3.16) |
| `vertical_merge` | `start` \| `continue` \| absent | |
| `borders` | `cell_borders` | §3.16 |
| `vertical_alignment` | `top` \| `center` \| `bottom` | |
| `blocks` | `block[]` | A cell holds paragraphs, so multi-paragraph cells are natural |

Multi-paragraph cells matter: F050's tenancy row carries two labels and two amounts in single cells.

### 3.16 `cell_borders` and cell merge

| Property | Type | Meaning |
|---|---|---|
| `top`, `bottom`, `left`, `right` | `border` \| `"nil"` | **Every edge stated explicitly** |

A `border` is `{ style, size, color }` where `style` is an OOXML value (`single`,
`thinThickSmallGap`, `thickThinSmallGap`, …) and `size` is in eighths of a point.

**Explicitness is mandatory here.** Both completion accounts declare table-level borders and then override
nearly every cell edge to `nil`, leaving three or four visible rules. A contract that omits an edge, expecting a
sensible default, will produce a fully gridded table — badly wrong. The generator states all four edges on every
cell of a bordered table.

Horizontal merge is expressed by `grid_span` on the surviving cell, with the merged-away cells absent from the
row — matching OOXML and avoiding an ambiguous "merge these two" instruction.

### 3.17 `paragraph_borders`

| Property | Type | Meaning |
|---|---|---|
| `top`, `bottom`, `left`, `right` | `border` \| absent | Each edge carries its own style, size, colour and optional `space` |

A `border` is either `nil` or an object with `style`, `size`, `color`, and optional integer `space`. Border
spacing is **per edge**, matching OOXML `w:space`; it is not one shared paragraph-border value.

Distinct from cell borders. F060's sender banner proves the distinction: its top edge has
`thinThickSmallGap`, size 24, space 1, while its bottom edge has `thickThinSmallGap`, size 24, space 0.

### 3.18 `tab_stop`

| Property | Type | Meaning |
|---|---|---|
| `position` | twips | |
| `alignment` | `left` \| `right` \| `center` \| **`decimal`** \| `bar` | |
| `leader` | `none` \| `dot` \| `hyphen` \| `underscore` | |

`decimal` is required: both accounts align figures on the decimal point at 5040 and 7020 twips.

### 3.19 `signature_block`

A first-class node because signature layout is load-bearing and takes two distinct shapes.

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"signature_block"` | |
| `form` | `table` \| `paragraphs` | Full form vs minimal form |
| `signer_index` | int | Position within an expanded repeat |
| `signing_space_lines` | int | Blank paragraphs reserved for the wet signature |
| `signature_rule` | boolean | Whether a ruled line is drawn. **False for F060** |
| `blocks` | `block[]` | The fully resolved content |
| `keep_together` | boolean | §3.21 |

Modelled explicitly rather than as an anonymous table so that `keep_together` and signing space are addressable,
and so a renderer cannot silently collapse the blank signing paragraphs.

### 3.20 `manual_blank`

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"manual_blank"` | |
| `label` | string | Printed label, e.g. `Name of Bank: ` |
| `blank_style` | `underscore_run` \| `open_space` \| `none` | |
| `length` | int | Characters, for `underscore_run` — **the authored length** |
| `prohibited_to_populate` | boolean | True for F060's payment blanks (REN-014) |
| `reason` | string | Optional, e.g. "client payment instruction, completed manually" |

`prohibited_to_populate` is a **hard guard**: a renderer receiving a value for such a node must abort (§5). It
encodes at the contract level what `AMR-022` requires, so the prohibition cannot be lost in implementation.


### 3.20.1 `inline_manual_blank`

An `inline_manual_blank` is allowed only inside a paragraph's inline sequence, alongside ordinary `run` nodes.

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"inline_manual_blank"` | |
| `blank_style` | `underscore_run` \| `open_space` \| `none` | Same semantics as block-level manual blanks |
| `length` | int | Required for `underscore_run`; authored character count |
| `prohibited_to_populate` | boolean | Hard guard |
| `reason` | string | Optional audit explanation |

The renderer must keep it on the same paragraph line as the surrounding runs. It must not promote the blank to
a separate paragraph. This is required for F010's execution and acceptance-copy fill-in lines.


### 3.21 `page_break`, keep-with-next and keep-together

| Node | Property | Meaning |
|---|---|---|
| `page_break` | `kind` | An explicit break between blocks |
| any paragraph | `keep_with_next` | Do not separate from the following paragraph |
| any paragraph / signature block | `keep_together` | Do not split internally across a page |

No canonical document contains an explicit page break; pagination is natural. `keep_together` on signature
blocks is a **renderer quality choice**, not migrated behaviour, and is flagged as such so it is never mistaken
for source fidelity.

### 3.22 `styles`

The contract references styles **by name** and never defines them.

| Property | Type | Meaning |
|---|---|---|
| `base_styles` | string | Identifier of the style set the renderer must provide |
| `required_styles` | string[] | Names the contract uses, e.g. `Title`, `Heading2`, `Normal` |

The renderer must supply a base document or style definitions containing every name in `required_styles`, and
must **fail if one is missing** rather than substituting a default. A supplied base document may carry styles
and numbering definitions but **no content and no wording** — that would reintroduce template-driven generation.

### 3.23 `spacer`

| Property | Type | Meaning |
|---|---|---|
| `kind` | `"spacer"` | |
| `count` | int | Number of empty paragraphs |

Distinguishes deliberate vertical rhythm from incidental blank lines. F060 alone carries 17 spacer blocks with
differing counts.

---

## 4. Text fidelity

Binding on every renderer:

1. **Emit `text` verbatim.** No spell-check, no autocorrect, no smart-quote conversion, no whitespace
   normalisation, no punctuation tidying.
2. **Typographic characters are content.** Curly quotes, typographic apostrophes, en-dashes and non-breaking
   spaces are preserved exactly as supplied.
3. **Trailing and leading spaces are significant** — several source paragraphs end with a deliberate space
   before a following field.
4. **Underscore runs are literal text** at the authored length. Never substitute tab leaders or form fields.
5. `preserve_verbatim` marks strings carrying known legacy spelling or punctuation. Nothing may "fix" them.

---

## 5. Renderer obligations and abort conditions

A renderer **must abort with a diagnostic** — never guess, never degrade — when:

| Condition | Reason |
|---|---|
| An unevaluated predicate appears in the contract | Conditions must be resolved upstream (§3.7) |
| A `manual_blank` with `prohibited_to_populate` carries a value | `AMR-022` prohibition |
| A `numbering_ref` names an undeclared instance | Numbering would silently misnumber |
| A required style is missing from the base styles | Silent substitution changes the document's appearance |
| A bordered table cell omits an edge specification | Would fall back to the table default and over-draw rules |
| `column_widths` is absent or inconsistent with the row cell spans | Column geometry is load-bearing |
| A capability in `rendering-primitives.md` §10 is unavailable in the backend | Better to fail than to produce a plausible, wrong document |

This mirrors the generator's fail-fast principles: a legal document that looks complete and is wrong is worse
than no document.

---

## 6. What the contract deliberately excludes

| Excluded | Why | Where it lives |
|---|---|---|
| Legal wording as structured data | Wording is opaque to the renderer | Document specifications, shared fragments |
| Conditions and predicates | Resolved before rendering | Document specifications, validation |
| Formulas and arithmetic | Resolved before rendering | `calculation-rules.md` |
| Field names and lookups | Values arrive pre-resolved | `matter-schema.md` |
| Backend API concepts | The point of the boundary | Renderer adapter |
| Style *definitions* | Referenced by name only | Base style set |
| Output paths, file naming, approval workflow | Not rendering | Future `SKILL.md` |

---

## 7. Coverage

Every element required of this contract is defined above: document §3.1, section §3.2, paragraph §3.5, run §3.6,
conditional block §3.7, repeat block §3.8, numbering definition §3.9, numbering instance §3.10, list level
§3.12, table §3.13, row §3.14, cell §3.15, cell merge and cell borders §3.16, paragraph borders §3.17, tab stops
and decimal tabs §3.18, spacing §3.5, alignment §3.5, heading §3.5 with §3.22, signature block §3.19, manual
blank §3.20, page break and keep-with-next / keep-together §3.21, styles §3.22.
