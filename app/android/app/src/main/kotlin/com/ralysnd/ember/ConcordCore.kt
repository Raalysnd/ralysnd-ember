package com.ralysnd.ember

import android.content.Context
import android.net.ConnectivityManager
import android.net.VpnService
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.lang.ref.WeakReference
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicLong

/**
 * The Concord engine (build 2197, owner order 2026-12-16):
 * the Rust core from concord-net/concord (GPL-3.0),
 * built from source in CI as libconcord.so (pinned
 * commit) and driven over its C ABI + JSON-RPC control
 * through the JNI shim in cpp/concord_jni.c.
 *
 * Shape: an OPTIONAL sidecar dialer, default OFF (the
 * Sudoku/TrustTunnel shape). While the Concord engine
 * setting is on, a profile the Dart converter can
 * express in Clash YAML (concord_config.dart) is dialed
 * by Concord behind one loopback mixed-port inbound;
 * the Xray tunnel's proxy outbound is a plain SOCKS
 * outbound aimed at [PORT]. The Xray tunnel still owns
 * TUN/routing/DNS/stats/proof — Concord never gets a
 * TUN fd in this shape, so no EngineClaim identity and
 * no manifest service. The platform-host callbacks are
 * still registered for real: protect delegates to the
 * live VpnService when one is registered (the app is
 * disallowed from its own VPN, so egress is direct
 * either way — the same posture every subprocess
 * sidecar has), resolve_uid/package answer from the
 * platform.
 *
 * Lifecycle: the core is a process-global OnceLock with
 * no teardown (upstream contract); stopping a session
 * is RPC engine.stop (listeners close), the core stays
 * resident for the next start. MITM is never enabled:
 * the generated profile carries mitm.enable:false and
 * config.apply carries mitmCapture:false.
 */
object ConcordCore {
    /** The fixed local mixed-inbound port (mirrored in
     *  Dart: concordListenPort in concord_config.dart). */
    const val PORT = 20868

    private const val LABEL = "Concord engine"

    @Volatile private var libLoaded = false
    @Volatile private var coreStarted = false
    @Volatile private var session: Long = 0
    @Volatile private var running = false
    @Volatile private var stage = "idle"
    @Volatile private var lastError = ""
    // Build 2203: start diagnostics — exact step + stable
    // code (fixed vocabulary) for state()/problem report.
    @Volatile private var step = "idle"
    @Volatile private var code = ""
    @Volatile private var homeDir: File? = null
    @Volatile private var vpnService: WeakReference<VpnService>? = null
    // Build 2198 (audit High 20/25): start runs on its
    // own thread (the MethodChannel worker is a single
    // thread — a blocking start queued stop/state behind
    // it for up to ~60 s), and a generation counter lets
    // stop supersede an in-flight start.
    private val generation = AtomicLong(0)
    @Volatile private var startThread: Thread? = null
    private val claimLock = Any()

    /**
     * Build 2205 (scan 1/3): claim a start generation at
     * MethodChannel receipt. A second start while one is
     * in flight claims NOTHING (-1) and — critically —
     * does not advance the generation, which used to kill
     * the first start it was merely duplicating.
     */
    @Volatile private var claimedPending: Long = 0

    @Volatile private var startThreadGen: Long = 0

    fun claimStart(): Long = synchronized(claimLock) {
        // 2205r2 (N6): a start thread a stop already
        // superseded does not block a reconnect claim; the
        // new start joins it (bounded) before spawning.
        val busy = claimedPending != 0L ||
            (startThread?.isAlive == true &&
                startThreadGen == generation.get())
        if (busy) {
            -1
        } else {
            generation.incrementAndGet().also { claimedPending = it }
        }
    }

    /** 2205r2 (1b): supersede at stop RECEIPT. */
    fun noteStopIntent(): Long {
        val g = generation.incrementAndGet()
        synchronized(claimLock) { claimedPending = 0 }
        startThread?.interrupt()
        return g
    }
    @Volatile private var protectFailed = false

    private val nextId = AtomicLong(1)
    private val pending = ConcurrentHashMap<Long, Pending>()

    private class Pending {
        val latch = CountDownLatch(1)
        @Volatile var reply: JSONObject? = null
    }

