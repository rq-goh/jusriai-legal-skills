#!/usr/bin/env python3
"""
Content assertions for a NEW-CASE F010 DOCX.

Unlike validate_f010_docx.py (which compares the DOCX with the renderer contract), this checks
the Word file against the SUPPLIED MATTER: the case's own names, amounts, dates and conditional
clauses must appear, the clauses that do not apply must be absent, and nothing from the
baseline fixture may leak into the new document. Protected manual blanks must stay empty.

Expectations are read from the matter JSON, not hard-coded per case.

Usage:
  python assert_new_case_docx.py --docx OUT.docx --matter matter.json [--report-json R.json]
Exit: 0 all checks passed, 1 at least one failed, 2 unreadable input.
"""

import argparse
import datetime
import json
import re
import sys

from docx import Document
from docx.oxml.ns import qn

# Strings that belong to the baseline fixture family. They must not appear in a new-case DOCX
# unless the supplied matter itself contains them.
BASELINE_ONLY = ["Victor Lim", "Alice Tan", "ABC Law LLC", "Prime Property Agency",
                 "S1234567A", "Tenant One Pte Ltd", "P9-F010-BASE", "P9-F010-LANDED",
                 "PLANTED", "F011", "UNDER DEVELOPMENT", "111,111.11", "444,444.44", "77,777.77",
                 # values from the earlier SYNTHETIC landed/tenanted test case
                 "Mock Vendor", "Mock Purchaser", "Mock Realty", "Mock Tenant", "Mock Chambers",
                 # (formatted amounts of that case are deliberately not listed: the matter stores
                 # raw numbers, so a formatted-amount test would flag the case's own correct figures)
                 "Mock Crescent", "SYN-F010"]


def docx_paragraph_texts(doc):
    out = []
    for p in doc.element.body.iter(qn("w:p")):
        out.append("".join((n.text or "") for n in p.iter(qn("w:t"))))
    return out


