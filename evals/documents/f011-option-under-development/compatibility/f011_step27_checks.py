#!/usr/bin/env python3
"""
F011 Step 27 independent checks (no PowerShell logic reused).

1. Schema compatibility: each F011 assembly JSON and the F010 baseline assembly JSON are validated
   against (a) the APPROVED shared assembly model and (b) the ISOLATED proposed F011 extension.
2. Negative tests: mutated copies must be REJECTED by the proposed model (unknown property,
   PAGE field outside header paragraphs, invalid distances, wrong field type).
3. Main-clause count recomputed from the JSON (distinct level-0 clause ids, GST schedule excluded).
4. ASM-07 replacement: the block order is compared with the INDEPENDENT source manifest
   (knowledge/documents/f011-option-under-development/f011-block-manifest.proposed.json:
   top_level_logical_order and conditional clauses), using the preflight branch-coverage gates.
   Consecutive duplicates are collapsed, because a clause can span several paragraphs. Repeat
   iteration counts are compared with the party counts in the fixtures.

Writes: <out>/f011-step27-compatibility-report.json and .md
Usage (project root):
  python evals/documents/f011-option-under-development/compatibility/f011_step27_checks.py
Exit: 0 all checks passed; 1 at least one check failed.
"""

import copy
import glob
import json
import os
import sys

from jsonschema import Draft202012Validator, FormatChecker

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", ".."))
SHARED = os.path.join(ROOT, "knowledge", "shared", "generation", "assembly-model.json")
PROPOSED = os.path.join(ROOT, "evals", "documents", "f011-option-under-development", "compatibility",
                        "assembly-model.f011-step27.proposed.json")
MANIFEST = os.path.join(ROOT, "knowledge", "documents", "f011-option-under-development",
                        "f011-block-manifest.proposed.json")
BRANCH = os.path.join(ROOT, "evals", "documents", "f011-option-under-development", "preflight", "reports",
                      "branch-coverage.json")
FIXTURES = os.path.join(ROOT, "evals", "documents", "f011-option-under-development", "preflight", "fixtures", "valid")
F011_OUT = os.path.join(ROOT, "outputs", "drafts", "f011-step27-proposed")
F010_BASE = os.path.join(ROOT, "outputs", "drafts", "pilot-work", "baseline-residential-vacant-single.assembly.json")
REPORT_DIR = F011_OUT


def load(p):
    with open(p, encoding="utf-8-sig") as f:
        return json.load(f)


def validator(schema):
    Draft202012Validator.check_schema(schema)
    return Draft202012Validator(schema, format_checker=FormatChecker())


def errs(v, doc):
    return [f"{'/'.join(str(x) for x in e.absolute_path) or '(root)'}: {e.message}"
            for e in sorted(v.iter_errors(doc), key=lambda e: [str(x) for x in e.absolute_path])]


def walk_nodes(node, fn, path="$"):
    if isinstance(node, list):
        for i, x in enumerate(node):
            walk_nodes(x, fn, f"{path}[{i}]")
    elif isinstance(node, dict):
        fn(node, path)
        for k, v in node.items():
            walk_nodes(v, fn, f"{path}.{k}")


def main_clause_ids(doc):
    ids = set()

    def visit(n, _):
        if n.get("kind") == "numbered_paragraph" and n.get("numbering_instance_id") != "F011-NUM-GST" \
           and int(n.get("numbering_level", -1)) == 0:
            ids.add(n["trace"]["spec_block_id"])
    walk_nodes(doc, visit)
    return ids


