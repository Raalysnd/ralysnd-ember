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
import hashlib
import os
import pathlib
import re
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


_DEX_STRINGS_CACHE = {}


def read_dex_strings(data):
    """Return the string table of one dex blob (cached by
    identity: the 2205 gate looks up ~80 classes in the same
    dex, and reparsing the string table each time dominated
    the runtime)."""
    cached = _DEX_STRINGS_CACHE.get(id(data))
    if cached is not None and cached[0] is data:
        return cached[1]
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
    _DEX_STRINGS_CACHE[id(data)] = (data, strings)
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


# ---------------------------------------------------------------------------
# Build 2205 (scan findings 30, 71, 73, 76, 77, 78, 95-97 +
# libc++_shared deferral): the gate grows from the Concord
# contract to the whole packaged native/dex contract. The
# 2204 scan found this gate covered only 4 of 67 Gson DTOs
# and none of: OpenVPN by-name callbacks, Concord RPC
# protocol strings, Arena enum persistence, SONAME
# collisions, 16 KB alignment, byte-exact provenance of
# vendored .so files, or DT_NEEDED satisfaction.
# ---------------------------------------------------------------------------

# OpenVPN: native code resolves Session callbacks by name and
# the external entry points bind by class+method name
# (proguard-rules.pro, build 2028). Gate every one DEFINED.
REQUIRED_DEFINED.update({
    "Lcom/ralysnd/ember/OpenVpnNative;": [
        "apiVersion", "evaluate", "create", "run", "stop",
        "release", "setBreadcrumbFile"],
    "Lcom/ralysnd/ember/OpenVpnService$Session;": [
        "configureTun", "addAddress", "addRoute", "addDns",
        "addSearchDomain", "establishTun", "onCoreEvent",
        "onCoreTraffic", "onCoreLog"],
})

# Concord RPC protocol strings (ConcordCore.kt): the JSON-RPC
# method names and option keys the Rust core dispatches on.
# R8 must not strip the code paths carrying them.
REQUIRED_STRINGS += [
    "core.hello", "core.init", "config.apply",
    "protocol", "overlay", "skipCertVerify",
    # libam-go is loaded by this name from wgtunnel's Java
    # (scan finding 96: its exports looked orphaned because
    # nothing DT_NEEDEDs it — the load is by name).
    "am-go",
]

# Arena enums persist by constant NAME (ArenaModels.kt
# toJson/from via .name/valueOf). 2204's dex had NO class_def
# for any of the three (R8 renamed/inlined them; finding 97).
# proguard-rules.pro now keeps them; gate descriptor+constants.
REQUIRED_ENUM_FIELDS = {
    "Lcom/ralysnd/ember/arena/ArenaMode;": ["QUICK", "FULL"],
    "Lcom/ralysnd/ember/arena/ArenaFail;": [
        "NOT_INSTALLED", "NO_CONFIG", "INVALID", "UNREACHABLE",
        "TLS_REFUSED", "NO_RESPONSE"],
    "Lcom/ralysnd/ember/arena/Category;": [
        "OVERALL", "LATENCY", "SPEED", "STABLE", "REACH"],
}

# Deleted in 2205 (finding 77): must stay out of the dex.
FORBIDDEN_STRINGS = [
    "Lcom/ralysnd/ember/PsiphonBoxCore;",
    "libpsiphonbox.so",
]


def source_gson_contract(root):
    """Derive the full Gson DTO contract from Kotlin source.

    Returns {descriptor: (fields, serialized_names)} for every
    data class in the three Gson model files (67 DTOs at
    2205: StudioDtos 54 + MlmApiModels 9 + StudioHttpApi
    nested Pool*Dto 4), or None when the source tree is not
    beside the script (packaged-APK-only invocation)."""
    base = (root / "app/android/app/src/main/kotlin/com/"
            "ralysnd/ember/arena")
    if not base.is_dir():
        return None
    contract = {}
    for fname, nested in (("StudioDtos.kt", False),
                          ("MlmApiModels.kt", False),
                          ("StudioHttpApi.kt", True)):
        text = (base / fname).read_text(encoding="utf-8")
        for m in re.finditer(r"data class (\w+)\s*\(", text):
            i, depth, j = m.end() - 1, 0, m.end() - 1
            while j < len(text):
                if text[j] == "(":
                    depth += 1
                elif text[j] == ")":
                    depth -= 1
                    if depth == 0:
                        break
                j += 1
            body = text[i:j + 1]
            if nested and "SerializedName" not in body:
                continue
            desc = ("Lcom/ralysnd/ember/arena/"
                    + ("StudioHttpApi$" if nested else "")
                    + m.group(1) + ";")
            contract[desc] = (
                re.findall(r"\b(?:val|var)\s+(\w+)\s*:", body),
                re.findall(r'SerializedName\("([^"]+)"\)', body),
            )
    return contract