    private external fun nativeStart(): Int
    private external fun nativeOpen(): Long
    private external fun nativeSend(session: Long, data: ByteArray): Int
    private external fun nativeClose(session: Long)

    /** Register the live VpnService for protect() (called
     *  by XrayVpnService onCreate/onDestroy). */
    fun registerVpnService(service: VpnService?) {
        vpnService = service?.let { WeakReference(it) }
    }

    fun overlayJson(map: Map<*, *>): JSONObject =
        toJson(map) as JSONObject

    /** MethodChannel map/list -> JSONObject (overlay). */
    fun toJson(value: Any?): Any? = when (value) {
        is Map<*, *> -> JSONObject().apply {
            for ((k, v) in value) put(k.toString(), toJson(v))
        }
        is List<*> -> JSONArray().apply {
            for (v in value) put(toJson(v))
        }
        else -> value
    }

    // ---- platform-host callbacks (from core threads) ----

    @JvmStatic
    fun hostProtect(fd: Int): Boolean {
        // No live VpnService (test/ping path, or before
        // the tunnel service registers): the app is
        // disallowed from its own VPN, so egress is
        // direct either way — but the false is recorded
        // so state() can say protect is not in force
        // instead of implying it is (build 2198).
        val svc = vpnService?.get()
        if (svc == null) {
            protectFailed = true
            return false
        }
        val ok = runCatching { svc.protect(fd) }.getOrDefault(false)
        if (!ok) protectFailed = true
        return ok
    }

    @JvmStatic
    fun hostResolveUid(protocol: Int, source: String, target: String): Int {
        val ctx = appContext ?: return -1
        if (Build.VERSION.SDK_INT < 29) return -1
        return runCatching {
            val cm = ctx.getSystemService(ConnectivityManager::class.java)
                ?: return -1
            cm.getConnectionOwnerUid(
                protocol,
                parseAddr(source) ?: return -1,
                parseAddr(target) ?: return -1,
            )
        }.getOrDefault(-1)
    }

    @JvmStatic
    fun hostResolvePackage(uid: Int): String {
        val ctx = appContext ?: return ""
        return runCatching {
            ctx.packageManager.getPackagesForUid(uid)?.firstOrNull() ?: ""
        }.getOrDefault("")
    }

    private fun parseAddr(hostPort: String): InetSocketAddress? {
        // "1.2.3.4:443" or "[::1]:443"
        val idx = hostPort.lastIndexOf(':')
        if (idx <= 0) return null
        val host = hostPort.substring(0, idx).trim('[', ']')
        val port = hostPort.substring(idx + 1).toIntOrNull() ?: return null
        val addr = runCatching { InetAddress.getByName(host) }.getOrNull()
            ?: return null
        return InetSocketAddress(addr, port)
    }

    @Volatile private var appContext: Context? = null

    // ---- RPC ----

    /** RPC messages from the core (any core thread). */
    @JvmStatic
    fun onConcordMessage(data: ByteArray) {
        val msg = runCatching { JSONObject(String(data, Charsets.UTF_8)) }
            .getOrNull() ?: return
        val id = msg.optLong("id", -1)
        if (id >= 0) {
            pending.remove(id)?.let {
                it.reply = msg
                it.latch.countDown()
            }
        }
        // Notifications ($/event streams) are not
        // subscribed to in the sidecar shape; log.watch
        // would write destinations to disk at raised
        // levels, so it stays off (privacy law).
    }

    private fun rpc(method: String, params: JSONObject, timeoutMs: Long): JSONObject {
        val s = session
        check(s != 0L) { "$LABEL session is not open" }
        val id = nextId.getAndIncrement()
        val req = JSONObject()
            .put("jsonrpc", "2.0")
            .put("id", id)
            .put("method", method)
            .put("params", params)
        val p = Pending()
        pending[id] = p
        val sent = nativeSend(s, req.toString().toByteArray(Charsets.UTF_8))
        if (sent != 1) {
            pending.remove(id)
            throw IllegalStateException("$LABEL did not accept the $method request")
        }
        val answered = try {
            p.latch.await(timeoutMs, TimeUnit.MILLISECONDS)
        } catch (e: InterruptedException) {
            pending.remove(id)
            throw e
        }
        if (!answered) {
            pending.remove(id)
            throw IllegalStateException("$LABEL timed out on $method")
        }
        val reply = p.reply ?: throw IllegalStateException("$LABEL gave no reply to $method")
        reply.optJSONObject("error")?.let { err ->
            val kind = err.optJSONObject("data")?.optString("kind") ?: ""
            val message = err.optString("message", "unknown error")
            throw IllegalStateException(
                "$LABEL $method failed${if (kind.isNotEmpty()) " ($kind)" else ""}: $message"
            )
        }
        return reply.optJSONObject("result") ?: JSONObject()
    }

