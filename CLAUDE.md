# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository state and source of truth

JurisAI v2 is an **active migration**, not an empty scaffold. The unpacked project contains populated specifications under `docs/` and `knowledge/`, test runners and fixtures under `evals/`, and legacy HotDocs assets under `legacy/`. Some files remain empty placeholders; inspect the individual file before relying on it. Do not treat a populated directory as proof that every file within it is complete.

The designated master is the unpacked Google Drive folder `jusriai-legal-skills` (https://drive.google.com/drive/folders/1YPiJ9_PZsWi8T3C1dD10D-lNT2XrHWfh). Preserve its existing file identities and contents unless a specific change has been approved. Chat uploads and Colab files are working snapshots, not a second master. Do not use the ZIP archives as the authoritative copy. Do not assume Git history is available unless checked in the relevant environment.

The file `PHASE9-SESSION-CHECKPOINT.txt` records the position **as at 17 November 2026**:

- **Gate A, regression:** recorded as PASSED; all nine test suites exited successfully. The checkpoint also mentions 452 recorded checks/fixture outcomes, with a schema counting distinction.
- **Gate B, JSON Schema:** recorded as PASSED with Ajv 8 and `ajv-formats`. Draft 2020-12 meta-schema validation and schema compilation passed; four valid fixtures were accepted, eight invalid fixtures were rejected, and four calendar-date controls passed.
- **Gate C, documentation:** recorded as IN PROGRESS. The remaining work is to approve and update `CLAUDE.md`, update `knowledge/shared/schemas/matter-schema-contract.md` §13, and verify the documentation edits.

These are **checkpoint results**, not evidence that tests have been rerun in the current session. While closing Gate C, do not alter builders, schemas or test fixtures, and do not rerun Gate A/B without a reason.

## What this project does

Singapore conveyancing document automation. The legacy system is **HotDocs**: Word templates with `«merge field»` tokens plus a paired component library that defines fields, interview dialogs, and computations. A Python script re-implements enough of the HotDocs runtime to fill templates without HotDocs itself.

The migration uses specifications and rules in `knowledge/` and `docs/`, implementation and regression fixtures in `evals/`, and the Claude skill area under `.claude/skills/`. The intended document flow is `outputs/drafts` → `outputs/approved`. The presence of implemented reference builders and tests does **not** mean the complete production document-generation pipeline is finished or legally approved.

## Document families

Each family in `legacy/document-families/<id>/` pairs a `cmp/` component library with a `docx/` Word template of the same basename.

| ID | Title |
|---|---|
| f010 | Option to Purchase (`f010.cmp` and a `f010v2` variant) |
| f011 | Option for Property under Development |
| f050 | Completion Account (to Client) (`f050` and near-identical `f050a`) |
| f055 | Completion Account to Purchaser |
| f060 | Client's Authority for payment of sale proceeds |

`legacy/shared-components/` holds cross-cutting pieces: `info` (a 98-field "Information Summary" answer sheet defining the canonical dialogs — Vendor Details, Purchaser Details, Contract Details, Redemption Details, etc.), `i-hd` (letterhead, pulled in by `«INSERT "i-hd.docx"»`), and `i-yf` (the "Yours faithfully" sign-off block).

`f010.cmp`/`f010v2.cmp` and `f050.cmp`/`f050a.cmp` are near-duplicates — diff them before treating either as authoritative.

## Running the fill pipeline

```bash
python legacy/implementation/python/process_template.py \
  --docx legacy/document-families/f050-purchaser-completion-account/docx/f050.docx \
  --cmp  legacy/document-families/f050-purchaser-completion-account/cmp/f050.cmp \
  --anx  path/to/answers.anx \
  --output outputs/drafts/f050-filled.docx
```

This command invokes the **legacy Python fill prototype**, not the Phase 9 F010 reference builder. Its Python dependencies include `lxml` and `num2words`; verify the Python environment and dependencies before running it. A previous Windows environment resolved `python`/`python3` to a Store stub, but interpreter availability must be checked again in the environment where work is actually performed.

The root `package.json` now exists and declares `ajv` and `ajv-formats` as development dependencies. Its `npm test` script remains a placeholder, **not** the regression test command. Working PowerShell runners and fixtures are located under `evals/` (for example, `evals/documents/f010-option-to-purchase/run-f010-fixtures.ps1`); consult their own instructions and the Phase 9 checkpoint. Do not report execution or test success without the corresponding evidence.

## Inspecting HotDocs artifacts

`.cmp` files come in two incompatible forms. The document-family ones and `info.cmp` are UTF-8-with-BOM XML (namespace `http://www.hotdocs.com/schemas/component_library/2009`) — readable and greppable directly. `i-hd.cmp` and `i-yf.cmp` are **binary** HotDocs component files (magic string `HotDocs Component File`); the XML parser cannot read them.

`.docx` files are zip archives. To read template markup:

```bash
unzip -o -q <template>.docx -d /tmp/x && sed 's/<[^>]*>//g' /tmp/x/word/document.xml
```

Stripping tags is necessary because Word splits a single `«Token»` across multiple `<w:r>` runs — grepping the raw XML for a field name will miss most occurrences. This run-splitting is the central difficulty in `process_template.py`.

## HotDocs semantics the pipeline implements

Tokens are delimited by `«»`. A colon suffix is a format spec: `«PropPrice:9,999.00»` (thousands-separated), `«OptionAmt:Nine Dollars and Twelve Cents»` (spelled out via `num2words`), `«PropAdd:LIKE THIS»` (uppercase), `«CompletionDateScheduled:15th day of June, 1990»` (date pattern).

Structural directives: `«IF expr»`/`«ELSE»`/`«END IF»`, `«REPEAT Dialog Name»`/`«END REPEAT»`, plus a join form `«REPEAT Purchaser Details:A, B, & C»` with no closing tag that renders names as "A, B and C". Conditions support `ANSWERED(Field)`, and `=`/`>`/`<` against a quoted string or number.

Repeated dialogs (`<hd:repeated/>` in the `.cmp`) become `RptValue`/`Record` lists in the `.anx` answer file and lists of dicts in Python. A `LIMIT VenNumber` script caps rows; `«VENCLEANUPCOMP»`-style computations blank rows beyond the count.

**Computations in `.cmp` files are the legal calculation spec.** They are HotDocs script, not Python, and `process_template.py` hard-codes their arithmetic in `compute_fields()` rather than interpreting them. The two live in different languages and drift silently. When touching a calculation, read the `<hd:script>` in the relevant `.cmp` and the matching branch of `compute_fields()` together. Key ones:

- `PROPDEPOSIT = OptionAmt + OptionExerciseAmt`
- `SALESLESSRENTETC = PropPrice + GST - PROPDEPOSIT - TenantDeposit - RentApportion`
- `PurCompletionTotal = SALESLESSRENTETC + PropTaxApportion + MaintenanceApportion`
- f055 additionally subtracts `CPFRefund`, `REDEMPTIONTOTALAMT`, `AgentCommission`, `VenSolBills`
- Bidirectional pairs: HotDocs takes either an amount or a percentage/period and derives the other (`OPTIONEXERCISEAMT`, `OPTIONPERIOD`, `COMPLETIONPERIOD`). The `*Temp` field is the user-entered side; `ANSWERED(...Temp)` selects which direction runs. Python only implements the percentage→amount direction.
- Apportionment periods are `MONTHS FROM` + residual `DAYS FROM`, not a plain day count.

`GST` is set by dialog script from `GSTRate` (7% or 9%), not by a computation.

### Not implemented by `process_template.py`

Templates contain directives the Python has no handling for; they will pass through or silently no-op:

- `«SET Field TO 0»` — used heavily in f050/f055 `«ELSE»` branches to zero out inapplicable lines
- `«INSERT "i-hd.docx"»` — letterhead inclusion
- `«ASK Dialog Name»` — interview ordering (harmless when answers come from `.anx`)
- `AND`/`OR` compound conditions (e.g. `«IF PropFlatType = "Landed" AND PropType = "Residential"»`) — `_evaluate_condition` returns `False`, silently dropping the branch
- `mlTe_*`/`mlDa_*` matter-link fields (`mlTe_MatterNo`, `mlDa_CompletionDate_1`, …), which `DEFAULT` other fields from an external matter-management system

### Word formatting hazards

`_fill_paragraph` has three fallback paths of decreasing fidelity, ending in "dump all text into the first run." Templates mark field placeholders with run-level highlight/shading/color; `_cleanup_generated_doc` strips these from the whole document afterward so placeholder styling doesn't land on final legal wording. Changes here are easy to get subtly wrong — verify by opening the output DOCX, not by reading the XML.

## Working rules carried over from the legacy skill

`legacy/implementation/old-skill/SKILL.md` encodes the operating discipline for filling these forms, and it should survive the migration:

- Never reuse answers from a previous conversation, a stale workspace `.anx`, or cached state — only answers given in the current conversation or a freshly uploaded `.anx`.
- Evaluate conditionals *before* deciding which fields are required; only fields active after evaluation must be collected.
- Never invent, infer, or autofill a required value. If any is missing: stop, list every missing field in one response, and do not generate the `.anx` or run the pipeline.
- If a `.cmp` or matching `.docx` is missing, or the script reports errors, stop and report — do not retry with guessed values.
