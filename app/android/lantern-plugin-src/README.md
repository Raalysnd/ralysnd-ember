# Lantern plugin dexes — provenance and rebuild (build 2129, core v11.0.1 in 2229)

The Lantern engine's Java side ships as two dex assets, loaded by
`LanternVpnService` (:lantern process) through a child-first
`DexClassLoader` — the plugin-dex pattern. A compile-time AAR is
not possible: the bindings' `go.*` classes would collide with the
Mozilla `core.aar`'s `go.*` in the main dex.

## assets/lantern-plugin.dex — the official bindings (trust chain)

Contents: `go.*` + `lantern.io.*` (237 classes) — the official
Lantern Android **v11.0.1** app's own gomobile bindings, taken
from the official APK (`org.getlantern.lantern`, versionName
exactly 11.0.1, versionCode 566772377; APK sha256
fa680e430ed6ba358f5e01c719d8e0a549a833da4d96c374abbf83f51bfc69fe,
== GitHub's published asset digest for `lantern-installer.apk`
in the getlantern/lantern v11.0.1 release, 2026-12-17; updated
in build 2229 from v10.0.5-beta.1, owner order 2026-12-22).

Build steps (2026-12-22, tooling: baksmali/smali 2.5.2 from
Maven Central):

1. Extract `classes4.dex` from the official APK (in v11 the
   `go/*` + `lantern/*` bindings all live there; classes.dex /
   classes2.dex / classes3.dex hold none of them).
2. `baksmali disassemble`; keep only `go/` and `lantern/`
   (237 classes: go 14, lantern/io/libbox 210,
   lantern/io/mobile 2, lantern/io/utils 11).
3. ONE disclosed patch, in `go/Seq.smali`:
   `const-string v0, "gojni"` → `const-string v0, "lantern_gojni"`
   — the bindings must load the renamed native library, never
   Mozilla's `libgojni.so`.
4. `smali assemble` the staging tree → `lantern-plugin.dex`
   (234,672 B, sha256
   aa2d5633702a77e041d4ccbb078dae0570d0636ef336e5ecf874cd128d4fad5f).
   Round-trip check: baksmali of the produced dex is
   smali-identical to the staging tree.

API delta v10.0.5-beta.1 → v11.0.1 (checked class by class
against the old plugin dex): every `Mobile.*` method the bridge
calls exists with the same signature (additions only:
clearSplitTunnelApps, findConnectionOwner, getUsageStats,
helperCall, normalizeSplitTunnelWebsite, resetUsageStats,
restartVPN, setSnapshotPolling, switchSplitTunnelPolicy);
`Opts`, `PrivateServerEventListener`, `FlutterEvent(Emitter)`
unchanged. `PlatformInterface` gained 13 abstract methods
(cancelNotification, checkPlatformShell, start/closeNeighbor-
Monitor, createBridge, lookupSFTPServer, lookupUser,
openShellSession, readSystemSSHHostKey, registerMyInterface,
tailscaleHostname, usePlatformBridge, usePlatformShell) —
implemented in LanternEngine in the official client's own
unsupported/no-op/false shape. `InterfaceUpdateListener` gained
updateNetworkPath; `TunOptions.getDNSServerAddress()` now
returns StringIterator with a new getDNSMode() (the bridge does
not call either — the user's DNS wins in openTun);
`NetworkInterface` gained gateway accessors (unused).

## assets/lantern-bridge.dex — Ember's own bridge

Contents: `com.ralysnd.ember.lanternplugin.LanternEngine` (+ its
inner classes) — Ember's libbox `PlatformInterface` bridge,
source in this directory (`LanternEngine.java`), modelled on
LML's decompiled LanternEngine with Ember's Builder values and
per-app logic.

Rebuild (build 2198, audit H5): CI recompiles this dex on
every build via `scripts/build-lantern-bridge.sh` — `javac`
against the compile-time stubs in `stubs/` (signatures from
the shipped plugin dex), `d8 --min-api 26`, then a
verification pass that every `lantern.io` reference in the
built dex exists in `lantern-plugin.dex` before installing
over the asset. Source edits now reach the APK; a stub or
signature drift fails CI instead of shipping stale. The
committed asset remains the fallback for local builds that
do not run the script. The version pin `11.0.1`
(appVersion + plugin dex + native lib) is the official
core's own — it moves only with a new official core.

## Native libraries (jniLibs/arm64-v8a)

- `liblantern_gojni.so` — the official v11.0.1 APK's
  `lib/arm64-v8a/libgojni.so`, byte-identical (91,289,000 B,
  sha256
  730d3a9de290da06945b1e88d44b77cfc6068c7c851386af0ae6a84e8f4beee7),
  renamed only. Its DT_NEEDED no longer includes
  `libc++_shared.so` (liblog/libandroid/libdl/libm/libc only).
- `libc++_shared.so` — byte-identical from the official
  v10.0.5-beta.1 APK (sha256
  cd61762848882a16c8244c964a6f396c0caa0b440588a210ce9cc4ab0e6d9f0c),
  kept packaged in 2229 so the packaged set and its gates do
  not churn; nothing else DT_NEEDEDs it.

Both are pinned `keepDebugSymbols` in `build.gradle.kts` so AGP
never strips them.
