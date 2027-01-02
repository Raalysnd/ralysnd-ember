package com.ralysnd.ember

import android.content.Context
import android.util.Log
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.Inet6Address
import java.net.InetAddress
import java.net.URL
import java.util.Locale

/**
 * Build 2175 — Warp country list + real per-country ping (NAT64).
 *
 * Port of donor `Nat64Exits.kt` (Ralysnd v1.2.45, GPL-3.0; credited in
 * Settings → Info → Open Source Licenses). The exit country of the WARP
 * family, chosen through a public NAT64 gateway: the WARP endpoint is
 * written into the gateway's /96 prefix as
 * `[<prefix>:<Cloudflare-IPv4-hex>]:<port>`, which the gateway
 * translates. It needs one thing from the line: IPv6.
 *
 * ADAPTATIONS vs the donor (spec §2.1 — nothing else changed):
 * - `refreshIfStale` fetches on `HttpURLConnection` (Ember Kotlin has
 *   no OkHttp); `parseTable` / `countryCode` copy verbatim.
 * - The `Ipv4Exits.disable(ctx)` call in `setSelection` is DROPPED:
 *   the IPv4 exit does not exist in Ember, so there is nothing to turn
 *   off. Selection is NAT64-only.
 * - `Proto.MASQUE` is kept (the endpoint math is protocol-parameterised)
 *   but the live application in 2175 is WG only (spec D-3).
 * - Pure overloads (`builtInGateways`, `onePerCountryOf`,
 *   `countriesOf`, `candidatesFor`, `pickFor`) expose the catalogue /
 *   ranking without a `Context`, so the JVM contract tests (C-1, C-2,
 *   C-4) drive the real seams; the `Context` functions delegate to
 *   them. `evidence` / `order` are public here for the same reason
 *   (donor: `internal`).
 *
 * Storage: `SharedPreferences "nat64_exit"`, same keys as the donor
 * (`selection`, `probes`, `custom`, `fetched`, `fetched_at`,
 * `fail_<key>`), owned by the new `WarpCountryPlugin`.
 */
object WarpCountryExits {

    private const val TAG = "WarpCountryExits"
    private const val PREFS = "nat64_exit"

    const val DIRECT = ""
    const val FASTEST = "fastest"

    /** Where each protocol's endpoint lives: Cloudflare's own anycast addresses. */
    enum class Proto(val v4: String, val port: Int) {
        /** engage.cloudflareclient.com -- the WireGuard endpoint of every WARP client. */
        WG("162.159.192.1", 2408),

        /** The MASQUE gateway (HTTP/3 on UDP 443). */
        MASQUE("162.159.198.1", 443),
    }

    data class Gateway(
        /** The /96 prefix, written out: `2a00:1098:2c:0:0:5::`. */
        val prefix: String,
        val country: String,
        val city: String,
        val provider: String,
        val source: Source,
        /** Carried WARP end to end when this list was written. */
        val verified: Boolean = false,
    ) {
        val key: String get() = keyOf(prefix) ?: prefix

        /** The map the Dart client reads (`WarpCountryGateway.fromMap`). */
        fun toMap(): Map<String, Any> = mapOf(
            "prefix" to prefix,
            "country" to country,
            "city" to city,
            "provider" to provider,
            "verified" to verified,
        )
    }

    enum class Source { BUILT_IN, FETCHED, CUSTOM }