    private fun appVersion(context: Context): String =
        runCatching {
            context.packageManager
                .getPackageInfo(context.packageName, 0).versionName ?: ""
        }.getOrDefault("")

    @Synchronized
    private fun ensureCore(context: Context): Boolean {
        appContext = context.applicationContext
        // Build 2199 (crash-proof connect): EVERY native
        // step below is Throwable-netted, not Exception-
        // netted. A broken/absent .so, a JNI registration
        // failure (the 2198 R8 rename: GetMethodID found
        // no hostProtect & friends), or a class-init Error
        // surfaces as an Error (UnsatisfiedLinkError,
        // NoSuchMethodError, ExceptionInInitializerError),
        // which the old Exception-only catches let escape
        // the start thread and kill the process on a
        // connect tap. Breadcrumbs land BEFORE each native
        // call so even a native abort (no Java handler
        // runs) leaves the dying step named in crash.log —
        // the Psiphon trail's shape (CrashLog).
        if (!libLoaded) {
            step = "load-library"
            CrashLog.breadcrumb(context, "concord:loadLibrary")
            try {
                System.loadLibrary("concord")
                System.loadLibrary("concordjni")
                libLoaded = true
                CrashLog.breadcrumb(context, "concord:loadLibrary-ok")
            } catch (e: Throwable) {
                CrashLog.append(context, "ConcordCore.loadLibrary", e)
                lastError = "$LABEL library is missing: ${e.message}"
                stage = "error"
                return false
            }
        }
        if (!coreStarted) {
            step = "native-start"
            CrashLog.breadcrumb(context, "concord:nativeStart")
            val rc = try {
                nativeStart()
            } catch (e: Throwable) {
                CrashLog.append(context, "ConcordCore.nativeStart", e)
                lastError = "$LABEL could not start: ${e.message}"
                stage = "error"
                return false
            }
            if (rc != 0) {
                lastError = "$LABEL could not start"
                stage = "error"
                return false
            }
            coreStarted = true
            CrashLog.breadcrumb(context, "concord:nativeStart-ok")
        }
        if (session == 0L) {
            step = "native-open"
            CrashLog.breadcrumb(context, "concord:nativeOpen")
            session = try {
                nativeOpen()
            } catch (e: Throwable) {
                CrashLog.append(context, "ConcordCore.nativeOpen", e)
                lastError = "$LABEL session could not open: ${e.message}"
                stage = "error"
                return false
            }
            if (session == 0L) {
                lastError = "$LABEL session could not open"
                stage = "error"
                return false
            }
            CrashLog.breadcrumb(context, "concord:nativeOpen-ok")
            try {
                step = "hello"
                rpc(
                    "core.hello",
                    JSONObject()
                        .put("protocol", JSONObject().put("min", 1).put("max", 1))
                        .put(
                            "client",
                            JSONObject().put("name", "ember")
                                .put("version", appVersion(context)),
                        ),
                    5_000,
                )
                // Build 2205 (scan 45): the core home is under
                // noBackupFilesDir — Dart writes the session
                // YAML there (credentials, 0600), and
                // config.apply confines the profile path to
                // the home, so home and config must move
                // together or every Concord start rejects.
                val home = File(context.noBackupFilesDir, "concord")
                home.mkdirs()
                homeDir = home
                step = "init"
                rpc(
                    "core.init",
                    JSONObject()
                        .put("home", home.absolutePath)
                        .put("sdkInt", Build.VERSION.SDK_INT),
                    5_000,
                )
            } catch (e: Throwable) {
                // Build 2199: Throwable, not Exception — the
                // hello/init RPC rides nativeSend, whose JNI
                // failure is an Error. The close is netted
                // too: it must not re-throw over the record.
                CrashLog.append(context, "ConcordCore.init", e)
                lastError = e.message ?: "$LABEL init failed"
                stage = "error"
                runCatching { nativeClose(session) }
                session = 0
                return false
            }
        }
        return true
    }

