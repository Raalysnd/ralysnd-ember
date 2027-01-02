package com.ralysnd.ember

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Build 2264 (M4) regression lock: a resurrecting WG
 *  tunnel takes a free/own/dead-owned slot without killing
 *  anyone, and stands down for a live owner. */
class ResurrectionClaimTest {
    @Test fun freeSlotMayTake() =
        assertTrue(EngineClaimDecision.resurrectionMayTake(null, "wireguard", false))

    @Test fun ownSlotMayTake() =
        assertTrue(EngineClaimDecision.resurrectionMayTake("wireguard", "wireguard", false))

    @Test fun deadOwnerMayTake() =
        assertTrue(EngineClaimDecision.resurrectionMayTake("xray", "wireguard", true))

    @Test fun liveOwnerStandsDown() =
        assertFalse(EngineClaimDecision.resurrectionMayTake("xray", "wireguard", false))

    @Test fun liveLanternStandsDown() =
        assertFalse(EngineClaimDecision.resurrectionMayTake("lantern", "wireguard", false))
}
