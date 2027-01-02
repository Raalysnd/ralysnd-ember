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

Build 2205 round 2 (scan 75+86): core.aar is now ALSO
rebuilt in CI from this source tree (gomobile bind in
.github/workflows/android.yml, arm64, -trimpath,
-androidapi 24) — the committed AAR is the local-build
copy, and the shipped AAR is built from the pinned
source on the runner, so a Go edit (the 2205 log scrub)
cannot silently miss the APK again. CI therefore runs
this gate with --source-only BEFORE the rebuild: the
recorded source hash is the conscious pin (a core edit
without updating RECORDED + the committed AAR fails),
while the AAR byte hash is a local-build pin only (CI
toolchain bytes legitimately differ). A plain run
(no flag) still checks both hashes.
"""
import hashlib
import pathlib
import sys

# Pair verified 2026-12-17 (2205 round 2): core.aar rebuilt
# with gomobile (-trimpath, android/arm64, api 24) from this
# source tree — log scrub (86) + bootstrap credentials (47)
# inside; matches EXPECTED_AARS in check-2182-gomobile.sh.
# Build 2206 (rescan B3): source pin re-pointed for the
# Mozilla LAN-proxy fail-closed guard; CI rebuilds core.aar
# from this pinned source (source-only gate), committed
# AAR byte pin unchanged until next local gomobile rebuild.
# Build 2264 (scan M16/M18): source pin re-pointed for the
# Android DoH fallback default + upstream keepalive 30s;
# CI rebuilds core.aar from this pinned source.
RECORDED = {
    "core_src_sha256": "75b21f9c6a31e05a8f99a2f2ad406c25bf96772cb4aaed0395aa64db96044cd0",
    "core_aar_sha256": "0d9e8a0d2e869751f7abd73057180a62138f5b78426b01ff19a1d5881f07e14f",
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
    source_only = "--source-only" in sys.argv[1:]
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
    if not source_only and aar_hash != RECORDED["core_aar_sha256"]:
        print(
            "FAIL: core.aar changed without a recorded source "
            f"pair (aar {aar_hash} != recorded "
            f"{RECORDED['core_aar_sha256']})."
        )
        ok = False
    if ok and source_only:
        print("native freshness: PASS (core sources match the "
              "recorded pin; CI rebuilds core.aar from them)")
    elif ok:
        print("native freshness: PASS (core.aar matches recorded core sources)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
