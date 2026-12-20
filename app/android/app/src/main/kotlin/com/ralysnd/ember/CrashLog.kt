package com.ralysnd.ember

import android.content.Context
import android.os.Build
import java.io.File
import java.io.FileOutputStream
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Build 2068: the crash recorder.
 *
 * Two blind fix rounds (2066's bridge, 2067's start guard) failed
 * to stop the owner's fresh-install Psiphon tap-crash, and both
 * times the evidence on the phone was the same: no log at all.
 * The start handoff's remaining throwables are either
 * [java.lang.Error]s — which the 2067 guards, catching only
 * Exception, let straight through — or natives that leave no
 * trace anywhere Ember looks. This file exists so the NEXT
 * failure records itself:
 *
 *  - [install] puts a default uncaught-exception handler in
 *    place as early as the process allows (EmberApplication's
 *    attachBaseContext). On an uncaught throwable it appends
 *    one record (timestamp, build, thread, throwable class,
 *    message, full stack) to filesDir/crash.log with plain
 *    synchronous file IO, then CHAINS to the handler it
 *    replaced — the system still kills the app exactly as
 *    before; the death just stops being silent.
 *  - [append] is the same record for throwables a guard DID
 *    catch (the 2067 start branches, askForNotifications, the
 *    VPN services' onStartCommand nets): a handled fatal leaves
 *    the same evidence an unhandled one does.
 *
 * The file is bounded: past ~256 KB it rotates to
 * crash.log.old. Every write is wrapped so a recorder failure
 * can never mask the crash it was recording, and [install]
 * itself can never break app start.
 */
object CrashLog {

    const val FILE_NAME = "crash.log"
    private const val OLD_NAME = "crash.log.old"
    private const val MAX_BYTES = 256L * 1024L

    @Volatile
    private var filesDir: File? = null

    @Volatile
    private var versionLabel: String = "unknown"

    @Volatile
    private var installed = false

    /**
     * Remembers where crash.log lives and (once per process)
     * installs the chaining uncaught-exception handler. Safe to
     * call from every component; later calls only refresh the
     * remembered directory/label.
     */
    fun install(context: Context) {
        try {
            val app = context.applicationContext ?: context
            filesDir = app.filesDir
            versionLabel = versionLabelOf(app)
            synchronized(this) {
                if (installed) return
                installed = true
                val previous = Thread.getDefaultUncaughtExceptionHandler()
                Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
                    try {
                        appendRecord("uncaught", thread.name, throwable)
                    } catch (_: Throwable) {
                        // The record is best-effort; the chain
                        // below is the behaviour that must hold.
                    }
                    if (previous != null) {
                        previous.uncaughtException(thread, throwable)
                    } else {
                        // No system handler to chain to (cannot
                        // happen on Android — the runtime installs
                        // one before app code runs): keep the
                        // system's observable behaviour, a dead
                        // process, rather than limping on.
                        android.os.Process.killProcess(android.os.Process.myPid())
                    }
                }
            }
        } catch (_: Throwable) {
            // A recorder that can break app start is worse than
            // no recorder.
        }
    }

    /**
     * Appends one record to filesDir/crash.log for a throwable
     * a guard caught. Never throws.
     */
    fun append(context: Context, where: String, throwable: Throwable) {
        try {
            if (filesDir == null) install(context)
            appendRecord(where, Thread.currentThread().name, throwable)
        } catch (_: Throwable) {
            // Evidence is best-effort; the caller's own handling
            // (the channel error, the graceful stop) must proceed.
        }
    }

    /**
     * Appends ONE breadcrumb line (timestamp + [tag]) to
     * crash.log, synchronously, before the caller takes its
     * next step. Breadcrumbs are the trail that survives the
     * deaths this recorder otherwise cannot see: a native
     * abort (a .so load/init failure in this process) runs no
     * Java handler at all, but every breadcrumb written before
     * it is already on disk, interleaved with any crash record
     * in the one file the owner pastes. The build tags every
     * stage boundary of the Psiphon start path (the engine
     * that dies on the owner's phone) `psiphon:<step>`, plus a
     * coarse Xray trail as the healthy control — the LAST
     * breadcrumb before a death names the dying step.
     * Cheap by construction: one small append, no UI, no
     * behaviour change, never throws.
     */
    fun breadcrumb(context: Context, tag: String) {
        try {
            if (filesDir == null) install(context)
            val dir = filesDir ?: return
            appendBounded(File(dir, FILE_NAME), formatBreadcrumb(timestampNow(), tag))
        } catch (_: Throwable) {
            // A breadcrumb must never become a failure of its
            // own; the trail is evidence, not behaviour.
        }
    }

    /** One breadcrumb line, exactly as it lands in the file. Pure. */
    fun formatBreadcrumb(timestamp: String, tag: String): String =
        "$timestamp [breadcrumb] ${scrub(tag)}\n"

    /**
     * Build 2205 (scan 87): scrub a crash message/tag
     * before it is stored. Exception messages routinely
     * embed server hosts, URLs, IPs and tokens; the record
     * keeps the throwable class and frames (what diagnosis
     * needs) without retaining destinations or secrets.
     * Fail-closed: anything URL/IP/host/token-shaped is
     * redacted. Pure.
     */
    fun scrub(text: String): String {
        var out = text
        // Build 2223 (rescan 2222 Low C6): the private-
        // key BLOCK rule — Kotlin had none, so a key
        // block in a crash message rode crash.log
        // whole. Lowercase and PGP BLOCK forms too;
        // unterminated redacts to the end (fail
        // closed). Dart mirror.
        // Build 2224 (Low C5): double-space/tab and
        // 4-dash SSH2 forms + PuTTY — Dart mirror.
        out = out.replace(
            Regex(
                "-{4,}[ \\t]*BEGIN[^-]*?PRIVATE[ \\t]+KEY(?:[ \\t]+BLOCK)?[ \\t]*-{4,}" +
                    "[\\s\\S]*?" +
                    "-{4,}[ \\t]*END[^-]*?PRIVATE[ \\t]+KEY(?:[ \\t]+BLOCK)?[ \\t]*-{4,}",
                RegexOption.IGNORE_CASE,
            ),
            "<redacted-key>",
        )
        out = out.replace(
            Regex(
                "-{4,}[ \\t]*BEGIN[^-]*?PRIVATE[ \\t]+KEY(?:[ \\t]+BLOCK)?[ \\t]*-{4,}[\\s\\S]*$",
                RegexOption.IGNORE_CASE,
            ),
            "<redacted-key>",
        )
        out = out.replace(
            Regex(
                "PuTTY-User-Key-File-\\d+:[^\\n]*\\n[\\s\\S]*?" +
                    "(?:Private-MAC:[^\\n]*|Private-Lines:[^\\n]*(?:\\n[^\\n]*)*)",
                RegexOption.IGNORE_CASE,
            ),
            "<redacted-key>",
        )
        // Build 2223 (rescan 2222 Medium C2): multi-
        // word mnemonic value — whole rest of line.
        // Dart mirror.
        out = out.replace(
            Regex(
                // Build 2224 (Medium C): multi-word
                // family completes — Dart mirror.
                "\\b([A-Za-z0-9_-]*?(?:mnemonic(?:[\\s_-]?(?:phrase|words)(?:[\\s_-]?(?:value|list|array|text))?)?|seed(?:[\\s_-]?(?:phrase|words)(?:[\\s_-]?(?:value|list|array|text))?)?|recovery[\\s_-]?(?:phrase|words|seed)(?:[\\s_-]?(?:value|list|array|text))?|backup[\\s_-]?(?:phrase|words?)|wallet[\\s_-]?(?:words|seed)|secret[\\s_-]?(?:phrase|words|answer)|security[\\s_-]?answer|credentials))" +
                    "(\\s*(?:[:=：]|[-—–])\\s*|\\s+(?:is\\s+)?)" +
                    "(?![\"'\\[{])" +
                    "(?!required\\b|missing\\b|empty\\b|none\\b|failed\\b|error\\b|" +
                    "invalid\\b|expired\\b|field\\b|input\\b|prompt\\b|dialog\\b|" +
                    "screen\\b|page\\b|settings\\b|setup\\b|check\\b|verification\\b|" +
                    "reset\\b|recovery\\b|change\\b|update\\b|is\\b|the\\b|a\\b|an\\b|phrase\\b|words\\b)" +
                    "[^\\n}\\]]+",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${'$'}{m.groupValues[1]}${'$'}{m.groupValues[2]}<redacted>" }
        out = out.replace(Regex("[a-zA-Z][a-zA-Z0-9+.-]*://\\S+"), "<redacted-url>")
        out = out.replace(
            Regex("\\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\\b"),
            "<redacted-uuid>",
        )
        out = out.replace(Regex("[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}"), "<redacted-email>")
        out = out.replace(Regex("\\[[0-9a-fA-F:]{2,}\\]"), "<redacted-ip>")
        // Build 2212 (rescan 2211 M4): bare (unbracketed)
        // IPv6 — only the bracketed form was caught, so
        // "dial fe80::1 failed" kept the address. Same
        // clock guard as the Dart scrub: a hex letter, a
        // "::" run, or 5+ groups; 03:54:02 stays.
        out = out.replace(Regex("\\b(?:[0-9a-fA-F]{0,4}:){2,}[0-9a-fA-F]{0,4}\\b")) { m ->
            val v = m.value
            val groups = v.split(":").count { it.isNotEmpty() }
            val isIp = v.contains("::") ||
                v.any { it in 'a'..'f' || it in 'A'..'F' } || groups >= 5
            if (isIp) "<redacted-ip>" else v
        }
        out = out.replace(Regex("\\b(?:\\d{1,3}\\.){3}\\d{1,3}(?::\\d+)?\\b"), "<redacted-ip>")
        // Build 2214 (rescan 2213 Medium C): the Dart
        // scrub's grown keyword set (pwd, passphrase,
        // privateKey/private_key, api_key, username/user)
        // and its three closed shapes — JSON-quoted key,
        // multi-word quoted value, numeric JSON leaf.
        // Build 2215 (rescan 2214 Medium 3): compound
        // keys (sshPassword, client_secret, x-api-key,
        // set-cookie, Authorization) — any identifier
        // ending in a credential suffix, the Dart
        // scrub's endsWith mirror.
        // Build 2216 (rescan 2215 Medium C1): suffix-
        // after keys (private_key_id, tokenId,
        // passwordHash, sessionId, cookieValue, pinCode,
        // userId, keyMaterial), passcode/psk/session
        // stems, indexed keys (password[0]) — the Dart
        // scrub's mirror.
        val secretSuffix =
            "(?:passphrase|password|passwd|passcode|pwd|" +
                "private[_-]?key|api[_-]?key|access[_-]?token|" +
                "refresh[_-]?token|" +
                // Build 2221 (Medium C-M3 + Low C1):
                // credential/cred/login/bearer/basic/
                // signature/seed/otp — Dart mirror.
                // Build 2222 (Medium C-M1): mnemonic /
                // recovery-backup-seed phrase /
                // preshared / authStr / access-
                // security-backup-recovery-oneTime
                // code — Dart mirror.
                // Build 2223 (Medium C1): new stems —
                // Dart mirror.
                "mnemonic[\\s_-]?(?:phrase|words)|seed[\\s_-]?words|" +
                "recovery[\\s_-]?(?:words|seed)|auth[\\s_-]?string|credentials|" +
                "backup[\\s_-]?words?|wallet[\\s_-]?(?:words|seed)|" +
                "secret[\\s_-]?(?:phrase|words|question)|" +
                "security[\\s_-]?question|hint[\\s_-]?answer|" +
                "question[\\s_-]?answer|" +
                "pass[_-]words|secret[\\s_-]?answer|mfa(?:[\\s_-]?code)?|" +
                "two[\\s_-]?factor(?:[\\s_-]?code)?|2fa(?:[\\s_-]?code)?|verification(?:[\\s_-]?code)?|" +
                "reset[\\s_-]?code|security[\\s_-]?answer|" +
                "mnemonic|recovery[\\s_-]?phrase|backup[\\s_-]?phrase|" +
                "seed[\\s_-]?phrase|pre[\\s_-]?shared|auth[\\s_-]?str|" +
                "access[\\s_-]?code|security[\\s_-]?code|backup[\\s_-]?code|" +
                "recovery[\\s_-]?code|one[\\s_-]?time[\\s_-]?code|" +
                "credential|cred|login|bearer|basic|signature|seed|otp|" +
                "username|user|token|secret|session|auth|cookie|" +
                "pin|uuid|pass|psk|key)" +
                // Build 2217 (Medium C1): the tail repeats
                // (passwordHashValue), authorization takes
                // it too, indexes chain/quote — Dart mirror.
                // Build 2222 (Low C1): digit suffix —
                // Dart mirror.
                // Build 2223 (Low C1): password_2 tail.
                "(?:[_-]?\\d+)?(?:[_-]?(?:id|hash|code|value|material))*(?:[_-]?\\d+)?"
        val secretKeyword =
            "(?:authorization(?:[_-]?\\d+)?(?:[_-]?(?:id|hash|code|value|material))*(?:[_-]?\\d+)?|" +
                "(?:[A-Za-z0-9]+[_-])*[A-Za-z0-9]*?" +
                secretSuffix + ")"
        // Build 2219 (rescan 2218 Low C2/C3): indexed
        // keyword-then (no boundary after ]), quoted
        // index inside quotes, spaced dot member, and
        // relay=> / relay ( x) / relay#2 shapes — the
        // Dart scrub's mirror.
        // Build 2218 (rescan 2217 Low C1 + C3): spaced
        // indexes (token[0] [1], password [0]), an
        // escaped single quote inside a bracket index
        // (password['a\'b'] — the single-quote class
        // stopped at the escape and the whole shape
        // leaked), and dot members (token[0].value,
        // password.value) — the Dart scrub's mirror.
        val indexSegment =
            "(?:\\s*\\[\\s*(?:\\d+|'(?:\\\\.|[^'\\\\\\n])*'|\"(?:\\\\.|[^\"\\\\\\n])*\"|[A-Za-z0-9_-]+)\\s*\\]" +
                "|\\s*\\.{1,2}\\s*(?:value|id|hash|code|material|text|string|data|info|content|raw|blob|field|entry|item|list|array)\\b)"
        val secretKeywordIndexed =
            "(?:$secretKeyword$indexSegment*)"
        // Build 2220 (rescan 2219 Low C2): keyword-then
        // wrapper/comma/dash separators — Dart mirror.
        // Build 2221 (Low C1): token,x / token;x /
        // token. x / token (x) / token-x — Dart mirror.
        // Build 2222 (Low C2): token/x, token| x,
        // token#x, token@x, token->x, token：x and
        // the *token* / _token_ / <token> closers —
        // Dart mirror.
        val keywordThenSep =
            // Build 2223 (Low C2): ~+%&^$!? separators.
            // Build 2224 (Low C2): backslash, attached
            // bracket/quote, middle-dot/minus, ::/=>/:=.
            "(?:[`)\\]}*_>]*\\s*[,;/|#@~+%&^$!?\\\\·・−]\\s*|[`)\\]}*_>]*\\s*->\\s*|" +
                "[`)\\]}*_>]*\\s*(?:::|=>|:=)\\s*|" +
                "[`)\\]}*_>]*\\s*[-—–]\\s*|[`)\\]}*_>]*\\s*：\\s*|" +
                "[`)\\]}*_>]*\\.\\s+|[`)\\]}*_>]*\\s*(?:[\\({\"'']|\\[(?![^\\]\\n]*\\]\\s*[:=]))\\s*|" +
                "[`)\\]}*_>]*\\s+(?:is\\s+)?)"
        // Build 2217 (Medium C1): nested array/object
        // values, brackets inside strings — Dart mirror.
        // Build 2218 (Low C3): the single-quoted string
        // takes escapes too ('a\'b'), like the double.
        val quotedString =
            "\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'"
        val bracketValue =
            "(?:\\[(?:$quotedString|[^\\[\\]]|" +
                "\\[(?:$quotedString|[^\\]])*\\])*\\]|" +
                "\\{(?:$quotedString|[^{}]|" +
                "\\{(?:$quotedString|[^}])*\\})*\\})"
        // Build 2223 (Medium C1): passWords camel,
        // case-sensitive — Dart mirror.
        out = out.replace(
            Regex(
                "\\b([A-Za-z0-9_-]*?passWords(?:[_-]?\\d+)?)" +
                    "(\\s*[\"']?\\s*[:=：]\\s*[\"']?|\\s+(?:is\\s+)?)" +
                    "[\"']?([^\\s,}\\]\"']+)[^\\n}\\]]*",
            ),
        ) { m ->
            val prose = setOf(
                "required", "missing", "empty", "none", "failed", "error",
                "invalid", "expired", "field", "input", "prompt", "dialog",
                "screen", "page", "settings", "setup", "check", "reset",
                "recovery", "change", "update", "is", "the",
            )
            if (m.groupValues[3].lowercase() in prose) {
                m.value
            } else {
                "${'$'}{m.groupValues[1]}${'$'}{m.groupValues[2]}<redacted>"
            }
        }
        out = out.replace(
            Regex(
                "(['\"])($secretKeyword$indexSegment*)\\1(\\s*:\\s*)" +
                    // Build 2216 (Medium C1): array/object
                    // JSON values ride whole.
                    "(?:$bracketValue|" +
                    "\"(?:\\\\.|[^\"\\\\])*\"|'[^'\\n]*'|-?\\d+(?:\\.\\d+)?|[^\\s,}\\]\"]+)",
                RegexOption.IGNORE_CASE,
            ),
        ) { m ->
            "${m.groupValues[1]}${m.groupValues[2]}" +
                "${m.groupValues[1]}${m.groupValues[3]}<redacted>"
        }
        // Build 2215 (Medium 3): Authorization / Cookie /
        // Set-Cookie whole header value (scheme+credential
        // or parameter list), prose values stay.
        out = out.replace(
            Regex(
                "\\b(authorization|set-cookie|cookie)(\\s*[:=：]\\s*)" +
                    "(?!\\s*(?:required|missing|empty|none|failed|error|" +
                    "invalid|expired)\\b)" +
                    "(?:\"[^\"\\n]*\"|'[^'\\n]*'|[^\\n}\\]]+)",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        out = out.replace(
            Regex(
                "\\b(authorization)(\\s+(?:is\\s+)?)" +
                    "(?!(?:is|the|a|an|not|missing|empty|none|failed|" +
                    "error|required|invalid|expired|check|" +
                    "verification|authentication|header|headers)\\b)" +
                    "(?:[A-Za-z][A-Za-z0-9_-]*\\s+)?['\"]?" +
                    "[A-Za-z0-9._~+/=-]+['\"]?(?!\\s*\\]\\s*[:=])",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        // Build 2216 (Medium C1): headers[Authorization]
        // whole value, the Dart scrub's shape.
        out = out.replace(
            Regex(
                "\\b([A-Za-z0-9_-]*?headers?(?:List|Map|Array|Collection|Entries|Dict|Data|Values|Json|Set|Bag|Object|Record|Info|Blob|Raw|Text|String|Content|Payload|Fields|Params|Props|Entry|Items|Pairs|Group|Block|Container|Wrapper|Store|Cache|\\d+)*(?:\\.(?:list|map|array|collection|entries|dict|data|values|json|set|bag|object|record|info|blob|raw|text|string|content|payload|fields|params|props|entry|items|pairs|group|block|container|wrapper|store|cache))*(?:\\[\\s*['\"]?|\\.\\s*['\"]?)(?:authorization|set-cookie|cookie)['\"]?\\s*\\]?$indexSegment*)" +
                    "(\\s*[:=：]\\s*)" +
                    "(?:\"[^\"\\n]*\"|'[^'\\n]*'|[^\\n}\\]]+)",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        // Build 2217 (Low C1): headers[X-Api-Key]=… —
        // Dart mirror, single value.
        out = out.replace(
            Regex(
                "\\b([A-Za-z0-9_-]*?headers?(?:List|Map|Array|Collection|Entries|Dict|Data|Values|Json|Set|Bag|Object|Record|Info|Blob|Raw|Text|String|Content|Payload|Fields|Params|Props|Entry|Items|Pairs|Group|Block|Container|Wrapper|Store|Cache|\\d+)*(?:\\.(?:list|map|array|collection|entries|dict|data|values|json|set|bag|object|record|info|blob|raw|text|string|content|payload|fields|params|props|entry|items|pairs|group|block|container|wrapper|store|cache))*(?:\\[\\s*['\"]?|\\.\\s*['\"]?)$secretKeyword['\"]?\\s*\\]?$indexSegment*)" +
                    "(\\s*[:=：]\\s*)" +
                    "(?:$bracketValue|\"[^\"\\n]*\"|'[^'\\n]*'|[^\\s,}\\]]+)",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        // Build 2218 (Low C1): quoted / bracket-quoted
        // keys (['password']=…, "password"[0]=…) — the
        // Dart scrub's mirror.
        val quotedSecretKey =
            "(?:\\[\\s*(?:'|\"|`|\\*|_|<)$secretKeyword$indexSegment*(?:'|\"|`|\\*|_|>)\\s*\\]|(?:'|\"|`|\\*|_|<)$secretKeyword$indexSegment*(?:'|\"|`|\\*|_|>))"
        out = out.replace(
            Regex(
                "($quotedSecretKey$indexSegment*)(\\s*[:=：]\\s*)" +
                    "(?:$bracketValue|\"[^\"\\n]*\"|'[^'\\n]*'|[^\\s,}\\]]+)",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        out = out.replace(
            Regex(
                "($quotedSecretKey$indexSegment*)($keywordThenSep)['\"]?" +
                    "(?!(?:is|the|a|an|not|missing|empty|none|failed|error|required|invalid|expired|mismatch|check|verification|authentication|connected|disconnected|reset|recovery|change|changed|update|updated|field|input|prompt|dialog|screen|page|settings|setup|config|info|information|details|mode|type|token|password|secret|auth|key|user|username|session|cookie|pin|uuid|pass|psk|bearer|basic|credential|login|otp|seed|signature|value|values|mnemonic|phrase|preshared|authstr|accesscode|securitycode|backupcode|recoverycode|onetimecode|seedphrase|recoveryphrase|backupphrase|backupwords|backupword|walletwords|walletseed|secretphrase|secretwords|secretquestion|securityquestion|hintanswer|questionanswer|secretanswer|securityanswer|mfa|twofactor|verification|credentials|question|hint|wallet|enabled|disabled)\\b)" +
                    "[A-Za-z0-9._~+/=-]+['\"]?(?!\\s*\\]\\s*[:=])",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        out = out.replace(
            Regex(
                "\\b(?!(?:authorization|set-cookie|cookie)\\b)" +
                    "($secretKeywordIndexed)(?![A-Za-z0-9])(\\s*[:=：]\\s*)(?:\"[^\"\\n]*\"|'[^'\\n]*')",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        out = out.replace(
            Regex(
                "\\b(?!(?:authorization|set-cookie|cookie)\\b)" +
                    "($secretKeywordIndexed|bearer|basic)(?![A-Za-z0-9])($keywordThenSep)(?:\"[^\"\\n]*\"|'[^'\\n]*')(?!\\s*\\]\\s*[:=])",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        // Build 2213 (rescan 2212 Medium): a QUOTED value
        // (password: 'hunter2') goes with its quote.
        out = out.replace(
            Regex(
                "\\b(?!(?:authorization|set-cookie|cookie)\\b)" +
                    "($secretKeywordIndexed)(\\s*[:=：]\\s*)" +
                    "(?:$bracketValue|['\"]?\\S+)",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        // Build 2212 (M4): keyword-then-value without
        // key= ("password hunter2", "Bearer <redacted>").
        out = out.replace(
            Regex(
                "\\b(?!(?:authorization|set-cookie|cookie)\\b)" +
                    "($secretKeywordIndexed|bearer|basic)(?![A-Za-z0-9])($keywordThenSep)['\"]?" +
                    "(?!(?:is|the|a|an|not|missing|empty|none|failed|error|required|invalid|expired|mismatch|check|verification|authentication|connected|disconnected|clicked|opened|ended|began|started|closed|was|has|had|can|cannot|must|should|will|would|entered|typed|provided|supplied|name|agent|interface|manual|guide|account|rotation|exchange|pair|file|store|management|policy|reset|recovery|change|changed|update|updated|field|input|prompt|dialog|screen|page|settings|setup|config|info|information|details|mode|type|token|password|secret|auth|key|user|username|session|cookie|pin|uuid|pass|psk|bearer|basic|credential|login|otp|seed|signature|value|values|mnemonic|phrase|preshared|authstr|accesscode|securitycode|backupcode|recoverycode|onetimecode|seedphrase|recoveryphrase|backupphrase|backupwords|backupword|walletwords|walletseed|secretphrase|secretwords|secretquestion|securityquestion|hintanswer|questionanswer|secretanswer|securityanswer|mfa|twofactor|verification|credentials|question|hint|wallet|enabled|disabled)\\b)" +
                    "[A-Za-z0-9._~+/=-]+['\"]?(?!\\s*\\]\\s*[:=])",
                RegexOption.IGNORE_CASE,
            ),
        ) { m -> "${m.groupValues[1]}${m.groupValues[2]}<redacted>" }
        out = out.replace(Regex("\\b(?:[a-zA-Z0-9-]+\\.)+[a-zA-Z]{2,}(?::\\d+)?\\b")) { m ->
            // Build 2218 (Low C1): password.value /
            // headers.authorization is a member access,
            // not a hostname — Dart mirror.
            val labels = m.value.lowercase().split(".")
            if (labels.size == 2 &&
                (labels[0] == "headers" ||
                    (labels[1] in setOf("value", "id", "hash", "code", "material", "text", "string", "data", "info", "content", "raw", "blob", "field", "entry", "item", "list", "array") &&
                        Regex("(?:password|passwd|passphrase|passcode|credential|cred|login|bearer|basic|signature|seed|otp|token|secret|session|auth|cookie|pin|uuid|pass|psk|key|username|user|mnemonic|mnemonicphrase|mnemonicwords|seedphrase|seedwords|recoveryphrase|recoverywords|backupphrase|preshared|authstr|authstring|accesscode|securitycode|backupcode|recoverycode|onetimecode|credentials|passwords|secretanswer|mfacode|twofactorcode|verificationcode|resetcode|securityanswer|backupwords|backupword|walletwords|walletseed|secretphrase|secretwords|secretquestion|securityquestion|hintanswer|questionanswer|mfa|twofactor|verification)$")
                            .containsMatchIn(labels[0])))
            ) {
                m.value
            } else {
                "<redacted-host>"
            }
        }
        // Build 2212 (M4): single-label hostnames in
        // destination contexts (tcp:node1:8443,
        // myserver:443) — the dotted pattern misses them.
        out = out.replace(
            Regex("\\b(tcp|udp):([a-zA-Z][a-zA-Z0-9-]*)(:\\d{1,5})?\\b"),
        ) { m -> "${'$'}{m.groupValues[1]}:<redacted-host>" }
        out = out.replace(
            Regex(
                "\\b(?!(?:code|error|status|phase|build|version|port|count|level|type|mode|exit|http|https):)" +
                    "[a-zA-Z][a-zA-Z0-9-]*[a-zA-Z0-9]:\\d{2,5}\\b",
                RegexOption.IGNORE_CASE,
            ),
            "<redacted-host>",
        )
        // Build 2213 (rescan 2212 Medium): destination-
        // keyword single-label hosts — the Dart scrub's
        // rule, missing here: "connected to myserver",
        // "server: myserver", "host myserver", "via
        // gateway" kept the label whole in crash.log.
        // Plain labels redact; the prose stoplist keeps
        // "host unreachable" / "server error" readable.
        out = out.replace(
            Regex(
                // Build 2218 (Low C4): relays/relay2/
                // relay-2, relay (x), relay [x], relay
                // -> x, relay->x — Dart mirror.
                "\\b(host|server|endpoint|address|sni|domain|dns|dial|connecting to|connected to|accepted|via|gateway|peer|upstream|target|destination|remote|relays?(?:[-_#]?\\d+|\\s*[\\[(]\\s*\\d+\\s*[\\])])?|->|→)" +
                    "(\\s*(?:=+\\s*>\\s*|:=\\s*|[:=：]\\s*|->\\s*|→\\s*|[-—–]\\s*|[/|#@~+%&^$!?]\\s*)|\\s+#\\s*\\d+\\s*(?:=+\\s*>\\s*|:=\\s*|[:=：]\\s*|->\\s*|[-—–]\\s*|[/|#@~+%&^$!?]\\s*)?|\\s*#\\s*\\d+\\s*(?:=+\\s*>\\s*|:=\\s*|[:=：]\\s*|->\\s*|[-—–]\\s*|[/|#@~+%&^$!?]\\s*)?|\\s+\\d+\\s*[:=：]\\s*|\\s+\\d+\\s+|\\s+)((?:['\"`(\\[]\\s*)?)" +
                    "(?!(?:is|the|a|an|not|no|error|failed|failure|unreachable|timeout|timed|refused|closed|reset|down|up|ok|ready|started|stopped|changed|unknown|missing|empty|none|invalid|check|verification|authentication|tunnel|internet|network|proxy|direct|local|connection|code|tcp|udp|host|server|endpoint|address|sni|domain|dns|peer|node|target|destination|upstream|remote|relays?|settings|config|resolution|lookup|query|leak|over)\\b)" +
                    "([a-zA-Z][a-zA-Z0-9_-]*)(['\")`\\]]?)",
                RegexOption.IGNORE_CASE,
            ),
        ) { m ->
            "${'$'}{m.groupValues[1]}${'$'}{m.groupValues[2]}${'$'}{m.groupValues[3]}<redacted-host>${'$'}{m.groupValues[5]}"
        }
        out = out.replace(Regex("\\b[A-Za-z0-9_+/=-]{24,}\\b"), "<redacted>")
        return out
    }

    /**
     * Appends one record to an explicit file — the VPN services'
     * nets write straight into their own session log (e.g. the
     * psiphon workDir's psiphon.log), which the owner already
     * reads, in addition to crash.log. Plain synchronous IO,
     * same bounded rotation. Never throws.
     */
    fun appendToFile(file: File, where: String, throwable: Throwable) {
        try {
            val record = formatRecord(
                timestampNow(),
                versionLabel,
                where,
                Thread.currentThread().name,
                throwable,
            )
            appendBounded(file, record)
        } catch (_: Throwable) {
            // As in [append]: best-effort only.
        }
    }

    private fun appendRecord(where: String, threadName: String, throwable: Throwable) {
        val dir = filesDir ?: return
        val record = formatRecord(
            timestampNow(),
            versionLabel,
            where,
            threadName,
            throwable,
        )
        appendBounded(File(dir, FILE_NAME), record)
    }

    /**
     * One record, exactly as it lands in the file. Pure (no
     * Android, no IO) so the shape is host-testable: header
     * lines naming when/what/where, then the throwable's own
     * full stack trace, cause chain included.
     */
    fun formatRecord(
        timestamp: String,
        version: String,
        where: String,
        threadName: String,
        throwable: Throwable,
    ): String {
        // Build 2205 (scan 87): frames only, scrubbed and
        // capped — never the raw message/stack verbatim
        // (messages embed hosts/URLs/tokens). Cause chain
        // classes are kept; their messages are scrubbed.
        val stack = buildString {
            var current: Throwable? = throwable
            var depth = 0
            while (current != null && depth < 4) {
                if (depth > 0) append("Caused by: ")
                append(current.javaClass.name)
                current.message?.let { append(": ").append(scrub(it)) }
                append('\n')
                for (frame in current.stackTrace.take(40)) {
                    append("    at ").append(frame.className)
                        .append('.').append(frame.methodName)
                    if (frame.fileName != null) {
                        append('(').append(frame.fileName)
                        if (frame.lineNumber >= 0) append(':').append(frame.lineNumber)
                        append(')')
                    }
                    append('\n')
                }
                current = current.cause
                depth++
            }
        }
        return buildString {
            append("==== ember crash record ====\n")
            append("time: ").append(timestamp).append('\n')
            append("build: ").append(version).append('\n')
            append("where: ").append(scrub(where)).append('\n')
            append("thread: ").append(threadName).append('\n')
            append("throwable: ").append(throwable.javaClass.name)
            append(": ").append(throwable.message?.let { scrub(it) }).append('\n')
            append(stack)
            if (!stack.endsWith("\n")) append('\n')
        }
    }

    /**
     * Appends [text] to [file], rotating the file to
     * "<name>.old" first when it has reached the size bound, so
     * crash.log stays bounded no matter how often a broken
     * build dies. Plain synchronous IO — deliberately no
     * executor, channel, or buffered writer that could itself
     * fail silently or lose the record when the process dies
     * right after.
     */
    fun appendBounded(file: File, text: String) {
        synchronized(this) {
            file.parentFile?.mkdirs()
            if (file.exists() && file.length() >= MAX_BYTES) {
                val old = File(file.parentFile, file.name + ".old")
                try {
                    if (old.exists()) old.delete()
                    file.renameTo(old)
                } catch (_: Throwable) {
                    // A failed rotation must not lose the record
                    // being written; appending past the bound
                    // once is the lesser evil.
                }
            }
            FileOutputStream(file, true).use { out ->
                out.write(text.toByteArray(Charsets.UTF_8))
                out.flush()
                // Build 2200: fsync before returning. A
                // breadcrumb only names the dying step if it
                // is on stable storage before the native call
                // that can abort the process; flush() alone
                // leaves it in the page cache (survives
                // process death, not a device freeze/reboot
                // in the same instant). Owner reported
                // "nothing new in log" after the 2199
                // Concord crash, so the trail is now durable
                // per record.
                try { out.fd.sync() } catch (_: Throwable) {}
            }
        }
    }

    private fun timestampNow(): String =
        SimpleDateFormat("yyyy-MM-dd HH:mm:ss.SSS Z", Locale.US).format(Date())

    private fun versionLabelOf(context: Context): String {
        return try {
            val info = context.packageManager.getPackageInfo(context.packageName, 0)
            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                info.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }
            "${info.versionName} ($code)"
        } catch (_: Throwable) {
            "unknown"
        }
    }
}
