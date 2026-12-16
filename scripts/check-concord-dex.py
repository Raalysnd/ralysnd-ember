#!/usr/bin/env python3
"""Build 2199 packaged-dex gate: the Concord JNI contract.

The JNI shim (app/android/app/src/main/cpp/concord_jni.c)
resolves ConcordCore's callbacks BY NAME from native code
(GetMethodID on hostProtect / hostResolveUid /
hostResolvePackage / onConcordMessage), and the
nativeStart/nativeOpen/nativeSend/nativeClose entry points
bind by class+method name. Build 2198 shipped with NO R8
keep rule for ConcordCore: the packaged dex carried the
class and nativeStart but ZERO occurrences of any callback
name (R8 renamed them), so nativeStart's GetMethodID
returned null and Concord could never start.

proguard-rules.pro now keeps the class whole (the
OpenVpnNative pattern). This gate runs on the PACKAGED APK
in CI and asserts the exact strings survive R8 in the main
dexes (classes*.dex) — a rename or strip fails the build
here instead of shipping a Concord that cannot start.

Usage: check-concord-dex.py <apk-or-dir-with-classes*.dex>
Exit 0 = every contract string present.
"""
import os
import struct
import sys
import zipfile

REQUIRED_STRINGS = [
    # The class descriptor itself (JNI entry-point binding).
    "Lcom/ralysnd/ember/ConcordCore;",
    # Callbacks the shim resolves by name (GetMethodID).
    "hostProtect",
    "hostResolveUid",
    "hostResolvePackage",
    "onConcordMessage",
    # Native entry points Kotlin calls by name.
    "nativeStart",
    "nativeOpen",
    "nativeSend",
    "nativeClose",
]


def read_dex_strings(data):
    """Return the string table of one dex blob."""
    if len(data) < 112 or data[:4] != b"dex\n":
        raise ValueError("not a dex file")
    string_ids_size, string_ids_off = struct.unpack_from("<2I", data, 56)

    def uleb(off):
        v, s = 0, 0
        while True:
            b = data[off]
            off += 1
            v |= (b & 0x7F) << s
            if not (b & 0x80):
                return v, off
            s += 7

    strings = []
    for i in range(string_ids_size):
        (off,) = struct.unpack_from("<I", data, string_ids_off + 4 * i)
        _n, p = uleb(off)
        end = data.index(b"\x00", p)
        strings.append(data[p:end].decode("utf-8", "replace"))
    return strings


def load_main_dexes(target):
    """Yield (name, bytes) for every main dex in the target."""
    if os.path.isdir(target):
        for name in sorted(os.listdir(target)):
            if name.startswith("classes") and name.endswith(".dex"):
                with open(os.path.join(target, name), "rb") as f:
                    yield name, f.read()
    else:
        with zipfile.ZipFile(target) as z:
            for name in sorted(z.namelist()):
                if name.startswith("classes") and name.endswith(".dex"):
                    yield name, z.read(name)


def main():
    if len(sys.argv) != 2:
        print("usage: check-concord-dex.py <apk>", file=sys.stderr)
        return 2
    target = sys.argv[1]
    strings = set()
    dex_count = 0
    for name, blob in load_main_dexes(target):
        dex_count += 1
        try:
            strings.update(read_dex_strings(blob))
        except ValueError as e:
            print(f"FAIL: {name}: {e}")
            return 1
    if dex_count == 0:
        print(f"FAIL: no classes*.dex found in {target}")
        return 1
    failures = [s for s in REQUIRED_STRINGS if s not in strings]
    for s in REQUIRED_STRINGS:
        if s in strings:
            print(f"PASS: main dex contains {s!r}")
        else:
            print(
                f"FAIL: main dex is missing {s!r} "
                "(R8 renamed/stripped the Concord JNI contract; "
                "see proguard-rules.pro)"
            )
    if failures:
        print(f"concord dex gate: {len(failures)} contract string(s) missing")
        return 1
    print("concord dex gate: all contract strings present")
    return 0


if __name__ == "__main__":
    sys.exit(main())
