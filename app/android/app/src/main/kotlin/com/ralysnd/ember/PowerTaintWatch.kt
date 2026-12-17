package com.ralysnd.ember

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import java.io.File
import org.json.JSONArray
import org.json.JSONObject

/**
 * Round-3 (scan 28): the native power-connected marker
 * behind the battery report's charging taint.
 *
 * The UI process alone cannot see a plug-in + unplug
 * that happens while it is dead or frozen with the VPN
 * service alive — the session then counted as a clean
 * drain measurement. ACTION_POWER_CONNECTED is not
 * exempt from the implicit-broadcast limits, so a
 * manifest receiver would never fire; instead every
 * VPN service registers this dynamic receiver for its
 * lifetime (the service process is exactly the one
 * that outlives the UI), and each plug-in is written
 * to a small marker file the Dart sampler reads on its
 * next tick (MainActivity "batteryStatus").
 *
 * Recording is gated by the battery report toggle
 * (default OFF): MainActivity writes/deletes the
 * [ENABLED_FILE] flag, the receiver checks it per
 * event, and OFF also clears the marker — no plug-in
 * history is kept while the report is off. The watch
 * window (since/until) lets Dart tell a covered gap
 * (watcher alive, marker authoritative) from an
 * unobserved one.
 *
 * Every entry point swallows failures: this watcher
 * must never break an engine service.
 *
 * 2205r4 (R3-4): the marker is shared by every VPN
 * service process (:psiphon/:lantern/:urnetwork/
 * :bridge plus the main process), so the
 * read-modify-write runs under the EngineClaim
 * two-level lock — an in-process monitor plus an
 * exclusive FileLock on a sibling lock file. The
 * @Synchronized-only form let a plug-in stamp in one
 * process and a watch-window stamp in another read
 * the same marker and overwrite each other, losing
 * the event. The toggle's flag+marker transaction
 * and the receiver's enabled check run under the
 * same lock, so an OFF cannot interleave with a
 * record and leave plug-in history behind.
 */
object PowerTaintWatch {
    private const val MARKER_FILE = "battery-power.json"
    private const val ENABLED_FILE = "battery-report-enabled"
    private const val MAX_EVENTS = 16

    private var receiver: BroadcastReceiver? = null
    private var refCount = 0

    @Synchronized
    fun register(context: Context) {
        try {
            refCount++
            if (receiver != null) return
            val app = context.applicationContext
            val r = object : BroadcastReceiver() {
                override fun onReceive(ctx: Context?, intent: Intent?) {
                    if (intent?.action == Intent.ACTION_POWER_CONNECTED) {
                        recordConnected(app)
                    }
                }
            }
            val filter = IntentFilter(Intent.ACTION_POWER_CONNECTED)
            app.registerReceiver(r, filter)
            receiver = r
            // A new watch begins; any previous until is
            // stale by construction (until < since reads
            // as "still watching" on the Dart side).
            // Only stamped while the report is on — OFF
            // records nothing at all. The check runs
            // inside the marker lock (R3-4).
            updateIfEnabled(app) {
                it.put("watchSinceMs", System.currentTimeMillis())
            }
        } catch (_: Throwable) {
            // Refused registration leaves the Dart-side
            // gap taint as the backstop.
            receiver = null
        }
    }

    @Synchronized
    fun unregister(context: Context) {
        try {
            if (refCount > 0) refCount--
            if (refCount > 0) return
            val app = context.applicationContext
            receiver?.let { app.unregisterReceiver(it) }
            receiver = null
            updateIfEnabled(app) {
                it.put("watchUntilMs", System.currentTimeMillis())
            }
        } catch (_: Throwable) {
            receiver = null
        }
    }

