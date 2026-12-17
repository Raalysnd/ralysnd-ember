package com.ralysnd.ember

import android.content.Context
import java.io.File
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

/**
 * The Mieru client sidecar (build 2075): the official
 * enfein/mieru v3.39.0 android_arm64 binary, vendored in
 * ~/workspace/ember-app/engines/mieru (see PROVENANCE.md
 * there) and staged in jniLibs as libmieru.so. sing-box
 * has no Mieru outbound (verified by config check against
 * sing-box 1.14.4: "unknown outbound type: mieru"), so
 * Mieru rides its own upstream client, like DNSTT does.
 *
 * Lifecycle differs from the other subprocess cores in one
 * step: mieru keeps its configuration in a protobuf store
 * under $HOME/.config/mieru, written by a one-shot
 * `mieru replace config <file>` invocation. SubprocessCore
 * already runs children with HOME=<workDir>, so
 * [startWithConfig] performs that replace first (a failure
 * — an unknown field, a bad port binding — fails the start
 * with mieru's own message as the plain error), then spawns
 * the foreground daemon form, `mieru run`, under the base
 * class's supervision. The daemon serves SOCKS5 on [PORT];
 * the generated client config also pins the management RPC
 * to a high loopback port (28964) so it cannot collide with
 * a separately installed Mieru app's default, and disables
 * mieru's self update check.
 *
 * The config shape was validated against the real binary
 * during development: replace config → start → the SOCKS
 * port opens → stop.
 */
object MieruCore : SubprocessCore(
    libName = "libmieru.so",
    dirName = "mieru",
    port = 20863,
    tcpProbe = true,
    label = "Mieru client",
) {
    /** The fixed local SOCKS5 port (mirrored in Dart:
     *  mieruListenPort in mieru_config.dart). */
    const val PORT = 20863

    // Build 2205 (scan 45): config + protobuf store under
    // noBackupFilesDir (0600 via AtomicFile).
    override fun homeDir(context: android.content.Context): java.io.File =
        java.io.File(context.noBackupFilesDir, "mieru").apply { mkdirs() }

    /**
     * Writes [configJson] as the client configuration via
     * `replace config`, then starts the daemon. Returns
     * false (with [state]'s error set) when either step
     * fails.
     */
    @Synchronized
    fun startWithConfig(context: Context, configJson: String, gen: Long = 0): Boolean {
        if (!startClaimCurrent(gen)) {
            stage = "idle"
            lastError = "the Mieru client start was stopped before it ran"
            return false
        }
        val bin = binary(context)
        if (!bin.exists()) {
            stage = "error"
            lastError = "the Mieru client is missing"
            return false
        }
        // Build 2198 (2197 audit, Mieru): stop the previous
        // daemon BEFORE `replace config`. The replace used
        // to run while the old daemon still held the
        // protobuf store (and the RPC/SOCKS ports), so the
        // store was swapped under a live reader and the
        // old session kept serving the old profile until
        // start() finally stopped it. A start replaces the
        // session either way; stopping first makes the
        // replace happen against a quiescent store.
        // 2205r2 (N6): internal stop — the public stop()
        // bumped the generation and killed a newer queued
        // claim; this start's own claim must survive.
        if (!stopInternal()) {
            stage = "error"
            if (lastError.isEmpty()) lastError = "the Mieru client did not stop"
            return false
        }
        val dir = homeDir(context)
        val configFile = File(dir, "client-config.json")
        try {
            // Build 2116 (AB-13): atomic — a kill mid-write
            // tore this config and the next start inherited
            // the tear.
            AtomicFile.writeText(configFile, configJson)
            val pb = ProcessBuilder(
                listOf(bin.absolutePath, "replace", "config", configFile.absolutePath),
            )
            pb.directory(dir)
            pb.redirectErrorStream(true)
            pb.redirectInput(File("/dev/null"))
            val env = pb.environment()
            env["HOME"] = dir.absolutePath
            env["TMPDIR"] = context.cacheDir.absolutePath
            val p = pb.start()
            // Build 2198: bounded wait, drained on a side
            // thread. readText()+waitFor() blocked forever
            // if the replace hung (a wedged store lock),
            // holding this object's monitor — and with it
            // every later start/stop — indefinitely.
            val out = StringBuilder()
            val drain = thread(isDaemon = true, name = "mieru-replace") {
                try {
                    p.inputStream.bufferedReader().forEachLine { line ->
                        synchronized(out) {
                            if (out.length < 4096) out.appendLine(line)
                        }
                    }
                } catch (_: Exception) {
                    // Stream closed with the process.
                }
            }
            if (!p.waitFor(10, TimeUnit.SECONDS)) {
                p.destroyForcibly()
                drain.join(1000)
                stage = "error"
                lastError = "the Mieru client did not take its config in time"
                return false
            }
            drain.join(1000)
            val code = p.exitValue()
            if (code != 0) {
                stage = "error"
                val text = synchronized(out) { out.toString().trim() }
                lastError = "the Mieru client rejected its config" +
                    if (text.isNotEmpty()) ": ${text.lineSequence().firstOrNull() ?: ""}" else ""
                return false
            }
        } catch (e: Exception) {
            stage = "error"
            lastError = "the Mieru client could not take its config: ${e.message}"
            return false
        } finally {
            // Privacy law (2197 audit HIGH 28, this lane's
            // slice): the JSON carries the profile password
            // in plaintext; once `replace config` has taken
            // it into the client's own store, the loose
            // copy must not persist on disk.
            try {
                configFile.delete()
            } catch (_: Exception) {
            }
        }
        return start(context, listOf("run"), gen)
    }
}