    /**
     * Start serving the profile YAML at [configPath]
     * (written by Dart into noBackupFilesDir/concord/). The file
     * must live inside the core home; Dart writes it
     * there. Returns true when the start was accepted;
     * readiness (listener accepts) completes
     * asynchronously — poll [state], the SubprocessCore
     * contract. Build 2198 (audit High 20): the RPC
     * sequence runs on a dedicated thread so the single
     * MethodChannel worker stays free for stop/state,
     * and the RPC budgets (5+5+12+6 s worst case, each
     * normally instant) fit inside Dart's 20 s readiness
     * wait for the apply/start pair that matters.
     */
    fun start(
        context: Context,
        configPath: String,
        overlay: JSONObject? = null,
        claimedGen: Long = 0,
    ): Boolean {
        // Build 2205 (scan 3): the already-starting check
        // comes FIRST and mutates nothing of the in-flight
        // start (no generation bump, no stage stamp).
        // 2205r2 (N6): join a superseded start thread
        // (bounded) so its RPCs cannot race this start.
        val prior = startThread
        if (prior?.isAlive == true && startThreadGen != generation.get()) {
            try { prior.join(12_000) } catch (_: InterruptedException) {}
        }
        val gen = synchronized(claimLock) {
            when {
                startThread?.isAlive == true &&
                    startThreadGen == generation.get() -> -1L
                claimedGen == -1L -> -1L
                claimedGen != 0L && claimedGen != generation.get() -> -2L
                claimedGen != 0L -> claimedGen
                else -> generation.incrementAndGet()
            }
        }
        if (gen == -1L) {
            lastError = "$LABEL is already starting"
            return false
        }
        if (gen == -2L) {
            synchronized(claimLock) {
                if (claimedPending == claimedGen) claimedPending = 0
            }
            lastError = "$LABEL start was stopped before it ran"
            return false
        }
        stage = "starting"
        step = "starting"
        code = ""
        lastError = ""
        protectFailed = false
        val appCtx = context.applicationContext
        val t = Thread({
            try {
                if (!ensureCore(appCtx)) {
                    if (code.isEmpty()) code = step
                    return@Thread
                }
                // Build 2205 (scan 15): a start over a LIVE
                // session stops the old engine and waits
                // its listener down BEFORE config.apply —
                // otherwise the old listener answered the
                // readiness check and the new profile was
                // declared ready on the old session.
                if (running || listenerUp()) {
                    step = "stop-previous"
                    runCatching { rpc("engine.stop", JSONObject(), 5_000) }
                    val downDeadline = System.currentTimeMillis() + 3_000
                    while (listenerUp() &&
                        System.currentTimeMillis() < downDeadline
                    ) {
                        Thread.sleep(100)
                    }
                    if (listenerUp()) {
                        code = "listener-still-open"
                        throw IllegalStateException(
                            "$LABEL previous listener did not close",
                        )
                    }
                    running = false
                }
                if (gen != generation.get()) return@Thread
                val home = homeDir ?: File(appCtx.noBackupFilesDir, "concord")
                // Build 2204 (owner report 2203, config-apply
                // failure): the profile path must be ABSOLUTE.
                // Concord's read_caller (platform home/mod.rs)
                // opens a non-elevated caller's path AS GIVEN
                // (File::open) — a home-relative "ember.yaml"
                // resolves against the process cwd, not the
                // core home, so config.apply died opening a
                // file that was never there. An absolute path
                // inside the home reads correctly elevated
                // (confined) and not.
                File(configPath).relativeToOrNull(home)
                    ?: throw IllegalStateException(
                        "config is outside the Concord home"
                    )
                step = "config-apply"
                CrashLog.breadcrumb(appCtx, "concord:configApply")
                val applyParams = JSONObject()
                        .put("profile", JSONObject().put("path", configPath))
                // Build 2203: listeners/DNS/MITM/TUN come
                // from the overlay ONLY — profile keys
                // outside proxies/rules are dropped.
                if (overlay != null) applyParams.put("overlay", overlay)
                val applied = rpc(
                    "config.apply",
                    applyParams
                        .put(
                            "options",
                            JSONObject()
                                .put("testUrl", "")
                                .put("skipCertVerify", false)
                                .put("delayTestTimeout", 0)
                                .put("mitmCapture", false),
                        ),
                    12_000,
                )
                // Build 2203: Concord emits only info/
                // warning levels; failing on ANY warning
                // killed starts over benign ignored-key
                // notices. Only codes that mean the node/
                // listener is not live fail the start; the
                // code rides state() for the report.
                step = "warnings"
                val fatal = setOf(
                    "proxy_quarantined", "group_refused",
                    "group_members_dropped", "provider_emptied",
                    "listener_skipped",
                )
                val warnings = applied.optJSONArray("warnings")
                if (warnings != null) {
                    for (i in 0 until warnings.length()) {
                        val w = warnings.optJSONObject(i) ?: continue
                        val wcode = w.optString("code")
                        if (wcode in fatal) {
                            code = wcode
                            throw IllegalStateException(
                                "$LABEL set the profile aside: " +
                                    w.optString("message")
                            )
                        }
                    }
                }
                CrashLog.breadcrumb(appCtx, "concord:configApply-ok")
                if (gen != generation.get()) {
                    runCatching { rpc("engine.stop", JSONObject(), 3_000) }
                    return@Thread
                }
                step = "engine-start"
                rpc("engine.start", JSONObject(), 6_000)
                // Build 2203: engine.start returns Ok even
                // when a listener bind fails (faults only)
                // — verify the port actually answers, and
                // name the step instead of an empty error.
                step = "listener"
                // Identity-checked (scan 36): a foreign
                // listener on the port is not readiness.
                var up = listenerIdentityUp()
                val deadline = System.currentTimeMillis() + 3_000
                while (!up && System.currentTimeMillis() < deadline) {
                    Thread.sleep(100)
                    up = listenerIdentityUp()
                }
                if (!up) {
                    code = "listener-not-open"
                    throw IllegalStateException(
                        "$LABEL listener did not open on port $PORT"
                    )
                }
                CrashLog.breadcrumb(appCtx, "concord:listener-ok")
                if (gen != generation.get()) {
                    runCatching { rpc("engine.stop", JSONObject(), 3_000) }
                    running = false
                    return@Thread
                }
                running = true
                stage = "ready"
                step = "ready"
                code = ""
            } catch (e: InterruptedException) {
                // Stop superseded this start.
                runCatching { rpc("engine.stop", JSONObject(), 3_000) }
                running = false
                if (stage == "starting") stage = "idle"
            } catch (e: Throwable) {
                // Build 2199 (crash-proof connect): Throwable,
                // not Exception — nativeSend/nativeStart/
                // nativeOpen Errors escaped this thread and
                // killed the process. Record stage + error
                // (state() is Dart's verdict surface) and
                // journal the throwable; the app stays up
                // and the connect fails in plain words.
                CrashLog.append(appCtx, "ConcordCore.start", e)
                if (gen == generation.get()) {
                    lastError = e.message ?: "$LABEL could not start"
                    stage = "error"
                    if (code.isEmpty()) code = step
                }
                running = false
                runCatching { rpc("engine.stop", JSONObject(), 3_000) }
            }
        }, "concord-start")
        t.isDaemon = true
        synchronized(claimLock) {
            startThread = t
            startThreadGen = gen
            if (claimedPending == gen) claimedPending = 0
        }
        t.start()
        return true
    }

