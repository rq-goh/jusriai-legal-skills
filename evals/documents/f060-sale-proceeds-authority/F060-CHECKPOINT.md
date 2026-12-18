# F060 — Client's Authority for Payment of Sale Proceeds
## Implementation Checkpoint — 2026-12-18

Branch: feature/restore-latest-step30
Pipeline status: DRAFT_PENDING_REVIEW
Legal approval: false

---

## Regression results

### Confirmed from saved evidence (this session)

| Suite | Result | Confirmed by |
|---|---|---|
| F060 consistency checks | 17/17 | Re-run 2026-12-18; `check-f060-consistency.ps1` |
| Assembly fixture regression | 23/23 | Re-run 2026-12-18; `run-f060-fixtures.ps1` |
| Single-vendor live DOCX verification | 25/25 | `F060-20261218-135322537/output/docx-verification-report.json` |
| Two-vendor live DOCX verification | 25/25 | `F060-20261218-140420544/output/docx-verification-report.json` |

### Operator-reported from prior sessions (no saved repository evidence)

| Suite | Reported result |
|---|---|
| Renderer negative tests | 18/18 |
| Independent verifier negative tests | 19/19 |
| Integrated positive regression | 60/60 |
| Integrated failure regression | 93/93 |
| Missing information live test | passed |

---

## Live test record

### Single-vendor — F060-LIVE-001

- Run directory: `F060-20261218-135322537`
- Vendor: Mr Daniel Tan Wei Ming (individual)
- Pipeline: COMPLETE, ok=true, stage=COMPLETE
- DOCX SHA256: `22E481CFF4AA41963A73B0C8C7F6C7DF0E60B742215E7BED07A584B6D0F1437D`
- Independent DOCX checks: 25/25
- Word launch: failed (prior session; root cause unconfirmed — see outstanding findings)

### Two-vendor — F060-LIVE-003

- Run directory: `F060-20261218-140420544`
- Vendors (source order): Mr Marcus Lim Jun Hao · Mrs Eleanor Lim Mei Ling (both individual)
- Sender banner address: vendors.entries[0].address (Mr Marcus Lim Jun Hao), per TA-10
- CALC-024 output: `Mr Marcus Lim Jun Hao and Mrs Eleanor Lim Mei Ling`
- Pipeline: COMPLETE, ok=true, stage=COMPLETE
- Extraction envelope verified: true
- DOCX SHA256: `A6263C484035F8F1DE7AEEDBDA6075063E836ECF97AE9CB6F94989A410F7CCFA`
- SHA256 match (pipeline-report vs verifier): confirmed
- Independent DOCX checks: 25/25
- Word launch: succeeded

---

## Outstanding findings

1. **Initial honorific extraction discrepancy** — an extraction discrepancy involving honorifics was identified and corrected before generation proceeded. Final extracted names were confirmed correct.
2. **Single-vendor layout** — visually passed.
3. **Two-vendor layout** — visually passed.
4. **Three-vendor layout** — spans two pages; requires visual review before use with three or more vendors.
5. **Word launch reliability** — launch succeeded in the two-vendor session; failed in the single-vendor session. Root cause not confirmed; not treated as a pipeline defect.
6. **Shared validation registry UTF-8 issue** — deferred; unresolved from earlier step.
7. **Programmatic extraction allowlist enforcement** — schema-level enforcement of the GenAI allowlist is not yet implemented in the pipeline. Currently enforced only by extraction contract and pre-flight check.
8. **Adversarial GenAI extraction tests** — pending. The extraction contract includes injection-resistance requirements; model compliance is not yet independently tested.
9. **Legal approval** — false. The document requires lawyer review and manual completion of payment details before use.

---

## Limitations

- The pipeline is a PowerShell/Python reference harness; it is not the production implementation language.
- Pagination is not independently verified (`pagination_verified: false` in both live runs).
- GenAI extraction uses `anthropic/claude-sonnet-4.6`; independent model compliance evaluation is pending.
- Both payment routes print on every copy; the vendor selects one by hand (D-8, deliberate design).
- Sole-vendor copies use plural wording throughout ("we", "our") — preserved from legacy (D-1, `AMR-002`).
- The letter date remains a manual blank with no visual underline guide (D-2, `AMR-022`).