# --- packaged native (.so) contract ---------------------------------------

# Finding 71: 16 KB page alignment. Every packaged library
# must be >=16 KB aligned EXCEPT these two recorded
# exceptions, pinned to EXACTLY 4096 below.
#
# Residual proof (2205 round 2, re-measured on the vendored
# bytes): libsingbox.so PT_LOAD aligns 0x1000 with segment
# offsets/vaddrs NOT 16 KB-congruent (off%16K 0x33f0/0x3540/
# 0xa0 vs va%16K 0x3f0/0x1540/0x30a0); libwstunnel.so the
# same (0x3c00/0x1fb0/0xdf0 vs 0xc00/0x3fb0/0x3df0). A
# header p_align rewrite would therefore be a lie the
# 16 KB loader still rejects — only a relink fixes them.
# Relink is not available without a regression: both are
# OFFICIAL upstream release binaries (sing-box v1.14.4,
# wstunnel v11.1.0; app/PROVENANCE.md). A sing-box
# self-build was already tried and discarded — its Naive
# outbound dies with "cronet: library not found" because
# the upstream CI bundles cronet-go's native library and a
# plain go build does not (engines/singbox/PROVENANCE.md);
# wstunnel has no source in the workspace at all (binary +
# release tarball only). So: allowlisted LOUDLY (warning
# every build), any NEW 4 KB library fails, an exception
# at any align other than exactly 4096 fails, and an
# exception becoming >=16384 fails on the stale entry.
# On a 16 KB-page device these two sidecars (sing-box
# protocols, WG-over-wstunnel) will not exec; every other
# engine is unaffected. Fix = upstream 16 KB release or a
# cronet-complete sing-box build, then delete the entry.
ALIGN_16K_EXCEPTIONS = {"libsingbox.so", "libwstunnel.so"}

# Finding 95: libraries with no DT_SONAME. Identity is then
# the load path, so loading the same file by two paths can
# create two runtimes. The recorded set is classified:
# subprocess executables (exec'd, never dlopened — SONAME is
# meaningless) and gomobile/JNI libraries loaded exactly
# once by loadLibrary name in their process. A NEW
# SONAME-less library fails until classified here; a listed
# library gaining a SONAME fails as a stale entry.
NO_SONAME_RECORDED = {
    # exec'd subprocess cores (SubprocessCore / ProcessBuilder)
    "libaether.so", "libdnscrypt.so", "libdnstt.so",
    "libemberwarp.so", "libmieru.so", "libolcrtc.so",
    "libsenpai_lml.so", "libsingbox.so", "libsudokubox.so",
    "libtunlink.so", "libwstunnel.so", "libxray.so",
    "libzapret.so",
    # JNI/gomobile, single loadLibrary-by-name per process
    "libbox.so", "libgojni.so", "liblantern_gojni.so",
    "libpgjni.so", "liburcore.so",
    # Flutter engine + app + wgtunnel JNI helpers
    "libapp.so", "libam.so", "libam-quick.so",
}

SYSTEM_LIBS = {
    "libc.so", "libm.so", "libdl.so", "liblog.so",
    "libandroid.so", "libEGL.so", "libGLESv2.so",
    "libjnigraphics.so", "libz.so", "libstdc++.so",
    "libaaudio.so", "libmediandk.so", "libOpenSLES.so",
    "libvulkan.so", "libcamera2ndk.so", "libnativewindow.so",
}