    private val BUILT_IN = listOf(
        // nat64.net (Kasper Dupont). The prefixes its DNS64 really answers with -- nat64.xyz writes
        // them shortened, and those shortened forms do not translate (kept below as backups).
        Gateway("2a00:1098:2c:0:0:5::", "GB", "London", "nat64.net", Source.BUILT_IN, verified = true),
        Gateway("2a00:1098:2b:0:0:1::", "NL", "Amsterdam", "nat64.net", Source.BUILT_IN, verified = true),
        Gateway("2a01:4f8:c2c:123f:64:5::", "DE", "Nuremberg", "nat64.net", Source.BUILT_IN, verified = true),
        Gateway("2a01:4f9:c010:3f02:64:0::", "FI", "Helsinki", "nat64.net", Source.BUILT_IN, verified = true),
        Gateway("2001:67c:2960:6464::", "DE", "Frankfurt", "level66", Source.BUILT_IN, verified = true),
        Gateway("2001:67c:2b0:db32:0:1::", "FI", "Tampere", "Trex", Source.BUILT_IN, verified = true),
        Gateway("2602:fc59:b0:64::", "US", "Fremont", "ZTVI", Source.BUILT_IN, verified = true),
        Gateway("2600:70ff:ac2c:64::", "HK", "Hong Kong", "rasde", Source.BUILT_IN, verified = true),
        Gateway("2602:fc59:11:64::", "US", "Chicago", "ZTVI", Source.BUILT_IN),
        Gateway("2a02:898:146:64::", "NL", "Netherlands", "BPB list", Source.BUILT_IN),
        Gateway("2001:67c:27e4:642::", "SI", "Ljubljana", "go6lab (A10)", Source.BUILT_IN),
        Gateway("2001:67c:27e4:64::", "SI", "Ljubljana", "go6lab (Palo Alto)", Source.BUILT_IN),
        Gateway("2001:67c:27e4:1064::", "SI", "Ljubljana", "go6lab (Jool)", Source.BUILT_IN),
        Gateway("2001:67c:27e4:11::", "SI", "Ljubljana", "go6lab (Cisco)", Source.BUILT_IN),
        Gateway("2403:780:fe00:7175::", "AU", "Sydney", "AS7175", Source.BUILT_IN),
        Gateway("2001:778:0:ffff:64::", "LT", "Vilnius", "ipv6.lt", Source.BUILT_IN),
        Gateway("2a00:1098:2c:1::", "GB", "London", "nat64.xyz", Source.BUILT_IN),
        Gateway("2a00:1098:2b::", "NL", "Amsterdam", "nat64.xyz", Source.BUILT_IN),
        Gateway("2a01:4f8:c2c:123f:64::", "DE", "Nuremberg", "nat64.xyz", Source.BUILT_IN),
    )

    /** The shipped catalogue (19 gateways / 9 countries — spec §0.1). */
    val builtInGateways: List<Gateway> get() = BUILT_IN

    /**
     * Lists re-read in the background, so a gateway a source adds reaches the app without a release.
     * Build 2260: nat64.xyz moved its table out of `content/_index.md` (now prose only — the old
     * URL parses to zero rows) into `data/providers.yaml`; the source follows it, with
     * [parseProvidersYaml] reading the new shape. The BPB markdown table stays.
     */
    private val SOURCES = listOf(
        "https://raw.githubusercontent.com/level66network/nat64.xyz/main/data/providers.yaml",
        "https://raw.githubusercontent.com/bia-pain-bache/BPB-Worker-Panel/main/docs/NAT64Prefixes.md",
    )

    // ── prefixes ────────────────────────────────────────────────────────────────────────────────

    /** The 96 bits that identify a gateway, as hex; null when it is not an IPv6 prefix at all. */
    fun keyOf(prefix: String): String? {
        val bytes = prefixBytes(prefix) ?: return null
        return bytes.take(12).joinToString("") { "%02x".format(it) }
    }

    private fun prefixBytes(prefix: String): ByteArray? {
        val p = prefix.trim().removePrefix("[").substringBefore('/').removeSuffix("]").trim()
        if (!p.contains(':') || p.any { !(it.isLetterOrDigit() || it == ':' || it == '.') }) return null
        return runCatching { (InetAddress.getByName(p) as? Inet6Address)?.address }.getOrNull()
    }

    /** `2a00:1098:2c:0:0:5:a29f:c001`: the IPv4 address written into the gateway's prefix. */
    fun embed(prefix: String, ipv4: String): String? {
        val b = prefixBytes(prefix) ?: return null
        val v4 = ipv4.split('.').mapNotNull { it.toIntOrNull() }
        if (v4.size != 4) return null
        for (i in 0 until 4) b[12 + i] = v4[i].toByte()
        return runCatching { InetAddress.getByAddress(b).hostAddress?.substringBefore('%') }.getOrNull()
    }

    /** The address the core dials: `[…]:2408`. */
    fun endpoint(gw: Gateway, proto: Proto): String? =
        embed(gw.prefix, proto.v4)?.let { "[$it]:${proto.port}" }

    fun protoOf(name: String?): Proto = if (name == "masque") Proto.MASQUE else Proto.WG

