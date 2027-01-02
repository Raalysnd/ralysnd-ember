package com.ralysnd.ember

import android.app.ActivityManager
import android.app.Application
import android.content.Context
import android.os.Build
import android.os.Process

/**
 * Build 2068: the application's own class, present for one
 * reason — to install [CrashLog] before anything else in the
 * process can run. attachBaseContext is the earliest point
 * Android gives app code; the uncaught-exception handler is in
 * place from there on, ahead of every activity, service,
 * receiver, and provider in the process.
 *
 * Until this build the manifest resolved to the stock
 * android.app.Application (the packaged 2067 manifest's
 * android:name was literally "android.app.Application"), so
 * this class changes nothing else about startup: it is a plain
 * [Application] whose only work is the recorder install, and
 * [CrashLog.install] is idempotent and failure-proof.
 *
 * Build 2073: PsiphonVpnService now runs in its own process
 * (:psiphon — see the manifest), so this class is instantiated
 * once per process, and onCreate additionally records ONE
 * process-birth breadcrumb naming the process being born. A
 * future crash.log paste then discriminates the two deaths the
 * Psiphon investigation could not tell apart: a birth line for
 * the main process right after a Psiphon attempt means the
 * main process died and was relaunched; its absence (with only
 * the :psiphon birth, or none) means the main process survived.
 */
