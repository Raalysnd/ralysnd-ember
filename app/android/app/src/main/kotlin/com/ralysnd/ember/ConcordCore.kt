package com.ralysnd.ember

import android.content.Context
import android.net.ConnectivityManager
import android.net.VpnService
import android.os.Build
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
    @Volatile private var homeDir: File? = null
    @Volatile private var vpnService: WeakReference<VpnService>? = null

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

    // ---- platform-host callbacks (from core threads) ----

    @JvmStatic
    fun hostProtect(fd: Int): Boolean {
        val svc = vpnService?.get() ?: return false
        return runCatching { svc.protect(fd) }.getOrDefault(false)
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
        if (!p.latch.await(timeoutMs, TimeUnit.MILLISECONDS)) {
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

    @Synchronized
    private fun ensureCore(context: Context): Boolean {
        appContext = context.applicationContext
        if (!libLoaded) {
            try {
                System.loadLibrary("concord")
                System.loadLibrary("concordjni")
                libLoaded = true
            } catch (e: UnsatisfiedLinkError) {
                lastError = "$LABEL library is missing: ${e.message}"
                stage = "error"
                return false
            }
        }
        if (!coreStarted) {
            if (nativeStart() != 0) {
                lastError = "$LABEL could not start"
                stage = "error"
                return false
            }
            coreStarted = true
        }
        if (session == 0L) {
            session = nativeOpen()
            if (session == 0L) {
                lastError = "$LABEL session could not open"
                stage = "error"
                return false
            }
            try {
                rpc(
                    "core.hello",
                    JSONObject()
                        .put("protocol", JSONObject().put("min", 1).put("max", 1))
                        .put(
                            "client",
                            JSONObject().put("name", "ember").put("version", "2197"),
                        ),
                    10_000,
                )
                val home = File(context.filesDir, "concord")
                home.mkdirs()
                homeDir = home
                rpc(
                    "core.init",
                    JSONObject()
                        .put("home", home.absolutePath)
                        .put("sdkInt", Build.VERSION.SDK_INT),
                    10_000,
                )
            } catch (e: Exception) {
                lastError = e.message ?: "$LABEL init failed"
                stage = "error"
                nativeClose(session)
                session = 0
                return false
            }
        }
        return true
    }

    /**
     * Start serving the profile YAML at [configPath]
     * (written by Dart into filesDir/concord/). The file
     * must live inside the core home; Dart writes it
     * there. Returns true when the mixed-port listener
     * accepts.
     */
    @Synchronized
    fun start(context: Context, configPath: String): Boolean {
        stage = "starting"
        lastError = ""
        if (!ensureCore(context)) return false
        return try {
            val home = homeDir ?: File(context.filesDir, "concord")
            val rel = File(configPath).relativeToOrNull(home)?.path
                ?: throw IllegalStateException("config is outside the Concord home")
            val applied = rpc(
                "config.apply",
                JSONObject()
                    .put("profile", JSONObject().put("path", rel))
                    .put(
                        "options",
                        JSONObject()
                            .put("testUrl", "")
                            .put("skipCertVerify", false)
                            .put("delayTestTimeout", 0)
                            .put("mitmCapture", false),
                    ),
                30_000,
            )
            // Unsupported nodes are set aside with a
            // warning instead of failing the profile —
            // surface the first warning as the error so a
            // quarantined node never reads as connected.
            val warnings = applied.optJSONArray("warnings")
            if (warnings != null) {
                for (i in 0 until warnings.length()) {
                    val w = warnings.optJSONObject(i) ?: continue
                    if (w.optString("level") == "warning") {
                        throw IllegalStateException(
                            "$LABEL set the profile aside: ${w.optString("message")}"
                        )
                    }
                }
            }
            rpc("engine.start", JSONObject(), 30_000)
            running = true
            stage = "ready"
            true
        } catch (e: Exception) {
            lastError = e.message ?: "$LABEL could not start"
            stage = "error"
            running = false
            runCatching { rpc("engine.stop", JSONObject(), 5_000) }
            false
        }
    }

    @Synchronized
    fun stop() {
        if (session != 0L && running) {
            runCatching { rpc("engine.stop", JSONObject(), 5_000) }
        }
        running = false
        if (stage != "error") stage = "idle"
    }

    private fun listenerReady(): Boolean {
        if (!running) return false
        return runCatching {
            Socket().use { it.connect(InetSocketAddress("127.0.0.1", PORT), 300) }
            true
        }.getOrDefault(false)
    }

    /** The SubprocessCore state shape Dart already reads. */
    fun state(context: Context): Map<String, Any> {
        appContext = context.applicationContext
        val ready = listenerReady()
        return mapOf(
            "available" to (libLoaded || File(
                context.applicationInfo.nativeLibraryDir, "libconcord.so",
            ).exists()),
            "running" to running,
            "ready" to ready,
            "stage" to if (running && ready) "ready" else stage,
            "error" to lastError,
            "logTail" to "",
        )
    }
}
