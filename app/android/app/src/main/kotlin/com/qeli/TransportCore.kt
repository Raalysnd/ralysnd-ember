package com.qeli

/*
 * Adapted for Ralysnd Ember (build 2209) from the Qeli
 * Android client (litvinovtd/qeli, qeli-android/), which
 * is licensed MPL-2.0; this file remains MPL-2.0. The
 * JNI symbols in libqeli.so are Java_com_qeli_* — the
 * package and class names are the upstream contract and
 * must not move. Ember changes: the VpnConfig and
 * AndroidRoamingPolicy dependencies are replaced by the
 * constants they carried, and the roaming path-transaction
 * entry points are omitted because Ember does not
 * advertise those platform capabilities (the core then
 * uses reconnect generations; see qeli-delta.md).
 */

/**
 * Generation-safe JNI owner for the shared Rust transport
 * control plane. Kotlin services platform-only requests
 * (VpnService.protect, trust and NetworkPlan/TUN). The
 * blocking [runTransport] entry point owns every handshake
 * and payload byte in Rust.
 */
internal class TransportCore private constructor(
    private var handle: Long,
) : AutoCloseable {
    @Synchronized
    fun start() = requireSuccess(nativeStart(requireHandle()), "start")

    @Synchronized
    fun stop() {
        val current = handle
        if (current != 0L) requireSuccess(nativeStop(current), "stop")
    }

    /** Run one complete transport generation without holding this object's monitor. */
    fun runTransport(
        fallbackDnsServers: List<String> = emptyList(),
        carrierAddresses: List<String> = emptyList(),
    ): Int {
        val current = synchronized(this) { requireHandle() }
        val envelope = org.json.JSONObject()
            .put("fallback_dns_servers", org.json.JSONArray(fallbackDnsServers))
            .put("carrier_addresses", org.json.JSONArray(carrierAddresses))
        val bytes = envelope.toString().toByteArray(Charsets.UTF_8)
        return try {
            nativeRunTransport(current, bytes)
        } finally {
            bytes.fill(0)
        }
    }

    @Synchronized
    fun stats(): TransportCoreStats {
        val values = nativeStats(requireHandle())
        check(values.size == 8) { "transport core returned malformed stats" }
        return TransportCoreStats(
            txBytes = values[0],
            rxBytes = values[1],
            txPackets = values[2],
            rxPackets = values[3],
            udpKernelDrops = values[4],
            udpInternalDrops = values[5],
            udpBufferGrows = values[6],
            udpRecvBufferBytes = values[7],
        )
    }

    @Synchronized
    fun state(): Int {
        val value = nativeState(requireHandle())
        check(value >= 0) { "transport core state failed (rc=$value)" }
        return value
    }

    @Synchronized
    fun pollEvent(): TransportCoreEvent? =
        nativePollEvent(requireHandle())?.let(TransportCoreEventCodec::decode)

    @Synchronized
    fun setTunFd(generation: Long, fd: Int) =
        requireSuccess(nativeSetTunFd(requireHandle(), generation, fd), "setTunFd")

    @Synchronized
    fun networkPlanResult(generation: Long, applied: Boolean, reason: String? = null) {
        require(generation > 0) { "network plan generation must be positive" }
        val bytes = if (applied) {
            ByteArray(0)
        } else {
            (reason ?: "platform rejected the network plan").take(512).toByteArray(Charsets.UTF_8)
        }
        try {
            acceptResult(
                nativeNetworkPlanResult(
                    requireHandle(),
                    generation,
                    if (applied) 0 else 1,
                    bytes,
                ),
                "networkPlanResult",
            )
        } finally {
            bytes.fill(0)
        }
    }

    @Synchronized
    fun socketProtectResult(requestSequence: Long, protected: Boolean, reason: String? = null) {
        require(requestSequence > 0) { "socket protect request sequence must be positive" }
        val bytes = if (protected) {
            ByteArray(0)
        } else {
            (reason ?: "platform rejected socket protection")
                .take(512)
                .toByteArray(Charsets.UTF_8)
        }
        try {
            acceptResult(
                nativeSocketProtectResult(
                    requireHandle(),
                    requestSequence,
                    if (protected) 0 else 1,
                    bytes,
                ),
                "socketProtectResult",
            )
        } finally {
            bytes.fill(0)
        }
    }

    @Synchronized
    fun serverIdentityResult(requestSequence: Long, trusted: Boolean, reason: String? = null) {
        require(requestSequence > 0) { "server identity request sequence must be positive" }
        val bytes = if (trusted) {
            ByteArray(0)
        } else {
            (reason ?: "platform rejected the server identity")
                .take(512)
                .toByteArray(Charsets.UTF_8)
        }
        try {
            acceptResult(
                nativeServerIdentityResult(
                    requireHandle(),
                    requestSequence,
                    if (trusted) 0 else 1,
                    bytes,
                ),
                "serverIdentityResult",
            )
        } finally {
            bytes.fill(0)
        }
    }

    @Synchronized
    override fun close() {
        val current = handle
        if (current == 0L) return
        // Stop is best-effort during teardown: free is the ownership boundary and closes
        // every native resource even if the event queue cannot accept stop notifications.
        nativeStop(current)
        handle = 0
        requireSuccess(nativeFree(current), "free")
    }

    private fun requireHandle(): Long {
        check(handle != 0L) { "transport core is closed" }
        return handle
    }

    companion object {
        @Volatile private var cancellableUdpProbeAvailable = true

        /** `QELI_CLIENT_STALE_REQUEST`: the generation this answer belonged to is gone. */
        const val RC_STALE_REQUEST = -11

        const val PLATFORM_ROUTES = 1L shl 0
        const val PLATFORM_DNS = 1L shl 1
        const val PLATFORM_KILL_SWITCH = 1L shl 2
        const val PLATFORM_TUN_FD = 1L shl 3
        const val PLATFORM_SOCKET_PROTECT = 1L shl 5
        const val PLATFORM_SERVER_IDENTITY = 1L shl 6
        const val PLATFORM_IPV6_TUN = 1L shl 8
        const val PLATFORM_IPV6_ROUTES = 1L shl 9
        const val PLATFORM_IPV6_DNS = 1L shl 10
        const val PLATFORM_IPV6_KILL_SWITCH = 1L shl 11
        const val PLATFORM_MANAGEMENT_EVENTS = 1L shl 15

        const val STATE_CREATED = 0
        const val STATE_CONNECTING = 1
        const val STATE_AWAITING_NETWORK = 2
        const val STATE_RUNNING = 3
        const val STATE_STOPPING = 4
        const val STATE_STOPPED = 5
        const val STATE_FAILED = 6

        // Upstream VpnConfig MTU bounds, inlined.
        const val MTU_MIN = 576
        const val MTU_MAX = 16602

        private const val COMPATIBILITY_ABI_VERSION = 0x00010010
        private const val CORE_STRICT_CONFIG = 1L shl 0
        private const val CORE_LIFECYCLE_EVENTS = 1L shl 1
        private const val CORE_NETWORK_PLAN_ACK = 1L shl 2
        private const val CORE_TUN_FD_OWNERSHIP = 1L shl 3
        private const val CORE_SOCKET_PROTECT_ACK = 1L shl 4
        private const val CORE_DEVICE_ID_INPUT = 1L shl 5
        private const val CORE_SERVER_IDENTITY_ACK = 1L shl 6
        private const val CORE_HANDSHAKE_NETWORK_INPUT = 1L shl 7
        private const val CORE_NATIVE_DATA_PLANE = 1L shl 8
        private const val REQUIRED_CORE_CAPABILITIES =
            CORE_STRICT_CONFIG or CORE_LIFECYCLE_EVENTS or CORE_NETWORK_PLAN_ACK or
                CORE_TUN_FD_OWNERSHIP or CORE_SOCKET_PROTECT_ACK or CORE_DEVICE_ID_INPUT or
                CORE_SERVER_IDENTITY_ACK or CORE_HANDSHAKE_NETWORK_INPUT or
                CORE_NATIVE_DATA_PLANE

        init {
            System.loadLibrary("qeli")
        }

        fun create(
            configText: String,
            deviceId: ByteArray,
            platformCapabilities: Long,
            eventCapacity: Int = 0,
        ): TransportCore {
            require(deviceId.size == 16 && deviceId.any { it != 0.toByte() }) {
                "device id must be 16 non-zero bytes"
            }
            val libraryVersion = nativeAbiVersion()
            check(
                libraryVersion ushr 16 == COMPATIBILITY_ABI_VERSION ushr 16 &&
                    (libraryVersion and 0xffff) >= (COMPATIBILITY_ABI_VERSION and 0xffff)
            ) {
                "incompatible transport core ABI ${formatAbiVersion(libraryVersion)} " +
                    "(0x${libraryVersion.toUInt().toString(16)}); compatibility floor " +
                    formatAbiVersion(COMPATIBILITY_ABI_VERSION)
            }
            val capabilities = nativeCoreCapabilities()
            check(capabilities and REQUIRED_CORE_CAPABILITIES == REQUIRED_CORE_CAPABILITIES) {
                "transport core is missing required lifecycle capabilities"
            }
            val bytes = configText.toByteArray(Charsets.UTF_8)
            val nativeHandle = try {
                nativeNew(bytes, platformCapabilities, eventCapacity)
            } finally {
                bytes.fill(0)
            }
            check(nativeHandle != 0L) { "transport core rejected the configuration" }
            try {
                requireSuccess(nativeSetDeviceId(nativeHandle, deviceId), "setDeviceId")
                return TransportCore(nativeHandle)
            } catch (error: Throwable) {
                nativeFree(nativeHandle)
                throw error
            }
        }

        fun abiVersion(): Int = nativeAbiVersion()

        internal fun formatAbiVersion(version: Int): String =
            "${version ushr 16}.${version and 0xffff}"

        /**
         * Send the shared Rust UDP ClientHello first flight and return milliseconds to any
         * server reply. This diagnostic does not authenticate, create a core handle or touch
         * TUN. [configText] must be the credential-free probe profile.
         */
        fun udpReachability(
            configText: String,
            host: String,
            probeId: Long,
            timeoutMs: Int = 1500,
        ): Long {
            require(timeoutMs in 100..5000) { "UDP probe timeout must be 100..5000 ms" }
            require(probeId > 0) { "UDP probe id must be positive" }
            require(host.isNotEmpty() && host.length <= 253 && host.none(Char::isISOControl)) {
                "invalid UDP probe host"
            }
            val config = configText.toByteArray(Charsets.UTF_8)
            val target = host.toByteArray(Charsets.UTF_8)
            return try {
                if (cancellableUdpProbeAvailable) {
                    try {
                        nativeUdpReachabilityCancellable(config, target, timeoutMs, probeId)
                    } catch (_: UnsatisfiedLinkError) {
                        cancellableUdpProbeAvailable = false
                        nativeUdpReachability(config, target, timeoutMs)
                    }
                } else {
                    nativeUdpReachability(config, target, timeoutMs)
                }
            } finally {
                config.fill(0)
                target.fill(0)
            }
        }

        private fun requireSuccess(result: Int, operation: String) {
            check(result == 0) { "transport core $operation failed (rc=$result)" }
        }

        /**
         * Answer an async request, tolerating the one outcome that is not an error: the
         * generation this request belonged to was torn down while we were computing the
         * answer. Treating it as fatal killed the event dispatcher upstream, and with it
         * every future protect() answer.
         */
        private fun acceptResult(result: Int, operation: String): Boolean {
            if (result == RC_STALE_REQUEST) return false
            requireSuccess(result, operation)
            return true
        }

        @JvmStatic private external fun nativeAbiVersion(): Int
        @JvmStatic private external fun nativeCoreCapabilities(): Long
        @JvmStatic private external fun nativeUdpReachability(
            config: ByteArray,
            host: ByteArray,
            timeoutMs: Int,
        ): Long
        @JvmStatic private external fun nativeUdpReachabilityCancellable(
            config: ByteArray,
            host: ByteArray,
            timeoutMs: Int,
            probeId: Long,
        ): Long
        @JvmStatic private external fun nativeNew(
            config: ByteArray,
            platformCapabilities: Long,
            eventCapacity: Int,
        ): Long
        @JvmStatic private external fun nativeStart(handle: Long): Int
        @JvmStatic private external fun nativeRunTransport(handle: Long, input: ByteArray): Int
        @JvmStatic private external fun nativeStop(handle: Long): Int
        @JvmStatic private external fun nativeSetDeviceId(handle: Long, deviceId: ByteArray): Int
        @JvmStatic private external fun nativeState(handle: Long): Int
        @JvmStatic private external fun nativeStats(handle: Long): LongArray
        @JvmStatic private external fun nativePollEvent(handle: Long): ByteArray?
        @JvmStatic private external fun nativeSetTunFd(handle: Long, generation: Long, fd: Int): Int
        @JvmStatic private external fun nativeNetworkPlanResult(
            handle: Long,
            generation: Long,
            resultCode: Int,
            reason: ByteArray,
        ): Int
        @JvmStatic private external fun nativeSocketProtectResult(
            handle: Long,
            requestSequence: Long,
            resultCode: Int,
            reason: ByteArray,
        ): Int
        @JvmStatic private external fun nativeServerIdentityResult(
            handle: Long,
            requestSequence: Long,
            resultCode: Int,
            reason: ByteArray,
        ): Int
        @JvmStatic private external fun nativeFree(handle: Long): Int
    }
}

internal data class TransportCoreStats(
    val txBytes: Long,
    val rxBytes: Long,
    val txPackets: Long,
    val rxPackets: Long,
    val udpKernelDrops: Long,
    val udpInternalDrops: Long,
    val udpBufferGrows: Long,
    val udpRecvBufferBytes: Long,
)
