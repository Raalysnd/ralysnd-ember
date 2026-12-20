package com.ralysnd.ember

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Build 2227 (rescan 2226 HIGH C): the regex cache's
 * plain branch called rx(pattern) — itself — so the
 * first non-ignoreCase pattern (the long-run cap,
 * scrub's very first step) recursed until the stack
 * died. CrashLog.scrub was dead on arrival and no
 * test ever EXECUTED it: the Dart side only counted
 * 'Regex(' occurrences (that count lock is dropped).
 * This host test runs scrub itself — plain, bracket,
 * index-assign, compound cookie, JWK, arrow and
 * long-run shapes — so a dead scrub fails here, not
 * on the owner's phone.
 */
class CrashLogScrubTest {

    @Test
    fun `scrub executes and redacts plain secrets`() {
        val out = CrashLog.scrub("password=hunter2227 host myserver2227")
        assertFalse(out.contains("hunter2227"))
        assertFalse(out.contains("myserver2227"))
    }

    @Test
    fun `scrub long run cap executes`() {
        val out = CrashLog.scrub("token " + "x".repeat(5000))
        assertFalse(out.contains("xxxx"))
    }

    @Test
    fun `bracket multiline unbalanced and over 8k fail closed`() {
        val multi = CrashLog.scrub("password={\n\"a\": \"hunter2227\"\nmore2227")
        assertFalse(multi.contains("hunter2227"))
        assertFalse(multi.contains("more2227"))
        val big = CrashLog.scrub(
            "password=[" + "x ".repeat(5000) + "hunter2227]",
        )
        assertFalse(big.contains("hunter2227"))
        val capped = CrashLog.scrub(
            "password=[" + "x".repeat(9000) + " hunter2227]",
        )
        assertFalse(capped.contains("hunter2227"))
    }

    @Test
    fun `index assign value redacts`() {
        assertFalse(CrashLog.scrub("password [0]=hunter2227").contains("hunter2227"))
        assertFalse(CrashLog.scrub("token [abc.def]=hunter2227").contains("hunter2227"))
    }

    @Test
    fun `compound cookie auth whole line`() {
        val out = CrashLog.scrub("myCookie hunter2227 extra2227")
        assertFalse(out.contains("hunter2227"))
        assertFalse(out.contains("extra2227"))
        val out2 = CrashLog.scrub("xAuthorization: hunter2227 extra2227")
        assertFalse(out2.contains("extra2227"))
    }

    @Test
    fun `jwk unquoted and backtick`() {
        assertFalse(CrashLog.scrub("{kty:EC,d:hunter2227}").contains("hunter2227"))
        assertFalse(
            CrashLog.scrub("{`kty`:`EC`,`d`:`hunter2227`}").contains("hunter2227"),
        )
    }

    @Test
    fun `arrow variants and dot tails and colon stems`() {
        assertFalse(CrashLog.scrub("⟶ hunter2227").contains("hunter2227"))
        assertFalse(CrashLog.scrub("token....hunter2227").contains("hunter2227"))
        assertFalse(
            CrashLog.scrub("installationId::hunter2227").contains("hunter2227"),
        )
        assertFalse(CrashLog.scrub("authorization::hunter2227").contains("hunter2227"))
        assertFalse(CrashLog.scrub("mac::hunter2227").contains("hunter2227"))
    }

    @Test
    fun `repeated headers entries redact whole`() {
        val out = CrashLog.scrub(
            "headers=[{name: Authorization, value: hunter2227}," +
                "{name: Cookie, value: extra2227}]",
        )
        assertFalse(out.contains("hunter2227"))
        assertFalse(out.contains("extra2227"))
    }

    @Test
    fun `prose survives`() {
        assertTrue(CrashLog.scrub("cookie required").contains("required"))
        assertTrue(CrashLog.scrub("password reset").contains("reset"))
    }
}
