#!/usr/bin/env python3
"""Review alert, not an automatic MAX protocol updater.

Compare current GitHub main heads with a dated *observation baseline*, NOT with
an assumed commit inside the uploaded source ZIP. Run in scheduled CI or manually.
"""
import json
import os
from pathlib import Path
import sys
import urllib.error
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
BASE = json.loads((ROOT / "docs/upstream_observation.json").read_text())
lines = ["## LibeNet Nebula upstream review", ""]
changed = False
failed = False
for repo, baseline in BASE["observed_commits"].items():
    url = f"https://api.github.com/repos/{repo}/commits/main"
    headers = {"User-Agent": "LibeNet-Nebula-compatibility-audit/1", "Accept": "application/vnd.github+json"}
    if os.environ.get("GITHUB_TOKEN"):
        headers["Authorization"] = "Bearer " + os.environ["GITHUB_TOKEN"]
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=15) as resp:
            new = json.load(resp)["sha"]
    except (urllib.error.URLError, KeyError, ValueError) as exc:
        lines.append(f"- ⚠️ `{repo}`: API check unavailable: {type(exc).__name__}")
        failed = True
        continue
    if new != baseline:
        changed = True
        lines.append(f"- ⚠️ `{repo}` has changed: `{baseline[:12]}` → `{new[:12]}`. Review commits, protocol, tests and licensing manually.")
    else:
        lines.append(f"- ✓ `{repo}` unchanged since recorded observation (`{new[:12]}`).")
lines.extend(["", "Updates are not automatically merged; API drift can happen without an upstream commit."])
report = "\n".join(lines)
print(report)
if os.environ.get("GITHUB_STEP_SUMMARY"):
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
        f.write(report + "\n")
if failed: sys.exit(2)
if changed: sys.exit(1)
