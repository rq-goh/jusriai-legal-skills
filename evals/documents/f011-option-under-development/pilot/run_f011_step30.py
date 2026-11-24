#!/usr/bin/env python3
"""
Step 30 runner: render and validate the five F011 Step 27 assemblies, one after another.

For each scenario:
  1. render_f011_docx.render()  -> outputs/drafts/f011-step30/<name>.docx
  2. validate_f011_docx.validate() on that DOCX, with the matching preflight fixture
  3. write per-scenario JSON and Markdown reports under outputs/drafts/f011-step30/reports/

Then writes STEP30-RUN-SUMMARY.json and .md. A failing validation does NOT stop the run:
failures are recorded, never hidden. A renderer abort is recorded as a RENDER_ABORTED scenario.

Run from the repository root (Windows PowerShell or Git Bash):
  python evals/documents/f011-option-under-development/pilot/run_f011_step30.py
"""

import datetime
import json
import os
import platform
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
sys.path.insert(0, HERE)

import render_f011_docx as rend  # noqa: E402
import validate_f011_docx as val  # noqa: E402

ASM_DIR = os.path.join(REPO, "outputs", "drafts", "f011-step29-assembly")  # Step 30 reuses the unchanged Step 29 assemblies
FIX_DIR = os.path.join(REPO, "evals", "documents", "f011-option-under-development", "preflight", "fixtures", "valid")
OUT_DIR = os.path.join(REPO, "outputs", "drafts", "f011-step30")
REP_DIR = os.path.join(OUT_DIR, "reports")

# Order matters for the report. Run sequentially.
SCENARIOS = [
    ("01-residential-no-top-single", "F011-NO-TOP-DRAFT"),
    ("02-residential-vacant-single", "F011-RESIDENTIAL-VACANT-DRAFT"),
    ("03-residential-tenanted-single", "F011-RESIDENTIAL-TENANTED-DRAFT"),
    ("04-commercial-with-agent", "F011-COMMERCIAL-AGENT-DRAFT"),
    ("05-landed-multiple-parties-zero-tax-hold", "F011-LANDED-MULTIPARTY-DRAFT"),
]


def run_one(asm_name, out_name):
    asm = os.path.join(ASM_DIR, asm_name + ".assembly.json")
    fix = os.path.join(FIX_DIR, asm_name + ".json")
    docx = os.path.join(OUT_DIR, out_name + ".docx")
    row = {"scenario": asm_name, "docx": os.path.relpath(docx, REPO).replace("\\", "/"),
           "render": None, "validation": None, "status": None}
    try:
        render_log = rend.render(asm, docx, draft_label=True)
        row["render"] = {"status": "RENDER_OK", "counts": render_log["counts"],
                         "open_space_blanks": len(render_log["open_space_blanks"]),
                         "output_sha256": render_log["output_sha256"]}
        with open(os.path.join(REP_DIR, out_name + ".render.json"), "w", encoding="utf-8") as f:
            json.dump(render_log, f, indent=2, ensure_ascii=False)
    except rend.RenderError as e:
        row["render"] = {"status": "RENDER_ABORTED", "reason": str(e)}
        row["status"] = "NOT_GENERATED"
        return row
    except Exception as e:  # unexpected defect: report, do not hide
        row["render"] = {"status": "RENDER_CRASHED", "reason": repr(e), "trace": traceback.format_exc()[-600:]}
        row["status"] = "NOT_GENERATED"
        return row

    res, meta = val.validate(docx, fix, asm)
    s = res.summary()
    base = os.path.join(REP_DIR, out_name)
    with open(base + ".validation.json", "w", encoding="utf-8") as f:
        json.dump({"docx": os.path.relpath(docx, REPO).replace("\\", "/"), "meta": meta, "summary": s,
                   "results": res.items}, f, indent=2, ensure_ascii=False)
    val.write_markdown(base + ".validation.md", res, meta, docx)
    row["validation"] = {"summary": s, "meta": meta,
                         "failures": [i["id"] + ": " + i["title"] for i in res.items if i["result"] == "FAIL"]}
    row["status"] = "GENERATED_WITH_FAILURES" if s["fail"] else "GENERATED_ALL_CHECKS_PASS"
    return row


def main():
    os.makedirs(REP_DIR, exist_ok=True)
    rows = []
    for asm_name, out_name in SCENARIOS:
        print(f"== {asm_name} -> {out_name}.docx", flush=True)
        row = run_one(asm_name, out_name)
        rows.append(row)
        v = row.get("validation")
        if v:
            print(f"   render {row['render']['status']}; validation {v['summary']['pass']} PASS, "
                  f"{v['summary']['fail']} FAIL, {v['summary']['info']} INFO", flush=True)
        else:
            print(f"   render {row['render']['status']}: {row['render'].get('reason', '')[:200]}", flush=True)
    total_pass = sum(r["validation"]["summary"]["pass"] for r in rows if r.get("validation"))
    total_fail = sum(r["validation"]["summary"]["fail"] for r in rows if r.get("validation"))
    generated = sum(1 for r in rows if r["status"] and r["status"].startswith("GENERATED"))
    summary = {
        "step": "F011 Step 30 regenerated drafts (renderer pagination fix; Step 29 assemblies unchanged)",
        "generated_at": datetime.datetime.now().isoformat(timespec="seconds"),
        "environment": {"python": platform.python_version(), "platform": platform.platform()},
        "status": "SYNTHETIC DEVELOPMENT DRAFT - NOT AN APPROVED LEGAL INSTRUMENT",
        "documents_generated": generated,
        "documents_requested": len(SCENARIOS),
        "validation_checks_pass_total": total_pass,
        "validation_checks_fail_total": total_fail,
        "not_performed": ["Microsoft Word visual check (LibreOffice render only)",
                          "legal review by a Singapore conveyancing lawyer", "Word display of numbering (modelled only)", "pagination checked in LibreOffice, not in Word"],
        "scenarios": rows,
    }
    with open(os.path.join(REP_DIR, "STEP30-RUN-SUMMARY.json"), "w", encoding="utf-8") as f:
        json.dump(summary, f, indent=2, ensure_ascii=False)
    lines = ["# F011 Step 30 run summary", "",
             "**SYNTHETIC DEVELOPMENT DRAFT - NOT AN APPROVED LEGAL INSTRUMENT.**", "",
             f"Documents generated: {generated} of {len(SCENARIOS)}. Validation checks: {total_pass} PASS, {total_fail} FAIL (PASS/FAIL checks only).",
             "", "| Scenario | DOCX | Render | Checks PASS | Checks FAIL | Failing checks |", "|---|---|---|---|---|---|"]
    for r in rows:
        v = r.get("validation")
        fails = "; ".join(v["failures"]) if v and v["failures"] else (r["render"].get("reason", "") if not v else "none")
        lines.append(f"| {r['scenario']} | `{r['docx']}` | {r['render']['status']} | "
                     f"{v['summary']['pass'] if v else '-'} | {v['summary']['fail'] if v else '-'} | {fails[:400]} |")
    lines += ["", "Not performed: rendered visual comparison; legal review; Word display of numbering (modelled).", ""]
    with open(os.path.join(REP_DIR, "STEP30-RUN-SUMMARY.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print(f"SUMMARY documents {generated}/{len(SCENARIOS)}; checks PASS {total_pass} FAIL {total_fail}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
