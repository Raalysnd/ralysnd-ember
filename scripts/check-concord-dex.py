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

Build 2200: also asserts the four callbacks are STATIC
methods in the packaged dex. They are @JvmStatic in a
Kotlin object, so R8 emits them static (0x0019); the JNI
shim must resolve/call them with GetStaticMethodID /
CallStatic*Method. The 2197-2199 shim used instance
dispatch (GetMethodID / Call*Method), which ART aborts
on -- the connect-tap crash with Concord ON. If a future
change makes the callbacks instance methods again, this
gate fails so the shim is updated in the same build.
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

CALLBACKS = ["hostProtect", "hostResolveUid",
             "hostResolvePackage", "onConcordMessage"]
# Build 2201: other by-name contracts the JNI/R8 audit found
# renamed/stripped in the packaged dex (string presence is
# not enough; the method must be DEFINED under its name).
REQUIRED_DEFINED = {
    "Lhev/htproxy/TProxyService;": [
        "TProxyStartService", "TProxyStopService",
        "TProxyIsRunning", "TProxyGetStats"],
    "Lcom/ralysnd/ember/Tun2SocksManager;": ["logTun2Socks"],
    "Lcom/ralysnd/ember/SmartIranNative;": [
        "loadOutsideApps", "effectiveSets"],
    "Lcom/ralysnd/ember/SmartIranNative$EffectiveSets;": [
        "getInclude", "getExclude"],
}
ACC_STATIC = 0x0008

# Build 2202: Gson reflective DTO contract. Arena panels
# parse API JSON by reflection; R8 stripped @SerializedName
# annotations and renamed DTO classes/fields in 2201, so
# annotated fields parsed null. Gate the annotation
# descriptor, serialized names and defined DTO fields.
REQUIRED_GSON_STRINGS = [
    "Lcom/google/gson/annotations/SerializedName;",
    "limit_gb", "daily_limit_gb", "proxy_ip", "quota_bytes",
    "Lcom/ralysnd/ember/arena/MlmUser;",
    "Lcom/ralysnd/ember/arena/UserDto;",
]
REQUIRED_GSON_FIELDS = {
    "Lcom/ralysnd/ember/arena/MlmUser;": [
        "username", "limitGb", "proxyIp", "usedBytes"],
    "Lcom/ralysnd/ember/arena/MlmUsersResponse;": [
        "users", "serverTime"],
    "Lcom/ralysnd/ember/arena/UserDto;": [
        "username", "groupId", "policy", "usage"],
    "Lcom/ralysnd/ember/arena/StudioHttpApi$PoolServerDto;": [
        "exitIp", "latencyMs"],
}


def class_field_names(data, descriptor):
    """{field_name} defined by one class, or None."""
    if len(data) < 112 or data[:4] != b"dex\n":
        return None
    strings = read_dex_strings(data)
    type_ids_size, type_ids_off = struct.unpack_from("<2I", data, 64)
    types = [strings[struct.unpack_from(
        "<I", data, type_ids_off + 4 * i)[0]]
        for i in range(type_ids_size)]
    field_ids_size, field_ids_off = struct.unpack_from(
        "<2I", data, 80)
    fields = []
    for i in range(field_ids_size):
        class_idx, _type, name_idx = struct.unpack_from(
            "<HHI", data, field_ids_off + 8 * i)
        fields.append((types[class_idx], strings[name_idx]))
    class_defs_size, class_defs_off = struct.unpack_from(
        "<2I", data, 96)

    def uleb(off):
        v, sh = 0, 0
        while True:
            b = data[off]; off += 1
            v |= (b & 0x7F) << sh
            if not (b & 0x80):
                return v, off
            sh += 7

    for i in range(class_defs_size):
        f = struct.unpack_from("<8I", data, class_defs_off + 32 * i)
        if types[f[0]] != descriptor:
            continue
        if f[6] == 0:
            return set()
        off = f[6]
        sf, off = uleb(off)
        inf, off = uleb(off)
        _direct, off = uleb(off)
        _virtual, off = uleb(off)
        names = set()
        for count in (sf, inf):
            idx = 0
            for _ in range(count):
                diff, off = uleb(off)
                _access, off = uleb(off)
                idx += diff
                names.add(fields[idx][1])
        return names
    return None


