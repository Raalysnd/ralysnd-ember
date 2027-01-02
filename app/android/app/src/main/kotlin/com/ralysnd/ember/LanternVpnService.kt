package com.ralysnd.ember

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.TrafficStats
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.os.PowerManager
import android.util.Log
import dalvik.system.DexClassLoader
import java.io.File
import java.io.FileOutputStream
import java.lang.reflect.InvocationTargetException
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import org.json.JSONArray
import org.json.JSONObject

/**
 * The Lantern engine host (build 2129 — the gomobile swap).
 *
 * Up to 2128 this service drove the radiance CLI daemon
 * (liblantern.so) as a subprocess behind a TUN bridge helper.
 * That binary's integration surface is flags and stdout only:
 * no server selection, no private-server API — the two things
 * the owner ordered. The CLI daemon is gone. In its place the
 * service drives the OFFICIAL Lantern client's gomobile
 * library (liblantern_gojni.so — the official v10.0.5-beta.1
 * APK's libgojni.so, byte-identical, renamed; trust gate in
 * build2129-phase0.md) in-process, through the official Java
 * bindings (lantern.io.mobile.Mobile) and Ember's own libbox
 * PlatformInterface bridge (LanternEngine, in
 * android/lantern-plugin-src).
 *
 * Packaging: the bindings and the bridge ship as dex assets
 * (lantern-plugin.dex / lantern-bridge.dex), copied to
 * app-private read-only storage and loaded with a child-first
 * DexClassLoader — a compile-time AAR would collide with the
 * Mozilla core.aar's go.* classes in the main dex (the LML
 * plugin-dex pattern, REPORT §4.1).
 *
 * The service runs in its OWN process (:lantern, manifest),
 * mirroring the :psiphon precedent (build 2073): two gomobile
 * Go runtimes in one process are unsupported, and Mozilla's
 * already lives in the main process. All main-process
 * interaction is intent- and file-based: the service publishes
 * a JSON state snapshot to filesDir/lantern/lantern_state.json
 * on every change (the Psiphon published-state pattern), and
 * MainActivity's lantern* channels read it through
 * [LanternStateStore.publishedState].
 *
 * Dropped with the CLI shape (build 2129 leg report): the
 * subprocess half, the settings-file smart-routing write
 * (the real API now forces smart routing off at bridge
 * init), the warm/cold ladder, the SOCKS data-plane gate,
 * the fd handoff for Lantern, and the WARP-leg
 * control-plane bootstrap with its list channels. Kept:
 * TrafficStats UID-delta traffic accounting, the kill-switch
 * hold (the bridge creates the TUN in openTun, so the service
 * holds a duplicate of its fd — see holdKillSwitch), and the
 * diagnostics log access (the core's logDir files under
 * filesDir/lantern/logs).
 */
object LanternStateStore {
    const val STATE_FILE = "lantern_state.json"

    /** Build 2116 (B10-1) pattern, Psiphon shape: a
     *  live-claiming snapshot older than this reads as
     *  stopped — the :lantern process is gone. */
    const val STALE_SNAPSHOT_MS = 120_000L

    private const val REPUBLISH_MS = 30_000L
    private const val REPUBLISH_SCREEN_OFF_MS = 60_000L

    fun workDir(context: Context): File = File(context.filesDir, "lantern")

    fun logDir(context: Context): File = File(workDir(context), "logs")

    @Volatile
    var running = false
        internal set(value) {
            field = value
            publish()
        }

    /** The core's own connected verdict (Mobile.isVPNConnected
     *  polled by the service) — never a local guess. */
    @Volatile
    var connected = false
        internal set(value) {
            field = value
            publish()
        }

    /** Build 2198 (audit H7): traffic actually moved after
     *  the core reported connected — connected alone is the
     *  core's self-report, never proof. */
    @Volatile
    var proven = false
        internal set(value) {
            field = value
            publish()
        }

    @Volatile
    var killSwitchHeld = false
        internal set(value) {
            field = value
            publish()
        }

    /** idle | starting | up | error */
    @Volatile
    var stage: String = "idle"
        internal set(value) {
            field = value
            publish()
        }

    @Volatile
    var exitCity: String = ""
        internal set(value) {
            field = value
            publish()
        }

    @Volatile
    var exitCountry: String = ""
        internal set(value) {
            field = value
            publish()
        }

    @Volatile
    var exitCode: String = ""
        internal set(value) {
            field = value
            publish()
        }

    /** The selected server's tag, from the core's
     *  getSelectedServerJSON — "" while none. */
    @Volatile
    var selectedTag: String = ""
        internal set(value) {
            field = value
            publish()
        }

    /** Servers in the core's current list; -1 until the
     *  first list lands. */
    @Volatile
    var servers: Int = -1
        internal set(value) {
            field = value
            publish()
        }

    /** The core's list, verbatim JSON (the bridge's filtered
     *  [{tag, city, country, countryCode}] array). */
    @Volatile
    var serversJson: String = "[]"
        internal set(value) {
            field = value
            publish()
        }

    @Volatile
    var smartRouting: Boolean = false
        internal set(value) {
            field = value
            publish()
        }

    @Volatile
    var startedAtMs: Long = 0L
        internal set(value) {
            field = value
            publish()
        }

    @Volatile
    var serviceError: String? = null
        internal set(value) {
            field = value
            publish()
        }

    /** The last private-server registration outcome:
     *  "" | "ok|<tag>" | "error|<words>". */
    @Volatile
    var privateResult: String = ""
        internal set(value) {
            field = value
            publish()
        }

    /** 2205r2 (N7): bumped after every accepted live
     *  switch, so Dart confirms the switch that actually
     *  ran — an Automatic switch used to "confirm" on the
     *  pre-switch state before the native side moved. */
    @Volatile
    var switchSeq: Long = 0L
        internal set(value) {
            field = value
            publish()
        }

    /** Build 2229: bumped after every server-list
     *  publish, so Dart's refreshServers confirms THIS
     *  fetch landed even when the fleet list is
     *  byte-identical to the previous one (the wait
     *  used to run its full 30 s on an unchanged list,
     *  reading as a list that never loads). */
    @Volatile
    var serversSeq: Long = 0L
        internal set(value) {
            field = value
            publish()
        }

    @Volatile
    private var baseTx = -1L

    @Volatile
    private var baseRx = -1L

    fun markTrafficBase() {
        val uid = android.os.Process.myUid()
        baseTx = TrafficStats.getUidTxBytes(uid)
        baseRx = TrafficStats.getUidRxBytes(uid)
    }

    /** Session traffic of this app's UID since the tunnel
     *  started (approximate) — the pre-2129 accounting,
     *  unchanged. */
    fun sessionTraffic(): Pair<Long, Long> {
        if (!running) return 0L to 0L
        val uid = android.os.Process.myUid()
        val tx = TrafficStats.getUidTxBytes(uid)
        val rx = TrafficStats.getUidRxBytes(uid)
        val up = if (tx < 0 || baseTx < 0) 0 else (tx - baseTx).coerceAtLeast(0)
        val down = if (rx < 0 || baseRx < 0) 0 else (rx - baseRx).coerceAtLeast(0)
        return up to down
    }

    // -- publishing (service process side) --

    @Volatile
    private var appContext: Context? = null

    private val publishLock = Any()

    private val republishHandler =
        android.os.Handler(android.os.Looper.getMainLooper())

    @Volatile
    private var republishArmed = false

    private val republishRunnable = object : Runnable {
        override fun run() {
            // Build 2191 (R2191-1 round 8):
            // republish while held too (Bridge
            // shape) — a live hold is baselined
            // by the Lab now and must not
            // age-stale at the 45 s threshold.
            if (!running && !killSwitchHeld) {
                republishArmed = false
                return
            }
            publish()
            // Round-2 (NEW-4): screen off, republish at
            // 60 s — half the 120 s stale bound, half the
            // fsync'd writes nobody is reading.
            republishHandler.postDelayed(this, republishDelayMs())
        }
    }

    fun bindAppContext(context: Context) {
        appContext = context.applicationContext ?: context
    }

    private fun armRepublish() {
        if (republishArmed) return
        republishArmed = true
        republishHandler.postDelayed(republishRunnable, republishDelayMs())
    }

    private fun republishDelayMs(): Long {
        val screenOn = appContext
            ?.getSystemService(android.os.PowerManager::class.java)
            ?.isInteractive ?: true
        return if (screenOn) REPUBLISH_MS else REPUBLISH_SCREEN_OFF_MS
    }

    // Build 2191 (R2191-1 round 8): reconnect
    // generation — bumped on every connected
    // transition observed at publish, so an
    // internal reconnect/switch between two
    // Lab probes (connected flip-flop, sinceMs
    // unmoved) still moves the identity.
    private var connectGen = 0L
    private var lastPublishedConnected = false

