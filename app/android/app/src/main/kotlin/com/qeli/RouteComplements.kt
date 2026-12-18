package com.qeli

/*
 * Adapted for Ralysnd Ember (build 2209) from the Qeli
 * Android client (litvinovtd/qeli, qeli-android/), MPL-2.0;
 * this file remains MPL-2.0.
 */

import org.json.JSONArray
import org.json.JSONObject

/** Thin adapter; CIDR parsing, subtraction and route budgets are owned by Rust. */
internal object RouteComplements {
    private fun call(op: String, data: JSONObject) = ConfigCore.policy(op, data)

    internal fun hostPrefix(address: String): Int =
        call("host_prefix", JSONObject().put("value", address.substringBefore('/')))
            .getInt("value")

    internal fun needsSyntheticSink(
        fullTunnel: Boolean,
        hasAddress: Boolean,
        allowLeak: Boolean,
    ): Boolean =
        call(
            "sink",
            JSONObject()
                .put("full", fullTunnel)
                .put("address", hasAddress)
                .put("leak", allowLeak),
        ).getBoolean("value")

    fun ipv4(excludes: List<String>): List<String>? = subtract("0.0.0.0/0", excludes)
    fun ipv6(excludes: List<String>): List<String>? = subtract("::/0", excludes)

    fun subtract(cidr: String, excludes: List<String>): List<String>? = try {
        val a = call(
            "subtract",
            JSONObject().put("cidr", cidr).put("excludes", JSONArray(excludes)),
        ).getJSONArray("value")
        (0 until a.length()).map(a::getString)
    } catch (_: IllegalArgumentException) {
        null
    }

    fun overlaps(a: String, b: String): Boolean = try {
        call("overlaps", JSONObject().put("a", a).put("b", b)).getBoolean("value")
    } catch (_: IllegalArgumentException) {
        false
    }
}
