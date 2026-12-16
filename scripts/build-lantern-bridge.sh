#!/usr/bin/env bash
# build-lantern-bridge.sh — rebuild lantern-bridge.dex from
# LanternEngine.java in CI (build 2198, audit H5).
#
# Before this, the bridge dex was a manual rebuild: edits to
# LanternEngine.java silently never reached the APK. CI now
# recompiles it on every build against compile-time stubs of
# the official bindings (app/android/lantern-plugin-src/stubs,
# signatures from the shipped lantern-plugin.dex) and
# verifies EVERY lantern.io method reference in the built dex
# against the shipped plugin dex's method table before
# installing it over the asset. Any mismatch fails the build
# loudly instead of shipping a stale or broken bridge
# (owner guard 2026-12-16: Lantern works — never ship an
# unverified bridge).
#
# Usage: build-lantern-bridge.sh [output-dex]
# Env: ANDROID_HOME (CI) or ANDROID_SDK_ROOT; javac on PATH.
set -eu
cd "$(dirname "$0")/.."
OUT="${1:-app/android/app/src/main/assets/lantern-bridge.dex}"
PLUGIN_DEX="app/android/app/src/main/assets/lantern-plugin.dex"
SRC_DIR="app/android/lantern-plugin-src"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
[ -n "$SDK" ] || { echo "ANDROID_HOME not set" >&2; exit 1; }
ANDROID_JAR=$(ls -d "$SDK"/platforms/android-*/android.jar | sort -V | tail -1)
D8=$(ls -d "$SDK"/build-tools/*/d8 | sort -V | tail -1)
[ -f "$ANDROID_JAR" ] && [ -x "$D8" ] || { echo "android.jar/d8 not found under $SDK" >&2; exit 1; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/classes" "$WORK/dex"
# shellcheck disable=SC2046
javac -cp "$ANDROID_JAR" -d "$WORK/classes" \
  $(find "$SRC_DIR/stubs" -name '*.java') \
  "$SRC_DIR/com/ralysnd/ember/lanternplugin/LanternEngine.java"
# Only Ember's bridge classes go into the dex — never stubs.
"$D8" --min-api 26 --lib "$ANDROID_JAR" --output "$WORK/dex" \
  "$WORK"/classes/com/ralysnd/ember/lanternplugin/*.class
BUILT="$WORK/dex/classes.dex"
[ -f "$BUILT" ] || { echo "d8 produced no classes.dex" >&2; exit 1; }

# Verify: every lantern.io reference in the built bridge must
# exist in the shipped plugin dex, and the bridge must define
# only com.ralysnd.ember.lanternplugin classes.
python3 - "$PLUGIN_DEX" "$BUILT" <<'PYEOF'
import struct, sys

def read_dex(path):
    data = open(path, 'rb').read()
    (ss, so, ts, to, ps, po, fs, fo, ms, mo, cs, co) = \
        struct.unpack_from('<12I', data, 56)
    def uleb(off):
        v = s = 0
        while True:
            b = data[off]; off += 1
            v |= (b & 0x7F) << s
            if not b & 0x80:
                return v, off
            s += 7
    strings = []
    for i in range(ss):
        (off,) = struct.unpack_from('<I', data, so + 4 * i)
        _n, p = uleb(off)
        end = data.index(b'\x00', p)
        strings.append(data[p:end].decode('utf-8', 'replace'))
    types = [strings[struct.unpack_from('<I', data, to + 4 * i)[0]]
             for i in range(ts)]
    protos = []
    for i in range(ps):
        _shorty, ret, params = struct.unpack_from('<III', data, po + 12 * i)
        plist = []
        if params:
            (n,) = struct.unpack_from('<I', data, params)
            plist = [types[struct.unpack_from('<H', data, params + 4 + 2 * j)[0]]
                     for j in range(n)]
        protos.append((types[ret], tuple(plist)))
    methods = set()
    for i in range(ms):
        cls, proto, name = struct.unpack_from('<HHI', data, mo + 8 * i)
        methods.add((types[cls], strings[name], protos[proto]))
    defined = [types[struct.unpack_from('<I', data, co + 32 * i)[0]]
               for i in range(cs)]
    return methods, defined

plugin_methods, _ = read_dex(sys.argv[1])
bridge_methods, bridge_defined = read_dex(sys.argv[2])
bad_defined = [c for c in bridge_defined
               if not c.startswith('Lcom/ralysnd/ember/lanternplugin/')
               and not c.startswith('Lcom/android/tools/r8/')]
if bad_defined:
    print(f"FAIL: bridge defines non-bridge classes: {bad_defined}", file=sys.stderr)
    sys.exit(1)
missing = sorted(m for m in bridge_methods
                 if m[0].startswith('Llantern/io/')
                 and m not in plugin_methods)
if missing:
    print("FAIL: bridge references lantern.io methods absent "
          "from the shipped plugin dex:", file=sys.stderr)
    for m in missing:
        print(f"  {m}", file=sys.stderr)
    sys.exit(1)
print(f"lantern-bridge verify: PASS "
      f"({len(bridge_defined)} classes, "
      f"{sum(1 for m in bridge_methods if m[0].startswith('Llantern/io/'))} "
      f"lantern.io refs all present in plugin dex)")
PYEOF

install -D -m 0644 "$BUILT" "$OUT"
echo "installed $OUT"
sha256sum "$OUT"
