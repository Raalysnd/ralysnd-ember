#!/usr/bin/env python3
"""Native freshness gate (build 2198, audit H5; widened 2205).

The Mozilla Go core ships as a committed core.aar; edits to
core/** silently never reached the APK because nothing
rebuilt or even checked the AAR against the source. This
gate records the (core source hash, core.aar hash) pair that
was last verified together. If either side changes without
the other, CI fails loudly: rebuild core.aar with gomobile
(see app/android/app/build.gradle.kts) and update RECORDED
below in the same commit, or revert the source change.

Build 2205 (scan finding 75): the source hash covers EVERY
build input under core/, not only *.go — go.mod, go.sum,
mobile/extra-roots.pem (go:embed in mobile/roots.go) and the
other embedded assets (dashboard web/, tray icons) were
outside the old hash, so a dependency bump or a roots change
could ship the stale AAR with the gate green. Only
documentation (*.md, core/doc/) and shell scripts, which
cannot reach the AAR, are excluded; *_test.go stays excluded
as before.

The Lantern bridge dex is rebuilt in CI instead
(scripts/build-lantern-bridge.sh), so it needs no pair here.
The libbox plugin/bridge dexes are likewise rebuilt in CI
since 2205 (app/android/libbox-plugin-src/).
"""
import hashlib
import pathlib
import sys

# Pair verified 2026-12-17 (2205): core.aar as committed
# (matches scripts/check-2182-gomobile.sh EXPECTED_AARS)
# against the full core source tree under the widened hash.
RECORDED = {
    "core_src_sha256": "ec79972631fb898df866724fc0d02b9fb068f96231ba95d3aa3bb2d4f0bb435b",
    "core_aar_sha256": "4e5140b7035b49b82853dc64c1e3d82f83b05fee0054538cde3cd2c43d25bdd3",
}


def core_src_hash(root: pathlib.Path) -> str:
    h = hashlib.sha256()
    for p in sorted((root / "core").rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(root)
        if p.name.endswith("_test.go"):
            continue
        if p.suffix in (".md", ".sh") or "doc" in rel.parts:
            continue
        h.update(str(rel).encode())
        h.update(p.read_bytes())
    return h.hexdigest()


def main() -> int:
    root = pathlib.Path(__file__).resolve().parent.parent
    src_hash = core_src_hash(root)
    aar = root / "app/android/app/libs/core.aar"
    aar_hash = hashlib.sha256(aar.read_bytes()).hexdigest()
    ok = True
    if src_hash != RECORDED["core_src_sha256"]:
        print(
            "FAIL: core sources changed since core.aar was "
            f"recorded (source {src_hash} != recorded "
            f"{RECORDED['core_src_sha256']}). Rebuild core.aar "
            "with gomobile and update RECORDED in "
            "scripts/check-native-freshness.py (and "
            "EXPECTED_AARS in scripts/check-2182-gomobile.sh) "
            "in the same commit."
        )
        ok = False
    if aar_hash != RECORDED["core_aar_sha256"]:
        print(
            "FAIL: core.aar changed without a recorded source "
            f"pair (aar {aar_hash} != recorded "
            f"{RECORDED['core_aar_sha256']})."
        )
        ok = False
    if ok:
        print("native freshness: PASS (core.aar matches recorded core sources)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
