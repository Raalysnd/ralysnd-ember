#!/usr/bin/env bash
# Build 2182 — build the libbox plugin dexes.
#
# The libbox bindings must NEVER be compiled into the main
# dex (2182 cause: their go.* killed Mozilla's core at
# startup). They ship as two asset dexes, loaded ONLY in
# the :bridge process by BridgeVpnService's child-first
# DexClassLoader (the Lantern pattern):
#
#   assets/libbox-plugin.dex — go.* + io.nekohasekai.libbox.*
#     (the libbox AAR's classes.jar, converted with d8)
#   assets/libbox-bridge.dex — com.ralysnd.ember.bridgeplugin.*
#     (BridgeCore + BridgePlatformInterface + BridgeEngine,
#     compiled with kotlinc, converted with d8)
#
# Inputs (all pinned, nothing fetched):
#   libs/libbox.aar            — sing-box 1.14.4 libbox AAR
#                                (engines/singbox/PROVENANCE.md)
#   libbox-plugin-src/com/...  — the bridgeplugin sources
#   $ANDROID_HOME/build-tools/*/d8
#   kotlin-compiler-embeddable from the Gradle distribution
#     ($KOTLIN_JAR when set — CI, where there is no local
#     toolchain tree; otherwise the local toolchain path)
#   $ANDROID_HOME/platforms/android-37/android.jar
#
# Usage: ./build-libbox-plugin.sh [--check-only]
#   --check-only rebuilds into a temp dir and compares
#   against the shipped assets instead of overwriting them.
set -eu
cd "$(dirname "$0")"

SRC_DIR="$PWD"
APP_DIR="$SRC_DIR/../app"
LIBS_DIR="$APP_DIR/libs"
ASSETS_DIR="$APP_DIR/src/main/assets"
ANDROID_HOME="${ANDROID_HOME:-/home/hatch/workspace/ember-app/toolchain/android-sdk}"

D8="$(ls -d "$ANDROID_HOME"/build-tools/*/d8 | sort -V | tail -1)"
ANDROID_JAR="$(ls -d "$ANDROID_HOME"/platforms/android-*/android.jar | sort -V | tail -1)"
KOTLIN_JAR="${KOTLIN_JAR:-$(find /home/hatch/workspace/ember-app/toolchain/gradle-home/wrapper/dists -name 'kotlin-compiler-embeddable-*.jar' 2>/dev/null | head -1)}"
# stdlib ships beside the compiler in the Gradle lib/ dir,
# at the compiler's own version (2.2.21 in gradle-9.3.1).
KOTLIN_VER="$(basename "$KOTLIN_JAR" | sed -n 's/^kotlin-compiler-embeddable-\(.*\)\.jar$/\1/p')"
STDLIB_JAR="$(dirname "$KOTLIN_JAR")/kotlin-stdlib-${KOTLIN_VER:-2.2.21}.jar"

for f in "$D8" "$ANDROID_JAR" "$KOTLIN_JAR" "$STDLIB_JAR" "$LIBS_DIR/libbox.aar"; do
  [ -f "$f" ] || { echo "MISSING: $f" >&2; exit 1; }
done
# Name the toolchain in the log: D8/ANDROID_JAR are "newest
# installed" picks, so local and CI legitimately differ
# (local build-tools 36 vs CI 37 on run 50003389558 — d8 9.2
# there emits a LambdaMethod synthetic annotation class the
# 36 build does not). Without this line that failure is a
# blind hunt; with it, the delta is in the log.
echo "d8: $D8 ($("$D8" --version 2>/dev/null | head -1))"
echo "android.jar: $ANDROID_JAR"
echo "kotlin compiler: $KOTLIN_JAR"

CHECK_ONLY=0
[ "${1:-}" = "--check-only" ] && CHECK_ONLY=1

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# -- 1. libbox-plugin.dex: the AAR's classes.jar, whole, via d8 ----------
mkdir -p "$WORK/plugin" "$WORK/plugin/out"
unzip -o -q "$LIBS_DIR/libbox.aar" "classes.jar" -d "$WORK/plugin"
"$D8" --min-api 26 --lib "$ANDROID_JAR" \
  --output "$WORK/plugin/out" "$WORK/plugin/classes.jar"
mv "$WORK/plugin/out/classes.dex" "$WORK/libbox-plugin.dex"

