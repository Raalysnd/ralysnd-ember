#!/usr/bin/env python3
"""Packaged-manifest privacy gate: no telemetry transport, no
unused merged permissions in the built APK.

Build 2209 (rescan2208-1218 lane B, LB1218-1/2/3): the 2208
packaged APK's merged manifest carried Google ML Kit's
datatransport (CCT/Firebase-logging) upload pipeline —
TransportBackendDiscovery + JobInfoSchedulerService +
AlarmManagerSchedulerBroadcastReceiver — plus three merged
permissions no Ember source uses (ACCESS_LOCAL_NETWORK,
SCHEDULE_EXACT_ALARM, FOREGROUND_SERVICE_SYSTEM_EXEMPTED).
None of it exists in any source file; every prior source-scoped
scan read clean while the shipped artifact phoned home. The
source manifest now strips all six at merge time
(tools:node="remove" in
app/android/app/src/main/AndroidManifest.xml); this gate parses
the PACKAGED binary AndroidManifest.xml (AXML) so a transitive
SDK can never re-enter silently — a source grep cannot see
this class, the artifact can.

Asserts on the built APK:
  FAIL  any component (activity/service/receiver/provider/
        activity-alias) under com.google.android.datatransport
  FAIL  any meta-data naming a datatransport backend
        (backend:com.google.android.datatransport.*)
  FAIL  ACCESS_LOCAL_NETWORK, SCHEDULE_EXACT_ALARM, or
        FOREGROUND_SERVICE_SYSTEM_EXEMPTED requested
  FAIL  CAMERA missing (the QR scanner's runtime permission —
        its absence means the strip over-reached)
  FAIL  MlKitInitProvider or MlKitComponentDiscoveryService
        missing (ML Kit barcode init the scanner needs; their
        absence means the strip broke the scanner)
  FAIL  firebase_analytics_collection_deactivated meta-data
        missing or not true (the documented opt-out lock)
Dex remnants: ML Kit classes still reference the transport
API in bytecode, so datatransport material legitimately
remains in classes*.dex — what must not remain is a manifest
component that can discover a backend or schedule an upload.
Build 2212 (rescan 2211 L4), wording corrected build 2213
(rescan 2212): the 2211 APK's remnant was measured at
exactly 1 counted reference, but it is NOT only a registrar
string — the CctBackendFactory class definition is present
in dex and backend-discovery reflection code exists that
could instantiate it by name (enableFirelog is a field name
in ML Kit's own options class). What this gate proves is
the packaged-manifest side: no discovery service, no
upload scheduler, no backend meta-data — no upload path
proven from the artifact. It does not prove the dex
remnants inert. The gate FAILs above a small ceiling
(MAX_DEX_REFS, unchanged) so the remnant can never grow
back into a real transport surface unnoticed; removing the
transitive dependency was judged unsafe for the QR scanner
runtime, which this gate cannot prove.

Usage: check-packaged-manifest.py <apk>
Exit 0 = pass, 1 = a forbidden entry is packaged (or a required
one is gone), 2 = the APK/manifest could not be parsed.
"""

import struct
import sys
import zipfile

FORBIDDEN_PERMISSIONS = (
    "android.permission.ACCESS_LOCAL_NETWORK",
    "android.permission.SCHEDULE_EXACT_ALARM",
    "android.permission.FOREGROUND_SERVICE_SYSTEM_EXEMPTED",
)
FORBIDDEN_COMPONENT_PREFIX = "com.google.android.datatransport"
REQUIRED_PERMISSIONS = ("android.permission.CAMERA",)
REQUIRED_COMPONENTS = (
    "com.google.mlkit.common.internal.MlKitInitProvider",
    "com.google.mlkit.common.internal.MlKitComponentDiscoveryService",
)
# Build 2240 (scan H2): the WHOLE packaged Google surface is
# allowlisted — exactly the three components the bundled
# ML Kit barcode engine needs (init provider, component
# discovery, inert Play-services resolution activity), all
# exported=false in the 2239 APK. Any other com.google.*
# component, or one of these turning exported, fails the
# gate: the residual GMS/ML Kit presence stays named and
# locked at this size, never silently growing. Removing
# ML Kit itself would break QR scanning (no alternative
# scanner is in the tree); that residual is documented in
# the manifest comment and the 2240 progress report.
ALLOWED_GOOGLE_COMPONENTS = frozenset(REQUIRED_COMPONENTS + (
    "com.google.android.gms.common.api.GoogleApiActivity",
))
MAX_DEX_REFS = 2
COMPONENT_TAGS = ("activity", "activity-alias", "service",
                  "receiver", "provider")