    /**
     * Stop the session. Build 2198 (audit High 25): the
     * state only clears when the engine actually
     * stopped — an RPC failure or a listener that still
     * answers keeps running=true and stage=error, so
     * Dart never believes a live engine is stopped.
     */
    fun stop(stopGen: Long = -1) {
        // 2205r2 (1b/N6): bump at receipt (noteStopIntent);
        // a newer claim since is a reconnect — leave it.
        if (stopGen == -1L) {
            generation.incrementAndGet()
            synchronized(claimLock) { claimedPending = 0 }
        } else if (generation.get() > stopGen) {
            return
        }
        val starting = startThread
        starting?.interrupt()
        if (starting?.isAlive == true) {
            // Build 2205 (Concord audit): a stop racing an
            // in-flight start used to RPC engine.stop
            // concurrently with config.apply/engine.start;
            // the RPC errored (nothing started yet) and
            // stop stamped running=true/stage=error over a
            // session the start thread then aborted by
            // generation. Wait (bounded — the start RPCs
            // are timeout-bounded and the interrupt cuts
            // its sleeps) for the start to observe the
            // generation bump and unwind, then judge the
            // settled state below.
            try {
                starting.join(6_000)
            } catch (_: InterruptedException) {
            }
        }
        if (session == 0L ||
            (!running && startThread?.isAlive != true && !listenerUp())
        ) {
            // Never started (or already stopped): an
            // engine.stop RPC here would error and the
            // error path below would stamp a stopped
            // engine as running — the opposite lie.
            running = false
            if (stage != "error") stage = "idle"
            return
        }
        val rpcOk = runCatching {
            rpc("engine.stop", JSONObject(), 3_000)
            true
        }.getOrDefault(false)
        // Give the listener a bounded moment to close,
        // then judge by the port, not by hope.
        var listenerUp = listenerUp()
        val deadline = System.currentTimeMillis() + 1_500
        while (listenerUp && System.currentTimeMillis() < deadline) {
            try {
                Thread.sleep(100)
            } catch (_: InterruptedException) {
                break
            }
            listenerUp = listenerUp()
        }
        if (rpcOk && !listenerUp) {
            running = false
            if (stage != "error") stage = "idle"
        } else {
            running = true
            stage = "error"
            lastError = if (!rpcOk) {
                "$LABEL did not answer the stop request"
            } else {
                "$LABEL listener is still open after stop"
            }
        }
    }

