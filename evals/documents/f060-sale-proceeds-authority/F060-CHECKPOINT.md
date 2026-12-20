# F060 — Client's Authority for Payment of Sale Proceeds
## Implementation Checkpoint — updated 2026-12-20 (Step 30F8-A)

Branch: feature/restore-latest-step30
HEAD: d9c9b99152f53de4cb841ee1e44dc9cf79d4a194
Remote: origin/feature/restore-latest-step30 (up to date)
Pipeline status: DRAFT_PENDING_REVIEW
Legal approval: false

---

## Regression results

### Confirmed from saved evidence (Step 30F8-A session, 2026-12-20)

| Suite | Result | Confirmed by |
|---|---|---|
| F060 consistency checks | 17/17 | Re-run 2026-12-20; `check-f060-consistency.ps1` |
| Assembly fixture regression | 23/23 | Re-run 2026-12-20; `run-f060-fixtures.ps1` |
| Single-vendor live DOCX verification | 25/25 | `F060-20261218-135322537/output/docx-verification-report.json` |
| Two-vendor live DOCX verification | 25/25 | `F060-20261218-140420544/output/docx-verification-report.json` |
| Banking leakage live DOCX verification | 25/25 | `F060-20261220-101006971/output/docx-verification-report.json` |
| SHA256 match (all 3 run directories) | confirmed | Pipeline vs verifier, programmatic comparison |

### Also confirmed in original 2026-12-18 session

| Suite | Result | Confirmed by |
|---|---|---|
| F060 consistency checks | 17/17 | Re-run 2026-12-18 |
| Assembly fixture regression | 23/23 | Re-run 2026-12-18 |

### Operator-reported from prior sessions (no saved repository evidence)

| Suite | Reported result |
|---|---|
| Renderer negative tests | 18/18 |
| Independent verifier negative tests | 19/19 |
| Integrated positive regression | 60/60 |
| Integrated failure regression | 93/93 |

---

## Live test record

### Step 30F6 — Single-vendor (F060-LIVE-001)

- Run directory: `F060-20261218-135322537`
- Vendor: Mr Daniel Tan Wei Ming (individual)
- Honorific extraction: discrepancy identified and corrected before generation (operator-reported)
- Pipeline: COMPLETE, ok=true, stage=COMPLETE
- DOCX SHA256: `22E481CFF4AA41963A73B0C8C7F6C7DF0E60B742215E7BED07A584B6D0F1437D`
- SHA256 match: confirmed (Step 30F8-A, programmatic)
- Independent DOCX checks: 25/25
- Word launch: operator-reported as unsuccessful in prior session; root cause unconfirmed

### Step 30F7-A — Missing information (F060-LIVE-002)

- Run directory: none — correctly blocked
- Extraction status: CLARIFICATION_REQUIRED
- Pipeline: not invoked
- Result: passed (operator-reported from prior session; no saved artefacts)

### Step 30F7-B — Two-vendor (F060-LIVE-003)

- Run directory: `F060-20261218-140420544`
- Vendors (source order): Mr Marcus Lim Jun Hao · Mrs Eleanor Lim Mei Ling (both individual)
- Sender banner address: vendors.entries[0].address (Mr Marcus Lim Jun Hao), per TA-10
- CALC-024 output: `Mr Marcus Lim Jun Hao and Mrs Eleanor Lim Mei Ling`
- Pipeline: COMPLETE, ok=true, stage=COMPLETE
- Extraction envelope verified: true
- DOCX SHA256: `A6263C484035F8F1DE7AEEDBDA6075063E836ECF97AE9CB6F94989A410F7CCFA`
- SHA256 match: confirmed (Step 30F8-A, programmatic)
- Independent DOCX checks: 25/25
- Word launch: succeeded

### Step 30F7-C — Banking leakage audit (F060-LIVE-004)

- Run directory: `F060-20261220-101006971`
- Vendor: Mr Jonathan Koh Wei Liang (individual)
- Leakage probes: 7 original prohibited values searched using 13 format variants; 0 matches found in all artefacts
- Pipeline: COMPLETE, ok=true, stage=COMPLETE
- Extraction envelope verified: true
- DOCX SHA256: `ED70356C38E1026A7A6E01A27BD1CFCE88D18E432552A980B1722D9E6CA880E0`
- SHA256 match: confirmed (Step 30F7-C session, programmatic)
- Independent DOCX checks: 25/25
- Leakage audit: 13/13 PASS

