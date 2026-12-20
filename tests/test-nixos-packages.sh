#!/usr/bin/env bash
# Every Arch manifest entry must have a NixOS decision in nix/package-map.json (no Nix needed).
set -euo pipefail
cd "$(dirname "$0")/.."
python3 -I - <<'PY'
import json, pathlib, sys
packages = json.loads(pathlib.Path("nix/package-map.json").read_text())
manifest = set()
for f in sorted(pathlib.Path("packages").glob("*.txt")):
    for line in f.read_text().splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            manifest.add(line)
missing = sorted(manifest - set(packages))
stale = sorted(set(packages) - manifest)
bad = []
for name, entry in packages.items():
    if isinstance(entry, str):
        ok = bool(entry)
    elif isinstance(entry, list):
        ok = bool(entry) and all(isinstance(x, str) and x for x in entry)
    elif isinstance(entry, dict):
        keys = set(entry)
        ok = (keys == {"skip"} and isinstance(entry["skip"], str) and entry["skip"]) or \
             (keys == {"special"} and entry["special"] in {"python", "rofi"}) or \
             (keys == {"attr", "font"} and entry["font"] is True) or \
             (keys == {"attr", "unfree"} and isinstance(entry["unfree"], str))
    else:
        ok = False
    if not ok:
        bad.append(name)
if missing: print("FAIL: no NixOS mapping for:", ", ".join(missing)); 
if stale: print("FAIL: mapping for packages no longer in any manifest:", ", ".join(stale))
if bad: print("FAIL: malformed entries:", ", ".join(bad))
if missing or stale or bad:
    sys.exit(1)
print(f"PASS package map covers {len(manifest)} manifest entries")
PY