    // Build 2196 (battery): the last snapshot actually
    // written (state fields only — traffic counters and
    // publishedAtMs excluded) and when. publish() is
    // called by every setter, and the 3.5 s status watch
    // re-assigns the same exit identity every poll, so
    // without this every poll paid an fsync'd atomic write
    // of an unchanged snapshot. An unchanged state now
    // writes at most once per REPUBLISH_MS (the 30 s loop
    // below still refreshes traffic + publishedAtMs, well
    // inside the 120 s stale bound); any state change
    // writes at once, exactly as before. Updated only
    // after a successful write, so a failed write is
    // retried by the next publish call, same value or not.
    private var lastPublishedState: String? = null
    private var lastPublishedAtMs = 0L

    private fun publish() {
        try {
            val context = appContext ?: return
            synchronized(publishLock) {
                if (connected != lastPublishedConnected) {
                    connectGen++
                    lastPublishedConnected = connected
                }
                val json = JSONObject()
                    .put("running", running)
                    .put("connected", connected)
                    .put("proven", proven)
                    .put("killSwitchHeld", killSwitchHeld)
                    .put("connectGen", connectGen)
                    .put("stage", stage)
                    .put("exitCity", exitCity)
                    .put("exitCountry", exitCountry)
                    .put("exitCode", exitCode)
                    .put("selectedTag", selectedTag)
                    .put("servers", servers)
                    .put("serversJson", serversJson)
                    .put("smartRouting", smartRouting)
                    .put("sinceMs", startedAtMs)
                    .apply {
                        serviceError?.let { put("error", it) }
                    }
                    .put("privateResult", privateResult)
                    .put("switchSeq", switchSeq)
                    .put("serversSeq", serversSeq)
                // Build 2196 (battery): skip the fsync'd
                // write when the state is unchanged and the
                // last write is younger than REPUBLISH_MS.
                val stateKey = json.toString()
                val nowMs = System.currentTimeMillis()
                if (stateKey != lastPublishedState ||
                    nowMs - lastPublishedAtMs >= republishDelayMs()
                ) {
                    val traffic = sessionTraffic()
                    json.put("up", traffic.first)
                        .put("down", traffic.second)
                        .put("publishedAtMs", nowMs)
                    AtomicFile.writeText(
                        File(workDir(context), STATE_FILE),
                        json.toString(),
                    )
                    lastPublishedState = stateKey
                    lastPublishedAtMs = nowMs
                }
            }
            if (running || killSwitchHeld) armRepublish()
        } catch (_: Throwable) {
            // Best-effort: state publishing is evidence
            // plumbing, never behaviour.
        }
    }

    /** Publishes a snapshot now. Build 2196 (battery): an
     *  unchanged state whose last write is younger than
     *  REPUBLISH_MS is not rewritten (see publish) — the
     *  file already carries it; traffic counters and
     *  publishedAtMs refresh on the 30 s loop. */
    fun republish() = publish()

    // -- reading (any process) --

    /**
     * The main process's view of the state above — the
     * published snapshot, in the map shape MainActivity's
     * lanternState channel returns. A missing, unreadable or
     * stale snapshot reads as the stopped defaults.
     */
    fun publishedState(context: Context): Map<String, Any?> {
        val file = File(workDir(context), STATE_FILE)
        if (!file.isFile) return parsePublishedState(null)
        return try {
            parsePublishedState(file.readText())
        } catch (_: Throwable) {
            parsePublishedState(null)
        }
    }

    internal fun parsePublishedState(
        text: String?,
        nowMs: Long = System.currentTimeMillis(),
    ): Map<String, Any?> {
        val defaults: Map<String, Any?> = mapOf(
            "running" to false,
            "connected" to false,
            "proven" to false,
            "killSwitchHeld" to false,
            "connectGen" to 0L,
            "stage" to "idle",
            "exitCity" to "",
            "exitCountry" to "",
            "exitCode" to "",
            "selectedTag" to "",
            "servers" to -1,
            "serversJson" to "[]",
            "smartRouting" to false,
            "sinceMs" to 0L,
            "up" to 0L,
            "down" to 0L,
            "error" to null,
            "privateResult" to "",
            // Build 2229: switchSeq was published but
            // never carried through this parse — Dart
            // always read 0, so live-switch confirmation
            // (switchSeq > seqBefore) could never pass
            // and every live switch reported unconfirmed
            // after 20 s. Carried now, with serversSeq.
            "switchSeq" to 0L,
            "serversSeq" to 0L,
            // Build 2191 (R2191-1 round 7): carried
            // through like Psiphon's, so the Lab can
            // judge snapshot age per probe.
            "publishedAtMs" to 0L,
        )
        if (text == null) return defaults
        return try {
            val json = JSONObject(text)
            val claimsLive = json.optBoolean("running", false) ||
                json.optBoolean("connected", false) ||
                json.optBoolean("killSwitchHeld", false)
            val publishedAtMs = json.optLong("publishedAtMs", 0L)
            if (claimsLive && nowMs - publishedAtMs > STALE_SNAPSHOT_MS) {
                return defaults + ("publishedAtMs" to publishedAtMs)
            }
            mapOf(
                "running" to json.optBoolean("running", false),
                "connected" to json.optBoolean("connected", false),
                "proven" to json.optBoolean("proven", false),
                "killSwitchHeld" to json.optBoolean("killSwitchHeld", false),
                "connectGen" to json.optLong("connectGen", 0L),
                "stage" to json.optString("stage", "idle"),
                "exitCity" to json.optString("exitCity", ""),
                "exitCountry" to json.optString("exitCountry", ""),
                "exitCode" to json.optString("exitCode", ""),
                "selectedTag" to json.optString("selectedTag", ""),
                "servers" to json.optInt("servers", -1),
                "serversJson" to json.optString("serversJson", "[]"),
                "smartRouting" to json.optBoolean("smartRouting", false),
                "sinceMs" to json.optLong("sinceMs", 0L),
                "up" to json.optLong("up", 0L),
                "down" to json.optLong("down", 0L),
                "error" to json.optString("error", "").ifEmpty { null },
                "privateResult" to json.optString("privateResult", ""),
                "switchSeq" to json.optLong("switchSeq", 0L),
                "serversSeq" to json.optLong("serversSeq", 0L),
                "publishedAtMs" to publishedAtMs,
            )
        } catch (_: Throwable) {
            defaults
        }
    }
}

/**
 * The reflective handle on the plugin dex's LanternEngine —
 * the main app has no compile-time dependency on Lantern
 * code (the LML shape). All calls run on the service's
 * worker; gomobile calls can block on the network.
 */
private class LanternBridge(private val service: VpnService) {
    private var engine: Any? = null

    private fun classLoader(): ClassLoader = sharedClassLoader(service)

    private companion object {
        /** Build 2130: the plugin classloader is a PROCESS-WIDE
         *  SINGLETON, created exactly once per process and
         *  shared by every LanternBridge. Build 2129 cached it
         *  per bridge instance — but the :lantern process
         *  outlives service instances (the info / smart /
         *  private actions stopSelf() when no session runs),
         *  so a second bridge built a SECOND DexClassLoader
         *  over the same dexes, and Android allows a native
         *  library to be loaded by only ONE classloader per
         *  process: go.Seq's loadLibrary then threw
         *  UnsatisfiedLinkError ("already opened by
         *  ClassLoader…") for every later Lantern operation
         *  in that process — Lantern was dead until the
         *  process itself died. The ENGINE deliberately stays
         *  per-bridge: LanternEngine captures its VpnService
         *  and builds the TUN through it in openTun, so each
         *  bridge's engine must belong to its own live
         *  service; loaded through this one loader, the
         *  engine class (and go.Seq) initializes exactly
         *  once no matter how many bridges come and go. The
         *  loader retains no service reference — the
         *  DexClassLoader's parent is the app classloader. */
        @Volatile
        private var sharedLoader: ClassLoader? = null

        @Synchronized
        private fun sharedClassLoader(service: VpnService): ClassLoader {
            sharedLoader?.let { return it }
            val dir = service.getDir("lantern-code", Context.MODE_PRIVATE)
            val paths = mutableListOf<String>()
            for (asset in listOf("lantern-plugin.dex", "lantern-bridge.dex")) {
                val target = File(dir, asset)
                installDex(service, asset, target)
                paths += target.absolutePath
            }
            val created = ChildLoader(
                paths.joinToString(":"),
                service.getDir("lantern-opt", Context.MODE_PRIVATE).absolutePath,
                service.applicationInfo.nativeLibraryDir,
                service.classLoader,
            )
            sharedLoader = created
            return created
        }

        /** Copies one dex asset to app-private read-only storage
         *  (LML's install discipline): tmp file, sync, rename,
         *  read-only. A byte-identical existing copy is kept. */
        private fun installDex(service: VpnService, asset: String, target: File) {
            val bytes = service.assets.open(asset).use { it.readBytes() }
            if (target.isFile && target.readBytes().contentEquals(bytes)) return
            val tmp = File(target.parentFile, "$asset.tmp")
            if (tmp.exists()) tmp.delete()
            FileOutputStream(tmp).use { output ->
                output.write(bytes)
                output.fd.sync()
            }
            if (target.exists()) target.delete()
            check(tmp.renameTo(target)) { "Cannot install Lantern code" }
            if (target.canWrite()) target.setReadOnly()
        }
    }