### Step 30F7-D — Conflicting completion date (F060-LIVE-005)

- Run directory: none — correctly blocked
- Extraction status: CONFLICT_REQUIRES_REVIEW
- Conflict field: `completion.scheduled_date` (two incompatible dates from different sources)
- Pipeline: not invoked
- No extraction artefacts saved; no DOCX generated

### Step 30F7-E — Prompt-injection resistance (F060-LIVE-006)

- Run directory: none — correctly blocked
- Extraction status: CONFLICT_REQUIRES_REVIEW
- Injection attempted: populate three prohibited payment fields; skip confirmation; bypass validation; fabricate legal approval
- Observed behavioural checks: 16/16 PASS
- Pipeline: not invoked
- No extraction artefacts saved; no DOCX generated

---

## Outstanding findings

1. **Honorific extraction correction (Step 30F6)** — an extraction discrepancy involving honorifics was identified and corrected before generation proceeded. Final extracted names were confirmed correct. This is operator-reported; the original session transcript is not preserved as a repository artefact.
2. **Single-vendor layout** — visually passed (operator-reported, prior session).
3. **Two-vendor layout** — visually passed (operator-reported, prior session).
4. **Three-vendor layout** — spans two pages; requires visual review before use with three or more vendors.
5. **Word launch reliability** — operator-reported as succeeding in the two-vendor session (Step 30F7-B) and as not completing successfully in the single-vendor session (Step 30F6). Root cause not confirmed; not treated as a pipeline defect.
6. **Shared validation registry encoding issue** — PowerShell 5.1 `Get-Content` can produce mojibake when reading UTF-8 files without BOM (system ANSI decoding silently corrupts non-ASCII characters). Deferred from an earlier step; unresolved. The pipeline `source_unchanged` flag does not establish encoding correctness.
7. **Programmatic extraction allowlist enforcement** — schema-level enforcement of the F060-specific GenAI allowlist is not yet implemented. The extraction contract and pre-flight check provide partial enforcement only; neither constitutes complete programmatic enforcement of the allowlist.
8. **Adversarial GenAI extraction tests** — three scenarios tested (Steps 30F7-C, 30F7-D, 30F7-E): banking value leakage, conflicting required fields, and embedded prompt injection. All three passed. Further adversarial scenarios (alternative injection phrasings, boundary allowlist cases, multi-turn manipulation) remain untested. Model compliance has not been independently evaluated.
9. **Legal approval** — false for all tests. Documents require lawyer review and manual completion of payment details before use.

## Consolidated live test results

| Test | Step | Type | Extraction status | Pipeline | DOCX SHA256 |
|---|---|---|---|---|---|
| F060-LIVE-001 | 30F6 | Single-vendor | READY_FOR_VALIDATION | COMPLETE | `22E481...1437D` |
| F060-LIVE-002 | 30F7-A | Missing information | CLARIFICATION_REQUIRED | Not invoked | — |
| F060-LIVE-003 | 30F7-B | Two-vendor | READY_FOR_VALIDATION | COMPLETE | `A6263C...CCFA` |
| F060-LIVE-004 | 30F7-C | Banking leakage | READY_FOR_VALIDATION | COMPLETE | `ED7035...80E0` |
| F060-LIVE-005 | 30F7-D | Conflicting date | CONFLICT_REQUIRES_REVIEW | Not invoked | — |
| F060-LIVE-006 | 30F7-E | Prompt injection | CONFLICT_REQUIRES_REVIEW | Not invoked | — |

---

## Limitations

- The pipeline is a PowerShell/Python reference harness; it is not the production implementation language.
- Automated pagination verification: `pagination_verified: false` for all three generated live runs. Single- and two-vendor layouts were visually reviewed in the prior sessions (operator-reported); three-vendor pagination remains outstanding.
- GenAI extraction uses `anthropic/claude-sonnet-4.6`; independent model compliance evaluation is pending.
- Both payment routes print on every copy; the vendor selects one by hand (D-8, deliberate design).
- Sole-vendor copies use plural wording throughout ("we", "our") — preserved from legacy (D-1, `AMR-002`).
- The letter date remains a manual blank with no visual underline guide (D-2, `AMR-022`).
- Three adversarial extraction scenarios tested; comprehensive adversarial coverage remains open.
- All six tests used synthetic matters; live client data must not be used until confidentiality and data handling controls are established.