def parse_string_pool(data, off, header_size):
    """Return the AXML string pool at chunk offset `off`."""
    count, _styles, flags, strings_start = struct.unpack_from(
        "<IIII", data, off + 8)
    utf8 = bool(flags & 0x100)
    strings = []
    for i in range(count):
        (rel,) = struct.unpack_from(
            "<I", data, off + header_size + 4 * i)
        p = off + strings_start + rel
        if utf8:
            # Two length fields (UTF-16 length, then UTF-8
            # length), each 1-2 bytes with the high bit as
            # continuation.
            for _ in range(2):
                first = data[p]
                if first & 0x80:
                    length = ((first & 0x7F) << 8) | data[p + 1]
                    p += 2
                else:
                    length = first
                    p += 1
            strings.append(
                data[p:p + length].decode("utf-8", "replace"))
        else:
            (length,) = struct.unpack_from("<H", data, p)
            p += 2
            if length & 0x8000:
                (low,) = struct.unpack_from("<H", data, p)
                length = ((length & 0x7FFF) << 16) | low
                p += 2
            strings.append(data[p:p + 2 * length].decode(
                "utf-16-le", "replace"))
    return strings


def parse_axml(data):
    """Parse binary AndroidManifest.xml into a list of
    (tag, {attr_name: value}) for every start element.
    Attribute values are strings where the pool carries them,
    booleans for typed boolean values, ints otherwise."""
    if len(data) < 8:
        raise ValueError("manifest too short")
    magic, _header, _size = struct.unpack_from("<HHI", data, 0)
    if magic != 0x0003:  # RES_XML_TYPE
        raise ValueError(f"not AXML (magic {magic:#06x})")
    strings = []
    elements = []
    off = 8
    while off + 8 <= len(data):
        chunk_type, header_size, chunk_size = struct.unpack_from(
            "<HHI", data, off)
        if chunk_size < 8 or off + chunk_size > len(data):
            raise ValueError(f"bad chunk at {off}")
        if chunk_type == 0x0001:  # RES_STRING_POOL_TYPE
            strings = parse_string_pool(data, off, header_size)
        elif chunk_type == 0x0102:  # RES_XML_START_ELEMENT_TYPE
            def s(idx):
                return strings[idx] if 0 <= idx < len(strings) \
                    else f"#{idx}"
            _ns, name_idx = struct.unpack_from("<ii", data, off + 16)
            attr_start, attr_size, attr_count = struct.unpack_from(
                "<HHH", data, off + 24)
            attrs = {}
            for i in range(attr_count):
                a = off + 16 + attr_start + i * attr_size
                _ans, aname_idx, raw_idx = struct.unpack_from(
                    "<iii", data, a)
                data_type = data[a + 15]
                (value,) = struct.unpack_from("<i", data, a + 16)
                if raw_idx != -1:
                    attrs[s(aname_idx)] = s(raw_idx)
                elif data_type == 0x12:  # TYPE_INT_BOOLEAN
                    attrs[s(aname_idx)] = value != 0
                elif data_type == 0x03:  # TYPE_STRING
                    attrs[s(aname_idx)] = s(value)
                else:
                    attrs[s(aname_idx)] = value
            elements.append((s(name_idx), attrs))
        off += chunk_size
    if not strings or not elements:
        raise ValueError("no string pool or no elements parsed")
    return elements