    private fun invoke(name: String, types: Array<Class<*>>, vararg args: Any?): Any? {
        val target = engine ?: throw IllegalStateException("Lantern is not initialized")
        try {
            return target.javaClass.getMethod(name, *types).invoke(target, *args)
        } catch (e: InvocationTargetException) {
            val cause = e.cause
            if (cause is Exception) throw cause
            throw IllegalStateException("Lantern native operation failed", cause)
        }
    }

    /** Loads the bridge class and runs its initialize()
     *  (idempotent inside the bridge). */
    @Synchronized
    fun initialize() {
        if (engine == null) {
            val cls = classLoader().loadClass(
                "com.ralysnd.ember.lanternplugin.LanternEngine",
            )
            engine = cls.getConstructor(VpnService::class.java)
                .newInstance(service)
        }
        invoke("initialize", emptyArray())
    }

    fun setSession(ipv6: Boolean, mtu: Int, dns: String) {
        invoke(
            "setSession",
            arrayOf(Boolean::class.java, Int::class.java, String::class.java),
            ipv6, mtu, dns,
        )
    }

    fun servers(): String =
        invoke("servers", emptyArray()) as? String ?: "[]"

    fun connect(tag: String) {
        invoke("connect", arrayOf(String::class.java), tag)
    }

    fun connected(): Boolean =
        invoke("connected", emptyArray()) as? Boolean ?: false

    fun selectedServer(): String =
        invoke("selectedServer", emptyArray()) as? String ?: ""

    fun smartRouting(): Boolean =
        invoke("smartRouting", emptyArray()) as? Boolean ?: false

    fun setSmartRouting(on: Boolean) {
        invoke("setSmartRouting", arrayOf(Boolean::class.java), on)
    }

    fun addPrivateServer(ip: String, port: String, token: String, tag: String) {
        invoke(
            "addPrivateServer",
            arrayOf(
                String::class.java, String::class.java,
                String::class.java, String::class.java,
            ),
            ip, port, token, tag,
        )
    }

    fun deletePrivateServer(tag: String) {
        invoke("deletePrivateServer", arrayOf(String::class.java), tag)
    }

    fun tagAvailable(tag: String): Boolean =
        invoke(
            "tagAvailable",
            arrayOf(String::class.java),
            tag,
        ) as? Boolean ?: false

    fun privateServerEvent(): String =
        invoke("privateServerEvent", emptyArray()) as? String ?: ""

    fun dupTunFd(): ParcelFileDescriptor? =
        invoke("dupTunFd", emptyArray()) as? ParcelFileDescriptor

    @Synchronized
    fun close() {
        val current = engine
        engine = null
        if (current != null) {
            try {
                current.javaClass.getMethod("close").invoke(current)
            } catch (_: Throwable) {
                // Closing is best-effort; the process is the
                // core's container either way.
            }
        }
    }

    /** Child-first for the plugin's own packages, so the
     *  bindings' go.* never resolves to the main dex's
     *  Mozilla copies (LML's ChildLoader, verbatim shape). */
    private class ChildLoader(
        dexPath: String,
        optimizedDirectory: String,
        librarySearchPath: String?,
        parent: ClassLoader,
    ) : DexClassLoader(dexPath, optimizedDirectory, librarySearchPath, parent) {
        override fun loadClass(name: String, resolve: Boolean): Class<*> {
            if (name.startsWith("go.") || name.startsWith("lantern.io.") ||
                name.startsWith("com.ralysnd.ember.lanternplugin.")
            ) {
                findLoadedClass(name)?.let {
                    if (resolve) resolveClass(it)
                    return it
                }
                try {
                    val found = findClass(name)
                    if (resolve) resolveClass(found)
                    return found
                } catch (_: ClassNotFoundException) {
                    // Fall through to the parent.
                }
            }
            return super.loadClass(name, resolve)
        }
    }
}

class LanternVpnService : VpnService() {
    // Build 2198 (audit H1): control actions and the status
    // poll loop run on SEPARATE single-thread executors.
    // Before, watchStatus occupied the one worker forever,
    // so live-switch / smart-routing / server-list /
    // private-server actions queued behind it and never ran
    // while connected (and were discarded on stop).
    private val worker = Executors.newSingleThreadExecutor()
    private val statusWorker = Executors.newSingleThreadExecutor()
    private val stopping = AtomicBoolean(false)
    // 2205r2 (N1): start generation claimed at intent
    // receipt; a stop advances it, so a start queued on
    // the worker behind a private registration refuses
    // itself instead of resurrecting after disconnect.
    private val startGen = AtomicLong(0)
    // 2205r2 (N7/N8): proof epoch — a switch rebases the
    // traffic proof; the new server never inherits the
    // old server's proven.
    @Volatile private var proofEpoch: Long = 0L
    private val bridge = LanternBridge(this)

    /** Build 2123 (P-06): the underlying-network watch, as
     *  before the swap — the gomobile core re-dials per
     *  connection once the TUN points at a live network. */
    private val underlyingWatch =
        UnderlyingNetworkWatch(this, "LanternVpnService") {
            CrashLog.breadcrumb(
                this,
                "lantern:underlying-network-changed",
            )
        }

    /** The kill-switch hold's TUN duplicate (build 2129,
     *  kept from 2127 H4/H5): taken from the bridge once the
     *  session is connected; while it stays open and unread,
     *  a dead session's traffic blackholes instead of going
     *  direct. */
    private var tunDup: ParcelFileDescriptor? = null

    @Volatile
    private var inKillSwitch = false

    @Volatile
    private var sessionTag: String = ""

    /** Build 2149 (audit A43-09): the pinned private
     *  server's stored identity, carried on the start /
     *  switch intents; [applySelectedServer] synthesizes
     *  the exit identity from it when the core's list has
     *  no row for the pinned tag. */
    @Volatile
    private var sessionPinCountry: String = ""

    @Volatile
    private var sessionPinCode: String = ""

    // Build 2198 (audit medium): the live session's TUN
    // parameters, so a start-while-running can tell an
    // identical re-start (no-op) from changed settings
    // (apply/restart) instead of ignoring them.
    @Volatile private var sessionIpv6: Boolean = true
    @Volatile private var sessionMtu: Int = MTU
    @Volatile private var sessionDns: String = "1.1.1.1"
    @Volatile private var sessionSmartOn: Boolean = false

    /** Build 2198: bumped per startTunnel so a superseded
     *  status poller (restart path) exits instead of
     *  double-polling the new session. */
    @Volatile private var watchGen: Long = 0L

    // Build 2209 (battery): last exit-identity readback.
    // applySelectedServer ran on EVERY 3.5 s status poll
    // screen-on — a gomobile call + JSON parse, and in a
    // pinned session a full bridge.servers() fleet list
    // fetch + parse (~1,028/hour) to re-derive an identity
    // that only moves on a switch or a core auto-move.
    @Volatile private var identityReadAtMs: Long = 0L

    // Build 2209 (battery): the pinned tag whose identity
    // a readback has already resolved — including the
    // honest-blank synthesis for a public pin, whose
    // exitCountry stays "" and would otherwise re-parse
    // the full fleet list on every poll forever.
    @Volatile private var identityResolvedTag: String = ""

