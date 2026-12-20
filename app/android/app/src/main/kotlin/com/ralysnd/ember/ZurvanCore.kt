package com.ralysnd.ember

import android.content.Context
import java.io.File

/**
 * The Zurvan core's JNI surface (build 2228): Ember's own
 * shim (cpp/zurvan_jni.c -> libzurvanjni.so) over the
 * Zurvan Rust core (Zurvan-Core/Zurvan, AGPL-3.0, v0.1.0,
 * libzurvan.so built from source in CI at a pinned
 * commit). Upstream's Kotlin binding uses JNA; Ember has
 * no JNA, so the C ABI (zurvan-ffi/include/zurvan.h) is
 * bound directly, the Concord shape.
 *
 * The core is process-global upstream (OnceLock state):
 * startLive replaces any previous engine, stop shuts it
 * down. Config text carries credentials — callers never
 * log it.
 */
object ZurvanCore {
    @Volatile private var libLoaded = false

    /** True when both native libraries are packaged. */
    fun available(context: Context): Boolean {
        val dir = context.applicationInfo.nativeLibraryDir
        return File(dir, "libzurvan.so").exists() &&
            File(dir, "libzurvanjni.so").exists()
    }

    /** Loads libzurvan.so then the shim (DT_NEEDED order).
     *  Throws UnsatisfiedLinkError when absent/broken —
     *  callers surface it, never swallow it into a fake
     *  start. */
    @Synchronized
    fun ensureLoaded() {
        if (libLoaded) return
        System.loadLibrary("zurvan")
        System.loadLibrary("zurvanjni")
        libLoaded = true
    }

    fun version(): String {
        ensureLoaded()
        return nativeVersion() ?: ""
    }

    /** 0 on success; negative codes are the core's
     *  (config parse / runtime / engine start). */
    fun startLive(configJson: String): Int {
        ensureLoaded()
        return nativeStartLive(configJson)
    }

    fun attachTunFd(fd: Int): Int {
        ensureLoaded()
        return nativeAttachTunFd(fd)
    }

    fun setProtectPath(path: String?): Int {
        ensureLoaded()
        return nativeSetProtectPath(path)
    }

    /** Stats JSON (running/generation/bytes_up/bytes_down/
     *  attached_tun_fd), or "{}" when the core has none. */
    fun queryStatsJson(): String {
        ensureLoaded()
        return nativeQueryStats() ?: "{}"
    }

    /** Share-URI ping JSON from the core (not wired to
     *  the UI yet; bound so the shim pair stays complete). */
    fun pingUriJson(uri: String, timeoutMs: Long = 5_000L): String {
        ensureLoaded()
        return nativePingUri(uri, timeoutMs) ?: "{}"
    }

    fun stop(): Int {
        if (!libLoaded) return 0
        return nativeStop()
    }

    private external fun nativeStartLive(config: String): Int
    private external fun nativeAttachTunFd(fd: Int): Int
    private external fun nativeSetProtectPath(path: String?): Int
    private external fun nativeQueryStats(): String?
    private external fun nativePingUri(uri: String, timeoutMs: Long): String?
    private external fun nativeVersion(): String?
    private external fun nativeStop(): Int
}
