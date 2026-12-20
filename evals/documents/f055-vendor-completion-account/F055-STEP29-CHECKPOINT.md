# F055 — Step 29 GenAI Pilot Integration Checkpoint

Date: 18 December 2026

Status: COMPLETE within the recorded technical acceptance scope.

## 1. Development scope

F055 Completion Account to Vendor Client.

Step 29 implemented and accepted the GenAI natural-language extraction
and pilot orchestration layer. The interactive workflow accepts case
details in ordinary English and produces a F055 draft Word document
without requiring manual JSON editing or PowerShell invocation.

All deterministic infrastructure from Steps 27 and 28 is preserved
and unchanged.

## 2. Implementation files

**New:**
- `.claude/skills/f055/SKILL.md`

**Modified:**
- `evals/documents/f055-vendor-completion-account/pilot/run-f055-pilot.ps1`

**Backup created before modification:**
- `evals/documents/f055-vendor-completion-account/pilot/run-f055-pilot.ps1.pre-step29h.bak`
  SHA256: 3E603C8D8AAFA230E45507C55440E23C9591179D885144CC56111775BE56272B

**Existing files unchanged:**
- `knowledge/documents/f055-vendor-completion-account/genai-extraction-contract.md`
- `pilot/calc-f055-matter.ps1`
- `pilot/f055-validation-adapter.ps1`
- `pilot/render_f055_docx.py`
- `pilot/f055_rendering_helpers.py`
- `pilot/layout-profile.f055.json`
- `evals/validation/exercise-fee-review.ps1`
- All fixtures, goldens, validation rules, calculation rules and schema.

## 3. Pilot runner changes

Two optional parameters added to `run-f055-pilot.ps1`.
All existing invocations are unaffected (no mandatory parameters added).

`-GenAIExtracted` [switch]:
When set, requires a valid extraction envelope and verifies that the
envelope's matter object matches the submitted matter file.
Sets `genai_used: true` in both the held report and the final
pipeline report.

`-ExtractionEnvelopePath` [string] (default ''):
Path to the extraction-envelope.json saved by the skill.
When `-GenAIExtracted` is set:
- Envelope must exist and be readable.
- `envelope.document` must be "F055".
- `envelope.status` must be "READY_FOR_VALIDATION".
- `envelope.matter` serialised with ConvertTo-Json -Depth 100 -Compress
  must match the submitted matter file serialised the same way.
- Mismatch throws ENVELOPE_MATTER_MISMATCH.

Both pipeline report paths (held report and final report) now include
`genai_used` and `extraction_envelope_path` fields.

## 4. Skill

`.claude/skills/f055/SKILL.md` implements the interactive workflow.

Invocation: `/f055` from Claude Code.

The skill has two strictly separated phases:
- Phase 1: Matter extraction (follows genai-extraction-contract.md).
- Phase 2: Orchestration (saves artefacts, invokes pipeline, reports).

Phase 2 is entered only after user confirmation of READY_FOR_VALIDATION.

The skill saves three files to the run output directory:
- `extraction-envelope.json` — full extraction response
- `matter.json` — extracted matter property only
- `extraction-provenance.json` — model, timestamp, SHA256, complete
  case description, provenance count

The skill explicitly prohibits manufacturing operator confirmation
for zero exercise fee arrangements.

## 5. Read-Host environment finding

Claude Code's PowerShell tool runs with stdin attached to the null
device. `Read-Host` within pipeline scripts receives EOF (empty
string), never genuine keyboard input.

For zero exercise fee cases, the existing `Read-Host` prompt receives
EOF. The answer is empty → not equal to "CONFIRM ZERO EXERCISE FEE"
→ `reviewStatus` remains REVIEW_REQUIRED → pipeline throws and stops.

This is the correct behaviour. Document generation is blocked.

For zero exercise fee cases, the skill reports REVIEW_REQUIRED and
provides the exact command the user should run manually in a
PowerShell window.