    // ── the catalogue ───────────────────────────────────────────────────────────────────────────

    private fun p(ctx: Context) = ctx.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /**
     * Built-in first, then what the sources added, then the user's own; one entry per gateway.
     * Build 2260 (dead removal): a built-in/fetched gateway whose probe failed
     * [DEAD_STREAK] times in a row leaves the selectable catalogue (countries, pick,
     * page) until a periodic recheck revives it — see [probeTargets]. The user's own
     * custom gateways are never removed by health state.
     */
    fun gateways(ctx: Context): List<Gateway> {
        val now = System.currentTimeMillis()
        val all = LinkedHashMap<String, Gateway>()
        for (g in BUILT_IN + fetched(ctx) + custom(ctx)) {
            val k = keyOf(g.prefix) ?: continue
            if (k !in all) all[k] = g
        }
        val deadKeys = all.values
            .filter { it.source != Source.CUSTOM && isDead(deadStreak(ctx, it.key), deadAt(ctx, it.key), now) }
            .map { it.key }
            .toSet()
        return applyCountryFloor(all.values.toList(), deadKeys)
    }

    /**
     * Build 2261 (H1 floor): dead gateways leave the catalogue, but a
     * country never loses its LAST gateway to health state — when every
     * gateway of a country is judged dead, the best of them (verified
     * first, then catalogue order) stays selectable. Three bad-line ping
     * runs must not empty the whole catalogue; the floor keeps one
     * dialable exit per country while rechecks revive the rest. Custom
     * gateways are never in [deadKeys] (the caller exempts them), so a
     * country with a custom gateway keeps it and needs no floor entry.
     * Pure (no `Context`) so the JVM tests drive this seam.
     */
    fun applyCountryFloor(all: List<Gateway>, deadKeys: Set<String>): List<Gateway> {
        if (deadKeys.isEmpty()) return all
        val liveCountries = all.filter { it.key !in deadKeys }
            .map { it.country.lowercase() }.toSet()
        val floorKeys = all.filter { it.key in deadKeys && it.country.lowercase() !in liveCountries }
            .groupBy { it.country.lowercase() }
            .values
            .map { group -> group.firstOrNull { it.verified } ?: group.first() }
            .map { it.key }
            .toSet()
        return all.filter { it.key !in deadKeys || it.key in floorKeys }
    }

    /**
     * Build 2261 (H1 local-cause signature): a ping run in which EVERY
     * measured gateway failed says more about the local line (no IPv6
     * route, captive portal, dead uplink) than about 19 independent
     * gateways in 9 countries — such a run must not count toward any
     * gateway's dead streak. A run with at least one success proves the
     * line works, so its failures are real evidence and count. Pure so
     * the JVM tests drive this seam.
     */
    fun runCountsTowardDead(okFlags: List<Boolean>): Boolean =
        okFlags.isNotEmpty() && okFlags.any { it }

    /**
     * Build 2260: what a ping run measures — the selectable catalogue plus a bounded
     * slice of dead gateways due their periodic recheck (oldest first, at most
     * [DEAD_RECHECK_PER_RUN]), so a gateway that comes back revives itself on the
     * next ping instead of staying buried forever. [country] scopes both halves.
     */
    fun probeTargets(ctx: Context, country: String?): List<Gateway> {
        val live = if (country.isNullOrBlank()) gateways(ctx) else gatewaysOf(ctx, country)
        val now = System.currentTimeMillis()
        val liveKeys = live.map { it.key }.toSet()
        val dead = (BUILT_IN + fetched(ctx))
            .filter { g ->
                val k = keyOf(g.prefix) ?: return@filter false
                k !in liveKeys &&
                    (country.isNullOrBlank() || g.country.equals(country, ignoreCase = true)) &&
                    isDead(deadStreak(ctx, k), deadAt(ctx, k), now) &&
                    deadRecheckDue(deadAt(ctx, k), now)
            }
            .distinctBy { it.key }
            .sortedBy { deadAt(ctx, it.key) }
            .take(DEAD_RECHECK_PER_RUN)
        return live + dead
    }

    // ── dead-gateway health (build 2260) ────────────────────────────────────────────────────────

    /** Consecutive failed probes before a gateway leaves the selectable catalogue. */
    const val DEAD_STREAK = 3

