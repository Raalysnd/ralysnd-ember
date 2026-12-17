package com.ralysnd.ember

/**
 * The TrustTunnel sidecar engine (2026-12-13, owner
 * order): AdGuard's TrustTunnel protocol — proxy CONNECT
 * with Basic auth over HTTP/2 (TLS) or HTTP/3 (QUIC).
 * The official sing-box 1.14.4 sidecar has no
 * TrustTunnel outbound, but Hiddify's sing-box fork —
 * already bundled for Sudoku as libsudokubox.so — does
 * (option/trusttunnel.go in the vendored fork source,
 * sing-trusttunnel). This face runs that SAME binary as
 * its own subprocess: own config directory, own port,
 * own supervision, so a TrustTunnel session and a Sudoku
 * session never share process state. No new binary, no
 * AAR change.
 *
 * Shape mirrors SudokuBoxCore exactly: one mixed inbound
 * on [PORT], the profile's trusttunnel outbound, and the
 * Xray tunnel's proxy outbound is a plain SOCKS outbound
 * aimed at that port. The Dart side writes the generated
 * config to noBackupFilesDir/trusttunnel/config.json and passes
 * `run -c <path>`.
 */
object TrustTunnelBoxCore : SubprocessCore(
    libName = "libsudokubox.so",
    dirName = "trusttunnel",
    port = 20867,
    tcpProbe = true,
    label = "TrustTunnel engine",
) {
    /** The fixed local mixed-inbound port (mirrored in
     *  Dart: trustTunnelListenPort in
     *  trusttunnel_config.dart). */
    const val PORT = 20867
}