# -- 2. libbox-bridge.dex: the bridgeplugin sources ------------------------
mkdir -p "$WORK/bridge/classes" "$WORK/bridge/out"
GRADLE_LIB="$(dirname "$KOTLIN_JAR")"
# kotlinc needs its whole lib/ dir (stdlib, reflect, script-runtime, trove4j, …).
java -cp "$GRADLE_LIB/*" org.jetbrains.kotlin.cli.jvm.K2JVMCompiler \
  -jvm-target 17 -no-stdlib -no-reflect \
  -cp "$ANDROID_JAR:$WORK/plugin/classes.jar:$STDLIB_JAR" \
  -d "$WORK/bridge/classes" \
  "$SRC_DIR"/com/ralysnd/ember/bridgeplugin/*.kt
# d8 takes jars, not a bare class directory — jar the compiled classes first.
(cd "$WORK/bridge/classes" && jar --create --file "$WORK/bridge/bridge.jar" .)
"$D8" --min-api 26 --lib "$ANDROID_JAR" --lib "$STDLIB_JAR" \
  --lib "$WORK/plugin/classes.jar" \
  --output "$WORK/bridge/out" "$WORK/bridge/bridge.jar"
mv "$WORK/bridge/out/classes.dex" "$WORK/libbox-bridge.dex"

# -- 3. Verify: class counts + package split --------------------------------
# NOTE: dex strings carry a ULEB128 length byte that `strings`
# renders as a leading printable char, so do NOT anchor (^).
count_in_dex() { # $1=dex $2=prefix
  strings "$1" | grep -c "L$2" || true
}
PLUGIN_GO="$(count_in_dex "$WORK/libbox-plugin.dex" 'go/')"
PLUGIN_BOX="$(count_in_dex "$WORK/libbox-plugin.dex" 'io/nekohasekai/libbox/')"
BRIDGE_PKG="$(count_in_dex "$WORK/libbox-bridge.dex" 'com/ralysnd/ember/bridgeplugin/')"
BRIDGE_GO="$(count_in_dex "$WORK/libbox-bridge.dex" 'go/')"
BRIDGE_BOX="$(count_in_dex "$WORK/libbox-bridge.dex" 'io/nekohasekai/libbox/')"
echo "libbox-plugin.dex: go=$PLUGIN_GO libbox=$PLUGIN_BOX"
echo "libbox-bridge.dex: bridgeplugin=$BRIDGE_PKG go=$BRIDGE_GO libbox=$BRIDGE_BOX"
[ "$PLUGIN_GO" -ge 12 ] || { echo "plugin dex is missing go.* classes" >&2; exit 1; }
[ "$PLUGIN_BOX" -ge 200 ] || { echo "plugin dex is missing libbox classes" >&2; exit 1; }
[ "$BRIDGE_PKG" -ge 3 ] || { echo "bridge dex is missing bridgeplugin classes" >&2; exit 1; }
# The bridge dex must DEFINE no go.* / libbox.* class (it may
# REFERENCE them — strings counts references too — so this
# check runs on the compiled class files, not the dex).
if ls "$WORK/bridge/classes"/go "$WORK/bridge/classes"/io 2>/dev/null | grep -q .; then
  echo "bridge classes contain go.* or io.* definitions" >&2; exit 1
fi
# Defined-class split, checked HERE (seconds) and not only
# by check-2182-gomobile.sh on the packaged APK (minutes
# later): the strings counts above cannot see a foreign
# DEFINED class — d8 9.2's LambdaMethod synthetic (build-
# tools 37, run 50003389558) sailed through them and failed
# the APK gate unnamed. Same rule as the gate: plugin =
# go.* + libbox.* only; bridge = bridgeplugin only, plus at
# most the one exact d8 LambdaMethod annotation class.
python3 - "$WORK/libbox-plugin.dex" "$WORK/libbox-bridge.dex" <<'PYEOF'
import struct, sys

def defined(path):
    data = open(path, 'rb').read()
    (s_sz, s_off, t_sz, t_off, _pr_sz, _pr_off, _f_sz, _f_off,
     _m_sz, _m_off, c_sz, c_off) = struct.unpack_from('<12I', data, 56)
    def uleb(off):
        v, s = 0, 0
        while True:
            b = data[off]; off += 1
            v |= (b & 0x7F) << s
            if not (b & 0x80):
                return v, off
            s += 7
    strings = []
    for i in range(s_sz):
        (off,) = struct.unpack_from('<I', data, s_off + 4 * i)
        _n, p = uleb(off)
        strings.append(data[p:data.index(b'\x00', p)].decode('utf-8', 'replace'))
    types = [strings[struct.unpack_from('<I', data, t_off + 4 * i)[0]]
             for i in range(t_sz)]
    return [types[struct.unpack_from('<I', data, c_off + 32 * i)[0]]
            for i in range(c_sz)]

plugin, bridge = defined(sys.argv[1]), defined(sys.argv[2])
foreign = [c for c in plugin
           if not c.startswith(('Lgo/', 'Lio/nekohasekai/libbox/'))]
if foreign:
    sys.exit(f"libbox-plugin.dex defines foreign classes: {sorted(foreign)}")
ALLOWED = {'Lcom/android/tools/r8/annotations/LambdaMethod;'}
foreign = [c for c in bridge
           if not c.startswith('Lcom/ralysnd/ember/bridgeplugin/')
           and c not in ALLOWED]
synthetics = [c for c in bridge if c in ALLOWED]
if foreign or len(synthetics) > 1:
    sys.exit(f"libbox-bridge.dex defines foreign classes: {sorted(foreign)}"
             + (f" (duplicate synthetic {synthetics})" if len(synthetics) > 1 else ""))
print(f"defined-class split OK: plugin={len(plugin)} bridge={len(bridge)}"
      f" (d8 synthetics={len(synthetics)})")
PYEOF

# -- 4. Ship (or compare) ----------------------------------------------------
sha256sum "$WORK/libbox-plugin.dex" "$WORK/libbox-bridge.dex"
if [ "$CHECK_ONLY" = 1 ]; then
  cmp "$WORK/libbox-plugin.dex" "$ASSETS_DIR/libbox-plugin.dex" \
    && cmp "$WORK/libbox-bridge.dex" "$ASSETS_DIR/libbox-bridge.dex" \
    && echo "CHECK-ONLY: shipped dexes are byte-identical to a fresh build"
else
  cp "$WORK/libbox-plugin.dex" "$WORK/libbox-bridge.dex" "$ASSETS_DIR/"
  echo "shipped to $ASSETS_DIR"
fi
