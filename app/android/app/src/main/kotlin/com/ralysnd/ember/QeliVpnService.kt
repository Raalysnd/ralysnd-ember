package com.ralysnd.ember

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import com.qeli.ConfigCore
import com.qeli.RouteComplements
import com.qeli.TransportCore
import com.qeli.TransportCoreEventCodec
import com.qeli.TransportCoreNetworkPlan
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.SecureRandom
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread
import org.json.JSONObject

/**
 * The Qeli engine's VPN (build 2209, owner pick): the
 * litvinovtd/qeli Rust core (libqeli.so, AGPL-3.0-only,
 * built from source in CI at a pinned commit) drives this
 * service's TUN through its transport-core event contract
 * — the same platform shape as upstream's QeliService
 * (MPL-2.0 Android client; see qeli-delta.md): the core
 * owns handshake + data plane, this service owns
 * TUN/routes/DNS, socket protect, and server-identity
 * trust. Roaming path transactions are not advertised;
 * the core reconnects in generations and each new
 * NetworkPlan is re-applied.
 *
 * Connected means traffic-proven (the OpenVPN proof
 * shape): phase stays "unproven" until a real request
 * crosses the tunnel. Never up at the same time as the
 * other engines; the app turns one off before another on
 * (EngineClaim.QELI + Dart arbitration).
 */
