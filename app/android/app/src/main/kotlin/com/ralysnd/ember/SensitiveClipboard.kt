package com.ralysnd.ember

import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import java.security.MessageDigest

/**
 * Build 2215 (rescan 2214 C1): the sensitive clipboard,
 * native half.
 *
 * The Dart copySensitive set the clipboard through
 * Flutter's plain Clipboard.setData — no
 * EXTRA_IS_SENSITIVE flag (Android 13+ shows the copied
 * secret in the clipboard preview / editor), and its
 * 60 s self-clear was a Dart Timer that died with the
 * process: kill the app inside the minute and the
 * credential sat on the clipboard indefinitely.
 *
 * Now: the copy lands natively with the sensitive flag,
 * only the text's SHA-256 and the expiry timestamp are
 * persisted (never the text), a Handler clears at
 * expiry while the process lives, and every launch /
 * resume re-checks the timestamp — an expired entry
 * whose hash still matches the clipboard is cleared
 * then, an unexpired one re-arms the Handler. No exact
 * alarm is used (no permission, no wakeup): the clear
 * lands at expiry in-process, or at the next launch /
 * resume after it — the feasible bound without a
 * resident service.
 */
object SensitiveClipboard {

    private const val PREFS = "ember_sensitive_clipboard"
    private const val KEY_HASH = "hash"
    private const val KEY_EXPIRY = "expiry_ms"
    private const val CLEAR_AFTER_MS = 60_000L

    private val handler = Handler(Looper.getMainLooper())
    private var pending: Runnable? = null

    /** Copies [text] flagged sensitive and arms the clear. */
    fun copy(context: Context, text: String) {
        val clipboard =
            context.getSystemService(Context.CLIPBOARD_SERVICE)
                as? ClipboardManager ?: return
        val clip = ClipData.newPlainText("ember", text)
        // EXTRA_IS_SENSITIVE (API 33+): hides the content
        // from the clipboard preview/editor. The bundle
        // key is set by name so older systems simply
        // ignore it.
        val extras = PersistableBundle()
        extras.putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
        clip.description.extras = extras
        clipboard.setPrimaryClip(clip)
        val expiry = System.currentTimeMillis() + CLEAR_AFTER_MS
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_HASH, sha256(text))
            .putLong(KEY_EXPIRY, expiry)
            .apply()
        arm(context, CLEAR_AFTER_MS)
    }

    /**
     * Launch/resume check: clear an expired entry the
     * clipboard still holds, re-arm an unexpired one.
     * Clipboard reads need focus on Android 10+, so
     * onResume is the reliable call site; a read that
     * comes back empty before focus simply retries at
     * the next resume (the record stays until expiry
     * passes AND a focused read can judge it).
     */
    fun checkOnResume(context: Context) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val hash = prefs.getString(KEY_HASH, null) ?: return
        val expiry = prefs.getLong(KEY_EXPIRY, 0L)
        val now = System.currentTimeMillis()
        if (expiry > now) {
            arm(context, expiry - now)
            return
        }
        clearIfMatches(context, hash)
    }

    private fun arm(context: Context, delayMs: Long) {
        pending?.let { handler.removeCallbacks(it) }
        val appContext = context.applicationContext
        val runnable = Runnable { checkOnResume(appContext) }
        pending = runnable
        handler.postDelayed(runnable, delayMs)
    }

    private fun clearIfMatches(context: Context, hash: String) {
        val clipboard =
            context.getSystemService(Context.CLIPBOARD_SERVICE)
                as? ClipboardManager ?: return
        val current = try {
            clipboard.primaryClip
                ?.takeIf { it.itemCount > 0 }
                ?.getItemAt(0)
                ?.coerceToText(context)
                ?.toString()
        } catch (_: Exception) {
            null
        }
        // Unreadable (unfocused) or already replaced:
        // only a hash match is ours to clear. A replaced
        // clipboard ends the record; an unreadable one
        // keeps it for the next focused resume — but
        // only while the clip description still exists.
        if (current != null && sha256(current) == hash) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                clipboard.clearPrimaryClip()
            } else {
                clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
            }
        }
        if (current != null) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit().clear().apply()
            pending?.let { handler.removeCallbacks(it) }
            pending = null
        }
    }

    private fun sha256(text: String): String =
        MessageDigest.getInstance("SHA-256")
            .digest(text.toByteArray(Charsets.UTF_8))
            .joinToString("") { "%02x".format(it) }
}