def fmt_money(v):
    return f"{float(v):,.2f}"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--docx", required=True)
    ap.add_argument("--matter", required=True)
    ap.add_argument("--report-json")
    a = ap.parse_args()

    try:
        with open(a.matter, encoding="utf-8-sig") as f:
            m = json.load(f)
        doc = Document(a.docx)
    except (OSError, json.JSONDecodeError) as e:
        print(f"ASSERT_INPUT_UNREADABLE: {e}")
        return 2

    paras = docx_paragraph_texts(doc)
    text = "\n".join(paras)
    footer_text = "".join(p.text for s in doc.sections for p in s.footer.paragraphs)
    results = []

    def check(cid, title, ok, detail=""):
        results.append({"id": cid, "check": title, "ok": bool(ok), "detail": detail})

    def has(s):
        return s in text

    # ---- identity of the case
    vendors = m["vendors"]["entries"]
    purchasers = m["purchasers"]["entries"]
    check("NC-01", "purchaser names printed in the recital",
          has(m["purchasers"]["names_joined"]), m["purchasers"]["names_joined"])
    for p in purchasers:
        check("NC-02", f"purchaser '{p['name']}' printed in capitals in the signature/recital blocks",
              p["name"].upper() in text)
    for v in vendors:
        check("NC-03", f"vendor '{v['name']}' printed in the offer", has(v["name"]))
    check("NC-04", "property address printed in capitals", has(m["property"]["address"].upper()))
    check("NC-05", "vendor solicitor firm printed", has(m["solicitors"]["vendor"]["firm"]))

    # ---- money and periods, from the matter
    price = m["sale"]["price_amount"]
    check("NC-06", "sale price figure printed in brackets", has(f"(${fmt_money(price)})"), fmt_money(price))
    check("NC-07", "option fee figure printed", has(f"(${fmt_money(m['option']['fee_amount'])})"))
    dep = m["deposit"]
    check("NC-08", "amount payable on exercise printed to two decimals in the acceptance copy",
          has("$ " + fmt_money(dep["amount_payable_on_exercise"])), fmt_money(dep["amount_payable_on_exercise"]))
    check("NC-09", "deposit percentage printed as a whole number",
          has(f"{int(dep['percentage'])}% of the purchase price"))
    days = int(m["option"]["period_days"])
    check("NC-10", "option period printed in words and figures",
          has(f"({days}) days from the date of this Option"))
    if "weeks" in m.get("completion", {}) or "period_weeks" in m.get("completion", {}):
        wk = int(m["completion"]["period_weeks"])
        check("NC-11", "completion period (weeks) printed",
              has(f"{wk} weeks from the date of the exercise of the Option"))
    else:
        d = datetime.date.fromisoformat(m["completion"]["scheduled_date"])
        printed = f"{d.day} {d.strftime('%B %Y')}"
        check("NC-11", "completion date printed (fixed-date branch)",
              has(f"on {printed}.") or has(f"on the {printed}") or has(printed), printed)

    # ---- conditional clauses: present only when the matter activates them
    tenanted = m["property"]["occupancy"] == "tenanted"
    tn = m.get("tenancy", {}).get("tenant_name")
    if tenanted:
        check("NC-12", "tenancy clause prints the tenant named in the matter", bool(tn) and has(tn))
    else:
        check("NC-12", "no tenancy clause for a vacant property", not has("subject to the tenancy made"))

    agent = m.get("agent")
    if agent:
        check("NC-13", "agent clause prints the named agent", has(agent["name"]))
        check("NC-14", "agent clause prints the commission rate",
              has(f"a commission of {int(agent['commission_rate_percent'])}% of the sale price"))
    else:
        check("NC-13", "no agent clause when no agent is named", not has("irrevocable authority to retain the commission"))

    landed_res = m["property"]["building_type"] == "landed" and m["property"]["use_type"] == "residential"
    check("NC-15", "landed residential warranty present only for landed residential",
          has("Residential Property Act") == landed_res)

    stake = bool(m["stakeholder_monies"]["held_by_vendor_solicitors"])
    stake_present = has("held by my solicitors as stakeholders") or has("held by our solicitors as stakeholders")
    check("NC-16", "stakeholding phrase present only when monies are held by vendor solicitors",
          stake_present == stake)
    nominee = bool(m["option"]["nominee_permitted"])
    check("NC-17", "AND / OR NOMINEE clause present only when nominees are permitted",
          has("AND / OR NOMINEE") == nominee)
    mcst = bool(m.get("mcst", {}).get("subject_to_mcst"))
    check("NC-18", "MCST clause present only when subject to MCST", has("Condition 6") == mcst)
    check("NC-19", "no GST schedule in a residential matter",
          not has("The Purchaser shall pay to the Vendors the Goods and Services Tax"))

    # ---- no leakage of baseline values unless the matter supplies them
    matter_blob = json.dumps(m, ensure_ascii=False)
    leaks = [s for s in BASELINE_ONLY if s in text and s not in matter_blob]
    check("NC-20", "no baseline-fixture or planted value leaks into the new document", not leaks, ", ".join(leaks))

    # ---- protected manual blanks stay empty
    # A-05 purchaser-solicitor name and address are protected manual blanks: never populated,
    # even when the matter supplies them.
    check("NC-21", "purchaser solicitor blanks in the acceptance copy are not populated",
          bool(re.search(r"is _{5,} of _{5,}\.", text)))
    check("NC-22", "vendor identity numbers are not populated (none in the matter)",
          not any(v.get("id_number") and v["id_number"] in text for v in vendors))
    id_counts = {p["id_number"]: text.count(p["id_number"]) for p in purchasers if p.get("id_number")}
    check("NC-23", "purchaser identity numbers print only in the recital (not reused in signature blocks)",
          all(c == 1 for c in id_counts.values()), json.dumps(id_counts))
    check("NC-24", "no unresolved HotDocs or template tokens", not any(t in text for t in ["«", "»", "{RSQ}", "{LDQ}", "IF ", "END IF"]))
    check("NC-25", "footer reads 'F010 Option To Purchase'", footer_text.strip() == "F010 Option To Purchase", footer_text)

    passed = sum(1 for r in results if r["ok"])
    failed = [r for r in results if not r["ok"]]
    for r in results:
        print(("PASS " if r["ok"] else "FAIL ") + r["id"] + " " + r["check"] + ("" if r["ok"] else " -> " + r["detail"]))
    print(f"CONTENT {passed} passed, {len(failed)} failed of {len(results)}")
    if a.report_json:
        with open(a.report_json, "w", encoding="utf-8") as f:
            json.dump({"docx": a.docx, "matter": a.matter, "checks_total": len(results),
                       "checks_passed": passed, "checks_failed": len(failed), "checks": results},
                      f, indent=2, ensure_ascii=False)
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
