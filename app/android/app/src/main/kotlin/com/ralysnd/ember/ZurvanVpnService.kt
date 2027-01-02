package com.ralysnd.ember

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.net.LocalServerSocket
import android.net.LocalSocket
import android.net.LocalSocketAddress
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import java.io.File
import java.net.HttpURLConnection
import java.net.InetSocketAddress
import java.net.Proxy
import java.net.URL
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread
import org.json.JSONObject

/**
 * The Zurvan engine's VPN (build 2228): the Zurvan Rust
 * core (Zurvan-Core/Zurvan, AGPL-3.0, v0.1.0, built from
 * source in CI at a pinned commit) drives this service's
 * TUN through its C ABI — upstream's platform shape
 * (packaging/android/ZurvanVpnService.kt): Builder
 * mtu 1500, 172.19.0.1/30 + fdfe:dcba:9876::1/126, DNS
 * 172.19.0.2, routes 0.0.0.0/0 + ::/0, own package
 * disallowed, socket protect over an SCM_RIGHTS
 * LocalServerSocket thread. Ember adds what every engine
 * here carries: per-app sets, EngineClaim arbitration,
 * kill-switch hold, confirmed stop, and traffic proof.
 *
 * Connected means traffic-proven (the Qeli doctrine):
 * phase stays "unproven" until a request through the
 * core's local mixed inbound (127.0.0.1:1080 SOCKS — the
 * app itself is disallowed from the TUN, so a direct
 * probe would prove nothing) answers. Never up at the
 * same time as the other engines; the app turns one off
 * before another on (EngineClaim.ZURVAN + Dart
 * arbitration).
 *
 * The config JSON carries credentials: it rides the
 * start intent extra only, is never persisted and never
 * logged (privacy law).
 */