    /** MainActivity: the report toggle's native gate. */
    fun setEnabled(context: Context, enabled: Boolean) {
        try {
            // R3-4: flag + marker move as one transaction
            // under the marker lock — a record in a
            // service process cannot land between the
            // flag delete and the marker delete and
            // resurrect history after OFF.
            withMarkerLock(context) {
                val flag = File(context.filesDir, ENABLED_FILE)
                if (enabled) {
                    if (!flag.exists()) flag.createNewFile()
                    // Recording coverage starts at the
                    // toggle: services already running
                    // hold the receiver, so events from
                    // here are seen.
                    updateLocked(context) {
                        it.put(
                            "watchSinceMs",
                            System.currentTimeMillis(),
                        )
                    }
                } else {
                    flag.delete()
                    // No plug-in history outlives the
                    // toggle.
                    File(context.filesDir, MARKER_FILE).delete()
                }
            }
        } catch (_: Throwable) {
        }
    }

    fun isEnabled(context: Context): Boolean =
        File(context.filesDir, ENABLED_FILE).exists()

    /** The marker as MainActivity forwards it to Dart. */
    fun marker(context: Context): Map<String, Any> {
        val json = read(context)
        val events = json.optJSONArray("connectedMs")
        var last = 0L
        if (events != null) {
            for (i in 0 until events.length()) {
                val v = events.optLong(i)
                if (v > last) last = v
            }
        }
        return mapOf(
            "lastPowerConnectedMs" to last,
            "powerWatchSinceMs" to json.optLong("watchSinceMs"),
            "powerWatchUntilMs" to json.optLong("watchUntilMs"),
        )
    }

    private fun recordConnected(context: Context) {
        try {
            val now = System.currentTimeMillis()
            // Enabled check inside the lock (R3-4): an
            // OFF landing between check and write used
            // to leave the event behind.
            updateIfEnabled(context) { json ->
                val events = json.optJSONArray("connectedMs") ?: JSONArray()
                events.put(now)
                while (events.length() > MAX_EVENTS) events.remove(0)
                json.put("connectedMs", events)
            }
        } catch (_: Throwable) {
        }
    }

    private fun read(context: Context): JSONObject = try {
        val f = File(context.filesDir, MARKER_FILE)
        if (f.exists()) JSONObject(f.readText()) else JSONObject()
    } catch (_: Throwable) {
        JSONObject()
    }

    private val markerMonitor = Any()

    /**
     * R3-4: the two-level lock (EngineClaim's shape) —
     * [markerMonitor] for threads in this process, an
     * exclusive FileLock on `battery-power.json.lock`
     * for the other service processes. A lock that
     * cannot be taken fails OPEN (the transaction runs
     * unguarded, the pre-R3-4 behaviour) rather than
     * dropping the stamp: this watcher must never
     * break an engine service, and a lost lock is
     * still better than a lost event. The lock file
     * itself is empty and carries no history.
     */
    private fun <T> withMarkerLock(
        context: Context,
        block: () -> T,
    ): T {
        synchronized(markerMonitor) {
            val raf = try {
                java.io.RandomAccessFile(
                    File(context.filesDir, "$MARKER_FILE.lock"),
                    "rw",
                )
            } catch (_: Throwable) {
                return block()
            }
            raf.use {
                val lock = try {
                    raf.channel.lock()
                } catch (_: Throwable) {
                    null
                }
                try {
                    return block()
                } finally {
                    try {
                        lock?.release()
                    } catch (_: Throwable) {
                        // Released by the channel close.
                    }
                }
            }
        }
    }

    /** [edit] under the marker lock, only while ON. */
    private fun updateIfEnabled(
        context: Context,
        edit: (JSONObject) -> Unit,
    ) {
        try {
            withMarkerLock(context) {
                if (isEnabled(context)) updateLocked(context, edit)
            }
        } catch (_: Throwable) {
        }
    }

    /** The read-modify-write; caller holds the lock. */
    private fun updateLocked(
        context: Context,
        edit: (JSONObject) -> Unit,
    ) {
        val json = read(context)
        edit(json)
        AtomicFile.writeText(
            File(context.filesDir, MARKER_FILE),
            json.toString(),
        )
    }
}