class EmberApplication : Application() {

    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
        // `base`, not `this`: this wrapper's own context is not
        // attached until super returns; the base context is
        // fully functional and is what install() needs.
        CrashLog.install(base)
    }

    override fun onCreate() {
        super.onCreate()
        // Idempotent: refreshes the remembered filesDir/label
        // and confirms the handler is installed.
        CrashLog.install(this)
        // Build 2073: one line per process start (see the class
        // doc). CrashLog.breadcrumb timestamps it and can never
        // throw, so the birth record cannot break the birth.
        CrashLog.breadcrumb(this, "process-birth ${currentProcessName()}")
        // Build 2104 (verification iteration 1, finding 1):
        // install the WG Tunnel backend eagerly in the MAIN
        // process. Its constructor is the only place
        // BackendRuntime.install runs, and the backend's own
        // services dereference that runtime when the system
        // restarts them — a lazy Dart-driven first build
        // would leave a fresh process crashing instead of
        // restoring. The :psiphon process never runs the
        // backend and skips this.
        if (currentProcessName() == packageName) {
            // Build 2183 (item 4): GUARDED — install() builds
            // TunnelBackend (BackendRuntime.install, file I/O,
            // provider, network monitor, always-on callback,
            // plus a coroutine restoring tunnels with a 15 s
            // timeout), and any of those steps can throw. An
            // uncaught throw in Application.onCreate kills the
            // process before the first frame — the 2181 crash
            // class. A failed backend install is recorded as a
            // breadcrumb and the app keeps starting; WireGuard
            // then builds its backend lazily on first use (or
            // not at all) instead of the app dying at birth.
            // See installWgBackendGuarded + WgBackendInstallGuardTest.
            installWgBackendGuarded(
                install = { WgTunnelEngine.install(this) },
                onFailure = { e ->
                    CrashLog.breadcrumb(
                        this,
                        "wg-backend install failed at birth: ${e.message}",
                    )
                },
            )
            // Build 2125 (audit A25-18 / P-25): reap helper
            // orphans at process birth. Each helper's
            // reapOrphan used to run only from its own
            // start(), so when Android killed the main
            // process mid-session, the orphaned helper kept
            // its loopback listener (and any egress) until
            // that same helper was next started —
            // potentially never. A pid file present at
            // birth in a fresh process is by construction
            // from a previous life. MAIN process only: the
            // :psiphon process must never reap the main
            // process's live helpers. Every reap is
            // failure-proof by design; the runCatching is
            // belt and braces — a sweep must never break a
            // birth.
            // 2205r2 (35): reap verdicts gate the config
            // sweep — a helper that survived its reap keeps
            // its config + pid record for the next attempt,
            // never an unsupervised listener with its
            // credential file deleted under it.
            // Build 2264 (B-M5): the reaps/sweeps below used
            // to run synchronously on the main thread in
            // onCreate, delaying first frame by every
            // orphan kill-wait. They now run on a background
            // executor; CONNECT (EngineClaim) waits bounded
            // on the latch instead, so a reap still cannot
            // race a just-started helper.
            startupExecutor.execute {
            try {
            val reapOk = mutableMapOf<String, Boolean>()
            fun reap(name: String, body: () -> Boolean) {
                reapOk[name] = runCatching { body() }.getOrDefault(false)
            }
            reap("singbox") { SingBoxCore.reapOrphan(this) }
            // Build 2135 (audit A34-03): the two
            // SubprocessCore families added in 2127 were
            // missing from this list — their orphans were
            // reaped only at their own next start(), so a
            // killed process left libzapret.so /
            // libsudokubox.so holding 127.0.0.1:20864 /
            // :20865 across restarts.
            reap("zapret") { ZapretCore.reapOrphan(this) }
            reap("sudokubox") { SudokuBoxCore.reapOrphan(this) }
            reap("trusttunnel") { TrustTunnelBoxCore.reapOrphan(this) }
            reap("mieru") { MieruCore.reapOrphan(this) }
            reap("dnscrypt") { DnsCryptCore.reapOrphan(this) }
            reap("dnstt") { DnsttCore.reapOrphan(this) }
            reap("olcrtc") { OlcrtcCore.reapOrphan(this) }
            reap("wstunnel") { WstunnelCore.reapOrphan(this) }
            reap("emberwarp") { EmberWarpCore.reapOrphan(this) }
            runCatching { AetherCore.reapOrphans(this) }
            // Build 2129 (Leg 3): the Senpai scanner — a
            // killed app's scan must not leak into the next
            // launch (its state file makes the run resumable
            // instead; see SenpaiCore).
            runCatching { SenpaiCore.reapOrphan(this) }
            // Build 2188 (strict-analysis A-1, privacy law):
            // sweep stale delay-test config files (full
            // profile credentials) that earlier builds left
            // in filesDir/xray/test/ indefinitely. At birth
            // no test instance of this process exists, so
            // every match is stale; MAIN process only, so
            // the :psiphon birth can never sweep under a
            // live main-process test. Guarded like the
            // reaps above — a sweep must never break a birth.
            runCatching { XrayTester.sweepStaleTestConfigs(this) }
            // Build 2189 (strict-analysis P-1, privacy law):
            // sweep stale gallery QR-pick cache copies
            // (qr-pick-*.img, full profile credentials)
            // earlier builds left in cacheDir indefinitely.
            // At birth no pick of this process exists, so
            // every match is stale; MAIN process only, so
            // the :psiphon birth can never sweep under a
            // live main-process pick. Guarded like the
            // sweeps above — never break a birth.
            runCatching { sweepStaleQrPicks(this) }
            // Build 2205 (scan 35): sweep plaintext sidecar
            // configs a killed process left behind. At
            // main-process birth no session of this process
            // exists and the orphan helpers were just
            // reaped above, so every generated config is
            // stale credential material (Concord/sing-box/
            // Sudoku/TrustTunnel/Mieru/OLCRTC). A fresh
            // connect rewrites the one it needs.
            runCatching { sweepStaleSidecarConfigs(this, reapOk) }
            } finally {
                startupReapsDone.countDown()
            }
            }
        } else {
            startupReapsDone.countDown()
        }
    }

    companion object {
        // Build 2264 (B-M5): background startup-work executor
        // + latch connect paths gate on (bounded).
        private val startupExecutor =
            java.util.concurrent.Executors.newSingleThreadExecutor { r ->
                Thread(r, "ember-startup-reaps").apply { isDaemon = true }
            }
        private val startupReapsDone =
            java.util.concurrent.CountDownLatch(1)

        /** Bounded wait for the startup orphan reaps.
         *  Never throws; a timeout proceeds (the reaps are
         *  best-effort and each helper also reaps at its
         *  own start). */
        fun awaitStartupReaps(timeoutMs: Long = 3_000) {
            try {
                startupReapsDone.await(
                    timeoutMs,
                    java.util.concurrent.TimeUnit.MILLISECONDS,
                )
            } catch (e: InterruptedException) {
                Thread.currentThread().interrupt()
            }
        }

        /**
         * Build 2183 (item 4): the guarded eager WG-backend
         * install — the seam [onCreate] calls, and the one
         * WgBackendInstallGuardTest drives. [install] is the
         * real [WgTunnelEngine.install] in production; the
         * test passes a throwing lambda. Returns true when
         * the backend installed, false when it threw (the
         * failure goes to [onFailure], never out of the
         * call — the app must reach its first frame either
         * way). The reporter is a parameter (not a direct
         * CrashLog call) so the test needs no Context.
         */
        internal fun installWgBackendGuarded(
            install: () -> Unit,
            onFailure: (Throwable) -> Unit,
        ): Boolean =
            runCatching { install() }.onFailure(onFailure).isSuccess

        /**
         * Build 2189 (strict-analysis P-1): one-time sweep
         * of stale gallery QR-pick copies at main-process
         * birth — the qr-pick-*.img files earlier builds
         * copied into cacheDir and never deleted (the
         * image is a profile share-link QR or pairing
         * code: full credentials, indefinite retention).
         * At birth no pick of THIS process exists yet, so
         * every match is stale by construction. Only the
         * qr-pick-*.img family is matched (prefix +
         * suffix, non-recursive); anything else in
         * cacheDir is untouched. Called guarded from
         * onCreate, main process only.
         */
        /** Build 2205 (scan 35): see the onCreate call. */
        internal fun sweepStaleSidecarConfigs(
            context: Context,
            reapOk: Map<String, Boolean> = emptyMap(),
        ) {
            // Build 2205 (scan 45): both the legacy filesDir
            // homes and the noBackupFilesDir session homes,
            // the Xray session config included. 2205r2 (35):
            // a helper whose orphan survived its reap keeps
            // its config (its listener is still supervised
            // by the pid record); in-process cores (Concord/
            // Xray) have no orphan and always sweep.
            fun allowed(rel: String): Boolean {
                val owner = rel.substringBefore('/')
                return when (owner) {
                    "concord", "xray" -> true
                    // 2205r3 (R2-16): unknown owner = no reap
                    // verdict = keep the config.
                    else -> reapOk[owner] ?: false
                }
            }
            for (base in listOf(context.filesDir, context.noBackupFilesDir)) {
                for (rel in listOf(
                    "concord/ember.yaml",
                    // Build 2205 (Concord audit): the merged
                    // profile Concord saves on apply carries
                    // the session's credentials; the state
                    // caches are session residue too.
                    "concord/config.yaml",
                    "concord/selected.bin",
                    "concord/fake-ip.cache",
                    "concord/fake-ip6.cache",
                    "singbox/config.json",
                    "sudokubox/config.json",
                    "trusttunnel/config.json",
                    "mieru/client-config.json",
                    "olcrtc/config.yaml",
                    // 2205r2 (35): was missing from the sweep.
                    "dnscrypt/dnscrypt-proxy.toml",
                    "xray/config.json",
                )) {
                    if (!allowed(rel)) continue
                    try {
                        java.io.File(base, rel).delete()
                    } catch (e: Throwable) {
                        // One undeletable file never stops the sweep.
                    }
                }
                if (allowed("mieru/x")) {
                    try {
                        java.io.File(base, "mieru/.config/mieru")
                            .deleteRecursively()
                    } catch (e: Throwable) {
                    }
                }
            }
        }

        internal fun sweepStaleQrPicks(context: Context) {
            val files = context.cacheDir.listFiles() ?: return
            for (file in files) {
                val name = file.name
                if (name.startsWith("qr-pick-") && name.endsWith(".img")) {
                    try {
                        file.delete()
                    } catch (e: Throwable) {
                        // One undeletable file never stops
                        // the sweep or the birth.
                    }
                }
            }
        }
    }

    /** This process's name ("com.ralysnd.ember" for the main
     *  process, "com.ralysnd.ember:psiphon" for the Psiphon
     *  service's), or "unknown" when the platform won't say. */
    private fun currentProcessName(): String {
        val named = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                getProcessName()
            } else {
                val manager =
                    getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
                manager?.runningAppProcesses
                    ?.firstOrNull { it.pid == Process.myPid() }
                    ?.processName
            }
        } catch (_: Throwable) {
            null
        }
        if (!named.isNullOrEmpty()) return named
        // Build 2104 (verification iteration 2, L1): on API
        // 26/27 — inside the new minSdk — the platform paths
        // above can yield nothing, and an "unknown" here
        // would silently skip the eager backend install the
        // guard in onCreate keys on. /proc/self/cmdline is
        // readable on every API level and always carries the
        // process name as its first NUL-terminated token.
        return try {
            val raw = java.io.File("/proc/self/cmdline").readBytes()
            String(raw, Charsets.UTF_8)
                .split('\u0000')
                .firstOrNull { it.isNotEmpty() } ?: "unknown"
        } catch (_: Throwable) {
            "unknown"
        }
    }
}
