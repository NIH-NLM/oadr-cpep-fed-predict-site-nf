#!/usr/bin/env python3
"""Check nextflow_schema.json against nextflow.config.

CloudOS renders its parameter form from the schema and takes defaults from the config,
so the two have to describe the same set of parameters. Each way of disagreeing fails
quietly rather than loudly:

* a property in the schema with no config default renders as a field that resolves to
  ``null`` when the user leaves it blank — the pipeline then behaves as though the
  parameter were never mentioned;
* a config parameter missing from the schema cannot be set from the platform at all,
  so a run there silently uses the default and nobody is told.

Also enforces the two structural rules this pipeline depends on: no ``required`` array
anywhere (that is what makes every orchestrator-injected parameter Optional), and
``additionalProperties: true`` (so a parameter the orchestrator sends but we did not
list cannot break a run).

    python3 tools/check_schema.py       # from the repository root
"""

import json
import re
import sys
from pathlib import Path


def config_params(path):
    """The names declared in the config's ``params { }`` block."""
    src = path.read_text(encoding="utf-8")
    start = src.index("params {")
    block = src[start:src.index("\n}", start)]
    return set(re.findall(r"(?m)^\s{4}([A-Za-z_][A-Za-z0-9_]*)\s*=", block))


def schema_properties(doc):
    """Every property name, with the group it sits in."""
    out = {}
    for group, body in doc["$defs"].items():
        for name in body.get("properties", {}):
            out[name] = group
    return out


def main(root=Path(".")):
    doc = json.loads((root / "nextflow_schema.json").read_text(encoding="utf-8"))
    problems = []

    if "definitions" in doc or "$defs" not in doc:
        problems.append("use $defs, not the older definitions key")
    if doc.get("additionalProperties") is not True:
        problems.append("additionalProperties must be true, so an unlisted "
                        "orchestrator parameter cannot break a run")
    for group, body in doc["$defs"].items():
        if "required" in body:
            problems.append(f"group {group} has a required array; every parameter the "
                            f"orchestrator injects must stay optional")

    refs = {r["$ref"].split("/")[-1] for r in doc.get("allOf", [])}
    missing = refs ^ set(doc["$defs"])
    if missing:
        problems.append(f"allOf and $defs disagree on: {sorted(missing)}")

    props = schema_properties(doc)
    cfg = config_params(root / "nextflow.config")
    for name in sorted(set(props) - cfg):
        problems.append(f"{name} is in the schema ({props[name]}) but has no config "
                        f"default, so it resolves to null when left blank")
    for name in sorted(cfg - set(props)):
        problems.append(f"{name} is in the config but not the schema, so the platform "
                        f"cannot set it")

    for p in problems:
        print(f"  {p}", file=sys.stderr)
    print(f"{len(props)} properties across {len(doc['$defs'])} groups; "
          f"{len(cfg)} config parameters", file=sys.stderr)
    if problems:
        print("FAIL: schema and config disagree", file=sys.stderr)
        return 1
    print("OK: schema and config agree", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(".")))
