#!/usr/bin/env python3
"""
Schema gate for a supplied F010 matter JSON (new-case input).

Validates a matter file against knowledge/shared/schemas/matter.schema.json using a
compliant JSON Schema Draft 2020-12 validator (python-docx/lxml toolchain: `jsonschema`).
Every error is reported, not only the first, so the user can correct the whole input in
one pass. Nothing is filled in or inferred.

Exit codes:
  0  matter conforms to the schema
  1  one or more schema errors (all listed on stdout)
  2  the matter or schema file could not be read or parsed

Usage:
  python validate_matter_schema.py --matter path/to/matter.json [--schema path/to/matter.schema.json]
"""

import argparse
import json
import os
import sys

from jsonschema import Draft202012Validator, FormatChecker

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
DEFAULT_SCHEMA = os.path.join(ROOT, "knowledge", "shared", "schemas", "matter.schema.json")


def load_json(path):
    with open(path, encoding="utf-8-sig") as f:
        return json.load(f)


def format_path(error):
    parts = [str(p) for p in error.absolute_path]
    return "/".join(parts) if parts else "(root)"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--matter", required=True)
    ap.add_argument("--schema", default=DEFAULT_SCHEMA)
    a = ap.parse_args()

    try:
        schema = load_json(a.schema)
        matter = load_json(a.matter)
    except (OSError, json.JSONDecodeError) as e:
        print(f"SCHEMA_INPUT_UNREADABLE: {e}")
        return 2

    Draft202012Validator.check_schema(schema)
    validator = Draft202012Validator(schema, format_checker=FormatChecker())
    errors = sorted(validator.iter_errors(matter), key=lambda e: [str(p) for p in e.absolute_path])

    if not errors:
        print(f"SCHEMA_OK {a.matter} (matter.schema.json, Draft 2020-12)")
        return 0

    print(f"SCHEMA_FAILED {len(errors)} error(s) in {a.matter}:")
    for e in errors:
        print(f"  - {format_path(e)}: {e.message}")
    return 1


if __name__ == "__main__":
    sys.exit(main())
