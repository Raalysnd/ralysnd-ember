<p align="center">
  <img src="assets/banner.png" alt="Ralysnd Ember — multi-engine VPN client for Android and Windows">
</p>

<h1 align="center">Ralysnd Ember</h1>

<p align="center">
  <b>Many engines. One map. Your exit, lit.</b><br>
  A multi-engine VPN client for <b>Android</b> and <b>Windows</b> — black glass panels over a living
  dotted world map, one ember-orange accent, a glowing arc to your exit.<br>
  No Ember account. No telemetry. Your configs, your servers, your keys — on your device.
</p>

<p align="center">
  <a href="https://github.com/Raalysnd/ralysnd-ember/releases/latest"><img src="https://img.shields.io/github/v/release/Raalysnd/ralysnd-ember?label=latest%20release&color=f97316" alt="Latest release"></a>
  <a href="https://github.com/Raalysnd/ralysnd-ember/releases"><img src="https://img.shields.io/github/downloads/Raalysnd/ralysnd-ember/total?color=f97316" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/platform-Android%20%7C%20Windows-f97316" alt="Platforms: Android and Windows">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/Raalysnd/ralysnd-ember?color=f97316" alt="License: GPL-3.0"></a>
</p>

<p align="center">
  <a href="#download"><b>⬇ Download</b></a> &nbsp;·&nbsp; <a href="README.fa.md">🇮🇷 فارسی</a>
</p>

---

## What is it?

Ralysnd Ember is not one VPN protocol — it is a **whole rack of engines in one app**, sharing one
design language and one home screen: a dotted world map that lights up with your home marker, the
exit pin, and a glowing arc while you are connected. Pick the engine that works on your network.
Exactly one tunnel is ever up: starting any engine cleanly stops the others first.

House rules, everywhere:

- **Every Ember-added feature ships OFF by default** — defaults stay at v2rayNG parity, DNS included,
  until you change them. (One named exception: the Concord dialer, which proved far lighter on
  battery, defaults ON.)
- **Honest status** — full-orange "Connected" only when traffic is actually proven through the
  tunnel; otherwise the app says **Unproven** instead of lying.
- **Privacy first** — no telemetry, no analytics, no crash uploads, no activity logging. Credentials
  live in an encrypted vault (Android Keystore / Windows DPAPI), never in plain settings.

## Download