def main(argv):
    if len(argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    apk_path = argv[1]
    try:
        with zipfile.ZipFile(apk_path) as z:
            names = z.namelist()
            if "AndroidManifest.xml" not in names:
                print("FAIL: APK has no AndroidManifest.xml",
                      file=sys.stderr)
                return 2
            elements = parse_axml(z.read("AndroidManifest.xml"))
            dex_hits = 0
            for name in names:
                if name.startswith("classes") \
                        and name.endswith(".dex"):
                    dex_hits += z.read(name).count(
                        b"com/google/android/datatransport")
    except (OSError, ValueError, zipfile.BadZipFile,
            struct.error, IndexError) as e:
        print(f"FAIL: cannot parse {apk_path}: {e}",
              file=sys.stderr)
        return 2

    permissions = [a.get("name") for tag, a in elements
                   if tag == "uses-permission"]
    components = [a.get("name") for tag, a in elements
                  if tag in COMPONENT_TAGS]
    component_attrs = [a for tag, a in elements
                       if tag in COMPONENT_TAGS]
    metadata = {a.get("name"): a.get("value")
                for tag, a in elements if tag == "meta-data"}

    failures = []
    for comp in components:
        if comp and comp.startswith(FORBIDDEN_COMPONENT_PREFIX):
            failures.append(
                f"datatransport component packaged: {comp}")
    for meta_name in metadata:
        if meta_name and "datatransport" in meta_name:
            failures.append(
                f"datatransport meta-data packaged: {meta_name}")
    for perm in FORBIDDEN_PERMISSIONS:
        if perm in permissions:
            failures.append(f"unused merged permission packaged: "
                            f"{perm}")
    for perm in REQUIRED_PERMISSIONS:
        if perm not in permissions:
            failures.append(f"required permission missing: {perm} "
                            f"(QR scanner)")
    for comp in REQUIRED_COMPONENTS:
        if comp not in components:
            failures.append(f"required ML Kit component missing: "
                            f"{comp} (scanner init)")
    for attrs in component_attrs:
        comp = attrs.get("name") or ""
        if comp.startswith("com.google."):
            if comp not in ALLOWED_GOOGLE_COMPONENTS:
                failures.append(
                    f"unallowlisted Google component packaged: "
                    f"{comp} (scan H2 surface lock)")
            elif attrs.get("exported") is True or \
                    attrs.get("exported") == "true":
                failures.append(
                    f"allowlisted Google component exported: "
                    f"{comp} (scan H2 surface lock)")
    analytics_enabled = metadata.get(
        "firebase_analytics_collection_enabled")
    if analytics_enabled is not False and \
            analytics_enabled != "false":
        failures.append(
            "firebase_analytics_collection_enabled meta-data "
            f"missing/not false (got {analytics_enabled!r})")
    deactivated = metadata.get(
        "firebase_analytics_collection_deactivated")
    if deactivated is not True and deactivated != "true":
        failures.append(
            "firebase_analytics_collection_deactivated meta-data "
            f"missing/not true (got {deactivated!r})")

    print(f"packaged manifest: {len(permissions)} permissions, "
          f"{len(components)} components, "
          f"{len(metadata)} meta-data entries")
    print(f"info: datatransport class references in dex: "
          f"{dex_hits} (ceiling {MAX_DEX_REFS}: the "
          f"CctBackendFactory class definition + discovery "
          f"reflection remain in dex; no manifest entry or "
          f"upload path is proven — the manifest components "
          f"that could run a transport are what this gate "
          f"forbids)")
    if dex_hits > MAX_DEX_REFS:
        failures.append(
            f"datatransport dex references grew to {dex_hits} "
            f"(ceiling {MAX_DEX_REFS}) — transport surface "
            f"creeping back")
    if failures:
        for failure in failures:
            print(f"FAIL: {failure}", file=sys.stderr)
        return 1
    print("PASS: no datatransport components/meta-data, no "
          "unused merged permissions, scanner surface intact")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