# Finding 76: packaged bytes must equal vendored bytes.
# Sources: jniLibs/arm64-v8a/<lib> when present (in CI this
# includes the freshly built Concord pair), else the AAR
# entry for the gomobile libraries. libhevbridge.so is the
# one documented exception: CI rewrites its SONAME in place
# (finding 30) IN THE jniLibs WORKING COPY, before the
# build — so in CI the "vendored" reference this gate reads
# already carries the rewritten SONAME, while a local run
# reads the pristine vendored bytes. (CI 50027205875 failed
# exactly here: only the packaged side was normalised back,
# so packaged-pristine was compared against reference-
# patched.) Provenance for this one library is therefore
# byte-equality modulo that single SONAME string slot,
# canonicalised on BOTH sides; the separate SONAME check
# above still requires the packaged SONAME to be the
# rewritten one, so a missing rewrite still fails.
AAR_LIB_SOURCES = {
    "libgojni.so": ("app/android/app/libs/core.aar",
                    "jni/arm64-v8a/libgojni.so"),
    "libpgjni.so": ("app/android/app/libs/psiphon.aar",
                    "jni/arm64-v8a/libpgjni.so"),
    "liburcore.so": ("app/android/app/libs/urnetwork.aar",
                     "jni/arm64-v8a/liburcore.so"),
    "libbox.so": ("app/android/app/libs/libbox.aar",
                  "jni/arm64-v8a/libbox.so"),
}
HEVB_PACKAGED_SONAME = b"libhevbridge.so\x00nnel.so\x00"
HEVB_VENDORED_SONAME = b"libhev-socks5-tunnel.so\x00"


def hevbridge_provenance(actual, expected):
    """(ok, reason): packaged vs vendored libhevbridge.so,
    byte-equal modulo the one SONAME string slot.

    Each side must carry exactly one occurrence of exactly
    one of the two SONAME forms (pristine vendored, or the
    CI-rewritten form — CI patches the jniLibs copy in
    place, so the reference side may be either). That one
    occurrence is canonicalised to the vendored form on
    both sides and every other byte must match exactly.
    Any other count (a second string occurrence, both forms
    present, neither) fails loudly for re-measurement
    instead of being normalised away."""
    canon = []
    for label, blob in (("packaged", actual),
                        ("vendored", expected)):
        n_pkg = blob.count(HEVB_PACKAGED_SONAME)
        n_ven = blob.count(HEVB_VENDORED_SONAME)
        if n_pkg + n_ven != 1:
            return False, (
                f"{label} libhevbridge.so carries {n_pkg} "
                f"rewritten + {n_ven} vendored SONAME string "
                "occurrences, expected exactly one of one "
                "form (finding 30/76 — re-measure the "
                "SONAME slot before trusting provenance)")
        canon.append(blob.replace(HEVB_PACKAGED_SONAME,
                                  HEVB_VENDORED_SONAME, 1))
    if canon[0] != canon[1]:
        return False, (
            "packaged bytes != vendored bytes outside the "
            f"SONAME string slot ({len(actual)} vs "
            f"{len(expected)} B) — AGP strip or a stale "
            "binary (finding 76; keepDebugSymbols in "
            "build.gradle.kts)")
    return True, ""


