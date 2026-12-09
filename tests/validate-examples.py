"""Checks the example settings files against the JSON Schema: every file in
valid/ must pass, every file in invalid/ must fail."""

import json
import sys
from pathlib import Path

from jsonschema import Draft202012Validator

schema_path, examples, *extra = map(Path, sys.argv[1:])
schema = json.loads(schema_path.read_text())
Draft202012Validator.check_schema(schema)
validator = Draft202012Validator(schema)


def errors(path):
    try:
        data = json.loads(path.read_text())
    except json.JSONDecodeError as error:
        return [str(error)]
    return [error.message for error in validator.iter_errors(data)]


failed = False
for path in sorted((examples / "valid").glob("*.json")) + extra:
    for message in errors(path):
        print(f"{path.name}: {message}")
        failed = True
for path in sorted((examples / "invalid").glob("*.json")):
    if not errors(path):
        print(f"{path.name}: accepted, but it is not valid")
        failed = True
sys.exit(1 if failed else 0)