def main():
    checks = []
    report = {"shared_model": SHARED, "proposed_model": PROPOSED, "schema_compatibility": [],
              "negative_tests": [], "main_clauses": [], "asm07_replacement": []}

    def check(group, cid, title, ok, detail=""):
        checks.append((group, cid, title, bool(ok), detail))

    shared_v = validator(load(SHARED))
    prop_v = validator(load(PROPOSED))

    # ---- 1. schema compatibility
    f011_files = sorted(glob.glob(os.path.join(F011_OUT, "*.assembly.json")))
    for p in f011_files + ([F010_BASE] if os.path.exists(F010_BASE) else []):
        doc = load(p)
        name = os.path.basename(p)
        s_err = errs(shared_v, doc)
        p_err = errs(prop_v, doc)
        report["schema_compatibility"].append({"file": name, "shared_errors": len(s_err),
                                               "proposed_errors": len(p_err),
                                               "shared_first": s_err[:2], "proposed_first": p_err[:2]})
        check("schema", "SC-" + name, f"{name} accepted by PROPOSED model", not p_err, "; ".join(p_err[:3]))
    f010_present = os.path.exists(F010_BASE)
    check("schema", "SC-F010-PRESENT", "F010 baseline assembly JSON found for compatibility test", f010_present)
    if f010_present:
        f010 = load(F010_BASE)
        check("schema", "SC-F010-PROPOSED", "F010 baseline accepted by PROPOSED model (unchanged behaviour)",
              not errs(prop_v, f010), "; ".join(errs(prop_v, f010)[:3]))
        check("schema", "SC-F010-SHARED", "F010 baseline accepted by SHARED model (baseline evidence)",
              not errs(shared_v, f010), "; ".join(errs(shared_v, f010)[:3]))

    # ---- 2. negative tests on the proposed model
    base = load(os.path.join(F011_OUT, "02-residential-vacant-single.assembly.json"))

    def first_body_paragraph(d):
        for b in d["sections"][0]["blocks"]:
            if b.get("kind") == "paragraph" and b.get("runs"):
                return b
        raise RuntimeError("no body paragraph")

    def field_node():
        return {"kind": "field", "trace": {"document_id": "F011", "spec_block_id": "F011-HEADER",
                                           "calculation_ids": [], "canonical_fields": [], "rendering_primitive_ids": [],
                                           "validation_ids": [], "wording_source": "document_spec"},
                "order": 1, "field_type": "PAGE", "instruction": "PAGE"}

    cases = []
    m = copy.deepcopy(base); m["sections"][0]["bogus_property"] = "x"; cases.append(("N01", "unknown section property", m))
    m = copy.deepcopy(base); first_body_paragraph(m)["runs"].append(field_node()); cases.append(("N02", "PAGE field in body paragraph", m))
    m = copy.deepcopy(base); m["sections"][0]["header_distance"] = -1; cases.append(("N03", "negative header_distance", m))
    m = copy.deepcopy(base); m["sections"][0]["header_distance"] = "720"; cases.append(("N04", "string header_distance", m))
    m = copy.deepcopy(base); m["sections"][0]["footer_distance"] = 720.5; cases.append(("N05", "non-integer footer_distance", m))
    m = copy.deepcopy(base); m["sections"][0]["footer_distance"] = 99999; cases.append(("N06", "footer_distance above maximum", m))
    m = copy.deepcopy(base)
    m["sections"][0]["footer"]["blocks"][0]["runs"].append(field_node()); cases.append(("N07", "PAGE field in footer paragraph", m))
    m = copy.deepcopy(base)
    hdr_run = m["sections"][0]["header"]["blocks"][0]["runs"][0]; hdr_run["field_type"] = "DATE"; hdr_run["instruction"] = "DATE"
    cases.append(("N08", "DATE field type in header", m))
    m = copy.deepcopy(base)
    m["sections"][0]["header"]["blocks"][0]["runs"][0]["switches"] = "\\* MERGEFORMAT"; cases.append(("N09", "field with extra switches property", m))
    for cid, title, doc in cases:
        e = errs(prop_v, doc)
        report["negative_tests"].append({"id": cid, "title": title, "rejected": bool(e), "first_error": e[:1]})
        check("negative", cid, f"REJECT {title}", bool(e), "" if e else "was accepted")

    # Positive control: the unmodified header PAGE document is accepted by the proposed model only.
    check("negative", "P01", "unmodified F011 header PAGE accepted by proposed model", not errs(prop_v, base))
    check("negative", "P02", "unmodified F011 header PAGE is rejected by shared model (compatibility gap recorded)",
          bool(errs(shared_v, base)))

    # ---- 3. main-clause count, recomputed from JSON
    branch = {c["fixture"]: c for c in load(BRANCH)["cases"]}
    for p in f011_files:
        name = os.path.basename(p)
        doc = load(p)
        fx = name.replace(".assembly.json", "")
        ids = main_clause_ids(doc)
        expected = branch[fx]["anticipated_main_clauses"]
        report["main_clauses"].append({"case": fx, "distinct_main_clauses": len(ids), "anticipated": expected})
        check("main_clauses", "MC-" + fx, f"distinct main clauses = {expected}", len(ids) == expected, str(len(ids)))

    # ---- 4. ASM-07 replacement: independent collapsed block order and repeat counts
    manifest = load(MANIFEST)
    order = manifest["top_level_logical_order"]
    cond_blocks = {c["block_id"] for c in manifest["conditional_numbered_clauses"]}
    repeat_ids = {r["block_id"]: r["collection_source"] for r in manifest["repeat_inventory"]}
    for p in f011_files:
        name = os.path.basename(p)
        fx = name.replace(".assembly.json", "")
        doc = load(p)
        active = set(branch[fx]["active_conditional_clauses"])
        expected = [b for b in order if b not in cond_blocks or b in active]
        fixture = load(os.path.join(FIXTURES, fx + ".json"))
        counts = {"vendors.entries": len(fixture["vendors"]["entries"]),
                  "purchasers.entries": len(fixture["purchasers"]["entries"])}
        actual = []
        repeat_iters = {}
        for b in doc["sections"][0]["blocks"]:
            bid = b["trace"]["spec_block_id"]
            if b.get("kind") == "resolved_conditional" and b.get("outcome") != "included":
                continue
            if b.get("kind") == "resolved_repeat":
                repeat_iters[bid] = len(b.get("iterations", []))
            if not actual or actual[-1] != bid:
                actual.append(bid)
        unexpected = [x for x in actual if x not in expected]
        missing = [x for x in expected if x not in actual]
        order_ok = actual == [x for i, x in enumerate(expected) if i == 0 or x != expected[i - 1]]
        rep_ok = all(repeat_iters.get(r) == counts[src] for r, src in repeat_ids.items() if r in repeat_iters) \
            and set(repeat_ids) <= set(repeat_iters)
        ok = (not unexpected) and (not missing) and order_ok and rep_ok
        report["asm07_replacement"].append({"case": fx, "unexpected_blocks": unexpected, "missing_blocks": missing,
                                            "repeat_iterations": repeat_iters, "party_counts": counts, "ok": ok})
        check("asm07", "A07-" + fx, "collapsed block order and repeat counts match independent manifest", ok,
              f"unexpected={unexpected} missing={missing} repeats={repeat_iters}")

    passed = sum(1 for c in checks if c[3])
    failed = [c for c in checks if not c[3]]
    os.makedirs(REPORT_DIR, exist_ok=True)
    report["checks"] = [{"group": g, "id": i, "title": t, "ok": o, "detail": d} for g, i, t, o, d in checks]
    report["passed"] = passed
    report["failed"] = len(failed)
    with open(os.path.join(REPORT_DIR, "f011-step27-compatibility-report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2, ensure_ascii=False)
    with open(os.path.join(REPORT_DIR, "f011-step27-compatibility-report.md"), "w", encoding="utf-8") as f:
        f.write("# F011 Step 27 compatibility checks\n\n")
        f.write(f"Result: **{passed} passed, {len(failed)} failed** of {len(checks)}\n\n")
        f.write("| Group | ID | Check | Result | Detail |\n|---|---|---|---|---|\n")
        for g, i, t, o, d in checks:
            f.write(f"| {g} | {i} | {t} | {'PASS' if o else 'FAIL'} | {str(d).replace('|', '/')} |\n")
    print(f"STEP27 CHECKS {passed} passed, {len(failed)} failed of {len(checks)}")
    for g, i, t, o, d in failed:
        print("FAIL", i, t, d)
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
