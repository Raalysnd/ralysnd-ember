#!/usr/bin/env python3
"""Native freshness gate (build 2198, audit H5).

The Mozilla Go core ships as a committed core.aar; edits to
core/**/*.go silently never reached the APK because nothing
rebuilt or even checked the AAR against the source. This
gate records the (core source hash, core.aar hash) pair that
was last verified together. If either side changes without
the other, CI fails loudly: rebuild core.aar with gomobile
(see app/android/app/build.gradle.kts) and update RECORDED
below in the same commit, or revert the source change.

The Lantern bridge dex is rebuilt in CI instead
(scripts/build-lantern-bridge.sh), so it needs no pair here.
"""
import hashlib
import pathlib
import sys

# Pair verified 2026-12-16: core.aar as committed (matches
# scripts/check-2182-gomobile.sh EXPECTED_AARS) against the
# core Go sources before the build-2198 Mozilla edits.
RECORDED = {
    "core_go_sha256": "672e66b8c3ed8c592ecda9af5a26d9bc2d6aae1e13b014a50390273ec8c072a7",
    "core_aar_sha256": "4e5140b7035b49b82853dc64c1e3d82f83b05fee0054538cde3cd2c43d25bdd3",
}


def core_go_hash(root: pathlib.Path) -> str:
    h = hashlib.sha256()
    for p in sorted((root / "core").rglob("*.go")):
        if p.name.endswith("_test.go"):
            continue
        h.update(str(p.relative_to(root)).encode())
        h.update(p.read_bytes())
    return h.hexdigest()


def main() -> int:
    root = pathlib.Path(__file__).resolve().parent.parent
    go_hash = core_go_hash(root)
    aar = root / "app/android/app/libs/core.aar"
    aar_hash = hashlib.sha256(aar.read_bytes()).hexdigest()
    ok = True
    if go_hash != RECORDED["core_go_sha256"]:
        print(
            "FAIL: core Go sources changed since core.aar was "
            f"recorded (source {go_hash} != recorded "
            f"{RECORDED['core_go_sha256']}). Rebuild core.aar "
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