class ZurvanVpnService : VpnService() {
    @Volatile private var tun: ParcelFileDescriptor? = null
    @Volatile private var protectServer: LocalServerSocket? = null
    @Volatile private var protectPath: String = ""
    private val protectRunning = AtomicBoolean(false)
    private val userStop = AtomicBoolean(false)
    private val generation = AtomicInteger(0)
    @Volatile private var killSwitchArmed: Boolean = false
    @Volatile private var tunApplied: Boolean = false
    @Volatile private var statsThread: Thread? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                if (intent.getStringExtra(EXTRA_STOP_ORIGIN) == null) {
                    ConnectWidget.noteLabNotificationStop(this)
                }
                thread(name = "zurvan-stop") { stopTunnel(userInitiated = true) }
                return START_NOT_STICKY
            }
            ACTION_START -> {
                val profileId = intent.getStringExtra(EXTRA_PROFILE_ID) ?: ""
                val name = intent.getStringExtra(EXTRA_NAME) ?: ""
                val config = intent.getStringExtra(EXTRA_CONFIG) ?: ""
                val killSwitch = intent.getBooleanExtra(EXTRA_KILL_SWITCH, false)
                startTunnel(profileId, name, config, killSwitch)
                return START_STICKY
            }
            else -> {
                // System restart with no intent: nothing to
                // resume (the config is never persisted here).
                stopSelf()
                return START_NOT_STICKY
            }
        }
    }

    private fun startTunnel(
        profileId: String,
        name: String,
        config: String,
        killSwitch: Boolean,
    ) {
        // Build 2262 (scan 24/26 shape): validate before
        // claim/teardown — a blank config must not destroy
        // a live session or displace a healthy engine.
        if (config.isBlank()) {
            error = "Zurvan could not start: the profile has no configuration"
            log("Zurvan: start refused — blank config")
            if (tun == null && !running) {
                phase = "error"
                startInForeground()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
            }
            return
        }
        // Build 2262 (scan 24): replace-session teardown is
        // internal (no stopSelf on the instance the new
        // session then runs on) and off the main thread.
        val replacing = tun != null || running
        // This increment supersedes the old session's
        // generation; the internal teardown below must
        // NOT advance it again (it would supersede THIS
        // start), so stopTunnel(stopService = false)
        // leaves generation/userStop to the caller.
        val gen = generation.incrementAndGet()
        userStop.set(false)
        tunApplied = false
        killSwitchArmed = killSwitch
        instance = this
        running = true
        phase = "connecting"
        ZurvanVpnService.profileId = profileId
        profileName = name
        startedAtMs = System.currentTimeMillis()
        upBytes = 0
        downBytes = 0
        exitIp = ""
        exitCountry = ""
        ipv6Captured = false
        killSwitchHeld = false
        error = null
        synchronized(logLines) { logLines.clear() }
        EngineClaim.claim(this, EngineClaim.ZURVAN)
        startInForeground()
        log("Zurvan: starting \"$name\"")
        thread(name = "zurvan-core") {
            if (replacing) {
                stopTunnel(userInitiated = true, stopService = false)
                if (gen != generation.get()) return@thread
                userStop.set(false)
                instance = this
                running = true
                phase = "connecting"
                killSwitchHeld = false
                error = null
            }
            try {
                if (!ZurvanCore.available(this)) {
                    failSession(
                        "the Zurvan core is missing from this build",
                        gen,
                    )
                    return@thread
                }
                coreVersion = ZurvanCore.version()
                // Protect socket first (upstream order): the
                // core must be able to protect its egress
                // sockets before it dials anything.
                val path = File(filesDir, "zurvan_protect.sock").absolutePath
                protectPath = path
                startProtectServer(path)
                val protectRc = ZurvanCore.setProtectPath(path)
                if (protectRc != 0) {
                    failSession("Zurvan protect socket refused (rc=$protectRc)", gen)
                    return@thread
                }
                val pfd = buildTun()
                if (pfd == null) {
                    failSession(
                        "VPN interface could not be established " +
                            "(permission not granted?)",
                        gen,
                    )
                    return@thread
                }
                tun = pfd
                tunApplied = true
                ipv6Captured = true
                val attachRc = ZurvanCore.attachTunFd(pfd.fd)
                if (attachRc != 0) {
                    failSession("Zurvan TUN attach refused (rc=$attachRc)", gen)
                    return@thread
                }
                if (gen != generation.get() || userStop.get()) {
                    // Build 2262 (scan 25): close THIS start's
                    // TUN on the stop race — it leaked. Only
                    // if it is still the field's TUN (a
                    // successor's must never be closed here).
                    if (tun === pfd) closeTun()
                    return@thread
                }
                val rc = ZurvanCore.startLive(config)
                if (rc != 0) {
                    failSession(
                        "the Zurvan core refused the config (rc=$rc: " +
                            "${startRcMeaning(rc)})",
                        gen,
                    )
                    return@thread
                }
                if (gen != generation.get() || userStop.get()) {
                    runCatching { ZurvanCore.stop() }
                    if (tun === pfd) closeTun()
                    return@thread
                }
                phase = "unproven"
                log(
                    "Zurvan: tunnel up (core $coreVersion) — " +
                        "proving traffic",
                )
                updateNotification()
                statsThread = thread(name = "zurvan-stats") { pollStats(gen) }
                verifyThroughCore(gen)
            } catch (e: Throwable) {
                if (gen == generation.get() && !userStop.get()) {
                    failSession("Zurvan could not start: ${e.message}", gen)
                }
            }
        }
    }

    private fun startRcMeaning(rc: Int): String = when (rc) {
        -1 -> "null config"
        -2 -> "config is not UTF-8"
        -3 -> "config parse/validation failed"
        -4 -> "core runtime unavailable"
        -5 -> "core state lock poisoned"
        -6 -> "engine start failed"
        else -> "unknown core error"
    }

    /** Upstream reference Builder shape + Ember per-app. */
    private fun buildTun(): ParcelFileDescriptor? {
        val builder = Builder()
            .setSession("Zurvan")
            .setMtu(1500)
            .addAddress("172.19.0.1", 30)
            .addAddress("fdfe:dcba:9876::1", 126)
            .addDnsServer("172.19.0.2")
            .addRoute("0.0.0.0", 0)
            .addRoute("::", 0)
        applyApps(builder)
        return builder.establish()
    }

    /** The shared per-app sets (CoreService shape, as
     *  Psiphon/Qeli apply them): Only-mode allow-list,
     *  else own package + bypass set disallowed. The own
     *  package stays out either way — the core's egress
     *  rides protect(), and the proof probes the mixed
     *  inbound on loopback. */
    private fun applyApps(builder: Builder) {
        fun each(packages: Set<String>, add: (String) -> Unit) {
            for (pkg in packages) {
                try {
                    add(pkg)
                } catch (e: PackageManager.NameNotFoundException) {
                    // Uninstalled since.
                }
            }
        }
        val mode = CoreService.appMode(this)
        val outside = SmartIranNative.loadOutsideApps(this)
        val sets = SmartIranNative.effectiveSets(
            mode,
            CoreService.appSet(this, CoreService.ONLY),
            CoreService.appSet(this, CoreService.BYPASS),
            outside,
        )
        if (outside.isNotEmpty()) {
            log("Smart Iran: ${outside.size} app(s) left outside the tunnel")
        }
        if (mode == CoreService.MODE_INCLUDE) {
            var added = 0
            each(sets.include - packageName) {
                builder.addAllowedApplication(it)
                added++
            }
            if (added > 0) return
            CrashLog.breadcrumb(
                this,
                "zurvan:per-app Only set empty — all apps use the tunnel",
            )
        }
        builder.addDisallowedApplication(packageName)
        each(sets.exclude - packageName) {
            builder.addDisallowedApplication(it)
        }
    }

    /** SCM_RIGHTS protect server (upstream shape): the
     *  core sends each egress fd, we protect() it and
     *  answer one byte (0 = protected). */
    private fun startProtectServer(path: String) {
        stopProtectServer()
        File(path).delete()
        protectRunning.set(true)
        val bindSock = LocalSocket()
        bindSock.bind(LocalSocketAddress(path, LocalSocketAddress.Namespace.FILESYSTEM))
        val server = LocalServerSocket(bindSock.fileDescriptor)
        protectServer = server
        thread(name = "zurvan-protect-srv", isDaemon = true) {
            while (protectRunning.get()) {
                try {
                    val client = server.accept()
                    client.use { conn ->
                        val buf = ByteArray(1)
                        conn.inputStream.read(buf)
                        val fds = conn.ancillaryFileDescriptors
                        var ok = false
                        if (fds != null && fds.isNotEmpty()) {
                            for ((idx, fd) in fds.withIndex()) {
                                try {
                                    if (idx == 0) {
                                        val dup = ParcelFileDescriptor.dup(fd)
                                        ok = dup.use { protect(it.fd) }
                                    }
                                } finally {
                                    runCatching { android.system.Os.close(fd) }
                                }
                            }
                        }
                        conn.outputStream.write(if (ok) 0 else 1)
                        conn.outputStream.flush()
                    }
                } catch (_: Exception) {
                    if (protectRunning.get()) {
                        log("Zurvan: protect socket accept error")
                    }
                }
            }
        }
    }

    private fun stopProtectServer() {
        protectRunning.set(false)
        runCatching { protectServer?.close() }
        protectServer = null
        if (protectPath.isNotEmpty()) {
            runCatching { File(protectPath).delete() }
        }
    }

    /** Counters from zurvan_query_stats, 2 s cadence. */
    private fun pollStats(gen: Int) {
        while (gen == generation.get() && !userStop.get() && running) {
            try {
                val stats = JSONObject(ZurvanCore.queryStatsJson())
                if (stats.optBoolean("running", false)) {
                    upBytes = stats.optLong("bytes_up", upBytes)
                    downBytes = stats.optLong("bytes_down", downBytes)
                }
            } catch (_: Exception) {
                // A torn read keeps the last counters.
            }
            try {
                // Build 2236 (battery): counters nobody reads
                // screen-off stretch 2 s -> 10 s.
                val screenOn = (getSystemService(POWER_SERVICE)
                    as? android.os.PowerManager)?.isInteractive ?: true
                Thread.sleep(if (screenOn) 2_000 else 10_000)
            } catch (_: InterruptedException) {
                return
            }
        }
    }

    private fun failSession(reason: String, gen: Int = -1) {
        // Build 2262 (scan 25): a superseded start's failure
        // must not tear down its successor.
        if (gen != -1 && gen != generation.get()) return
        error = reason
        log("Zurvan: $reason")
        // Build 2262 (scan 25): hold ONLY a traffic-proven
        // session (phase connected) — a never-connected
        // start failure held a TUN that had never carried
        // traffic, blackholing the device on a config that
        // simply never worked.
        val hold = killSwitchArmed && tunApplied && tun != null &&
            phase == "connected"
        running = false
        phase = "error"
        runCatching { ZurvanCore.stop() }
        runCatching { ZurvanCore.setProtectPath(null) }
        stopProtectServer()
        if (hold) {
            // Kill switch: keep the TUN as a blackhole until
            // the user disconnects or reconnects — traffic
            // must not fall back to direct.
            killSwitchHeld = true
            log("Zurvan: kill switch holding — traffic is blocked")
            updateNotification()
        } else {
            closeTun()
            EngineClaim.release(this, EngineClaim.ZURVAN)
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    /**
     * Confirmed stop: core stop + TUN closed + protect
     * server down. Returns true only when nothing is
     * running afterwards. A kill-switch hold is released
     * by this same path.
     */
    @Synchronized
    fun stopTunnel(
        userInitiated: Boolean,
        stopService: Boolean = true,
    ): Boolean {
        if (stopService) {
            userStop.set(true)
            generation.incrementAndGet()
        }
        runCatching { ZurvanCore.stop() }
        runCatching { ZurvanCore.setProtectPath(null) }
        statsThread?.interrupt()
        statsThread = null
        stopProtectServer()
        closeTun()
        val confirmed = tun == null
        running = false
        killSwitchHeld = false
        if (phase != "error" || userInitiated) phase = "idle"
        if (userInitiated) error = null
        if (stopService) {
            EngineClaim.release(this, EngineClaim.ZURVAN)
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            if (instance === this) instance = null
        }
        return confirmed
    }

    private fun closeTun() {
        runCatching { tun?.close() }
        tun = null
        tunApplied = false
    }

    override fun onRevoke() {
        // Build 2264 (A-L2): journal the revoke by engine name.
        CrashLog.breadcrumb(this, "onRevoke:zurvan")
        ConnectWidget.noteLabRevokeStop(this)
        thread(name = "zurvan-revoke") { stopTunnel(userInitiated = true) }
        super.onRevoke()
    }

    override fun onDestroy() {
        if (running || tun != null) {
            runCatching { ZurvanCore.stop() }
            stopProtectServer()
            closeTun()
            running = false
            EngineClaim.release(this, EngineClaim.ZURVAN)
        }
        if (instance === this) instance = null
        super.onDestroy()
    }

    // ── Traffic proof (through the mixed inbound) ──────

    private fun verifyThroughCore(gen: Int) {
        var downBaseline = downBytes
        repeat(3) { attempt ->
            if (gen != generation.get() || userStop.get() || !running) return
            val exit = probeExit()
            if (exit != null) {
                if (gen != generation.get() || userStop.get()) return
                exitIp = exit.first
                exitCountry = exit.second
                phase = "connected"
                log("Zurvan: verified — exit ${exit.first} ${exit.second}")
                updateNotification()
                return
            }
            if (probeGenerate204()) {
                if (gen != generation.get() || userStop.get()) return
                phase = "connected"
                log("Zurvan: verified — traffic crossed (generate_204)")
                updateNotification()
                return
            }
            if (attempt == 0) downBaseline = downBytes
            if (attempt < 2) {
                try {
                    Thread.sleep(2_000)
                } catch (_: InterruptedException) {
                    return
                }
            }
        }
        if (gen != generation.get() || userStop.get() || !running) return
        if (downBytes - downBaseline > COUNTER_VERIFY_THRESHOLD_BYTES) {
            phase = "connected"
            log("Zurvan: verified — core counters moved past the probe baseline")
            updateNotification()
            return
        }
        // Honest Unproven: the tunnel stays up, but nothing
        // claims Connected.
        phase = "unproven"
        log("Zurvan: traffic unproven — probes did not answer through the core")
        updateNotification()
    }

    private fun mixedProxy(): Proxy =
        Proxy(Proxy.Type.SOCKS, InetSocketAddress("127.0.0.1", MIXED_PORT))

    private fun probeExit(): Pair<String, String>? {
        return try {
            val conn = URL("https://www.cloudflare.com/cdn-cgi/trace")
                .openConnection(mixedProxy()) as HttpURLConnection
            conn.connectTimeout = 6_000
            conn.readTimeout = 6_000
            conn.setRequestProperty("User-Agent", "RalysndEmber")
            val text = conn.inputStream.bufferedReader().readText()
            conn.disconnect()
            var ip = ""
            var loc = ""
            for (line in text.lineSequence()) {
                when {
                    line.startsWith("ip=") -> ip = line.substring(3).trim()
                    line.startsWith("loc=") -> loc = line.substring(4).trim()
                }
            }
            if (ip.isNotEmpty()) ip to loc else null
        } catch (_: Exception) {
            null
        }
    }

    private fun probeGenerate204(): Boolean {
        return try {
            val conn = URL("https://www.google.com/generate_204")
                .openConnection(mixedProxy()) as HttpURLConnection
            conn.connectTimeout = 6_000
            conn.readTimeout = 6_000
            conn.setRequestProperty("User-Agent", "RalysndEmber")
            val ok = conn.responseCode == 204
            conn.disconnect()
            ok
        } catch (_: Exception) {
            false
        }
    }

    // ── Notification ────────────────────────────────────

    private fun startInForeground() {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    getString(R.string.notification_channel),
                    NotificationManager.IMPORTANCE_LOW,
                ).apply { setShowBadge(false) },
            )
        }
        val notification = notification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification() {
        runCatching {
            getSystemService(NotificationManager::class.java)
                .notify(NOTIFICATION_ID, notification())
        }
    }

    private fun notification(): Notification {
        val open = PendingIntent.getActivity(
            this,
            62,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val stop = PendingIntent.getService(
            this,
            63,
            Intent(this, ZurvanVpnService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val text = when {
            killSwitchHeld -> "Zurvan · kill switch holding — traffic is blocked"
            phase == "connected" && exitCountry.isNotEmpty() ->
                "Zurvan · $profileName · $exitCountry"
            phase == "connected" -> "Zurvan · $profileName"
            phase == "unproven" -> "Zurvan · $profileName · traffic unproven"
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
            .addAction(
                Notification.Action.Builder(
                    null,
                    getString(R.string.notification_stop),
                    stop,
                ).build(),
            )
            .build()
    }

    companion object {
        const val ACTION_START = "com.ralysnd.ember.ZURVAN_START"
        const val ACTION_STOP = "com.ralysnd.ember.ZURVAN_STOP"
        private const val EXTRA_STOP_ORIGIN = "stopOrigin"
        private const val EXTRA_PROFILE_ID = "profileId"
        private const val EXTRA_NAME = "name"
        private const val EXTRA_CONFIG = "config"
        private const val EXTRA_KILL_SWITCH = "killSwitch"
        private const val CHANNEL = "zurvan_status"
        private const val NOTIFICATION_ID = 9
        private const val MIXED_PORT = 1080
        private const val COUNTER_VERIFY_THRESHOLD_BYTES = 16_384L

        @Volatile var instance: ZurvanVpnService? = null
        @Volatile var running: Boolean = false
        @Volatile var phase: String = "idle"
        @Volatile var profileId: String = ""
        @Volatile var profileName: String = ""
        @Volatile var startedAtMs: Long = 0
        @Volatile var upBytes: Long = 0
        @Volatile var downBytes: Long = 0
        @Volatile var exitIp: String = ""
        @Volatile var exitCountry: String = ""
        @Volatile var ipv6Captured: Boolean = false
        @Volatile var killSwitchHeld: Boolean = false
        @Volatile var coreVersion: String = ""
        @Volatile var error: String? = null

        private val logLines = mutableListOf<String>()

        fun log(line: String) {
            synchronized(logLines) {
                logLines.add(line)
                while (logLines.size > 200) logLines.removeAt(0)
            }
        }

        fun logTail(): List<String> = synchronized(logLines) { logLines.toList() }

        fun available(context: Context): Boolean = ZurvanCore.available(context)

        fun start(
            context: Context,
            profileId: String,
            name: String,
            config: String,
            killSwitch: Boolean,
        ) {
            val intent = Intent(context, ZurvanVpnService::class.java)
                .setAction(ACTION_START)
                .putExtra(EXTRA_PROFILE_ID, profileId)
                .putExtra(EXTRA_NAME, name)
                .putExtra(EXTRA_CONFIG, config)
                .putExtra(EXTRA_KILL_SWITCH, killSwitch)
            context.startForegroundService(intent)
        }

        /** Confirmed stop verdict for the channel: true only
         *  when nothing runs afterwards. */
        fun stop(context: Context): Boolean {
            val live = instance
            if (live != null) return live.stopTunnel(userInitiated = true)
            running = false
            killSwitchHeld = false
            if (phase != "error") phase = "idle"
            EngineClaim.release(context, EngineClaim.ZURVAN)
            return true
        }
    }
}