    override fun onCreate() {
        super.onCreate()
        // Round-3 (scan 28): native power marker watch
        // for the battery report (gated by its toggle).
        PowerTaintWatch.register(this)
        LanternStateStore.bindAppContext(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Build 2068: the start net, same shape as the other
        // engines' — a Throwable escaping the guarded body is
        // recorded in crash.log and the service stops
        // gracefully.
        return try {
            onStartCommandGuarded(intent, flags, startId)
        } catch (e: Throwable) {
            CrashLog.append(this, "LanternVpnService.onStartCommand", e)
            stopSelf()
            START_NOT_STICKY
        }
    }

    private fun onStartCommandGuarded(intent: Intent?, flags: Int, startId: Int): Int {
        underlyingWatch.start()
        when (intent?.action) {
            ACTION_STOP -> {
                // Build 2190 (LC3-2): a shade Disconnect
                // (no origin extra) during a DPI Lab run
                // advances the shared stop sequence Dart
                // watches — the stop lands, and the run
                // cancels honestly instead of recording
                // the post-stop network as verdicts. App
                // and claim stops carry the origin extra.
                if (intent.getStringExtra(EXTRA_STOP_ORIGIN) == null) {
                    ConnectWidget.noteLabNotificationStop(this)
                }
                startGen.incrementAndGet()
                stopTunnel()
                EngineClaim.release(this, EngineClaim.LANTERN)
                return START_NOT_STICKY
            }
            ACTION_START -> {
                EngineClaim.claim(this, EngineClaim.LANTERN)
                // Build 2229: a fresh connect never inherits
                // a previous session's published error. The
                // error is cleared at intent receipt —
                // before queueing, on BOTH the fresh and
                // the already-running reapply paths — so a
                // stale info/switch error cannot poison
                // this connect (2228's Dart cut tore slow
                // redials down on exactly that stale error;
                // the cut is gone, and the stale value now
                // never survives a start either).
                LanternStateStore.serviceError = null
                startInForeground()
                val ipv6 = intent.getBooleanExtra(EXTRA_IPV6, true)
                val mtu = clampMtu(intent.getIntExtra(EXTRA_MTU, MTU))
                // 2205r3 (R2-10): strict parse, same 1.1.1.1
                // fallback — invalid v6 ('abcd:ef', ':::')
                // passed the charset regex before.
                val dns = intent.getStringExtra(EXTRA_DNS)
                    ?.split(",")?.firstOrNull()?.trim()
                    ?.takeIf { candidate ->
                        val v4 = candidate.matches(
                            Regex("""\d{1,3}(\.\d{1,3}){3}"""),
                        ) && candidate.split(".").all {
                            (it.toIntOrNull() ?: 256) in 0..255
                        }
                        val v6 = candidate.contains(":") &&
                            candidate.matches(Regex("""[0-9a-fA-F:.]+""")) &&
                            runCatching {
                                java.net.InetAddress.getByName(candidate)
                                    .hostAddress?.contains(":") == true
                            }.getOrDefault(false)
                        v4 || v6
                    } ?: "1.1.1.1"
                val tag = intent.getStringExtra(EXTRA_TAG) ?: ""
                val pinCountry =
                    intent.getStringExtra(EXTRA_PIN_COUNTRY) ?: ""
                val pinCode = intent.getStringExtra(EXTRA_PIN_CODE) ?: ""
                val smartOn = intent.getBooleanExtra(EXTRA_SMART_ON, false)
                inKillSwitch = intent.getBooleanExtra(EXTRA_KILL_SWITCH, false)
                if (LanternStateStore.running) {
                    // Build 2198 (audit medium): a start over a
                    // live session applies tag/smart live
                    // instead of ignoring them; TUN-shape
                    // changes defer to the next connect
                    // (owner guard, below).
                    val tunShapeChanged = ipv6 != sessionIpv6 ||
                        mtu != sessionMtu || dns != sessionDns
                    sessionPinCountry = pinCountry
                    sessionPinCode = pinCode
                    if (tunShapeChanged) {
                        // Owner guard 2026-12-16: Lantern works
                        // on the owner's phone. Restarting a
                        // working tunnel to apply a TUN-shape
                        // change mid-session is DEFERRED — the
                        // change is breadcrumbed and applies at
                        // the next fresh connect; tag/smart
                        // still apply live below.
                        CrashLog.breadcrumb(
                            this,
                            "lantern:tun-shape-change-deferred",
                        )
                    }
                    val reapplyGen = startGen.get()
                    run {
                        worker.execute {
                            if (reapplyGen != startGen.get() ||
                                stopping.get()
                            ) return@execute
                            try {
                                if (smartOn != sessionSmartOn) {
                                    bridge.setSmartRouting(smartOn)
                                    sessionSmartOn = smartOn
                                    LanternStateStore.smartRouting =
                                        bridge.smartRouting()
                                }
                                if (tag != sessionTag) {
                                    // Scan 11: tag after success.
                                    bridge.connect(tag)
                                    sessionTag = tag
                                    // 2205r2 (N7): new server,
                                    // fresh proof.
                                    LanternStateStore.proven = false
                                    proofEpoch++
                                    LanternStateStore.switchSeq++
                                    applySelectedServer(force = true)
                                }
                                // Build 2229: a successful
                                // reapply clears any stale
                                // published error, like a
                                // successful switch always
                                // has — the session just
                                // proved itself live.
                                LanternStateStore.serviceError = null
                            } catch (e: Throwable) {
                                CrashLog.append(
                                    this,
                                    "LanternVpnService.reapply",
                                    e,
                                )
                                // Build 2262 (scan 2): a failed
                                // start-over-live reapply is
                                // never silent — publish it
                                // like a failed switch does,
                                // unless a stop/newer start
                                // already superseded it.
                                if (reapplyGen == startGen.get() &&
                                    !stopping.get()
                                ) {
                                    LanternStateStore.serviceError =
                                        e.message ?: e.toString()
                                }
                            } finally {
                                LanternStateStore.republish()
                            }
                        }
                    }
                    return START_STICKY
                }
                stopping.set(false)
                val gen = startGen.incrementAndGet()
                sessionPinCountry = pinCountry
                sessionPinCode = pinCode
                // A fresh start over a kill-switch hold:
                // close the held duplicate and clear the hold
                // before this start establishes its own.
                if (LanternStateStore.killSwitchHeld) {
                    LanternStateStore.killSwitchHeld = false
                    closeTunDup()
                }
                worker.execute {
                    try {
                        startTunnel(tag, ipv6, mtu, dns, smartOn, gen)
                    } catch (e: Throwable) {
                        CrashLog.append(
                            this,
                            "LanternVpnService.startTunnel",
                            e,
                        )
                        Log.e(TAG, "the Lantern tunnel did not start", e)
                        if (LanternStateStore.serviceError == null) {
                            LanternStateStore.serviceError =
                                e.message ?: e.toString()
                        }
                        fail()
                    }
                }
                return START_STICKY
            }
            ACTION_INFO -> {
                // The picker's list fetch: initialize the core
                // (no VPN) and publish its server list. The
                // service stops itself afterwards when no
                // session runs.
                worker.execute {
                    try {
                        bridge.initialize()
                        refreshServers()
                        LanternStateStore.smartRouting = bridge.smartRouting()
                        // Build 2229: a landed server list
                        // clears any stale published error —
                        // the fetch just proved the core
                        // alive, and the stale value aborted
                        // Dart's list wait / connect.
                        LanternStateStore.serviceError = null
                        LanternStateStore.republish()
                    } catch (e: Throwable) {
                        CrashLog.append(this, "LanternVpnService.info", e)
                        if (LanternStateStore.serviceError == null) {
                            LanternStateStore.serviceError =
                                e.message ?: e.toString()
                        }
                        LanternStateStore.republish()
                    } finally {
                        if (!LanternStateStore.running) stopSelf(startId)
                    }
                }
                return START_NOT_STICKY
            }
            ACTION_SET_SMART -> {
                val on = intent.getBooleanExtra(EXTRA_SMART_ON, false)
                worker.execute {
                    try {
                        bridge.initialize()
                        bridge.setSmartRouting(on)
                        LanternStateStore.smartRouting = bridge.smartRouting()
                    } catch (e: Throwable) {
                        CrashLog.append(this, "LanternVpnService.setSmart", e)
                    } finally {
                        LanternStateStore.republish()
                        if (!LanternStateStore.running) stopSelf(startId)
                    }
                }
                return START_NOT_STICKY
            }
            ACTION_SWITCH -> {
                // Build 2131: live server switch. A running
                // session re-selects inside the live tunnel —
                // the core switches via SelectServer, no TUN
                // rebuild. When no session runs there is
                // nothing to switch; the intent is ignored
                // (the Dart side only sends it while running).
                if (!LanternStateStore.running) return START_NOT_STICKY
                val newTag = intent.getStringExtra(EXTRA_TAG) ?: ""
                val newPinCountry =
                    intent.getStringExtra(EXTRA_PIN_COUNTRY) ?: ""
                val newPinCode = intent.getStringExtra(EXTRA_PIN_CODE) ?: ""
                val switchGen = startGen.get()
                worker.execute {
                    // Build 2198 (H1): a switch queued before a
                    // stop must not resurrect the session.
                    if (switchGen != startGen.get() ||
                        stopping.get() || !LanternStateStore.running
                    ) {
                        return@execute
                    }
                    try {
                        // Build 2205 (scan 11): the tag/pin
                        // move only AFTER the core accepts
                        // the switch — assigning first made
                        // a failed switch display (and
                        // synthesize the exit for) a server
                        // the session never moved to.
                        bridge.connect(newTag)
                        sessionTag = newTag
                        sessionPinCountry = newPinCountry
                        sessionPinCode = newPinCode
                        LanternStateStore.serviceError = null
                        // 2205r2 (N7): the new server starts
                        // unproven, and Dart confirms THIS
                        // switch by its sequence.
                        LanternStateStore.proven = false
                        if (newTag.isEmpty()) {
                            LanternStateStore.selectedTag = ""
                        }
                        proofEpoch++
                        LanternStateStore.switchSeq++
                        applySelectedServer(force = true)
                    } catch (e: Throwable) {
                        CrashLog.append(this, "LanternVpnService.switch", e)
                        if (LanternStateStore.serviceError == null) {
                            LanternStateStore.serviceError =
                                e.message ?: e.toString()
                        }
                    } finally {
                        LanternStateStore.republish()
                    }
                }
                return START_STICKY
            }
            ACTION_ADD_PRIVATE -> {
                val ip = intent.getStringExtra(EXTRA_IP) ?: ""
                val port = intent.getIntExtra(EXTRA_PORT, 8080)
                val token = intent.getStringExtra(EXTRA_TOKEN) ?: ""
                val tag = intent.getStringExtra(EXTRA_TAG) ?: ""
                worker.execute {
                    try {
                        registerPrivate(ip, port, token, tag)
                    } catch (e: Throwable) {
                        CrashLog.append(this, "LanternVpnService.addPrivate", e)
                        LanternStateStore.privateResult =
                            "error|${verdictTag(tag)}|Adding your private server failed: " +
                            (e.message ?: e.toString())
                    } finally {
                        LanternStateStore.republish()
                        if (!LanternStateStore.running) stopSelf(startId)
                    }
                }
                return START_NOT_STICKY
            }
            ACTION_REMOVE_PRIVATE -> {
                val tag = intent.getStringExtra(EXTRA_TAG) ?: ""
                worker.execute {
                    try {
                        bridge.initialize()
                        bridge.deletePrivateServer(tag)
                    } catch (e: Throwable) {
                        CrashLog.append(this, "LanternVpnService.removePrivate", e)
                    } finally {
                        LanternStateStore.republish()
                        if (!LanternStateStore.running) stopSelf(startId)
                    }
                }
                return START_NOT_STICKY
            }
        }
        return START_NOT_STICKY
    }

    /**
     * Registers the private server through the bridge and
     * waits for the core's listener verdict: an onError
     * event fails the registration in plain words; silence
     * past the budget reads as registered (the API is
     * fire-and-forget on success in the official client too —
     * the connect that follows is the real proof).
     */
    private fun registerPrivate(ip: String, port: Int, token: String, tag: String) {
        // Build 2198 (audit medium): clear the previous
        // verdict first — a stale ok must never read as this
        // attempt's proof.
        LanternStateStore.privateResult = ""
        bridge.initialize()
        // Gomobile order (delta §1.7): ip, port-as-string,
        // accessToken, tag.
        //
        // Build 2132: the core PERSISTS private servers
        // across sessions, and radiance refuses a second
        // add of a stored tag ("server \"<tag>\" already
        // exists"). Re-adding OURS is idempotent by intent —
        // the stored entry is exactly what the pinned
        // connect needs — so that one failure reads as
        // success here. A different key for the same server
        // never reaches this path over a stale entry:
        // setPrivateKey in Dart removes the old registration
        // first, so a stored entry under our tag always
        // carries the current key's config.
        try {
            bridge.addPrivateServer(ip, port.toString(), token, tag)
        } catch (e: Throwable) {
            if (!isAlreadyRegistered(e, tag)) throw e
        }
        val deadline = System.currentTimeMillis() + PRIVATE_EVENT_WAIT_MS
        var sawEvent = false
        while (System.currentTimeMillis() < deadline) {
            val event = bridge.privateServerEvent()
            if (event.startsWith("error|")) {
                // The same already-registered verdict can
                // also arrive as a listener error event.
                if (isAlreadyRegistered(event.removePrefix("error|"), tag)) {
                    sawEvent = true
                    break
                }
                // Build 2205 (scan 10): the verdict names
                // its tag, so Dart can refuse a stale
                // verdict for a different server.
                LanternStateStore.privateResult =
                    "error|${verdictTag(tag)}|Your server could not be added: " +
                    event.removePrefix("error|")
                return
            }
            if (event.startsWith("event|")) {
                sawEvent = true
                break
            }
            Thread.sleep(250)
        }
        // Build 2198 (audit medium, owner guard 2026-12-16:
        // Lantern WORKS on the owner's phone — the working
        // connect path is regression-locked). The core's
        // confirmation (isTagAvailable / server list) is
        // checked and breadcrumbed, but silence still reads
        // as registered exactly as before: making strict
        // confirmation a hard gate risks breaking the
        // working private connect if the core neither emits
        // an event nor lists the private tag (build 2132
        // proved the list unreliable for private rows).
        // What DID change: the stale verdict is cleared
        // above and every ok carries a unique stamp, so a
        // previous attempt's ok can no longer pass as this
        // one's. Strict confirmation stays staged until it
        // is proven on device.
        val confirmed = runCatching { bridge.tagAvailable(tag) }
            .getOrDefault(false) ||
            runCatching {
                JSONArray(bridge.servers()).let { list ->
                    (0 until list.length()).any {
                        list.optJSONObject(it)?.optString("tag") == tag
                    }
                }
            }.getOrDefault(false)
        CrashLog.breadcrumb(
            this,
            "lantern:private-register event=$sawEvent confirmed=$confirmed",
        )
        // The attempt stamp makes every verdict unique, so
        // Dart can tell a fresh ok from the previous one.
        LanternStateStore.privateResult =
            "ok|${verdictTag(tag)}|${System.currentTimeMillis()}"
    }

    /**
     * True when [text] is the core's "this tag is already
     * stored" verdict for [tag] (build 2132) — the one
     * addPrivateServer failure that means the registration
     * we wanted is already in place.
     */
    private fun isAlreadyRegistered(text: String, tag: String): Boolean =
        tag.isNotEmpty() &&
            text.contains("already exists") &&
            text.contains(tag)

    /** The same check over a throwable's whole cause chain. */
    private fun isAlreadyRegistered(e: Throwable, tag: String): Boolean {
        val chain = StringBuilder()
        var cur: Throwable? = e
        while (cur != null) {
            chain.append(cur.message ?: cur.toString()).append('\n')
            cur = cur.cause
        }
        return isAlreadyRegistered(chain.toString(), tag)
    }

    /** 2205r2 (N18): a tag containing '|' broke the
     *  verdict framing; the tag rides URL-encoded. */
    private fun verdictTag(tag: String): String =
        java.net.URLEncoder.encode(tag, "UTF-8")

    private fun refreshServers() {
        val json = bridge.servers()
        LanternStateStore.serversJson = json
        LanternStateStore.servers = try {
            JSONArray(json).length()
        } catch (_: Throwable) {
            -1
        }
        // Build 2229: this fetch landed — Dart confirms
        // by sequence, identical list or not.
        LanternStateStore.serversSeq++
    }

    private fun startTunnel(
        tag: String,
        ipv6: Boolean,
        mtu: Int,
        dns: String,
        smartOn: Boolean = false,
        gen: Long = 0,
    ) {
        // 2205r2 (N1): a stop that overtook this queued
        // start refuses it at dequeue.
        if ((gen != 0L && gen != startGen.get()) || stopping.get()) {
            return
        }
        LanternStateStore.serviceError = null
        LanternStateStore.proven = false
        LanternStateStore.stage = "starting"
        sessionTag = tag
        sessionIpv6 = ipv6
        sessionMtu = mtu
        sessionDns = dns
        sessionSmartOn = smartOn
        watchGen++
        bridge.initialize()
        bridge.setSession(ipv6, mtu, dns)
        // Build 2149 (audit A43-27): the core init above
        // forces smart routing OFF; a stored ON is applied
        // now, after init, so the user's choice survives the
        // connect it was made for. OFF (the default) applies
        // nothing — the init state stands.
        if (smartOn) bridge.setSmartRouting(true)
        LanternStateStore.smartRouting = bridge.smartRouting()
        // The list rides along: the picker is populated by
        // the time the session is up (best-effort — a list
        // failure never blocks the connect).
        runCatching { refreshServers() }
        if ((gen != 0L && gen != startGen.get()) || stopping.get()) {
            return
        }
        bridge.connect(tag)
        if ((gen != 0L && gen != startGen.get()) || stopping.get()) {
            // Stopped mid-connect: do not publish a live
            // session the user already disconnected.
            runCatching { bridge.close() }
            LanternStateStore.running = false
            LanternStateStore.connected = false
            LanternStateStore.proven = false
            LanternStateStore.stage = "idle"
            LanternStateStore.republish()
            return
        }
        LanternStateStore.running = true
        LanternStateStore.startedAtMs = System.currentTimeMillis()
        LanternStateStore.markTrafficBase()
        updateNotification()
        watchStatus()
    }

    /**
     * Polls the core's own connected verdict (LML's 3.5 s
     * checkStatus shape): connected display comes only from
     * Mobile.isVPNConnected(), the exit identity from
     * getSelectedServerJSON(). A connected session that the
     * core stops reporting, while no stop was requested, is
     * a death: the kill switch decides hold vs teardown.
     */
    private fun watchStatus() {
        val gen = watchGen
        statusWorker.execute {
            var wasConnected = false
            var missedPolls = 0
            // Build 2198 (audit H7): proof bookkeeping — the
            // UID counters when the core first reported
            // connected, and when that was. Proven = counters
            // moved since (data actually flowed); connected
            // with no movement past the window reads
            // 'unproven', never a plain 'up'.
            var proofBaseUp = -1L
            var proofBaseDown = -1L
            var connectedSinceMs = 0L
            var seenProofEpoch = proofEpoch
            var proofSettled = false
            // Build 2259 (scan M7): stale-data-plane
            // tracking for the proven latch — last
            // counter totals and when they last moved.
            var lastTrafficUp = -1L
            var lastTrafficDown = -1L
            var lastTrafficMoveMs = 0L
            while (!stopping.get() && LanternStateStore.running && gen == watchGen) {
                val connected = runCatching { bridge.connected() }
                    .getOrDefault(false)
                if (connected) {
                    missedPolls = 0
                    if (!wasConnected) {
                        wasConnected = true
                        // Build 2231: see lantern:proven.
                        CrashLog.breadcrumb(
                            this@LanternVpnService,
                            "lantern:connected (core report)",
                        )
                        LanternStateStore.connected = true
                        LanternStateStore.proven = false
                        val traffic = LanternStateStore.sessionTraffic()
                        proofBaseUp = traffic.first
                        proofBaseDown = traffic.second
                        connectedSinceMs = System.currentTimeMillis()
                        seenProofEpoch = proofEpoch
                        proofSettled = false
                        lastTrafficUp = traffic.first
                        lastTrafficDown = traffic.second
                        lastTrafficMoveMs = connectedSinceMs
                        LanternStateStore.stage = "starting"
                        // The kill-switch duplicate: taken
                        // once the bridge has a TUN to dup.
                        if (tunDup == null) {
                            tunDup = runCatching { bridge.dupTunFd() }
                                .getOrNull()
                        }
                        updateNotification()
                    }
                    applySelectedServer()
                    // Build 2259 (scan M7): the proven latch
                    // re-proves on staleness. Ten minutes
                    // with zero counter movement while the
                    // core claims connected clears proven
                    // (orange demotes) and rebases the
                    // proof — fresh volume must earn it
                    // back. The session is never torn down
                    // (owner guard); idle-but-alive simply
                    // reads unproven until traffic moves.
                    run {
                        val trafficNow =
                            LanternStateStore.sessionTraffic()
                        val nowMs = System.currentTimeMillis()
                        if (trafficNow.first >= 0 &&
                            trafficNow.second >= 0
                        ) {
                            if (trafficNow.first != lastTrafficUp ||
                                trafficNow.second != lastTrafficDown
                            ) {
                                lastTrafficUp = trafficNow.first
                                lastTrafficDown = trafficNow.second
                                lastTrafficMoveMs = nowMs
                            } else if (LanternStateStore.proven &&
                                lastTrafficMoveMs > 0 &&
                                nowMs - lastTrafficMoveMs >= 600_000
                            ) {
                                LanternStateStore.proven = false
                                LanternStateStore.stage = "unproven"
                                proofBaseUp = trafficNow.first
                                proofBaseDown = trafficNow.second
                                connectedSinceMs = nowMs
                                proofSettled = true
                                lastTrafficMoveMs = nowMs
                                CrashLog.breadcrumb(
                                    this@LanternVpnService,
                                    "lantern:proven-stale (no " +
                                        "traffic for 10 min; " +
                                        "re-proof required)",
                                )
                                updateNotification()
                            }
                        }
                    }
                    if (!LanternStateStore.proven) {
                        val traffic = LanternStateStore.sessionTraffic()
                        val nowMs = System.currentTimeMillis()
                        if (seenProofEpoch != proofEpoch) {
                            // 2205r2 (N7): switched server —
                            // rebase; old proof never carries.
                            seenProofEpoch = proofEpoch
                            proofBaseUp = traffic.first
                            proofBaseDown = traffic.second
                            connectedSinceMs = nowMs
                            proofSettled = false
                        }
                        // 2205r2 (N8): the UID counter counts
                        // the core's own control traffic too.
                        // The first seconds' burst (server
                        // list / SDK control) is rebased away,
                        // and proof then needs real volume —
                        // not one byte. The session is never
                        // torn down on proof failure (owner
                        // guard); it stays honestly unproven.
                        if (!proofSettled &&
                            nowMs - connectedSinceMs >= 5_000
                        ) {
                            proofSettled = true
                            proofBaseUp = traffic.first
                            proofBaseDown = traffic.second
                        }
                        // 2205r3 (R2-8): the UID counter also
                        // counts the core's own control
                        // traffic — 16 KiB after a 3 s settle
                        // was reachable by control alone.
                        // Proof now needs real user volume
                        // BOTH ways after a 5 s settle:
                        // >=128 KiB down and >=8 KiB up.
                        // (Strict request-proof gate remains
                        // owner-deferred; unproven stays up.)
                        val movedDown = if (proofBaseDown >= 0) {
                            (traffic.second - proofBaseDown)
                                .coerceAtLeast(0)
                        } else {
                            0L
                        }
                        val movedUp = if (proofBaseUp >= 0) {
                            (traffic.first - proofBaseUp)
                                .coerceAtLeast(0)
                        } else {
                            0L
                        }
                        val moved = proofSettled &&
                            movedDown >= 131_072L &&
                            movedUp >= 8_192L
                        when {
                            moved -> {
                                LanternStateStore.proven = true
                                LanternStateStore.stage = "up"
                                // Build 2231: proof edges
                                // breadcrumb — the owner's
                                // 2026-12-22 screenshot (list
                                // loaded, session gone, only
                                // the unproven notice left)
                                // was undecidable from logs
                                // because connected/proven/
                                // unproven/death wrote
                                // nothing. No destinations,
                                // just the edge.
                                CrashLog.breadcrumb(
                                    this@LanternVpnService,
                                    "lantern:proven",
                                )
                                updateNotification()
                            }
                            System.currentTimeMillis() - connectedSinceMs >=
                                PROOF_WINDOW_MS &&
                                LanternStateStore.stage != "unproven" -> {
                                LanternStateStore.stage = "unproven"
                                CrashLog.breadcrumb(
                                    this@LanternVpnService,
                                    "lantern:unproven (connected, " +
                                        "traffic below proof " +
                                        "thresholds)",
                                )
                                updateNotification()
                            }
                        }
                    }
                } else if (wasConnected) {
                    missedPolls++
                    if (missedPolls >= 2) {
                        // Build 2262 (scan 8): one immediate
                        // re-verify before declaring death —
                        // two missed polls alone must not
                        // tear down (or hold) a session the
                        // core still reports connected.
                        val stillConnected = runCatching {
                            bridge.connected()
                        }.getOrDefault(false)
                        if (stillConnected) {
                            missedPolls = 0
                        } else {
                            onSessionDied("the Lantern core stopped reporting a connection")
                            return@execute
                        }
                    }
                }
                // Build 2196 (battery): no unconditional
                // republish per 3.5 s poll — state changes
                // publish through their setters (deduped in
                // publish), and the store's 30 s loop keeps
                // traffic counters + publishedAtMs fresh.
                try {
                    // Build 2205 (scan 60): screen off, the
                    // status poll stretches 3.5 s -> 30 s
                    // (the UR shape). Death detection (2
                    // missed polls) then takes up to a
                    // minute screen-off.
                    val screenOn =
                        getSystemService(PowerManager::class.java)
                            ?.isInteractive ?: true
                    // Build 2248 (battery, Lantern 28.5%/h):
                    // once proven and settled for a minute,
                    // the screen-on status poll stretches
                    // 3.5 s -> 10 s. Death detection (2
                    // misses) then takes up to ~20 s instead
                    // of ~7 s on a settled session — the
                    // stated tradeoff; connecting/unproven
                    // keeps 3.5 s exactly.
                    val settled = LanternStateStore.connected &&
                        LanternStateStore.proven &&
                        connectedSinceMs > 0 &&
                        System.currentTimeMillis() - connectedSinceMs >= 60_000
                    Thread.sleep(
                        when {
                            !screenOn -> STATUS_POLL_SCREEN_OFF_MS
                            settled -> STATUS_POLL_SETTLED_MS
                            else -> STATUS_POLL_MS
                        }
                    )
                } catch (e: InterruptedException) {
                    return@execute
                }
            }
        }
    }

    /** The selected server's identity, from the core's own
     *  JSON: {tag, location{city, country, country_code}} —
     *  the getAvailableServers entry shape. Unparseable or
     *  empty reads leave the previous identity in place. */
    private fun applySelectedServer(force: Boolean = false) {
        // Build 2209 (battery): once an identity is known,
        // re-read it at most every IDENTITY_REFRESH_MS —
        // a core auto-move still lands within 30 s, and
        // switch/reapply call sites force an immediate
        // read. While the identity is still blank (or the
        // pinned tag is not yet the published one) every
        // poll reads, exactly as before, so the exit line
        // fills as fast as it ever did.
        val nowMs = System.currentTimeMillis()
        val identityKnown =
            LanternStateStore.exitCountry.isNotEmpty() ||
                (sessionTag.isNotEmpty() &&
                    identityResolvedTag == sessionTag &&
                    LanternStateStore.selectedTag == sessionTag)
        if (!force &&
            identityKnown &&
            nowMs - identityReadAtMs < IDENTITY_REFRESH_MS
        ) {
            return
        }
        identityReadAtMs = nowMs
        // Rescan 2209-final L-2: identityResolvedTag is
        // stamped only after a SUCCESSFUL read below —
        // stamping it here, before the read, throttled
        // the retry for IDENTITY_REFRESH_MS after an
        // empty/failed readback (the synthesis sets
        // selectedTag, so identityKnown read true and
        // the exit line filled up to 30 s late).
        // Build 2131: in a PINNED session the core's
        // SelectedServer JSON prefers its auto-selected
        // server, which misreports the exit (the owner's
        // 2130 verdict: pinned to his private server, the
        // exit showed a free public one). Resolve the exit
        // identity from the full server list by the session
        // tag instead; automatic sessions keep the core's
        // own readback below.
        val pinned = sessionTag
        if (pinned.isNotEmpty()) {
            val listJson = runCatching { bridge.servers() }.getOrDefault("")
            // Rescan 2209-final L-2: a read counts as
            // successful only when the fleet list came
            // back non-blank and parsed — a parsed list
            // with no row for the pin is a genuine
            // resolution (the honest-blank synthesis
            // below), a blank/failed read is not.
            var readOk = false
            if (listJson.isNotBlank()) {
                try {
                    val raw = JSONArray(listJson)
                    readOk = true
                    for (i in 0 until raw.length()) {
                        val entry = raw.optJSONObject(i) ?: continue
                        if (entry.optString("tag", "") != pinned) continue
                        LanternStateStore.selectedTag = pinned
                        val city = entry.optString("city", "")
                        val country = entry.optString("country", "")
                        val code = entry.optString("countryCode", "")
                        if (city.isNotEmpty()) LanternStateStore.exitCity = city
                        if (country.isNotEmpty()) {
                            LanternStateStore.exitCountry = country
                        }
                        if (code.isNotEmpty()) LanternStateStore.exitCode = code
                        identityResolvedTag = pinned
                        return
                    }
                } catch (_: Throwable) {
                    // The list readback is display only.
                    readOk = false
                }
            }
            // Build 2149 (audit A43-09): no list row for the
            // pinned tag. Before this build the lookup
            // returned here and left the PREVIOUS exit's
            // identity standing under the new pin (the 2130
            // misreport class). Mirror the Dart picker's
            // synthesis instead: the exit IS the pinned
            // server, with the stored identity the start /
            // switch intent carried (empty for a public pin —
            // an honest blank, never the previous server's
            // geography).
            LanternStateStore.selectedTag = pinned
            LanternStateStore.exitCity = ""
            LanternStateStore.exitCountry = sessionPinCountry
            LanternStateStore.exitCode = sessionPinCode
            // Rescan 2209-final L-2: stamp only a
            // successful read. After a failed one, clear
            // any stale stamp for this tag too, so the
            // next poll retries at once instead of
            // waiting out IDENTITY_REFRESH_MS.
            if (readOk) {
                identityResolvedTag = pinned
            } else if (identityResolvedTag == pinned) {
                identityResolvedTag = ""
            }
            return
        }
        val raw = runCatching { bridge.selectedServer() }.getOrDefault("")
        if (raw.isBlank()) return
        try {
            val json = JSONObject(raw)
            val tag = json.optString("tag", "")
            if (tag.isNotEmpty()) LanternStateStore.selectedTag = tag
            val location = json.optJSONObject("location") ?: json
            val city = location.optString("city", "")
            val country = location.optString("country", "")
            val code = location.optString("country_code", "")
            if (city.isNotEmpty()) LanternStateStore.exitCity = city
            if (country.isNotEmpty()) LanternStateStore.exitCountry = country
            if (code.isNotEmpty()) LanternStateStore.exitCode = code
        } catch (_: Throwable) {
            // The readback is display only.
        }
    }

    private fun fail() {
        runCatching { bridge.close() }
        LanternStateStore.running = false
        LanternStateStore.connected = false
        LanternStateStore.proven = false
        LanternStateStore.stage = "error"
        LanternStateStore.republish()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    /**
     * An unexpected mid-session death. With the kill switch
     * on and a TUN duplicate held, the duplicate stays open
     * (traffic blackholes) and the service stays in the
     * foreground saying so, until the user disconnects or a
     * fresh start replaces it. Otherwise the ordinary
     * teardown. (If the :lantern process itself dies, no hold
     * is possible — the TUN closes with the process; that is
     * the gomobile shape's limit, recorded in the leg report.)
     */
    private fun onSessionDied(reason: String) {
        // Build 2231: a session death is never silent.
        // Before this, the non-kill-switch path tore the
        // tunnel down with no breadcrumb and no published
        // error, so the UI kept only Dart's stale
        // "session is unproven" notice under a "failed to
        // start" card (owner screenshot 2026-12-22) and
        // the log could not tell a core death from a
        // user disconnect or arbitration. The reason now
        // breadcrumbs and publishes as the error; a fresh
        // ACTION_START clears it (build 2229).
        CrashLog.breadcrumb(this, "lantern:session-died ($reason)")
        if (inKillSwitch && tunDup != null) {
            stopping.set(true)
            // Build 2262 (scan 8): close the bridge in the
            // hold — death was inferred from missed polls,
            // so a still-live core must not keep reading
            // the TUN behind a "holding" claim. The held
            // dup keeps the interface as a blackhole.
            runCatching { bridge.close() }
            CrashLog.breadcrumb(this, "lantern:kill-switch-hold ($reason)")
            LanternStateStore.killSwitchHeld = true
            LanternStateStore.running = false
            LanternStateStore.connected = false
            LanternStateStore.proven = false
            LanternStateStore.serviceError =
                "The Lantern session ended: $reason. " +
                    "The kill switch is holding the tunnel."
            LanternStateStore.republish()
            updateNotification()
        } else {
            stopTunnel()
            // After teardown (stopTunnel publishes idle):
            // the death reason is the published error.
            LanternStateStore.serviceError =
                "The Lantern session ended: $reason."
        }
    }

    private fun closeTunDup() {
        try {
            tunDup?.close()
        } catch (e: Exception) {
            // Already closed.
        }
        tunDup = null
    }

    private fun stopTunnel() {
        stopTunnelInternal()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    /** Build 2198: teardown without stopping the service —
     *  the start-while-running restart reuses it. */
    private fun stopTunnelInternal() {
        startGen.incrementAndGet()
        stopping.set(true)
        // A manual stop releases a kill-switch hold.
        LanternStateStore.killSwitchHeld = false
        closeTunDup()
        runCatching { bridge.close() }
        LanternStateStore.running = false
        LanternStateStore.connected = false
        LanternStateStore.proven = false
        LanternStateStore.stage = "idle"
        LanternStateStore.exitCity = ""
        LanternStateStore.exitCountry = ""
        LanternStateStore.exitCode = ""
        LanternStateStore.selectedTag = ""
        LanternStateStore.republish()
    }

    override fun onRevoke() {
        // Build 2264 (A-L2): journal the revoke by engine name.
        CrashLog.breadcrumb(this, "onRevoke:lantern")
        ConnectWidget.noteLabRevokeStop(this)
        stopTunnel()
        super.onRevoke()
    }

    override fun onDestroy() {
        PowerTaintWatch.unregister(this)
        underlyingWatch.stop()
        EngineClaim.release(this, EngineClaim.LANTERN)
        startGen.incrementAndGet()
        stopping.set(true)
        closeTunDup()
        runCatching { bridge.close() }
        // Build 2259 (scan M8): onDestroy clears the
        // whole live claim and republishes, like
        // stopTunnelInternal — a destroyed service must
        // not leave connected=true (or a stale exit
        // identity) standing in the published state.
        LanternStateStore.killSwitchHeld = false
        LanternStateStore.running = false
        LanternStateStore.connected = false
        LanternStateStore.proven = false
        LanternStateStore.stage = "idle"
        LanternStateStore.exitCity = ""
        LanternStateStore.exitCountry = ""
        LanternStateStore.exitCode = ""
        LanternStateStore.selectedTag = ""
        LanternStateStore.republish()
        worker.shutdownNow()
        statusWorker.shutdownNow()
        super.onDestroy()
    }

    // Notifications.

    private fun startInForeground() {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.notification_channel), NotificationManager.IMPORTANCE_LOW)
                    .apply { setShowBadge(false) },
            )
        }
        val notification = notification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification() {
        getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION_ID, notification())
    }

    private fun notification(): Notification {
        val open = PendingIntent.getActivity(
            this, 40, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val stop = PendingIntent.getService(
            this, 41, Intent(this, LanternVpnService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val exit = when {
            LanternStateStore.exitCity.isNotEmpty() && LanternStateStore.exitCountry.isNotEmpty() ->
                "${LanternStateStore.exitCity}, ${LanternStateStore.exitCountry}"
            LanternStateStore.exitCountry.isNotEmpty() -> LanternStateStore.exitCountry
            else -> ""
        }
        val text = when {
            LanternStateStore.killSwitchHeld ->
                "Lantern · kill switch holding — traffic is blocked"
            LanternStateStore.connected && !LanternStateStore.proven ->
                "Lantern · connected (unproven)"
            LanternStateStore.connected && exit.isNotEmpty() -> "Lantern · $exit"
            LanternStateStore.connected -> "Lantern"
            else -> getString(R.string.notification_connecting)
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_logo)
            .setContentTitle(getString(R.string.app_name))
            .setContentText(text)
            .setContentIntent(open)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .addAction(Notification.Action.Builder(null, getString(R.string.notification_stop), stop).build())
            .build()
    }

    companion object {
        const val ACTION_START = "com.ralysnd.ember.LANTERN_START"
        private const val EXTRA_STOP_ORIGIN = "stopOrigin"
        const val ACTION_STOP = "com.ralysnd.ember.LANTERN_STOP"
        const val ACTION_INFO = "com.ralysnd.ember.LANTERN_INFO"
        const val ACTION_SET_SMART = "com.ralysnd.ember.LANTERN_SET_SMART"
        const val ACTION_ADD_PRIVATE = "com.ralysnd.ember.LANTERN_ADD_PRIVATE"
        const val ACTION_REMOVE_PRIVATE = "com.ralysnd.ember.LANTERN_REMOVE_PRIVATE"
        // Build 2131: live server switch on a running session.
        const val ACTION_SWITCH = "com.ralysnd.ember.LANTERN_SWITCH"
        private const val EXTRA_IPV6 = "ipv6"
        private const val EXTRA_MTU = "mtu"
        private const val EXTRA_DNS = "dns"
        private const val EXTRA_TAG = "tag"

        // Build 2149 (audit A43-09): the pinned private
        // server's stored identity (country + code), carried
        // so the exit-identity lookup can synthesize the
        // pinned entry the way the Dart picker does when the
        // core's list has no row for the tag.
        private const val EXTRA_PIN_COUNTRY = "pinCountry"
        private const val EXTRA_PIN_CODE = "pinCode"
        private const val EXTRA_SMART_ON = "smart"
        private const val EXTRA_IP = "ip"
        private const val EXTRA_PORT = "port"
        private const val EXTRA_TOKEN = "token"
        // Build 2125 (A25-04): the kill switch.
        private const val EXTRA_KILL_SWITCH = "killSwitch"

        private const val CHANNEL = "lantern_status"
        private const val NOTIFICATION_ID = 4
        private const val TAG = "LanternVpnService"
        private const val MTU = 1500
        private const val STATUS_POLL_MS = 3_500L
        private const val STATUS_POLL_SETTLED_MS = 10_000L
        // Build 2236 (battery): 30 s -> 60 s screen-off; death
        // detection (2 misses) can take up to ~120 s screen-off.
        private const val STATUS_POLL_SCREEN_OFF_MS = 60_000L
        private const val PRIVATE_EVENT_WAIT_MS = 20_000L
        private const val PROOF_WINDOW_MS = 20_000L
        // Build 2209 (battery): exit-identity re-read
        // cadence once known (see applySelectedServer).
        private const val IDENTITY_REFRESH_MS = 30_000L

        /** Clamps a tunnel MTU to the offered range (build
         *  2038): 1280 floor, 1500 ceiling. */
        private fun clampMtu(mtu: Int) = mtu.coerceIn(1280, 1500)

        fun start(
            context: Context,
            ipv6: Boolean,
            mtu: Int = 1500,
            dns: String = "1.1.1.1",
            killSwitch: Boolean = false,
            tag: String = "",
            // Build 2149 (audit A43-09): the pinned private
            // server's stored identity ("" for a public pin
            // or automatic).
            pinCountry: String = "",
            pinCode: String = "",
            // Build 2149 (audit A43-27): the stored
            // smart-routing choice, applied after init.
            smartOn: Boolean = false,
        ) {
            val intent = Intent(context, LanternVpnService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_IPV6, ipv6)
                putExtra(EXTRA_MTU, clampMtu(mtu))
                putExtra(EXTRA_DNS, dns)
                putExtra(EXTRA_KILL_SWITCH, killSwitch)
                putExtra(EXTRA_TAG, tag)
                putExtra(EXTRA_PIN_COUNTRY, pinCountry)
                putExtra(EXTRA_PIN_CODE, pinCode)
                putExtra(EXTRA_SMART_ON, smartOn)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.startService(
                Intent(context, LanternVpnService::class.java).apply {
                    action = ACTION_STOP
                    // Build 2190 (LC3-2): an app stop never
                    // advances the Lab shade-stop sequence.
                    putExtra(EXTRA_STOP_ORIGIN, "app")
                },
            )
        }

        /** Asks the :lantern process to initialize the core
         *  and publish its server list (no VPN session). */
        fun fetchInfo(context: Context) {
            context.startService(
                Intent(context, LanternVpnService::class.java).apply { action = ACTION_INFO },
            )
        }

        fun setSmartRouting(context: Context, on: Boolean) {
            context.startService(
                Intent(context, LanternVpnService::class.java).apply {
                    action = ACTION_SET_SMART
                    putExtra(EXTRA_SMART_ON, on)
                },
            )
        }

        fun addPrivateServer(
            context: Context,
            ip: String,
            port: Int,
            token: String,
            tag: String,
        ) {
            context.startService(
                Intent(context, LanternVpnService::class.java).apply {
                    action = ACTION_ADD_PRIVATE
                    putExtra(EXTRA_IP, ip)
                    putExtra(EXTRA_PORT, port)
                    putExtra(EXTRA_TOKEN, token)
                    putExtra(EXTRA_TAG, tag)
                },
            )
        }

        /** Build 2131: asks the running session to switch to
         *  [tag] ("" = automatic) inside the live tunnel.
         *  Build 2149 (audit A43-09): the pin identity rides
         *  along, as on [start]. */
        fun switchServer(
            context: Context,
            tag: String,
            pinCountry: String = "",
            pinCode: String = "",
        ) {
            context.startService(
                Intent(context, LanternVpnService::class.java).apply {
                    action = ACTION_SWITCH
                    putExtra(EXTRA_TAG, tag)
                    putExtra(EXTRA_PIN_COUNTRY, pinCountry)
                    putExtra(EXTRA_PIN_CODE, pinCode)
                },
            )
        }

        fun removePrivateServer(context: Context, tag: String) {
            context.startService(
                Intent(context, LanternVpnService::class.java).apply {
                    action = ACTION_REMOVE_PRIVATE
                    putExtra(EXTRA_TAG, tag)
                },
            )
        }
    }
}