    /** A dead gateway is rechecked at most this often (and revives on success). */
    const val DEAD_RECHECK_MS = 6 * 3600_000L

    /** Dead state older than this ages out entirely — the gateway returns for a fresh judgement. */
    const val DEAD_AGE_OUT_MS = 7 * 24 * 3600_000L

    /** Bounded rechecks per ping run, so revival never turns a ping into a sweep. */
    const val DEAD_RECHECK_PER_RUN = 4

    /** Pure dead judgement (the JVM tests drive this seam; Dart mirrors it in warp_country.dart). */
    fun isDead(streak: Int, deadAtMs: Long, nowMs: Long): Boolean =
        streak >= DEAD_STREAK && deadAtMs > 0 && nowMs - deadAtMs < DEAD_AGE_OUT_MS

    /** Pure recheck-due judgement: dead long enough that another probe is worth its lane. */
    fun deadRecheckDue(deadAtMs: Long, nowMs: Long): Boolean =
        deadAtMs > 0 && nowMs - deadAtMs >= DEAD_RECHECK_MS

    private fun deadStreak(ctx: Context, key: String): Int = p(ctx).getInt("dead_$key", 0)

    private fun deadAt(ctx: Context, key: String): Long = p(ctx).getLong("dead_at_$key", 0L)

    /**
     * One gateway for each country, the first that [gateways] lists for it: what the ping
     * measures. A country is one exit, whichever of its gateways carries it.
     */
    fun onePerCountry(ctx: Context): List<Gateway> = onePerCountryOf(gateways(ctx))

    /** Pure form of [onePerCountry] (no `Context` — the contract tests drive this seam). */
    fun onePerCountryOf(all: List<Gateway>): List<Gateway> =
        all.groupBy { it.country.lowercase() }.values.map { it.first() }

    /** Every country with a gateway, verified ones first, then by how many gateways it has. */
    fun countries(ctx: Context): List<String> = countriesOf(gateways(ctx))

    /** Pure form of [countries] (no `Context` — the contract tests drive this seam). */
    fun countriesOf(all: List<Gateway>): List<String> =
        all.groupBy { it.country }
            .entries
            .sortedWith(compareByDescending<Map.Entry<String, List<Gateway>>> { e -> e.value.any { it.verified } }
                .thenByDescending { it.value.size })
            .map { it.key }

    fun gatewaysOf(ctx: Context, country: String): List<Gateway> =
        gateways(ctx).filter { it.country.equals(country, ignoreCase = true) }

    // ── the user's own gateways ─────────────────────────────────────────────────────────────────

    fun custom(ctx: Context): List<Gateway> = readList(p(ctx).getString("custom", null), Source.CUSTOM)

    /** Null on success, else why it was refused. */
    fun addCustom(ctx: Context, prefix: String, country: String): String? {
        val cc = country.trim().uppercase(Locale.US)
        if (cc.length != 2 || cc.any { it !in 'A'..'Z' }) return "country"
        val key = keyOf(prefix) ?: return "prefix"
        val canonical = canonicalPrefix(prefix) ?: return "prefix"
        val list = custom(ctx).filterNot { keyOf(it.prefix) == key } +
            Gateway(canonical, cc, "", "custom", Source.CUSTOM)
        p(ctx).edit().putString("custom", writeList(list)).apply()
        return null
    }

    fun removeCustom(ctx: Context, prefix: String) {
        val key = keyOf(prefix) ?: return
        p(ctx).edit().putString("custom", writeList(custom(ctx).filterNot { keyOf(it.prefix) == key })).apply()
    }

    private fun canonicalPrefix(prefix: String): String? {
        val b = prefixBytes(prefix) ?: return null
        val groups = (0 until 6).map { i -> Integer.toHexString(((b[2 * i].toInt() and 0xff) shl 8) or (b[2 * i + 1].toInt() and 0xff)) }
        return groups.joinToString(":") + "::"
    }

    // ── the fetched lists ───────────────────────────────────────────────────────────────────────

    private fun fetched(ctx: Context): List<Gateway> = readList(p(ctx).getString("fetched", null), Source.FETCHED)