    private fun listenerUp(): Boolean =
        runCatching {
            Socket().use {
                it.connect(InetSocketAddress("127.0.0.1", PORT), 300)
            }
            true
        }.getOrDefault(false)

    private fun listenerIdentityUp(): Boolean =
        runCatching {
            Socket().use { s ->
                s.connect(InetSocketAddress("127.0.0.1", PORT), 300)
                s.soTimeout = 1_000
                s.getOutputStream().apply {
                    write(byteArrayOf(5, 1, 0))
                    flush()
                }
                val a = s.getInputStream().read()
                val b = s.getInputStream().read()
                a == 5 && b in 0..255
            }
        }.getOrDefault(false)

    private fun listenerReady(): Boolean {
        if (!running) return false
        // Build 2205 (scan 36): identity, not just an open
        // port — the mixed inbound must answer a SOCKS5
        // greeting (05 <method>).
        return runCatching {
            Socket().use { s ->
                s.connect(InetSocketAddress("127.0.0.1", PORT), 300)
                s.soTimeout = 1_000
                s.getOutputStream().apply {
                    write(byteArrayOf(5, 1, 0))
                    flush()
                }
                val a = s.getInputStream().read()
                val b = s.getInputStream().read()
                a == 5 && b in 0..255
            }
        }.getOrDefault(false)
    }

    /** The SubprocessCore state shape Dart already reads. */
    fun state(context: Context): Map<String, Any> {
        appContext = context.applicationContext
        val ready = listenerReady()
        return mapOf(
            "available" to (libLoaded || (File(
                context.applicationInfo.nativeLibraryDir, "libconcord.so",
            ).exists() && File(
                context.applicationInfo.nativeLibraryDir, "libconcordjni.so",
            ).exists())),
            "running" to running,
            "ready" to ready,
            "stage" to when {
                startThread?.isAlive == true -> "starting"
                running && ready -> "ready"
                running && !ready && stage == "ready" -> "error"
                else -> stage
            },
            "error" to lastError,
            "step" to step,
            "code" to code,
            "logTail" to if (protectFailed) {
                "protect() is not in force (no live VPN service)"
            } else {
                ""
            },
        )
    }
}
