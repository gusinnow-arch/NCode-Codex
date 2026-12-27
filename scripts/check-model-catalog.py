#!/usr/bin/env python3
"""Check ONLY the packaged, offline catalog. Not an entitlement or inference test."""
import argparse
import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

UPSTREAM = "0.180.0"
REQUIRED = {
    "gpt-6.3-astra": "0.177.0",
    "gpt-6.2-astra": "0.166.0",
    "gpt-6.2-sol": "0.166.0",
    "gpt-6-astra": "0.153.0",
    "gpt-6-luna": "0.155.0",
}

def inspect(catalog, source=True):
    if not isinstance(catalog, dict) or not isinstance(catalog.get("models"), list):
        raise ValueError("invalid catalog envelope")
    models = catalog["models"]
    slugs = [m["slug"] for m in models]
    if len(set(slugs)) != len(slugs):
        raise ValueError("duplicate model slugs")
    by_slug = {m["slug"]: m for m in models}
    for slug, minimum in REQUIRED.items():
        m = by_slug.get(slug)
        if not m or m.get("visibility") != "list":
            raise ValueError("missing visible bundled model: " + slug)
        # Raw release data includes this field; 0.180.0 ModelInfo intentionally
        # omits it when the CLI serializes its processed bundled catalog.
        if source and m.get("minimal_client_version") != minimum:
            raise ValueError("missing or unexpected upstream metadata: " + slug)
    return len(slugs)

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--binary", type=Path, help="compiled client's bin/codex")
    source.add_argument("--catalog", type=Path, help="upstream source models.json (source check only)")
    args = parser.parse_args()
    if args.binary:
        binary = args.binary.resolve(strict=True)
        with tempfile.TemporaryDirectory() as isolated:
            import os
            env = dict(os.environ, CODEX_HOME=isolated)
            version = subprocess.run([str(binary), "--version"], env=env, check=True,
                stdout=subprocess.PIPE, universal_newlines=True, timeout=30).stdout.strip()
            if not re.search(r"(?<![\w.])" + re.escape(UPSTREAM) + r"(?![\w.\-+])", version):
                raise ValueError("not the pinned 0.180.0 binary: " + version)
            raw = subprocess.run([str(binary), "debug", "models", "--bundled"], env=env, check=True,
                stdout=subprocess.PIPE, universal_newlines=True, timeout=60).stdout
        count = inspect(json.loads(raw), source=False)
        print("PASS offline binary:", version, ";", count, "catalog entries; account access not tested")
    else:
        count = inspect(json.loads(args.catalog.read_text()))
        print("PASS source catalog:", count, "entries; binary and account access not tested")
if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as exc:
        print("FAIL:", exc, file=sys.stderr)
        sys.exit(1)