| Platform | Get it | Notes |
|---|---|---|
| **Android** | [**Latest release**](https://github.com/Raalysnd/ralysnd-ember/releases/latest) | Android 8.0+, arm64. APK + small delta update file; the in-app updater follows the latest release and verifies digests before installing. |
| **Windows** | [**v2094-windows**](https://github.com/Raalysnd/ralysnd-ember/releases/tag/v2094-windows) | Windows 10/11 x64 installer. Electron shell + Go engine service; Mozilla, Lantern and V2Ray engines. |

All releases: [github.com/Raalysnd/ralysnd-ember/releases](https://github.com/Raalysnd/ralysnd-ember/releases)

## Screenshots

### Android

<p align="center">
  <img src="assets/screenshots-20261224/android-home.png" width="270" alt="Android home — Map Control over the dotted world map">
  <img src="assets/screenshots-20261224/android-v2ray.png" width="270" alt="Android V2Ray — subscriptions, protocol filters, per-subscription ping">
  <img src="assets/screenshots-20261224/android-wireguard.png" width="270" alt="Android WireGuard profiles — live download/upload and totals">
</p>
<p align="center">
  <img src="assets/screenshots-20261224/android-subscriptions.png" width="270" alt="Android subscriptions with traffic quota and expiry">
</p>

### Windows

<p align="center">
  <img src="assets/screenshots-20261224/windows-home.png" width="620" alt="Windows home — Control Deck, map card, engine rail">
</p>
<p align="center">
  <img src="assets/screenshots-20261224/windows-v2ray.png" width="620" alt="Windows V2Ray engine page with per-config traffic counters">
</p>
<p align="center">
  <img src="assets/screenshots-20261224/windows-lantern.png" width="620" alt="Windows Lantern engine page">
</p>
<p align="center">
  <img src="assets/screenshots-20261224/windows-settings.png" width="620" alt="Windows settings">
</p>

## Engines (Android)

| Engine | What it is |
|---|---|
| **V2Ray / Xray** | Complete Xray client: VLESS, VMess, Trojan, Shadowsocks, WireGuard, Hysteria2, SOCKS5, HTTP; REALITY, XHTTP, gRPC, WebSocket, HTTPUpgrade, mKCP, QUIC, ECH, uTLS fingerprints, fragment, mux, fakeDNS. Includes **Decoy222 / dialMode** SNI-spoofing support — preserved through import and editable in the profile editor. |
| **Concord** | Rust core (concord-net) sidecar dialer for V2Ray profiles; measured ~2–3%/hour whole-phone vs ~11.8%/hour for the Xray path, so it defaults ON with automatic one-time fallback. |
| **Mozilla** | Firefox IP Protection — Firefox Account sign-in, live location list, real through-tunnel ping with green/yellow/red results. Built on **armanlife's** firefox-vpn-client work, credited in-app. |
| **Lantern** | Radiance core, standard connection, Automatic server list or pinned server, private-server import. Telemetry consent is forced OFF. |
| **WARP / MASQUE** | Cloudflare WARP and MASQUE via the Aether core (**EmberWarp**), country selection with real ping on the main WARP page, self-testing SNI list that rotates when filtered. |
| **WireGuard / AmneziaWG** | Your own profiles with live download/upload, totals, per-profile ping; AmneziaWG obfuscation parameters supported. |
| **Qeli** | Self-hosted Rust VPN engine by **litvinovtd**, default OFF, `qeli://` import, credited in-app. |
| **Zurvan** | Rust proxy core by **ZethRise**, separate default-OFF engine, credited in-app. |
| **Psiphon** | Exit regions, transports, bridge mode, per-network winner memory. |
| **URnetwork** | SDK engine with your own account key in the vault; Best Available or country pick; managed SOCKS/WireGuard profiles. |
| **Sidecars & more** | sing-box sidecar (TUIC, AnyTLS, ShadowTLS, Snell, NaiveProxy, Mieru), TrustTunnel, OpenVPN, ByeDPI/Zapret desync hop, DNSTT and wstunnel underlays, custom multi-hop chains. |

**Windows** ships the focused trio — **Mozilla + Lantern + V2Ray** — in the Control Deck UI,
with per-subscription ping (16-wide, no Ping All), built-in starter subscriptions, and a service
that leaves nothing behind after quit: no persistent firewall rule, no resident tunnel, no
auto-connect.

## Highlights

### Connection & verification
- **Traffic-proof gate** — "Connected" means bytes actually moved through the tunnel; unproven
  sessions are labelled, never dressed up, and a connected-but-blocked alert says so plainly.
- **Real ping everywhere** — per-config, per-subscription (each subscription tests separately,
  results under its own card), Mozilla locations, WARP countries; green ≤120 ms, yellow 121–399,
  red ≥400, honest "Failed" with the real error.
- **Per-config traffic accounting** — persisted download/upload per config and per WireGuard
  profile, shown on the row, resettable.
- **Subscriptions** — auto-update (opt-in), quota/expiry from provider headers, dedupe and
  damaged-line reporting on refresh, built-in starter subscriptions.
- **Import everything** — paste, clipboard, file, QR scan; share links for every protocol, raw
  JSON, Clash YAML; dialMode/Decoy222 survives every import path.

### Anti-filter & routing
- **DPI Strategy Lab** *(default OFF)* — discovers which traffic-shaping strategy defeats your
  network's DPI for a chosen config, with honest verdicts (a strategy that freezes is never
  called a winner).
- **Routing presets + custom rules**, per-app proxy/bypass (Android), fakeDNS, sniffing controls,
  Block QUIC *(default OFF)*, DNS preset catalogue incl. Iran anti-sanctions resolvers.
- **13 newest core features** *(all default OFF, rolling out)*: fail-closed profile apply,
  exit-never-dialed-direct, Disorder TLS fragmentation, TLS fingerprint memory, stall-triggered
  switch, bridge traffic-proof fallback, uTLS session resumption, VLESS 0-RTT retry, per-node
  engine bridging, hot-swap outbounds, multi-port loss scanner, strict DNS interception,
  packet-size discovery.

### Privacy & platform
- **No account, no telemetry, no logs of your activity** — diagnostics are user-initiated and
  minimal; log scrubbing is fail-closed.
- **Encrypted secret vault**, kill switch, app lock with biometric unlock (Android).
- **In-app delta updater** — small delta downloads instead of the full APK, digest-verified.
- **Complete Persian UI** (selectable, RTL) alongside English default; Latin digits.
- **Battery-aware** — wakeups, polling and probes are traffic-aware and screen-state-aware;
  per-engine battery accounting in-app.

## Credits

Ember stands on open-source work, credited in-app and here:

- **armanlife** — firefox-vpn-client, upstream of the Mozilla engine
- **patterniha** — PattNG / Aether lineage; Xray core builds and EmberWarp
- **parsa222** — Decoy222 zero-copy SNI-spoofing technique
- **litvinovtd** — Qeli engine
- **ZethRise** — Zurvan core
- Xray-core, sing-box, Lantern/Radiance, Psiphon, AmneziaWG, URnetwork SDK, concord-net and the
  many other projects whose licenses travel with the app

## Build from source

- **Android**: Flutter app in `app/`, Go core in `core/`. Release builds run on GitHub Actions
  (`ember-android` workflow); CI green alone is never called "ready" — real-device verdicts count.
- **Windows**: Electron shell + Go service, built by the `ember-windows` workflow.

## Honest notes

- Ember is under **active development** on real filtered networks. Features arrive behind
  OFF-by-default toggles, and anything unproven on a real device is labelled as such.
- Some engines need **your own accounts**: Mozilla (Firefox Account), URnetwork (your key),
  Lantern private servers (bring your own), Qeli/Zurvan (your own server/profile).

## License

GPL-3.0 — see [LICENSE](LICENSE).