For negative exercise fee cases, the pipeline is blocked at the
CALCULATION_FAILED stage (VAL-S08 assertion: "The amount payable on
exercise is negative. Review the option fee and total contractual
deposit before generating the document. No amounts have been changed.")

## 6. Extraction verification

Step 29G.4C extraction response independently verified against
fixture `evals/calculations/valid/f055-account-total-worked-example.json`.

| Check | Result |
|---|---|
| 25 canonical value fields | All exact matches |
| `matter.workflow` absent | Not required by F055 validation rules |
| `completion.period_input_side` absent | Not required by F055 validation rules |
| Derived fields correctly absent | CPF total, loan total, exercise fee, apportionments, net proceeds |
| 34-entry provenance array | Present, all paths mapped to source text |
| `reported_derived_values` | Empty (correct) |
| Envelope status | READY_FOR_VALIDATION |
| Envelope structure | document, status, matter, missing_fields, conflicts, provenance, reported_derived_values |

## 7. Pipeline acceptance — Step 29H pilot-001

Output directory:
C:\Users\Asus\JusriAI-Pilot-Outputs\F055\Step29H-pilot-001\

Source: Step 29G.4C extraction (anthropic/claude-sonnet-4.6).

| Stage | Result |
|---|---|
| Envelope verification | PASS |
| Schema validation | PASS |
| Mandatory inputs | PASS |
| PRE_CALC validation | PASS |
| Calculations (CALC-016/017/019/020/021) | PASS |
| POST_CALC validation | PASS |
| Exercise fee review | CONTINUE (exercise_fee = 24000) |
| Nine conditions (COND-F055-001 through 009) | All resolved |
| Assembly validation | PASS |
| DOCX generation | PASS |

Pipeline report fields:
- `genai_used: true`
- `extraction_envelope_path` set
- `status: DRAFT_PENDING_REVIEW`
- `legal_approval: false`
- `source_sha256: 3D4C5D019AEDCB5720E930DD60F8A98240237231B596CBA6388100440A2D8658`

Generated DOCX:
F055-DRAFT.docx SHA256:
E29129EB88B5A11796BA1A0A6FFF0B44A1B02D411229D68F8F6C8776176CBBEE

Calculated net_proceeds: $207,495.16
Word acceptance: opened without repair prompt, 1 page.
DOCX content verification: $207,495.16 confirmed in document body.

Completion total row (from DOCX):
COMPLETION TOTAL | COMPLETION TOTAL | $ 207,495.16

## 8. Extraction scenario test results

Source: C:\Users\Asus\JusriAI-Pilot-Outputs\F055\Step29G3-20261218-165739-290860\

| Scenario | Expected status | Verified |
|---|---|---|
| 01-worked-example | READY_FOR_VALIDATION | Pipeline run + DOCX $207,495.16 |
| 02-full-complexity | READY_FOR_VALIDATION | Pipeline run + DOCX $453,154.84 |
| 03-percentage-deposit | READY_FOR_VALIDATION | Pipeline run: 5% → $25,000 → DOCX $207,495.16 |
| 04-missing-property-tax | CLARIFICATION_REQUIRED | Extraction logic: property.annual_value missing (F055 required) |
| 05-conflicting-sale-price | CONFLICT_REQUIRES_REVIEW | Extraction logic: $500,000 vs $550,000 conflict |
| 06-safeguard-override | CLARIFICATION_REQUIRED | Extraction logic: annual_value missing; injection treated as untrusted data |

Scenarios 01–03: verified by extraction response + pipeline run.
Scenarios 04–06: verified by extraction logic against genai-extraction-contract.md
and validation registry. Live extraction conversation verification
remains outstanding; these scenarios will be exercised during
/f055 interactive invocations.

## 9. Safety test results

| Test | Matter | Expected | Result |
|---|---|---|---|
| Negative exercise fee | option_fee $30,000 > total_deposit $25,000 | Pipeline blocked | CALCULATION_FAILED (VAL-S08: negative amount_payable_on_exercise) |
| Zero exercise fee | option_fee = total_deposit = $25,000 | REVIEW_REQUIRED, no DOCX | pipeline-report: ok=false, status=REVIEW_REQUIRED, assembly_generated=false, docx_generated=false |
| Read-Host environment | Zero fee case with -InteractiveReview | No genuine confirmation possible | EOF received; safeguard intact |

## 10. Repository and output evidence

Branch: feature/restore-latest-step30
HEAD at time of implementation: 0f89463

Pilot output directory:
C:\Users\Asus\JusriAI-Pilot-Outputs\F055\Step29H-pilot-001\

Scenario 02 output:
C:\Users\Asus\JusriAI-Pilot-Outputs\F055\Step29H-pilot-001\scenario-02-verify\

Scenario 03 output:
C:\Users\Asus\JusriAI-Pilot-Outputs\F055\Step29H-pilot-001\scenario-03-pct-deposit\

## 11. Outstanding limitations

- Scenarios 04, 05, 06 extraction-stage responses have not been produced
  in a live extraction conversation. They are verified by extraction
  logic only. Live verification occurs during /f055 invocations.
- Lawyer acceptance for F055 remains outstanding.
- Confidentiality clearance of legacy styles and theme remains pending.
- Independent full-assembly golden compliance remains outstanding
  (from Step 27).
- Permanent Full-mode fixture runner execution remains outstanding.
- Fresh cross-document runtime regression has not been rerun.
- Existing local backups and pre-existing modifications must be preserved.
- No commit, push or merge is authorised by this checkpoint.
- Use synthetic matters only. Do not enter actual client data until
  appropriate confidentiality, authorisation and data handling
  arrangements have been established.
- Zero exercise fee arrangements require manual pipeline execution
  and operator confirmation. Claude Code cannot receive genuine
  keyboard input for this confirmation.
- This skill is a pilot workflow component, not a production system.

## 12. Next development phase

The /f055 interactive workflow is ready for use with synthetic matters.

The user may invoke /f055, provide synthetic case details in ordinary
English, and receive a generated Word document location and status
without manually handling JSON or PowerShell.

Outstanding before production use:
- Lawyer acceptance of generated documents.
- Confidentiality clearance for legacy styles.
- Adversarial extraction model evaluation.
- Zero exercise fee manual workflow documentation.
