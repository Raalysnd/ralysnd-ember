#!/usr/bin/env python3
"""Build 2226 (rescan 2225 Low D1): sync drift guard.

The src2 tree is synced to the GitHub repo by hand;
build 2220's workflow provenance gate and its script
landed only on the repo side, so the next sync would
have silently reverted them, and a stray app/xray
geo-data directory rode src2. This guard fails when
the synced tree drifts from that shape again:
  - the Android workflow carries the native
    provenance gate step;
  - scripts/check-native-provenance.py exists;
  - app/native-provenance.json exists;
  - no stray app/xray directory (geo data is
    bundled by the build, never synced loose).
Run from the repo/src2 root.
"""
import pathlib
import sys

root = pathlib.Path(__file__).resolve().parent.parent
problems = []

workflow = root / ".github" / "workflows" / "android.yml"
if not workflow.is_file():
    problems.append("missing .github/workflows/android.yml")
elif "check-native-provenance.py" not in workflow.read_text():
    problems.append("android workflow lost the provenance gate step")

if not (root / "scripts" / "check-native-provenance.py").is_file():
    problems.append("missing scripts/check-native-provenance.py")

if not (root / "app" / "native-provenance.json").is_file():
    problems.append("missing app/native-provenance.json")

if (root / "app" / "xray").exists():
    problems.append("stray app/xray directory present")

if problems:
    for problem in problems:
        print(f"sync-drift: {problem}", file=sys.stderr)
    sys.exit(1)
print("sync-drift: ok")