def class_method_flags(data, descriptor):
    """{method_name: access_flags} for one class, or None."""
    if len(data) < 112 or data[:4] != b"dex\n":
        return None
    strings = read_dex_strings(data)
    type_ids_size, type_ids_off = struct.unpack_from("<2I", data, 64)
    types = []
    for i in range(type_ids_size):
        (idx,) = struct.unpack_from("<I", data, type_ids_off + 4 * i)
        types.append(strings[idx])
    method_ids_size, method_ids_off = struct.unpack_from("<2I", data, 88)
    methods = []
    for i in range(method_ids_size):
        class_idx, _proto, name_idx = struct.unpack_from(
            "<HHI", data, method_ids_off + 8 * i)
        methods.append((types[class_idx], strings[name_idx]))
    class_defs_size, class_defs_off = struct.unpack_from("<2I", data, 96)

    def uleb(off):
        v, sh = 0, 0
        while True:
            b = data[off]; off += 1
            v |= (b & 0x7F) << sh
            if not (b & 0x80):
                return v, off
            sh += 7

    for i in range(class_defs_size):
        fields = struct.unpack_from("<8I", data, class_defs_off + 32 * i)
        class_idx, class_data_off = fields[0], fields[6]
        if types[class_idx] != descriptor:
            continue
        if class_data_off == 0:
            return {}
        off = class_data_off
        _sf, off = uleb(off)
        _inf, off = uleb(off)
        direct_n, off = uleb(off)
        virtual_n, off = uleb(off)
        for _ in range(_sf + _inf):  # fields: idx_diff, access
            _, off = uleb(off); _, off = uleb(off)
        flags = {}
        for count in (direct_n, virtual_n):
            idx = 0
            for _ in range(count):
                diff, off = uleb(off)
                access, off = uleb(off)
                _code, off = uleb(off)
                idx += diff
                _cls, name = methods[idx]
                flags[name] = access
        return flags
    return None


def main():
    if len(sys.argv) != 2:
        print("usage: check-concord-dex.py <apk>", file=sys.stderr)
        return 2
    target = sys.argv[1]
    strings = set()
    dex_count = 0
    callback_flags = None
    defined = {}
    gson_fields = {}
    for name, blob in load_main_dexes(target):
        dex_count += 1
        try:
            strings.update(read_dex_strings(blob))
            found = class_method_flags(blob, "Lcom/ralysnd/ember/ConcordCore;")
            if found is not None:
                callback_flags = found
            for desc in REQUIRED_DEFINED:
                flags = class_method_flags(blob, desc)
                if flags is not None:
                    defined[desc] = flags
            for desc in REQUIRED_GSON_FIELDS:
                names = class_field_names(blob, desc)
                if names is not None:
                    gson_fields[desc] = names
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
    if callback_flags is None:
        print("FAIL: ConcordCore class_def not found in main dex")
        return 1
    bad = []
    for cb in CALLBACKS:
        access = callback_flags.get(cb)
        if access is None:
            bad.append(f"{cb} not a ConcordCore method")
        elif not (access & ACC_STATIC):
            bad.append(
                f"{cb} access={access:#06x} is NOT static; the JNI "
                "shim calls it via GetStaticMethodID/CallStatic*Method")
        else:
            print(f"PASS: {cb} is static (access={access:#06x})")
    if bad:
        for b in bad:
            print(f"FAIL: {b}")
        return 1
    missing = []
    for desc, names in REQUIRED_DEFINED.items():
        flags = defined.get(desc)
        for name in names:
            if flags is None or name not in flags:
                missing.append(f"{desc} {name} not defined")
            else:
                print(f"PASS: {desc} defines {name}")
    if missing:
        for m in missing:
            print(f"FAIL: {m} (R8 renamed/stripped; see proguard-rules.pro)")
        return 1
    gson_missing = [x for x in REQUIRED_GSON_STRINGS
                    if x not in strings]
    for x in REQUIRED_GSON_STRINGS:
        print(f"{'FAIL' if x in gson_missing else 'PASS'}: "
              f"gson contract string {x!r}")
    for desc, names in REQUIRED_GSON_FIELDS.items():
        have = gson_fields.get(desc)
        for name in names:
            if have is None or name not in have:
                gson_missing.append(f"{desc} field {name}")
                print(f"FAIL: {desc} field {name} not defined "
                      f"(have={sorted(have) if have else have}; "
                      "R8 renamed/stripped; see proguard-rules.pro)")
            else:
                print(f"PASS: {desc} defines field {name}")
    if gson_missing:
        print(f"gson dex gate: {len(gson_missing)} item(s) missing")
        return 1
    print("concord dex gate: contract strings present, callbacks static, "
          "by-name contracts defined, gson DTOs intact")
    return 0


if __name__ == "__main__":
    sys.exit(main())