    /**
     * Re-reads [SOURCES] when the copy is over a day old. Safe to call often; quiet on failure (the
     * sources live on GitHub, which some lines cannot reach -- the built-in list stands then).
     * ADAPTED: `HttpURLConnection` (Ember Kotlin has no OkHttp); 8 s connect / 10 s read, as the
     * donor's client timeouts. Must be called OFF the main thread.
     */
    fun refreshIfStale(ctx: Context, force: Boolean = false) {
        val prefs = p(ctx)
        if (!force && System.currentTimeMillis() - prefs.getLong("fetched_at", 0L) < 24 * 3600_000L) return
        val rows = ArrayList<Pair<String, String>>()   // prefix -> country
        var any = false
        for (url in SOURCES) {
            val text = runCatching {
                val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                    connectTimeout = 8_000
                    readTimeout = 10_000
                    requestMethod = "GET"
                    setRequestProperty("Accept", "text/plain, text/markdown, */*")
                }
                conn.inputStream.bufferedReader().use { r ->
                    if (conn.responseCode in 200..299) r.readText() else null
                }.also { conn.disconnect() }
            }.getOrNull() ?: continue
            any = true
            // Build 2260: each source in its own shape — the
            // providers.yaml list and the markdown tables.
            rows += if (url.endsWith(".yaml")) parseProvidersYaml(text) else parseTable(text)
        }
        if (!any) return
        // Build 2260: a source that answered with a shape we no longer
        // parse (the nat64.xyz _index.md move) must not wipe the fetched
        // catalogue to empty — keep the previous list, stamp the check.
        if (rows.isEmpty()) {
            prefs.edit().putLong("fetched_at", System.currentTimeMillis()).apply()
            Log.i(TAG, "sources: no rows parsed, keeping previous fetched list")
            return
        }
        // A prefix a source files under two different countries is the source's own copy-paste
        // (nat64.xyz lists all four of one provider's prefixes under each of its cities): its
        // country is unknown, so it is left out rather than guessed.
        val byKey = rows.groupBy { keyOf(it.first) }
        val list = byKey.mapNotNull { (k, v) ->
            if (k == null) return@mapNotNull null
            val countries = v.map { it.second }.distinct()
            if (countries.size != 1) return@mapNotNull null
            val prefix = canonicalPrefix(v.first().first) ?: return@mapNotNull null
            Gateway(prefix, countries.first(), "", "list", Source.FETCHED)
        }
        // Build 2264 (A-L9): cap the fetched catalogue — a
        // hostile/bloated source list must not grow prefs,
        // the page, or a ping run without bound.
        val capped = list.take(MAX_FETCHED_GATEWAYS)
        prefs.edit().putString("fetched", writeList(capped)).putLong("fetched_at", System.currentTimeMillis()).apply()
        Log.i(TAG, "sources: ${capped.size} gateways listed")
    }

    private val PREFIX_RE = Regex("""\[?([0-9a-fA-F]{1,4}(?::[0-9a-fA-F]{0,4}){2,7})(?:/96)?\]?""")

    /** Markdown tables: any row naming a known country, with every /96-looking prefix in it. */
    fun parseTable(md: String): List<Pair<String, String>> {
        val out = ArrayList<Pair<String, String>>()
        for (line in md.lines()) {
            if (!line.trim().startsWith("|")) continue
            val cells = line.split('|').map { it.trim() }
            val country = cells.firstNotNullOfOrNull { countryCode(it.substringBefore('/').trim()) } ?: continue
            // Only the prefix column: a DNS64 server address is not a prefix. A prefix ends in "::"
            // or carries "/96"; the resolvers in these tables end in a host part.
            for (cell in cells) {
                for (m in PREFIX_RE.findAll(cell)) {
                    val raw = m.value.trim('[', ']')
                    if (!(raw.endsWith("/96") || m.groupValues[1].endsWith("::"))) continue
                    out += m.groupValues[1] to country
                }
            }
        }
        return out
    }

    /**
     * Build 2260: nat64.xyz's `data/providers.yaml` — entries with `location: Country / City`
     * and `prefixes: ["a::/96", ...]`, YAML anchors (`&name [...]` / `*name`) resolved.
     * Returns prefix -> country rows like [parseTable]; the multi-country-prefix drop in
     * [refreshIfStale] still applies (one provider lists the same prefixes under each of
     * its cities, so those prefixes' country is not guessed — the built-ins cover them).
     * Only the `prefixes:` line is read: `dns64:` resolver addresses are not prefixes.
     */
    fun parseProvidersYaml(text: String): List<Pair<String, String>> {
        val out = ArrayList<Pair<String, String>>()
        val anchors = HashMap<String, List<String>>()
        var country: String? = null
        for (rawLine in text.lines()) {
            val line = rawLine.trim()
            when {
                line.startsWith("- name:") -> country = null
                line.startsWith("location:") -> {
                    val loc = line.removePrefix("location:").trim().trim('"', '\'')
                    country = countryCode(loc.substringBefore('/').trim())
                }
                line.startsWith("prefixes:") -> {
                    val rest = line.removePrefix("prefixes:").trim()
                    val prefixes: List<String> = when {
                        rest.startsWith("*") -> anchors[rest.removePrefix("*").trim()].orEmpty()
                        rest.contains('[') -> {
                            val found = PREFIX_RE.findAll(rest)
                                .map { it.groupValues[1] }
                                .filter { it.endsWith("::") }
                                .toList()
                            val anchor = Regex("""&(\w+)""").find(rest)?.groupValues?.get(1)
                            if (anchor != null) anchors[anchor] = found
                            found
                        }
                        else -> emptyList()
                    }
                    val cc = country ?: continue
                    for (prefix in prefixes) out += prefix to cc
                }
            }
        }
        return out
    }

    private val ALIASES = mapOf(
        "usa" to "US", "u.s.a." to "US", "u.s.a" to "US", "united states" to "US",
        "uk" to "GB", "united kingdom" to "GB", "england" to "GB",
        "netherland" to "NL", "netherlands" to "NL", "holland" to "NL",
        "hong kong" to "HK", "hongkong" to "HK",
    )

    private val countryNames: Map<String, String> by lazy {
        Locale.getISOCountries().associateBy { Locale("", it).getDisplayCountry(Locale.ENGLISH).lowercase(Locale.US) }
    }

    fun countryCode(name: String): String? {
        val n = name.replace(Regex("""\[|\]|\(.*?\)"""), "").trim().lowercase(Locale.US)
        if (n.length < 2) return null
        ALIASES[n]?.let { return it }
        return countryNames[n]
    }

    // Build 2264 (A-L9): catalogue caps (see refreshIfStale).
    private const val MAX_FETCHED_GATEWAYS = 200
    private const val MAX_STORED_GATEWAYS = 500

    private fun readList(json: String?, source: Source): List<Gateway> {
        if (json.isNullOrBlank()) return emptyList()
        return runCatching {
            val a = JSONArray(json)
            (0 until minOf(a.length(), MAX_STORED_GATEWAYS)).map { i ->
                val o = a.getJSONObject(i)
                Gateway(o.getString("p"), o.getString("c"), o.optString("city"), o.optString("by"), source)
            }
        }.getOrDefault(emptyList())
    }

    private fun writeList(list: List<Gateway>): String = JSONArray().apply {
        list.forEach { put(JSONObject().put("p", it.prefix).put("c", it.country).put("city", it.city).put("by", it.provider)) }
    }.toString()

    // ── the selection ───────────────────────────────────────────────────────────────────────────

    private val _selection = MutableStateFlow<String?>(null)

    fun selection(ctx: Context): String = p(ctx).getString("selection", DIRECT).orEmpty()

    /** For the UI: recomposes when the selection changes. */
    fun selectionFlow(ctx: Context): StateFlow<String?> {
        if (_selection.value == null) _selection.value = selection(ctx)
        return _selection.asStateFlow()
    }

    fun setSelection(ctx: Context, value: String) {
        p(ctx).edit().putString("selection", value).apply()
        _selection.value = value
        // ADAPTED (spec §2.1): the donor turns the IPv4 exit off here
        // (`Ipv4Exits.disable(ctx)`). The IPv4 exit does not exist in
        // Ember, so there is nothing to turn off — selection is NAT64-only.
    }

    fun isDirect(ctx: Context): Boolean = selection(ctx).isBlank()

    // ── health ──────────────────────────────────────────────────────────────────────────────────

    /** What the last ping found for one gateway. */
    data class Probe(
        val ok: Boolean,
        val rttMs: Long? = null,
        val mbps: Double? = null,
        /** The exit country Cloudflare reported through the tunnel. */
        val exitLoc: String? = null,
        val colo: String? = null,
        val at: Long = System.currentTimeMillis(),
    ) {
        /** The map the Dart client reads (`WarpCountryProbe.fromMap`). */
        fun toMap(): Map<String, Any?> = mapOf(
            "ok" to ok,
            "rttMs" to rttMs,
            "mbps" to mbps,
            "exitLoc" to exitLoc,
            "colo" to colo,
            "at" to at,
        )
    }

    private val _probes = MutableStateFlow<Map<String, Probe>>(emptyMap())
    val probes: StateFlow<Map<String, Probe>> = _probes.asStateFlow()

    fun loadProbes(ctx: Context) {
        if (_probes.value.isNotEmpty()) return
        val json = p(ctx).getString("probes", null) ?: return
        _probes.value = runCatching {
            val o = JSONObject(json)
            o.keys().asSequence().associateWith { k ->
                val x = o.getJSONObject(k)
                Probe(
                    ok = x.optBoolean("ok"),
                    rttMs = x.optLong("rtt", -1).takeIf { it >= 0 },
                    mbps = x.optDouble("mbps", -1.0).takeIf { it >= 0 },
                    exitLoc = x.optString("loc").ifBlank { null },
                    colo = x.optString("colo").ifBlank { null },
                    at = x.optLong("at"),
                )
            }
        }.getOrDefault(emptyMap())
    }

    /** Last probes, keyed by gateway key, as the Dart client reads them. */
    fun probesMap(ctx: Context): Map<String, Map<String, Any?>> {
        loadProbes(ctx)
        return _probes.value.mapValues { it.value.toMap() }
    }

    fun recordProbe(ctx: Context, gw: Gateway, probe: Probe, countTowardDead: Boolean = true) {
        // Build 2260 (dead removal): the consecutive-failure streak behind
        // [gateways]' filter. A success clears it (revival); a failure
        // extends it and stamps when. Custom gateways are tracked too
        // (harmless — the filter never removes them).
        // Build 2261 (H1): [countTowardDead] is false for an
        // all-probes-failed run (see [runCountsTowardDead]) — the probe
        // result is still recorded for display/evidence, but the dead
        // streak is left exactly as it was.
        val prefs = p(ctx)
        if (probe.ok) {
            prefs.edit().remove("dead_${gw.key}").remove("dead_at_${gw.key}").apply()
        } else if (!countTowardDead) {
            // Local-cause signature: no streak change.
        } else {
            prefs.edit()
                .putInt("dead_${gw.key}", prefs.getInt("dead_${gw.key}", 0) + 1)
                .putLong("dead_at_${gw.key}", System.currentTimeMillis())
                .apply()
        }
        _probes.value = _probes.value + (gw.key to probe)
        val o = JSONObject()
        for ((k, v) in _probes.value) {
            o.put(k, JSONObject().put("ok", v.ok).put("rtt", v.rttMs ?: -1).put("mbps", v.mbps ?: -1.0)
                .put("loc", v.exitLoc.orEmpty()).put("colo", v.colo.orEmpty()).put("at", v.at))
        }
        p(ctx).edit().putString("probes", o.toString()).apply()
    }

    /**
     * Build 2261 (H1): the deferred dead-streak increment for one failed
     * probe, applied by the probe run only after the whole run is known
     * not to be an all-failed (local-cause) run — see
     * [runCountsTowardDead]. The probe itself was already recorded for
     * display with `countTowardDead = false`.
     */
    fun countProbeFailureTowardDead(ctx: Context, gw: Gateway) {
        val prefs = p(ctx)
        prefs.edit()
            .putInt("dead_${gw.key}", prefs.getInt("dead_${gw.key}", 0) + 1)
            .putLong("dead_at_${gw.key}", System.currentTimeMillis())
            .apply()
    }

    /** Connection outcomes, per gateway: a gateway that failed to connect moves to the back. */
    fun failures(ctx: Context, gw: Gateway): Int = p(ctx).getInt("fail_${gw.key}", 0)

    fun reportOutcome(ctx: Context, endpoint: String?, ok: Boolean) {
        val gw = gatewayOfEndpoint(ctx, endpoint) ?: return
        val k = "fail_${gw.key}"
        val prefs = p(ctx)
        if (ok) prefs.edit().remove(k).apply() else prefs.edit().putInt(k, prefs.getInt(k, 0) + 1).apply()
    }

    private fun gatewayOfEndpoint(ctx: Context, endpoint: String?): Gateway? {
        val host = endpoint?.substringAfter('[', "")?.substringBefore(']')?.ifBlank { null } ?: return null
        val key = keyOf(host) ?: return null
        return gateways(ctx).firstOrNull { it.key == key }
    }

    /** How long a ping still counts as what the gateway does now. */
    const val FRESH_MS = 6 * 3600_000L

    /**
     * What the last ping says about a gateway, best first: it carried the speed test (0), it
     * answered Cloudflare's trace but not the download (1), it was not measured lately (2), it did
     * not answer (3).
     */
    fun evidence(p: Probe?, now: Long): Int = when {
        p == null || now - p.at > FRESH_MS -> 2
        !p.ok -> 3
        p.mbps != null -> 0
        else -> 1
    }

    /**
     * The gateways to try for the current selection, best first: what the last ping proved (see
     * [evidence]), each failed connect counting as one step down, then the shortest round trip, then
     * the ones that carried WARP when the list was written.
     */
    fun candidates(ctx: Context): List<Gateway> = candidatesFor(
        selection(ctx),
        gateways(ctx),
        probesSnapshot(ctx),
        { failures(ctx, it) },
        System.currentTimeMillis(),
    )

    /** Pure form of [candidates] (no `Context` — the contract tests drive this seam). */
    fun candidatesFor(
        selection: String,
        all: List<Gateway>,
        probes: Map<String, Probe>,
        failures: (Gateway) -> Int,
        now: Long,
    ): List<Gateway> {
        if (selection.isBlank()) return emptyList()
        val pool = if (selection == FASTEST) {
            all.filter { probes[it.key]?.ok == true }.ifEmpty { all.filter { it.verified } }
        } else {
            all.filter { it.country.equals(selection, ignoreCase = true) }
        }
        return order(pool, probes, failures, now)
    }

    private fun probesSnapshot(ctx: Context): Map<String, Probe> {
        loadProbes(ctx)
        return _probes.value
    }

    /**
     * [candidates]' order. A failed connect weighs one step of evidence rather than everything: a
     * gateway that answered the ping and then went quiet once is still a better next try than one
     * the same ping found dead, which would cost a whole gateway budget to find out again.
     */
    fun order(pool: List<Gateway>, probes: Map<String, Probe>, failures: (Gateway) -> Int, now: Long): List<Gateway> =
        pool.sortedWith(
            compareBy<Gateway> { evidence(probes[it.key], now) + failures(it).coerceIn(0, 3) }
                .thenBy { probes[it.key]?.takeIf { p -> p.ok }?.rttMs ?: Long.MAX_VALUE }
                .thenByDescending { it.verified }
        )

    /** Of the pings that answered, the one that says most: it carried the speed test, then the shortest round trip. */
    val BETTER_PROBE: Comparator<Probe> = compareBy<Probe> { it.mbps == null }.thenBy { it.rttMs ?: Long.MAX_VALUE }

    /** The endpoint the next connection should dial for the stored selection, or null for direct. */
    fun pick(ctx: Context, proto: Proto): String? = pick(ctx, selection(ctx), proto)

    /** The endpoint the next connection should dial for [selection], or null for direct. */
    fun pick(ctx: Context, selection: String, proto: Proto): String? {
        val endpoint = pickFor(
            selection,
            gateways(ctx),
            probesSnapshot(ctx),
            { failures(ctx, it) },
            System.currentTimeMillis(),
            proto,
        )
        return endpoint
    }

    /** Pure form of [pick] (no `Context` — the contract tests drive this seam). */
    fun pickFor(
        selection: String,
        all: List<Gateway>,
        probes: Map<String, Probe>,
        failures: (Gateway) -> Int,
        now: Long,
        proto: Proto,
    ): String? = candidatesFor(selection, all, probes, failures, now)
        .firstNotNullOfOrNull { endpoint(it, proto) }

    /** The country the current selection means, for messages: a code, or null for direct. */
    fun selectedCountry(ctx: Context): String? = when (val s = selection(ctx)) {
        DIRECT -> null
        FASTEST -> candidates(ctx).firstOrNull()?.country
        else -> s
    }
}
