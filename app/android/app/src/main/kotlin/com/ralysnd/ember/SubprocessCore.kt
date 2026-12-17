package com.ralysnd.ember

import android.content.Context
import java.io.BufferedReader
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.io.InputStreamReader
import java.net.InetSocketAddress
import java.net.Socket
import java.util.concurrent.atomic.AtomicLong
import kotlin.concurrent.thread

/**
 * The shared lifecycle for a tunnel helper that ships as a
 * standalone executable staged in jniLibs (build 2072: the
 * DNSTT client and wstunnel). Modelled on EmberWarpCore's
 * spawn contract, with the stream discipline the Lantern core
 * established:
 *
 * - The binary runs from the native library directory; the
 *   child PID is written to a pid file at spawn and a recorded
 *   orphan is reaped deterministically at the next start (no
 *   /proc scan — hidepid makes that unreliable on Android 10+).
 * - stdout and stderr are drained by SEPARATE threads into
 *   SEPARATE files and are never merged: a helper's readiness
 *   and failure words live on a specific stream (dnstt logs
 *   everything to stderr; wstunnel logs to stderr too), and a
 *   merged log once hid exactly that distinction. Both files
 *   flush per line — these helpers are quiet, and the start
 *   phase is exactly when the evidence matters (the buffered
 *   writer lesson of build 2068).
 * - A waiter thread owns unexpected exit: stage becomes
 *   "error" and lastError names the exit code and the last
 *   stderr line, so a start failure surfaces as a plain error
 *   plus a log line, never as a silent dead port.
 * - Readiness is per-helper ([tcpProbe]): a TCP listener is
 *   probed by connecting to it; a UDP forwarder has no
 *   handshake to probe, so readiness is a liveness window —
 *   the process must survive its own argument parsing and
 *   listener bind, which is where wstunnel fails fast.
 *
 * Stop funnels through ProcessKill (the one kill contract).
 */