def elf_info(data):
    """(max PT_LOAD align, SONAME, DT_NEEDED, defined, undef)
    for a 64-bit little-endian ELF, else None."""
    if len(data) < 64 or data[:4] != b"\x7fELF" or data[4] != 2:
        return None
    e_phoff, = struct.unpack_from("<Q", data, 32)
    e_phentsize, e_phnum = struct.unpack_from("<HH", data, 54)
    segs, dyn = [], None
    for i in range(e_phnum):
        off = e_phoff + i * e_phentsize
        p_type, = struct.unpack_from("<I", data, off)
        p_offset, p_vaddr, _p, p_filesz, _m, p_align = \
            struct.unpack_from("<QQQQQQ", data, off + 8)
        segs.append((p_type, p_offset, p_vaddr, p_filesz, p_align))
        if p_type == 2:
            dyn = (p_offset, p_filesz)
    align = max((a for t, _o, _v, _f, a in segs if t == 1),
                default=0)
    soname, needed = None, []
    if dyn:
        entries = [struct.unpack_from("<qQ", data, dyn[0] + 16 * j)
                   for j in range(dyn[1] // 16)]
        strtab = next((v for t, v in entries if t == 5), None)
        if strtab is not None:
            so = strtab
            for t, o, va, fs, _a in segs:
                if t == 1 and va <= strtab < va + fs:
                    so = o + (strtab - va)
                    break

            def dynstr(idx):
                end = data.index(b"\x00", so + idx)
                return data[so + idx:end].decode("utf-8", "replace")

            for tag, val in entries:
                if tag == 14:
                    soname = dynstr(val)
                elif tag == 1:
                    needed.append(dynstr(val))
    defined, undef = set(), set()
    e_shoff, = struct.unpack_from("<Q", data, 40)
    e_shentsize, e_shnum, _x = struct.unpack_from("<HHH", data, 58)
    secs = []
    for i in range(e_shnum):
        off = e_shoff + i * e_shentsize
        _name, typ = struct.unpack_from("<II", data, off)
        _addr, offset, size = struct.unpack_from("<QQQ", data, off + 16)
        link, _info = struct.unpack_from("<II", data, off + 40)
        entsize, = struct.unpack_from("<Q", data, off + 56)
        secs.append((typ, offset, size, link, entsize))
    for typ, offset, size, link, entsize in secs:
        if typ != 11 or not entsize:  # SHT_DYNSYM
            continue
        so = secs[link][1]
        for j in range(size // entsize):
            o = offset + j * entsize
            st_name, = struct.unpack_from("<I", data, o)
            st_shndx, = struct.unpack_from("<H", data, o + 6)
            if st_name:
                end = data.index(b"\x00", so + st_name)
                sym = data[so + st_name:end].decode("utf-8", "replace")
                (defined if st_shndx else undef).add(sym)
    return align, soname, needed, defined, undef


def native_gate(target, root):
    """Packaged .so contract. Returns list of failures."""
    if os.path.isdir(target):
        print("native gate: SKIP (directory target, no APK libs)")
        return []
    failures = []
    with zipfile.ZipFile(target) as z:
        lib_names = [n for n in z.namelist()
                     if n.startswith("lib/") and n.endswith(".so")]
        libs = {os.path.basename(n): z.read(n) for n in lib_names}
        abis = sorted({n.split("/")[1] for n in lib_names})
    # Finding 78/99: arm64-only is the recorded decision;
    # anything else packaged is a regression, and a second
    # ABI would ship engines that are silently unavailable.
    if abis != ["arm64-v8a"]:
        failures.append(f"packaged ABIs {abis} != ['arm64-v8a'] "
                        "(arm64-only decision, findings 78/99)")
    else:
        print(f"PASS: packaged libs are arm64-v8a only "
              f"({len(libs)} libraries)")
    infos = {}
    for name in sorted(libs):
        info = elf_info(libs[name])
        if info is None:
            failures.append(f"{name}: not a 64-bit ELF")
            continue
        infos[name] = info
    # Alignment (71).
    for name, (align, _s, _n, _d, _u) in sorted(infos.items()):
        if align >= 16384:
            if name in ALIGN_16K_EXCEPTIONS:
                failures.append(
                    f"{name}: now {align}-aligned; remove it from "
                    "ALIGN_16K_EXCEPTIONS (stale allowlist)")
        elif name in ALIGN_16K_EXCEPTIONS and align == 4096:
            print(f"WARNING: {name} is {align}-aligned (recorded "
                  "16 KB exception, finding 71 — needs an "
                  "upstream relink with max-page-size=16384)")
        elif name in ALIGN_16K_EXCEPTIONS:
            failures.append(
                f"{name}: recorded 16 KB exception is now "
                f"{align}-aligned, not the pinned 4096 — "
                "re-measure and update the residual record "
                "(finding 71)")
        else:
            failures.append(
                f"{name}: PT_LOAD align {align} < 16384 "
                "(breaks on 16 KB-page devices, finding 71)")
    print("PASS: 16 KB alignment (except recorded "
          f"{sorted(ALIGN_16K_EXCEPTIONS)})")
    # SONAME uniqueness + hevbridge (30) + recorded set (95).
    by_soname = {}
    for name, (_a, soname, _n, _d, _u) in infos.items():
        if soname:
            by_soname.setdefault(soname, []).append(name)
    for soname, names in sorted(by_soname.items()):
        if len(names) > 1:
            failures.append(
                f"SONAME {soname!r} shared by {sorted(names)} — "
                "the second to load gets the first's handle and "
                "its JNI_OnLoad never runs (finding 30)")
    hev = infos.get("libhevbridge.so")
    if hev is None:
        failures.append("libhevbridge.so missing from APK")
    elif hev[1] != "libhevbridge.so":
        failures.append(
            f"libhevbridge.so SONAME is {hev[1]!r}, expected "
            "'libhevbridge.so' (CI SONAME rewrite missing, "
            "finding 30)")
    else:
        print("PASS: libhevbridge.so SONAME rewritten, no "
              "SONAME collisions")
    no_soname = {n for n, i in infos.items() if not i[1]}
    for name in sorted(no_soname - NO_SONAME_RECORDED):
        failures.append(
            f"{name}: no DT_SONAME and not in the recorded "
            "classification (finding 95 — classify its load "
            "path or give it a SONAME)")
    for name in sorted(NO_SONAME_RECORDED - no_soname):
        if name in infos:
            failures.append(
                f"{name}: gained a SONAME; remove it from "
                "NO_SONAME_RECORDED (stale classification)")
    print(f"PASS: SONAME-less set matches the recorded "
          f"classification ({len(no_soname)} libraries)")
    # DT_NEEDED satisfaction + libc++_shared symbol subset.
    packaged_sonames = {i[1] for i in infos.values() if i[1]}
    packaged_files = set(libs)
    for name, (_a, _s, needed, _d, _u) in sorted(infos.items()):
        for need in needed:
            if (need not in SYSTEM_LIBS
                    and need not in packaged_sonames
                    and need not in packaged_files):
                failures.append(
                    f"{name}: DT_NEEDED {need} is neither a "
                    "system library nor packaged")
    cpp = infos.get("libc++_shared.so")
    if cpp is None:
        failures.append("libc++_shared.so missing (Concord and "
                        "Lantern both DT_NEEDED it)")
    else:
        for name in ("libconcord.so", "liblantern_gojni.so"):
            info = infos.get(name)
            if info is None:
                failures.append(f"{name} missing from APK")
                continue
            cxx_undef = {s for s in info[4] if s.startswith("_Z")}
            missing = sorted(cxx_undef - cpp[3])
            if missing:
                failures.append(
                    f"{name}: {len(missing)} C++ symbols not in "
                    f"the shipped libc++_shared.so: {missing[:5]}")
            else:
                print(f"PASS: {name} C++ symbols "
                      f"({len(cxx_undef)}) all in shipped "
                      "libc++_shared.so")
    # libam-go (96): loaded by name, exports must exist.
    am = infos.get("libam-go.so")
    if am is None:
        failures.append("libam-go.so missing from APK")
    elif not any(s.startswith("Java_com_wgtunnel_")
                 for s in am[3]):
        failures.append("libam-go.so exports no "
                        "Java_com_wgtunnel_* JNI symbols")
    else:
        print("PASS: libam-go.so present with wgtunnel JNI "
              "exports (loaded by name 'am-go')")
    # Byte-exact provenance (76).
    # Build 2224 (rescan 2223 Low D1): CI-built
    # libraries (libconcord/libconcordjni/libqeli/
    # libgojni) consult the recorded manifest
    # (app/native-provenance.json) — a LOCAL run
    # against a CI artifact compared the packaged
    # CI bytes against a stale/absent local copy
    # and false-failed (or skipped) exactly the
    # libraries provenance matters most for.
    manifest_hashes = {}
    manifest = root / "app" / "native-provenance.json"
    if manifest.is_file():
        try:
            import json as _json
            for lib in _json.loads(manifest.read_text()).get(
                    "libraries", []):
                if lib.get("name") and lib.get("sha256"):
                    manifest_hashes[lib["name"]] = lib["sha256"]
        except Exception as exc:  # unreadable manifest fails loudly
            failures.append(
                f"native-provenance.json unreadable: {exc}")
    checked = 0
    for name in sorted(libs):
        if name in manifest_hashes:
            checked += 1
            actual_hash = hashlib.sha256(libs[name]).hexdigest()
            if actual_hash != manifest_hashes[name]:
                failures.append(
                    f"{name}: packaged sha256 {actual_hash} != "
                    f"native-provenance.json {manifest_hashes[name]} "
                    "(CI-built library provenance, finding 76/D1)")
            continue
        src = (root / "app/android/app/src/main/jniLibs/"
               "arm64-v8a" / name)
        expected = None
        if src.is_file():
            expected = src.read_bytes()
        elif name in AAR_LIB_SOURCES:
            aar_rel, entry = AAR_LIB_SOURCES[name]
            aar = root / aar_rel
            if aar.is_file():
                with zipfile.ZipFile(aar) as z:
                    if entry in z.namelist():
                        expected = z.read(entry)
        if expected is None:
            continue
        actual = libs[name]
        checked += 1
        if name == "libhevbridge.so":
            ok, reason = hevbridge_provenance(actual, expected)
            if not ok:
                failures.append(f"{name}: {reason}")
            continue
        if hashlib.sha256(actual).digest() != \
                hashlib.sha256(expected).digest():
            failures.append(
                f"{name}: packaged bytes != vendored bytes "
                f"({len(libs[name])} vs {len(expected)} B) — "
                "AGP strip or a stale binary (finding 76; "
                "keepDebugSymbols in build.gradle.kts)")
    print(f"PASS: byte-exact provenance checked for {checked} "
          "vendored libraries")
    return failures


def main():
    if len(sys.argv) != 2:
        print("usage: check-concord-dex.py <apk>", file=sys.stderr)
        return 2
    target = sys.argv[1]
    root = pathlib.Path(__file__).resolve().parent.parent
    # Finding 73: derive the FULL Gson DTO contract (67 DTOs)
    # from source; the hand list above is only the fallback
    # when the source tree is absent.
    contract = source_gson_contract(root)
    if contract is not None:
        if len(contract) < 60:
            print(f"FAIL: source Gson contract parsed only "
                  f"{len(contract)} DTOs (expected >=60); the "
                  "parser or the model files changed shape")
            return 1
        for desc, (fields, _ser) in contract.items():
            REQUIRED_GSON_FIELDS[desc] = fields
        print(f"gson contract: {len(contract)} DTOs derived "
              "from source")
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
            for desc in list(REQUIRED_GSON_FIELDS) + \
                    list(REQUIRED_ENUM_FIELDS):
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
    dto_ok = 0
    for desc, names in REQUIRED_GSON_FIELDS.items():
        have = gson_fields.get(desc)
        bad_fields = [n for n in names
                      if have is None or n not in have]
        if bad_fields:
            gson_missing += [f"{desc} field {n}"
                             for n in bad_fields]
            print(f"FAIL: {desc} fields not defined: "
                  f"{bad_fields} (have="
                  f"{sorted(have) if have else have}; R8 "
                  "renamed/stripped; see proguard-rules.pro)")
        else:
            dto_ok += 1
    print(f"PASS: {dto_ok}/{len(REQUIRED_GSON_FIELDS)} Gson "
          "DTOs defined with every field")
    if contract is not None:
        ser_missing = sorted({
            s for _f, sers in contract.values() for s in sers
            if s not in strings})
        if ser_missing:
            gson_missing += [f"SerializedName {s}"
                             for s in ser_missing]
            print(f"FAIL: @SerializedName values missing from "
                  f"dex: {ser_missing}")
        else:
            print("PASS: every @SerializedName value present "
                  "in dex")
    if gson_missing:
        print(f"gson dex gate: {len(gson_missing)} item(s) missing")
        return 1
    # Arena enums (97) + deleted PsiphonBoxCore (77).
    enum_missing = []
    for desc, names in REQUIRED_ENUM_FIELDS.items():
        have = gson_fields.get(desc)
        for name in names:
            if have is None or name not in have:
                enum_missing.append(f"{desc} constant {name}")
    tail_failures = []
    if enum_missing:
        for m in enum_missing:
            print(f"FAIL: {m} not defined (R8 renamed/inlined "
                  "the enum; see proguard-rules.pro finding 97)")
        tail_failures += enum_missing
    else:
        print("PASS: Arena enums defined with every constant")
    forbidden = [s for s in FORBIDDEN_STRINGS if s in strings]
    if forbidden:
        print(f"FAIL: deleted contract still in dex: "
              f"{forbidden} (finding 77)")
        tail_failures += forbidden
    else:
        print("PASS: PsiphonBoxCore absent from dex")
    # Packaged native contract (30/71/76/78/95/96/libc++).
    native_failures = native_gate(target, root)
    if native_failures:
        for f in native_failures:
            print(f"FAIL: {f}")
        tail_failures += native_failures
    if tail_failures:
        print(f"packaged gate: {len(tail_failures)} failure(s)")
        return 1
    print("concord dex gate: contract strings present, callbacks static, "
          "by-name contracts defined, gson DTOs intact, "
          "native packaged contract intact")
    return 0


if __name__ == "__main__":
    sys.exit(main())