class QeliVpnService : VpnService() {
    @Volatile private var core: TransportCore? = null
    @Volatile private var tun: ParcelFileDescriptor? = null
    @Volatile private var transportThread: Thread? = null
    @Volatile private var pumpThread: Thread? = null
    private val userStop = AtomicBoolean(false)
    private val generation = AtomicInteger(0)
    @Volatile private var ini: String = ""
    @Volatile private var killSwitchArmed: Boolean = false
    @Volatile private var planApplied: Boolean = false

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                // Build 2209 (2190 LC3-2 shape): a shade
                // stop (no origin extra) advances the Lab
                // shade-stop sequence; app/claim stops
                // carry the origin extra and never do.
                if (intent.getStringExtra(EXTRA_STOP_ORIGIN) == null) {
                    ConnectWidget.noteLabNotificationStop(this)
                }
                thread(name = "qeli-stop") { stopTunnel(userInitiated = true) }
                return START_NOT_STICKY
            }
            ACTION_START -> {
                val profileId = intent.getStringExtra(EXTRA_PROFILE_ID) ?: ""
                val name = intent.getStringExtra(EXTRA_NAME) ?: ""
                val config = intent.getStringExtra(EXTRA_INI) ?: ""
                val killSwitch = intent.getBooleanExtra(EXTRA_KILL_SWITCH, false)
                startTunnel(profileId, name, config, killSwitch)
                return START_STICKY
            }
            else -> {
                // System restart with no intent: nothing to
                // resume (the INI is never persisted here).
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
        // Build 2262 (scan 26): validate BEFORE claim and
        // before tearing a live session down — a blank
        // config displaced a healthy engine, then failed.
        if (config.isBlank()) {
            error = "Qeli could not start: the profile has no configuration"
            log("Qeli: start refused — blank config")
            if (core == null && tun == null && !running) {
                phase = "error"
                startInForeground()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
            }
            return
        }
        // Build 2262 (scan 24): a restart replaces the old
        // session wholesale, but the teardown joins the
        // transport thread for up to 10 s — that ran on the
        // MAIN thread here (ANR), and stopTunnel's stopSelf
        // could destroy this same instance under the new
        // session. Claim + foreground first (deadline),
        // then teardown (internal, no stopSelf) and spawn
        // on a background thread.
        val replacing = core != null || tun != null || running
        // This increment supersedes the old session's
        // generation; the internal teardown below must
        // NOT advance it again (it would supersede THIS
        // start), so stopTunnel(stopService = false)
        // leaves generation/userStop to the caller.
        val gen = generation.incrementAndGet()
        userStop.set(false)
        planApplied = false
        ini = config
        killSwitchArmed = killSwitch
        instance = this
        running = true
        phase = "connecting"
        QeliVpnService.profileId = profileId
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
        EngineClaim.claim(this, EngineClaim.QELI)
        startInForeground()
        log("Qeli: starting \"$name\"")
        thread(name = "qeli-core") {
            if (replacing) {
                // Internal teardown of the previous session:
                // join off-main, no stopSelf, no claim
                // release (the new session just claimed).
                stopTunnel(userInitiated = true, stopService = false)
                if (gen != generation.get()) return@thread
                // Teardown reset the shared state fields;
                // this start is the live one again.
                userStop.set(false)
                instance = this
                running = true
                phase = "connecting"
                killSwitchHeld = false
                error = null
            }
            try {
                val caps = TransportCore.PLATFORM_ROUTES or
                    TransportCore.PLATFORM_DNS or
                    TransportCore.PLATFORM_TUN_FD or
                    TransportCore.PLATFORM_SOCKET_PROTECT or
                    TransportCore.PLATFORM_SERVER_IDENTITY or
                    TransportCore.PLATFORM_IPV6_TUN or
                    TransportCore.PLATFORM_IPV6_ROUTES or
                    TransportCore.PLATFORM_IPV6_DNS or
                    TransportCore.PLATFORM_MANAGEMENT_EVENTS or
                    if (killSwitch) {
                        TransportCore.PLATFORM_KILL_SWITCH or
                            TransportCore.PLATFORM_IPV6_KILL_SWITCH
                    } else {
                        0L
                    }
                val created = TransportCore.create(
                    configText = config,
                    deviceId = deviceId(),
                    platformCapabilities = caps,
                )
                if (gen != generation.get() || userStop.get()) {
                    created.close()
                    return@thread
                }
                core = created
                created.start()
                pumpThread = thread(name = "qeli-events") { pumpEvents(gen, created) }
                transportThread = Thread.currentThread()
                val rc = created.runTransport(fallbackDnsServers = physicalDns())
                onTransportEnded(gen, rc)
            } catch (e: Throwable) {
                if (gen == generation.get() && !userStop.get()) {
                    failSession("Qeli could not start: ${e.message}")
                }
            }
        }
    }

    /** The transport generation ended (core reconnects
     *  internally; a return here is terminal). */
    private fun onTransportEnded(gen: Int, rc: Int) {
        if (gen != generation.get()) return
        if (userStop.get()) return // stopTunnel owns teardown
        val reason = error ?: "the Qeli core stopped (rc=$rc)"
        failSession(reason)
    }

    private fun failSession(reason: String) {
        error = reason
        log("Qeli: $reason")
        val hold = killSwitchArmed && planApplied && tun != null
        running = false
        phase = "error"
        // The core is done either way; free it so no native
        // resource outlives the session.
        runCatching { core?.close() }
        core = null
        if (hold) {
            // Kill switch: keep the TUN as a blackhole until
            // the user disconnects or reconnects — traffic
            // must not fall back to direct.
            killSwitchHeld = true
            log("Qeli: kill switch holding — traffic is blocked")
            updateNotification()
        } else {
            closeTun()
            EngineClaim.release(this, EngineClaim.QELI)
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }
    }

    /**
     * Confirmed stop: core stop + transport thread joined
     * (bounded) + TUN closed. Returns true only when
     * nothing is running afterwards. A kill-switch hold is
     * released by this same path.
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
        val c = core
        core = null
        runCatching { c?.stop() }
        val t = transportThread
        if (t != null && t !== Thread.currentThread()) {
            t.join(10_000)
        }
        runCatching { c?.close() }
        pumpThread?.interrupt()
        closeTun()
        val confirmed = (t == null || !t.isAlive) && tun == null
        running = false
        killSwitchHeld = false
        if (phase != "error" || userInitiated) phase = "idle"
        if (userInitiated) error = null
        if (stopService) {
            EngineClaim.release(this, EngineClaim.QELI)
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            if (instance === this) instance = null
        }
        return confirmed
    }

    private fun closeTun() {
        runCatching { tun?.close() }
        tun = null
        planApplied = false
    }

    override fun onRevoke() {
        // Build 2264 (A-L2): journal the revoke by engine name.
        CrashLog.breadcrumb(this, "onRevoke:qeli")
        // Build 2209 (2191 shape): revoke advances the
        // Lab shade-stop sequence before teardown.
        ConnectWidget.noteLabRevokeStop(this)
        thread(name = "qeli-revoke") { stopTunnel(userInitiated = true) }
        super.onRevoke()
    }

    override fun onDestroy() {
        if (core != null || tun != null) {
            // Best-effort: the process is going away; free
            // the core so its sockets die with us.
            runCatching { core?.close() }
            core = null
            closeTun()
            running = false
            EngineClaim.release(this, EngineClaim.QELI)
        }
        if (instance === this) instance = null
        super.onDestroy()
    }

    // ── Event pump ──────────────────────────────────────

    private fun pumpEvents(gen: Int, c: TransportCore) {
        var idleMs = 20L
        var lastStatsMs = 0L
        while (gen == generation.get() && !userStop.get()) {
            try {
                val event = c.pollEvent()
                if (event == null) {
                    Thread.sleep(idleMs)
                    // Build 2236 (battery): idle cap 250 ms
                    // screen-on, 1 s screen-off.
                    val screenOn = (getSystemService(POWER_SERVICE)
                        as? android.os.PowerManager)?.isInteractive ?: true
                    idleMs = (idleMs * 2).coerceAtMost(if (screenOn) 250 else 1_000)
                } else {
                    idleMs = 20
                    handleEvent(gen, c, event)
                }
                val now = System.currentTimeMillis()
                // Build 2236 (battery): stats 2 s screen-on, 10 s off.
                val statsPeriodMs = if ((getSystemService(POWER_SERVICE)
                        as? android.os.PowerManager)?.isInteractive ?: true) 2_000 else 10_000
                if (now - lastStatsMs >= statsPeriodMs) {
                    lastStatsMs = now
                    runCatching {
                        val s = c.stats()
                        upBytes = s.txBytes
                        downBytes = s.rxBytes
                    }
                }
            } catch (_: InterruptedException) {
                return
            } catch (e: Throwable) {
                if (gen == generation.get() && !userStop.get()) {
                    log("Qeli: event pump error: ${e.message}")
                    Thread.sleep(250)
                }
            }
        }
    }

    private fun handleEvent(
        gen: Int,
        c: TransportCore,
        event: com.qeli.TransportCoreEvent,
    ) {
        when (event.kind) {
            TransportCoreEventCodec.KIND_STATE_CHANGED -> {
                log("Qeli: core state ${event.state}")
                if (event.state == TransportCore.STATE_FAILED && !userStop.get()) {
                    // runTransport's return owns the terminal
                    // verdict; record the reason only.
                    if (error == null) error = "the Qeli core failed"
                }
            }
            TransportCoreEventCodec.KIND_NETWORK_PLAN -> {
                val plan = TransportCoreEventCodec.decodeNetworkPlan(event)
                try {
                    applyPlan(plan)
                    c.setTunFd(plan.generation, tun!!.fd)
                    c.networkPlanResult(plan.generation, applied = true)
                    planApplied = true
                    ipv6Captured = plan.addresses.any { it.family == "ipv6" } ||
                        !plan.allowIpv6Leak
                    phase = "unproven"
                    log(
                        "Qeli: tunnel up (${plan.familyMode}, mtu ${plan.mtu})" +
                            " — proving traffic",
                    )
                    updateNotification()
                    thread(name = "qeli-proof") { verifyThroughTunnel(gen) }
                } catch (e: Throwable) {
                    log("Qeli: network plan rejected: ${e.message}")
                    runCatching {
                        c.networkPlanResult(
                            plan.generation,
                            applied = false,
                            reason = (e.message ?: "plan apply failed").take(512),
                        )
                    }
                }
            }
            TransportCoreEventCodec.KIND_SOCKET_PROTECT -> {
                val req = TransportCoreEventCodec.decodeSocketProtect(event)
                val ok = runCatching { protect(req.fd) }.getOrDefault(false)
                c.socketProtectResult(
                    req.sequence,
                    ok,
                    if (ok) null else "VpnService.protect refused fd ${req.fd}",
                )
            }
            TransportCoreEventCodec.KIND_SERVER_IDENTITY -> {
                val req = TransportCoreEventCodec.decodeServerIdentity(event)
                val verdict = verifyServerIdentity(req.serverId, req.publicKey)
                c.serverIdentityResult(req.sequence, verdict.first, verdict.second)
            }
            TransportCoreEventCodec.KIND_NOTICE,
            TransportCoreEventCodec.KIND_KICK -> {
                val msg = runCatching {
                    TransportCoreEventCodec.decodeManagement(event)
                }.getOrNull()
                if (msg != null) {
                    log("Qeli: server ${msg.type}: ${msg.message}")
                    if (event.kind == TransportCoreEventCodec.KIND_KICK) {
                        error = "the server ended the session: ${msg.message}"
                    }
                }
            }
            TransportCoreEventCodec.KIND_ERROR -> {
                val text = event.payload.toString(Charsets.UTF_8)
                    .take(512)
                    .filter { !it.isISOControl() }
                if (text.isNotBlank()) {
                    log("Qeli: core error: $text")
                    if (error == null) error = text
                }
            }
            else -> log("Qeli: unhandled core event kind ${event.kind}")
        }
    }

    // ── NetworkPlan apply (upstream QeliService shape) ──

    private fun applyPlan(plan: TransportCoreNetworkPlan) {
        val pairs = iniPairs(ini)
        val allowLan = plan.fullTunnel && iniBool(pairs["allow_lan"], false)
        val excludes = buildList {
            addAll(iniList(pairs, "exclude"))
            if (allowLan) {
                addAll(lanPrefixes(4))
                addAll(lanPrefixes(6))
            }
        }
        val hasIpv4 = plan.addresses.any { it.family == "ipv4" }
        val hasIpv6 = plan.addresses.any { it.family == "ipv6" }
        val needsIpv4Sink = RouteComplements.needsSyntheticSink(
            fullTunnel = plan.fullTunnel,
            hasAddress = hasIpv4,
            allowLeak = plan.allowIpv4Leak,
        )
        val previous = tun
        val established = try {
            buildTun(plan, excludes, hasIpv4, hasIpv6, needsIpv4Sink, withIpv6Sink = true)
        } catch (e: Exception) {
            if (hasIpv6) throw e
            // Broken-ROM synthetic-IPv6-sink fallback (upstream):
            // Android still blocks an unmentioned family unless
            // allowIpv6Leak called allowFamily, so no leak opens.
            log("Qeli: TUN with IPv6 sink failed (${e.message}); retrying without")
            buildTun(plan, excludes, hasIpv4, hasIpv6, needsIpv4Sink, withIpv6Sink = false)
        }
        tun = established
        if (previous != null && previous !== established) {
            runCatching { previous.close() }
        }
    }

    private fun buildTun(
        plan: TransportCoreNetworkPlan,
        excludes: List<String>,
        hasIpv4: Boolean,
        hasIpv6: Boolean,
        needsIpv4Sink: Boolean,
        withIpv6Sink: Boolean,
    ): ParcelFileDescriptor {
        val pairs = iniPairs(ini)
        val builder = Builder()
        builder.setMtu(plan.mtu)
        builder.setSession("Qeli")
        builder.setBlocking(false)
        for (assigned in plan.addresses) {
            builder.addAddress(assigned.address, assigned.prefixLength)
            builder.addRoute(
                subnetBase(assigned.address, assigned.onLinkPrefixLength),
                assigned.onLinkPrefixLength,
            )
        }
        if (needsIpv4Sink) builder.addAddress("198.18.0.1", 32)
        if (plan.fullTunnel) {
            val captureIpv4 = hasIpv4 || needsIpv4Sink
            if (captureIpv4) {
                addCaptureRoute(builder, "0.0.0.0/0", excludes.filterNot { ':' in it })
            }
            when {
                hasIpv6 -> {
                    addCaptureRoute(builder, "::/0", excludes.filter { ':' in it })
                    builder.allowFamily(android.system.OsConstants.AF_INET6)
                }
                plan.allowIpv6Leak ->
                    builder.allowFamily(android.system.OsConstants.AF_INET6)
                withIpv6Sink -> {
                    builder.addAddress("fd00:71e1::1", 128)
                    addCaptureRoute(builder, "::/0", excludes.filter { ':' in it })
                    builder.allowFamily(android.system.OsConstants.AF_INET6)
                }
            }
            if (hasIpv4 || plan.allowIpv4Leak) {
                builder.allowFamily(android.system.OsConstants.AF_INET)
            }
        } else {
            if (!hasIpv4) builder.allowFamily(android.system.OsConstants.AF_INET)
            if (!hasIpv6) builder.allowFamily(android.system.OsConstants.AF_INET6)
        }
        // Canonical plan routes (pushed + include), minus excludes;
        // DNS host routes are protected from subtraction.
        val protectedDns = plan.dnsServers.mapTo(HashSet()) {
            "${it.address}/${RouteComplements.hostPrefix(it.address)}"
        }
        val seen = HashSet<String>()
        for (route in plan.routes) {
            if (!seen.add(route.cidr)) continue
            val fragments = if (route.cidr in protectedDns) {
                listOf(route.cidr)
            } else {
                RouteComplements.subtract(route.cidr, excludes)
                    ?: throw IllegalStateException(
                        "could not subtract excludes from route ${route.cidr}",
                    )
            }
            for (cidr in fragments) addCidrRoute(builder, cidr)
        }
        // Split-tunnel excludes on API 33+ (full-tunnel excludes
        // already rode the capture route above).
        if (!plan.fullTunnel && excludes.isNotEmpty() &&
            Build.VERSION.SDK_INT >= 33
        ) {
            for (cidr in excludes) excludeCidr(builder, cidr)
        }
        for (dns in plan.dnsServers) builder.addDnsServer(dns.address)
        applyPerApp(builder, pairs)
        return builder.establish()
            ?: throw IllegalStateException("Failed to establish VPN interface")
    }

    /** Full-tunnel capture with excludes: excludeRoute on
     *  API 33+, core-computed complement below. */
    private fun addCaptureRoute(
        builder: Builder,
        capture: String,
        familyExcludes: List<String>,
    ) {
        if (familyExcludes.isEmpty()) {
            addCidrRoute(builder, capture)
            return
        }
        if (Build.VERSION.SDK_INT >= 33) {
            addCidrRoute(builder, capture)
            for (cidr in familyExcludes) excludeCidr(builder, cidr)
        } else {
            val complement = RouteComplements.subtract(capture, familyExcludes)
                ?: throw IllegalStateException(
                    "cannot build route split excluding ${familyExcludes.joinToString(", ")}",
                )
            for (cidr in complement) addCidrRoute(builder, cidr)
        }
    }

    private fun excludeCidr(builder: Builder, cidr: String) {
        val slash = cidr.indexOf('/')
        val addr = if (slash < 0) cidr else cidr.substring(0, slash)
        val prefix = if (slash < 0) {
            RouteComplements.hostPrefix(addr)
        } else {
            cidr.substring(slash + 1).toIntOrNull()
                ?: throw IllegalArgumentException("bad exclude $cidr")
        }
        val family = if (':' in addr) {
            android.system.OsConstants.AF_INET6
        } else {
            android.system.OsConstants.AF_INET
        }
        val bytes = android.system.Os.inet_pton(family, addr)
            ?: throw IllegalArgumentException("bad exclude $cidr")
        builder.excludeRoute(android.net.IpPrefix(bytes, prefix))
    }

    private fun addCidrRoute(builder: Builder, cidr: String) {
        val slash = cidr.indexOf('/')
        if (slash < 0) {
            builder.addRoute(cidr, RouteComplements.hostPrefix(cidr))
            return
        }
        val prefix = cidr.substring(slash + 1).toIntOrNull()
            ?: throw IllegalArgumentException("bad route $cidr")
        builder.addRoute(cidr.substring(0, slash), prefix)
    }

    /** Build 2264 (M13): the profile's own apps_mode merges
     *  with the GLOBAL per-app sets exactly like Zurvan
     *  (CoreService mode + SmartIranNative.effectiveSets) —
     *  up to 2263 Qeli ignored the global sets entirely and,
     *  with no profile mode, captured Ember itself. Include
     *  (either source) wins as an allow-list; otherwise the
     *  union of excludes is disallowed and Ember's own
     *  package is ALWAYS disallowed in exclude/default mode
     *  (its egress rides protect(), never its own TUN). */
    private fun applyPerApp(builder: Builder, pairs: Map<String, String>) {
        val profileMode = (pairs["apps_mode"] ?: "").lowercase()
        val profileApps = iniList(pairs, "apps").toSet()
        val globalMode = CoreService.appMode(this)
        val outside = SmartIranNative.loadOutsideApps(this)
        val global = SmartIranNative.effectiveSets(
            globalMode,
            CoreService.appSet(this, CoreService.ONLY),
            CoreService.appSet(this, CoreService.BYPASS),
            outside,
        )
        if (outside.isNotEmpty()) {
            log("Smart Iran: ${outside.size} app(s) left outside the tunnel")
        }
        val include = buildSet {
            if (profileMode == "include") addAll(profileApps)
            if (globalMode == CoreService.MODE_INCLUDE) addAll(global.include)
        } - packageName
        val exclude = buildSet {
            if (profileMode == "exclude") addAll(profileApps)
            addAll(global.exclude)
        } - packageName
        fun addEach(pkgs: Set<String>, add: (String) -> Unit): Int {
            var added = 0
            for (pkg in pkgs) {
                try {
                    add(pkg); added++
                } catch (_: PackageManager.NameNotFoundException) {
                    log("Qeli: split-tunnel app not installed: $pkg")
                }
            }
            return added
        }
        if (profileMode == "include" ||
            globalMode == CoreService.MODE_INCLUDE
        ) {
            // Include mode: allow-list only (Android forbids
            // mixing allowed+disallowed). Own package is
            // excluded from the list above, so Ember is not
            // captured. Refuse an empty result instead of
            // silently routing EVERY app.
            val added = addEach(include) { builder.addAllowedApplication(it) }
            if (added == 0) {
                throw IllegalStateException(
                    "split-tunnel include matched no installed app",
                )
            }
            return
        }
        builder.addDisallowedApplication(packageName)
        val added = addEach(exclude) { builder.addDisallowedApplication(it) }
        if (exclude.isNotEmpty() && added == 0) {
            log("Qeli: WARNING exclude matched no installed app — every app is in the tunnel")
        }
    }

    private fun subnetBase(ip: String, prefix: Int): String {
        val bytes = java.net.InetAddress.getByName(ip).address
        require(prefix in 0..(bytes.size * 8)) { "invalid subnet prefix" }
        val fullBytes = prefix / 8
        val remaining = prefix % 8
        if (remaining != 0) {
            val mask = (0xff shl (8 - remaining)) and 0xff
            bytes[fullBytes] = (bytes[fullBytes].toInt() and mask).toByte()
        }
        val zeroFrom = fullBytes + if (remaining == 0) 0 else 1
        for (index in zeroFrom until bytes.size) bytes[index] = 0
        return java.net.InetAddress.getByAddress(bytes).hostAddress
            ?: throw IllegalArgumentException("subnet has no textual address")
    }

    private fun lanPrefixes(family: Int): List<String> {
        val values = ConfigCore.policy(
            "lan_prefixes",
            JSONObject().put("family", family),
        ).getJSONArray("value")
        return (0 until values.length()).map(values::getString)
    }

    // ── Server identity (TOFU / pin) ────────────────────

    /** Explicit `key` in the INI wins; otherwise first-seen
     *  pin per endpoint, mismatch rejected (upstream
     *  ServerIdentityPolicy shape). */
    private fun verifyServerIdentity(
        serverId: String,
        publicKey: String,
    ): Pair<Boolean, String?> {
        val pairs = iniPairs(ini)
        val explicit = (pairs["key"] ?: "")
            .replace(":", "").replace("-", "").replace(" ", "")
            .lowercase()
        if (explicit.length == 64 && explicit.any { it != '0' }) {
            return if (explicit == publicKey.lowercase()) {
                true to null
            } else {
                false to "SERVER KEY MISMATCH for $serverId — possible MITM"
            }
        }
        val pins = loadPins()
        val known = pins[serverId]
        if (known != null) {
            return if (known.equals(publicKey, ignoreCase = true)) {
                true to null
            } else {
                false to "SERVER KEY MISMATCH for $serverId — possible MITM. " +
                    "Verify the correct profile key before replacing any saved pin."
            }
        }
        pins[serverId] = publicKey.lowercase()
        savePins(pins)
        log("Qeli: pinned server identity for $serverId (trust on first use)")
        return true to null
    }

    private fun qeliDir(): File =
        File(noBackupFilesDir, "qeli").apply { mkdirs() }

    private fun loadPins(): MutableMap<String, String> {
        val file = File(qeliDir(), "identity-pins.json")
        if (!file.exists()) return mutableMapOf()
        return try {
            val json = JSONObject(file.readText())
            val out = mutableMapOf<String, String>()
            for (key in json.keys()) out[key] = json.getString(key)
            out
        } catch (_: Exception) {
            mutableMapOf()
        }
    }

    private fun savePins(pins: Map<String, String>) {
        runCatching {
            AtomicFile.writeText(
                File(qeliDir(), "identity-pins.json"),
                JSONObject(pins).toString(),
            )
        }
    }

    private fun deviceId(): ByteArray {
        val file = File(qeliDir(), "device-id")
        if (file.exists()) {
            val bytes = runCatching { file.readBytes() }.getOrNull()
            if (bytes != null && bytes.size == 16 && bytes.any { it != 0.toByte() }) {
                return bytes
            }
        }
        val bytes = ByteArray(16)
        SecureRandom().nextBytes(bytes)
        if (bytes.all { it == 0.toByte() }) bytes[0] = 1
        runCatching { AtomicFile.writeBytes(file, bytes) }
        return bytes
    }

    /** Build 2264 (M17): fallback DNS for the core's
     *  pre-tunnel resolution (TransportCore passes these as
     *  fallback_dns_servers; the core uses them only when
     *  the profile carries no resolver of its own — verified
     *  in-tree: QeliVpnService is the sole caller and the
     *  envelope field is named fallback). Physical-network
     *  resolvers leak the server hostname to the local ISP
     *  resolver and are often poisoned in Iran, so they are
     *  NOT handed over: a public resolver floors the list
     *  whenever the physical set is empty, and replaces it
     *  when every physical entry is private/loopback (a
     *  router resolver). A public physical resolver is kept
     *  first (it is the line's own, unpoisoned by being
     *  public) with the floor appended. */
    private fun physicalDns(): List<String> {
        val physical = try {
            val cm = getSystemService(ConnectivityManager::class.java)
            val out = mutableListOf<String>()
            for (network in cm.allNetworks) {
                val caps = cm.getNetworkCapabilities(network) ?: continue
                if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) continue
                val props = cm.getLinkProperties(network) ?: continue
                for (dns in props.dnsServers) {
                    dns.hostAddress?.let { if (it !in out) out.add(it) }
                }
            }
            out.take(4)
        } catch (_: Exception) {
            emptyList()
        }
        val publicPhysical = physical.filter { addr ->
            runCatching {
                val ip = java.net.InetAddress.getByName(addr)
                !ip.isSiteLocalAddress && !ip.isLoopbackAddress &&
                    !ip.isLinkLocalAddress && !ip.isAnyLocalAddress
            }.getOrDefault(false)
        }
        val result = (publicPhysical + PUBLIC_DNS_FLOOR).distinct().take(4)
        if (result != physical) {
            log(
                "Qeli: fallback DNS floored to public resolver " +
                    "(physical=${physical.size}, used=${result.size})",
            )
            CrashLog.breadcrumb(this, "qeli:dns-floor-public")
        }
        return result
    }

    // ── Traffic proof ───────────────────────────────────

    private fun verifyThroughTunnel(gen: Int) {
        var downBaseline = downBytes
        repeat(3) { attempt ->
            if (gen != generation.get() || userStop.get() || !running) return
            val exit = probeExit()
            if (exit != null) {
                if (gen != generation.get() || userStop.get()) return
                exitIp = exit.first
                exitCountry = exit.second
                phase = "connected"
                log("Qeli: verified — exit ${exit.first} ${exit.second}")
                updateNotification()
                return
            }
            if (probeGenerate204()) {
                if (gen != generation.get() || userStop.get()) return
                phase = "connected"
                log("Qeli: verified — traffic crossed (generate_204)")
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
        // Counter cross-check: meaningful downstream movement
        // past the probes' own chatter proves the data plane.
        if (downBytes - downBaseline > COUNTER_VERIFY_THRESHOLD_BYTES) {
            phase = "connected"
            log("Qeli: verified — core counters moved past the probe baseline")
            updateNotification()
            return
        }
        // Honest Unproven: the tunnel stays up (the core owns
        // reconnect), but nothing claims Connected.
        phase = "unproven"
        log("Qeli: traffic unproven — probes did not answer through the tunnel")
        updateNotification()
    }

    private fun probeExit(): Pair<String, String>? {
        return try {
            val conn = URL("https://www.cloudflare.com/cdn-cgi/trace")
                .openConnection() as HttpURLConnection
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
                .openConnection() as HttpURLConnection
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
            60,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val stop = PendingIntent.getService(
            this,
            61,
            Intent(this, QeliVpnService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val text = when {
            killSwitchHeld -> "Qeli · kill switch holding — traffic is blocked"
            phase == "connected" && exitCountry.isNotEmpty() ->
                "Qeli · $profileName · $exitCountry"
            phase == "connected" -> "Qeli · $profileName"
            phase == "unproven" -> "Qeli · $profileName · traffic unproven"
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
        const val ACTION_START = "com.ralysnd.ember.QELI_START"
        const val ACTION_STOP = "com.ralysnd.ember.QELI_STOP"
        private const val EXTRA_STOP_ORIGIN = "stopOrigin"
        private const val EXTRA_PROFILE_ID = "profileId"
        private const val EXTRA_NAME = "name"
        private const val EXTRA_INI = "ini"
        private const val EXTRA_KILL_SWITCH = "killSwitch"
        private const val CHANNEL = "qeli_status"
        private const val NOTIFICATION_ID = 8
        private const val COUNTER_VERIFY_THRESHOLD_BYTES = 16_384L
        // Build 2264 (M17): public-resolver floor (see physicalDns).
        private val PUBLIC_DNS_FLOOR = listOf("1.1.1.1", "8.8.8.8")

        @Volatile var instance: QeliVpnService? = null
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
        @Volatile var error: String? = null

        private val logLines = mutableListOf<String>()

        fun log(line: String) {
            synchronized(logLines) {
                logLines.add(line)
                while (logLines.size > 200) logLines.removeAt(0)
            }
        }

        fun logTail(): List<String> = synchronized(logLines) { logLines.toList() }

        fun available(context: Context): Boolean =
            File(context.applicationInfo.nativeLibraryDir, "libqeli.so").exists()

        fun start(
            context: Context,
            profileId: String,
            name: String,
            ini: String,
            killSwitch: Boolean,
        ) {
            val intent = Intent(context, QeliVpnService::class.java)
                .setAction(ACTION_START)
                .putExtra(EXTRA_PROFILE_ID, profileId)
                .putExtra(EXTRA_NAME, name)
                .putExtra(EXTRA_INI, ini)
                .putExtra(EXTRA_KILL_SWITCH, killSwitch)
            context.startForegroundService(intent)
        }

        /** Confirmed stop verdict for the channel: true only
         *  when nothing runs afterwards. */
        fun stop(context: Context): Boolean {
            val live = instance
            if (live != null) return live.stopTunnel(userInitiated = true)
            // No live instance: a held TUN cannot exist without
            // one (same process), so nothing is running.
            running = false
            killSwitchHeld = false
            if (phase != "error") phase = "idle"
            EngineClaim.release(context, EngineClaim.QELI)
            return true
        }

        // ── INI helpers (summary-level; core validates) ──

        fun iniPairs(ini: String): Map<String, String> {
            val pairs = mutableMapOf<String, String>()
            var inQeli = false
            for (raw in ini.split('\n')) {
                val line = raw.trim()
                if (line.isEmpty() || line.startsWith("#") || line.startsWith(";")) {
                    continue
                }
                if (line.startsWith("[")) {
                    inQeli = line.equals("[qeli]", ignoreCase = true)
                    continue
                }
                if (!inQeli) continue
                val eq = line.indexOf('=')
                if (eq <= 0) continue
                val key = line.substring(0, eq).trim().lowercase()
                var value = line.substring(eq + 1).trim()
                if (value.length >= 2 && value.startsWith("\"") && value.endsWith("\"")) {
                    value = value.substring(1, value.length - 1)
                }
                // Repeatable list keys accumulate comma-joined.
                val prev = pairs[key]
                pairs[key] = if (prev == null) value else "$prev,$value"
            }
            return pairs
        }

        fun iniList(pairs: Map<String, String>, key: String): List<String> =
            (pairs[key] ?: "")
                .split(',')
                .map { it.trim() }
                .filter { it.isNotEmpty() }

        fun iniBool(value: String?, fallback: Boolean): Boolean =
            when (value?.trim()?.lowercase()) {
                "true", "1", "yes", "on" -> true
                "false", "0", "no", "off" -> false
                else -> fallback
            }
    }
}
