#!/usr/bin/env python3
"""Build 2220 (rescan 2219 Low D1): CI-built native provenance gate.

The Concord/Qeli/Mozilla-Go libraries are compiled on the CI
runner, so comparing them only against other CI-built copies is
self-referential. This gate verifies the freshly built bytes
against the recorded expected hashes in
app/native-provenance.json (source pins + toolchain recorded
beside each hash). A mismatch fails the build and prints the
actual hashes: updating the manifest is a deliberate human
decision after verifying the source/toolchain pins, never an
automatic refresh.
"""
import hashlib
import json
import pathlib
import sys
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "app" / "native-provenance.json"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def main() -> int:
    manifest = json.loads(MANIFEST.read_text())
    failures = []
    for lib in manifest["libraries"]:
        if "aar" in lib:
            aar = ROOT / lib["aar"]
            if not aar.exists():
                failures.append(f"{lib['name']}: missing {lib['aar']}")
                continue
            with zipfile.ZipFile(aar) as z:
                try:
                    data = z.read(lib["aarEntry"])
                except KeyError:
                    failures.append(
                        f"{lib['name']}: {lib['aarEntry']} not in {lib['aar']}"
                    )
                    continue
        else:
            path = ROOT / lib["path"]
            if not path.exists():
                failures.append(f"{lib['name']}: missing {lib['path']}")
                continue
            data = path.read_bytes()
        actual = sha256(data)
        status = "OK" if actual == lib["sha256"] else "MISMATCH"
        print(f"{status} {lib['name']} sha256={actual} size={len(data)}")
        print(f"     source: {lib['source']}")
        print(f"     toolchain: {lib['toolchain']}")
        if actual != lib["sha256"]:
            failures.append(
                f"{lib['name']}: expected {lib['sha256']}, got {actual}"
            )
    if failures:
        print(
            "\nNative provenance gate FAILED. If the source pin or "
            "toolchain changed deliberately, verify it and update "
            "app/native-provenance.json with the actual hashes "
            "above in the same commit; otherwise treat this as a "
            "non-reproducible or compromised build.",
            file=sys.stderr,
        )
        for f in failures:
            print(f"  {f}", file=sys.stderr)
        return 1
    print("Native provenance gate: all CI-built libraries match the manifest.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