abstract class SubprocessCore(
    /** The staged executable's file name in jniLibs. */
    val libName: String,
    /** The per-helper directory under filesDir (logs + pid). */
    val dirName: String,
    /** The fixed loopback port the helper listens on. */
    val port: Int,
    /** True: readiness = the TCP listener accepts. False:
     *  readiness = the process survives the startup window. */
    val tcpProbe: Boolean,
    /** Short human name for errors ("DNSTT client"). */
    val label: String,
    /** How long the readiness probe waits for the TCP
     *  listener (build 2134): 20 s for every helper except
     *  OLCRTC, whose SOCKS listener opens only after its
     *  WebRTC link is up — it passes 120 s. The default
     *  keeps every existing helper's behaviour identical. */
    val probeTimeoutMs: Long = 20_000,
) {
    @Volatile
    var running: Boolean = false
        protected set

    @Volatile
    var ready: Boolean = false
        protected set

    /** idle | starting | ready | error */
    @Volatile
    var stage: String = "idle"
        protected set

    @Volatile
    var lastError: String = ""
        protected set

    private var process: Process? = null
    private var readyThread: Thread? = null

    // Build 2205 (scan 1): start generation, claimed at
    // MethodChannel receipt; a stop on the control lane
    // advances it, so a start queued behind a long engine
    // walk refuses itself instead of orphaning a helper
    // the user already disconnected.
    private val startGen = AtomicLong(0)

    fun claimStart(): Long = startGen.incrementAndGet()

    /** 2205r2 (1b/N4/N6): a stop supersedes queued starts at
     *  RECEIPT (main thread), not when the queued stop body
     *  finally runs — a bump at execution killed a newer
     *  reconnect claim made after the stop was requested. */
    fun noteStopIntent(): Long = startGen.incrementAndGet()

    fun startClaimCurrent(gen: Long): Boolean =
        gen == 0L || gen == startGen.get()

    @Volatile
    private var appContext: Context? = null

    private val stderrTail = mutableListOf<String>()

    fun binary(context: Context): File =
        File(context.applicationInfo.nativeLibraryDir, libName)

    fun workDir(context: Context): File =
        File(context.filesDir, dirName).apply { mkdirs() }

    /** Build 2205 (scan 45): the child's HOME. Mieru's
     *  protobuf store (credentials) overrides this to
     *  noBackupFilesDir; logs/pid stay in [workDir]. */
    open fun homeDir(context: Context): File = workDir(context)

    private fun stdoutLog(context: Context): File =
        File(workDir(context), "$dirName-stdout.log")

    private fun stderrLog(context: Context): File =
        File(workDir(context), "$dirName-stderr.log")

    private fun pidFile(context: Context): File =
        File(workDir(context), "core.pid")

    protected fun lastStderrLine(): String =
        synchronized(stderrTail) { stderrTail.lastOrNull() ?: "" }

    private fun appendTail(line: String) {
        synchronized(stderrTail) {
            stderrTail.add(line)
            while (stderrTail.size > 20) stderrTail.removeAt(0)
        }
    }

    /** Kills a recorded orphan from a previous process life.
     *  Internal (build 2125, audit A25-18): EmberApplication
     *  also calls it at process birth — up to 2124 it ran
     *  only from start(), so a helper whose owner process
     *  died kept its listener until that same helper was
     *  next started, potentially never. */
    /** Returns true only when no recorded orphan remains
     *  alive (2205r2 scan 35: the birth sweep may delete a
     *  helper's config only on this verdict). */
    internal fun reapOrphan(context: Context): Boolean {
        val file = pidFile(context)
        if (!file.exists()) return true
        // 2205r3 (R2-16): fail CLOSED — an unreadable pid
        // record or cmdline used to return true and delete
        // the record, so the birth sweep deleted a live
        // orphan's config under it. Only proven-gone /
        // proven-foreign records are forgotten.
        val pid = try {
            file.readText().trim().toIntOrNull()
        } catch (_: Exception) {
            return false
        } ?: run {
            file.delete()
            return true
        }
        val cmdline = File("/proc/$pid/cmdline")
        if (!cmdline.exists()) {
            file.delete()
            return true
        }
        val cmd = try {
            cmdline.readText()
        } catch (_: Exception) {
            return false // alive-or-unreadable: keep record+config
        }
        if (!cmd.contains(libName)) {
            file.delete()
            return true
        }
        android.os.Process.killProcess(pid)
        // Build 2198 (audit High 25): verify the orphan
        // actually died before forgetting its pid.
        val deadline = System.currentTimeMillis() + 2_000
        while (cmdline.exists() &&
            System.currentTimeMillis() < deadline
        ) {
            try {
                Thread.sleep(50)
            } catch (_: InterruptedException) {
                break
            }
        }
        if (cmdline.exists()) return false // still ours, still alive
        file.delete()
        return true
    }

    /**
     * Spawns the helper with [args] (built on the Dart side).
     * Returns true when the process started; readiness
     * completes asynchronously — poll [state].
     */
    @Synchronized
    fun start(
        context: Context,
        args: List<String>,
        gen: Long = 0,
    ): Boolean {
        appContext = context.applicationContext
        if (!startClaimCurrent(gen)) {
            stage = "idle"
            lastError = "the $label start was stopped before it ran"
            return false
        }
        if (!stopInternal()) {
            // Build 2198 (audit High 25): the previous
            // process is still alive — spawning a second
            // one onto its port would let readiness bless
            // the orphan. Refuse, with the reason kept.
            stage = "error"
            if (lastError.isEmpty()) {
                lastError = "the $label did not stop"
            }
            return false
        }
        reapOrphan(context)
        val bin = binary(context)
        if (!bin.exists()) {
            stage = "error"
            lastError = "the $label is missing"
            return false
        }
        // Build 2095 (third-pass audit 3-5): wait for the
        // helper's port to be free BEFORE spawning (mirrors
        // XrayVpnService's start) — reapOrphan's kill is
        // fire-and-forget, and spawning onto a still-held
        // port let the readiness probe bless a FOREIGN
        // listener while our process died on bind.
        if (tcpProbe && !ProcessKill.waitPortFree(port, 3000)) {
            stage = "error"
            lastError = "the $label's port $port is still in use"
            return false
        }
        // 2205r3 (R2-15): a UDP helper's readiness is
        // "port bound + our process" — that only proves
        // ownership if the port was FREE before spawn.
        // A foreign holder used to bless a bind-failed
        // process as ready.
        if (!tcpProbe && udpPortBound()) {
            stage = "error"
            lastError = "the $label's port $port is still in use"
            return false
        }
        val dir = workDir(context)
        synchronized(stderrTail) { stderrTail.clear() }
        try {
            val pb = ProcessBuilder(listOf(bin.absolutePath) + args)
            pb.directory(dir)
            // The streams stay separate end to end (class doc).
            pb.redirectErrorStream(false)
            pb.redirectInput(File("/dev/null"))
            val env = pb.environment()
            env["HOME"] = homeDir(context).absolutePath
            env["TMPDIR"] = context.cacheDir.absolutePath
            val p = pb.start()
            process = p
            running = true
            ready = false
            stage = "starting"
            lastError = ""
            try {
                val pid = p.javaClass.getMethod("pid").invoke(p) as? Long
                if (pid != null) AtomicFile.writeText(pidFile(context), pid.toString())
            } catch (_: Throwable) {
                // Best-effort bookkeeping only.
            }
            drain(p.inputStream, stdoutLog(context), isStderr = false)
            drain(p.errorStream, stderrLog(context), isStderr = true)
            watchExit(p)
            watchReadiness(p)
            return true
        } catch (e: Exception) {
            running = false
            stage = "error"
            lastError = "the $label could not start: ${e.message}"
            return false
        }
    }

    private fun drain(stream: InputStream, logFile: File, isStderr: Boolean) {
        thread(isDaemon = true, name = "$dirName-${if (isStderr) "stderr" else "stdout"}") {
            try {
                if (logFile.length() > 512 * 1024) logFile.delete()
            } catch (_: Exception) {
            }
            val reader = BufferedReader(InputStreamReader(stream, Charsets.UTF_8))
            try {
                var out = FileOutputStream(logFile, true).bufferedWriter()
                try {
                    // Build 2095 (third-pass audit 6-2): the
                    // size check used to run only when the
                    // drain thread started — a long session
                    // outgrew it. Build 2198: count BYTES
                    // written (a helper spewing long lines —
                    // ciadpi above all — outgrew the cap
                    // between 200-line checks), truncate
                    // absurd lines, rotate past 512 KB.
                    var bytesWritten = logFile.length()
                    while (true) {
                        val raw = reader.readLine() ?: break
                        val line =
                            if (raw.length > 4096) raw.substring(0, 4096)
                            else raw
                        if (isStderr) appendTail(line)
                        try {
                            out.write(line)
                            out.newLine()
                            // Per line (class doc): these
                            // helpers are quiet, and start-phase
                            // evidence must reach disk.
                            out.flush()
                            bytesWritten += line.length + 1
                            if (bytesWritten > 512 * 1024) {
                                out.close()
                                logFile.delete()
                                out = FileOutputStream(logFile, true)
                                    .bufferedWriter()
                                bytesWritten = 0
                            }
                        } catch (_: Exception) {
                            // The log must never kill the drain.
                        }
                    }
                } finally {
                    try {
                        out.close()
                    } catch (_: Exception) {
                    }
                }
            } catch (_: Exception) {
                // Stream closed with the process; nothing to do.
            }
        }
    }

    private fun watchExit(p: Process) {
        thread(isDaemon = true, name = "$dirName-waiter") {
            val code = runCatching { p.waitFor() }.getOrDefault(-1)
            synchronized(this@SubprocessCore) {
                if (process !== p) return@thread // A newer spawn owns the state.
                process = null
                running = false
                ready = false
                if (stage != "idle") {
                    stage = "error"
                    val tail = lastStderrLine()
                    lastError =
                        "the $label exited (code $code)" +
                            if (tail.isNotEmpty()) ": $tail" else ""
                }
            }
        }
    }

    private fun watchReadiness(p: Process) {
        readyThread = thread(isDaemon = true, name = "$dirName-ready") {
            if (tcpProbe) {
                val deadline = System.currentTimeMillis() + probeTimeoutMs
                while (System.currentTimeMillis() < deadline) {
                    if (!p.isAlive) return@thread // watchExit owns the error.
                    try {
                        // Build 2205 (scan 36): identity, not
                        // just an answering port — the
                        // listener must speak this helper's
                        // protocol (SOCKS5 greeting / DNS
                        // answer) and the spawned process
                        // must still be the recorded binary.
                        if (!probeIdentity()) {
                            throw java.io.IOException(
                                "listener identity check failed",
                            )
                        }
                        if (!p.isAlive || !processIsOurs(p)) {
                            return@thread
                        }
                        markReady(p)
                        return@thread
                    } catch (_: Exception) {
                        try {
                            Thread.sleep(250)
                        } catch (_: InterruptedException) {
                            return@thread
                        }
                    }
                }
                synchronized(this@SubprocessCore) {
                    if (process === p && !ready) {
                        stage = "error"
                        lastError =
                            "the $label did not open its listener in time"
                    }
                }
            } else {
                // UDP forwarder: no handshake exists to probe.
                // Surviving the startup window means the args
                // parsed and the listener bound — wstunnel dies
                // instantly on either failure.
                try {
                    Thread.sleep(900)
                } catch (_: InterruptedException) {
                    return@thread
                }
                // 2205r2 (36): a UDP forwarder gets an identity
                // too — our process alive with our cmdline AND
                // its UDP port actually bound (a bind attempt
                // must fail). Survival alone blessed a process
                // whose listener never opened.
                if (p.isAlive && processIsOurs(p) && udpPortBound()) {
                    markReady(p)
                } else if (p.isAlive) {
                    synchronized(this@SubprocessCore) {
                        if (process === p && !ready) {
                            stage = "error"
                            lastError =
                                "the $label did not open its listener"
                        }
                    }
                }
            }
        }
    }

    /** The spawned process is still our binary (scan 36,
     *  2205r2: fail-CLOSED — an unreadable cmdline/exe used
     *  to bless any listener; the Process object alone is
     *  identity only when the platform exposes no pid). */
    private fun processIsOurs(p: Process): Boolean {
        // 2205r3 (R2-15): no pid = no identity = not ours.
        // (The spawn path records the pid the same way;
        // a platform that cannot name the process cannot
        // prove the listener is its helper.)
        val pid = runCatching {
            p.javaClass.getMethod("pid").invoke(p) as? Long
        }.getOrNull() ?: return false
        val cmdline = runCatching {
            File("/proc/$pid/cmdline").readText()
        }.getOrNull()
        if (!cmdline.isNullOrEmpty()) return cmdline.contains(libName)
        val exe = runCatching {
            File("/proc/$pid/exe").canonicalPath
        }.getOrNull()
        return exe != null && exe.contains(libName)
    }

    /** True when something already holds our UDP port. */
    private fun udpPortBound(): Boolean = try {
        java.net.DatagramSocket(port).use { false }
    } catch (_: Exception) {
        true
    }

    /**
     * Protocol identity for the TCP listener (build 2205,
     * scan 36). SOCKS/mixed helpers must answer a SOCKS5
     * greeting (05 <method>); DNSCrypt must answer a DNS
     * query over TCP with the matching id + QR bit; DNSTT
     * forwards to a remote SOCKS, so its greeting proves
     * the tunnel end too. Unknown helpers keep the plain
     * connect (plus the cmdline check at the call site).
     */
    private fun probeIdentity(): Boolean {
        Socket().use { s ->
            s.connect(InetSocketAddress("127.0.0.1", port), 400)
            // DNSTT's greeting traverses the DNS tunnel.
            s.soTimeout = if (dirName == "dnstt") 5_000 else 1_500
            val out = s.getOutputStream()
            val input = s.getInputStream()
            return when (dirName) {
                "singbox", "sudokubox", "trusttunnel", "mieru",
                "olcrtc", "zapret", "dnstt" -> {
                    out.write(byteArrayOf(5, 1, 0))
                    out.flush()
                    val a = input.read()
                    val b = input.read()
                    a == 5 && b in 0..255 // FF = speaks SOCKS, wants auth
                }
                "dnscrypt" -> {
                    // DNS query: id 0x454d, RD, one question
                    // "." NS. TCP framing: 2-byte length.
                    val q = byteArrayOf(
                        0x45, 0x4d, 0x01, 0x00, 0x00, 0x01,
                        0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                        0x00, 0x00, 0x02, 0x00, 0x01,
                    )
                    out.write(byteArrayOf(0, q.size.toByte()))
                    out.write(q)
                    out.flush()
                    val hi = input.read()
                    val lo = input.read()
                    if (hi < 0 || lo < 0) return false
                    val len = (hi shl 8) or lo
                    if (len < 12 || len > 4096) return false
                    val buf = ByteArray(len)
                    var off = 0
                    while (off < len) {
                        val n = input.read(buf, off, len - off)
                        if (n < 0) return false
                        off += n
                    }
                    (buf[0].toInt() and 0xFF) == 0x45 &&
                        (buf[1].toInt() and 0xFF) == 0x4d &&
                        (buf[2].toInt() and 0x80) != 0
                }
                else -> true
            }
        }
    }

    private fun markReady(p: Process) {
        synchronized(this@SubprocessCore) {
            if (process === p && running) {
                ready = true
                stage = "ready"
            }
        }
    }

    /**
     * Stop the helper. Build 2198 (audit High 25): the
     * state only clears once the process is verified
     * dead; a process that survives the kill keeps its
     * record (process, pid file, running=true,
     * stage=error) so no caller believes it stopped and
     * a later stop/start can still reap it. Returns
     * true when nothing is running afterwards.
     */
    @Synchronized
    fun stop(stopGen: Long = -1): Boolean {
        // 2205r2 (1b/N6): the generation bumped at stop
        // RECEIPT (noteStopIntent); a newer claim since then
        // is a reconnect this queued stop must not kill —
        // its own start stops the old process first.
        if (stopGen == -1L) {
            startGen.incrementAndGet()
        } else if (startGen.get() > stopGen) {
            return true
        }
        return stopInternal()
    }

    @Synchronized
    protected fun stopInternal(): Boolean {
        val p = process
        readyThread?.interrupt()
        if (p != null && p.isAlive) {
            ProcessKill.kill(p)
        }
        if (p != null && p.isAlive) {
            running = true
            ready = false
            stage = "error"
            lastError = "the $label did not stop"
            return false
        }
        process = null
        running = false
        ready = false
        if (stage == "starting" || stage == "ready") stage = "idle"
        appContext?.let {
            try {
                pidFile(it).delete()
            } catch (_: Exception) {
            }
        }
        return true
    }

    /** Stop + start with the same arguments (the supervisor's
     *  revival path). */
    @Synchronized
    fun restart(context: Context, args: List<String>): Boolean {
        if (!stopInternal()) return false
        return start(context, args)
    }

    fun state(context: Context): Map<String, Any> {
        // Build 2198: report the process's live truth,
        // not the last stamped flags — a process that
        // died before its waiter ran must not read as
        // running/ready.
        val alive = process?.isAlive ?: false
        return mapOf(
            "available" to binary(context).exists(),
            "running" to (running && alive),
            "ready" to (ready && alive),
            "stage" to if (running && !alive && stage != "idle") {
                "error"
            } else {
                stage
            },
            "error" to lastError,
            "port" to port,
            "logTail" to synchronized(stderrTail) {
                stderrTail.joinToString("\n")
            },
        )
    }
}
