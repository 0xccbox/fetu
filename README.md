<div align="center">

<img src="assets/brand/fetu-icon.png" width="96" height="96" alt="Fetu VPN Logo" />

# Fetu VPN

**Calm, effortless `sing-box` 1.14+ VPN client for Android, Android TV & Windows — automated under the hood for users, free & extensible for developers and service owners.**

**English** · **[Русский](README.ru.md)**

[![Latest Release](https://img.shields.io/github/v/release/0xccbox/fetu?label=Download&color=10B981&style=for-the-badge)](https://github.com/0xccbox/fetu/releases/latest)
[![Quality Check](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI&style=for-the-badge)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![GitHub Downloads](https://img.shields.io/github/downloads/0xccbox/fetu/total?color=0F766E&style=for-the-badge)](https://github.com/0xccbox/fetu/releases)

[![Android](https://img.shields.io/badge/Android-7.0%2B%20%7C%20TV-3DDC84?logo=android&logoColor=white)](#download)
[![Windows](https://img.shields.io/badge/Windows-10%20%2F%2011%20x64-0078D4?logo=windows&logoColor=white)](#download)
[![sing-box](https://img.shields.io/badge/sing--box-1.14.7-F26419)](#supported-protocols--platforms)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3%20%2F%20Commercial-blue.svg)](LICENSE)

[Download](#download) · [Website](https://0xccbox.github.io/fetu/) · [Why Fetu](#why-fetu) · [For Developers](#for-developers--service-owners) · [Protocols](#supported-protocols--platforms) · [Providers API](PROVIDERS_API.md)

</div>

---

## Screenshot

<div align="center">
<img src="assets/screenshots/main-screen.png" width="300" alt="Fetu VPN main screen: protection status, live speed and session timer, provider links and a server list with per-server protocol" />
</div>

- **Protection status & live stats** — session timer, download/upload speed and traffic at a glance.
- **Provider links** — website, bot and support buttons, plus the provider's announcements.
- **Smart server selection** — pick the best server automatically, or tap any server to connect.
- **Per-server protocol** — Auto, AnyTLS, Hysteria 2, etc., with automatic failover.

---

## Download

Official signed releases and SHA-256 checksums are published on **[GitHub Releases](https://github.com/0xccbox/fetu/releases/latest)** and **[0xccbox.github.io/fetu](https://0xccbox.github.io/fetu/)**.

| Platform | File | Notes |
|----------|------|-------|
| **Android & Android TV** | `Fetu-v*-android-arm64.apk` | Android 7.0+ (`arm64-v8a`), phones, tablets & TV (Leanback). Open the `.apk` to install. |
| **Windows (Installer)** | `Fetu-v*-windows-x64-setup.exe` | **Recommended.** Windows 10/11 (64-bit) setup wizard with shortcuts and service scripts. |
| **Windows (Portable)** | `Fetu-v*-windows-x64.zip` | Ready-to-run archive (`fetu.exe`, `sing-box.exe`, `fetu-service.exe`). Extract and launch `fetu.exe`. |

**App Store Clients:** auto-update Android builds cleanly via **[Komi Store](https://github.com/komi-store/komi-store)** (search `0xccbox/fetu`) or **[Obtainium](https://github.com/ImranR98/Obtainium)** (`https://github.com/0xccbox/fetu`).

<details>
<summary>Release integrity &amp; Android signing certificate (SHA-256)</summary>

Every release file includes a matching `.sha256` checksum. Android APKs are obfuscated, 16 KB aligned, and signed consistently with certificate SHA-256:  
`50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`

</details>

---

## Why Fetu

**Fetu VPN** was designed around two simple goals:
1. **Minimize friction for everyday users** — paste a link or scan a QR code and connect. No complex manual tuning required: the interface stays calm and intuitive, while smart automation handles routing, network handovers, DNS protection, and node selection quietly in the background.
2. **Empower developers and VPN service owners for free** — publish and manage your own server lists, smart selection hints, protocol failover chains, custom routing rules, and in-app branding on top of an open, production-grade client with zero licensing fees for open/non-commercial use.

---

## For Everyday Users

- **Clean, Calm Interface**: choose **Simple Mode** for plain, jargon-free controls, or switch to **Advanced Mode** whenever you want deep protocol telemetry and manual rules. Dark and light themes, RU / EN localization.
- **Smart Auto-Selection**: automatically picks the fastest, cleanest node and best protocol for your current network (Wi-Fi or mobile) without manual trial and error.
- **Real Leak Protection**: configurable **Kill Switch** (Android lockdown TUN & Windows service WFP filters), **WebRTC/STUN leak blocking**, and encrypted DNS over `tunnel-resolver` so real IPs and lookups never leak.
- **35+ Encrypted DNS Presets**: ready-to-use cards (AdGuard DNS Knowledge Base, Cloudflare, Quad9, Mullvad, NextDNS, or custom DoH/DoT/DoQ) with automatic fallback and clear priority control alongside subscription DNS.
- **Seamless Roaming & Captive Portals**: switches smoothly between Wi-Fi and cellular without drops, pauses cleanly for hotel/cafe Wi-Fi sign-in pages (with explicit 1-tap consent when Kill Switch is active), and resumes protection automatically.
- **Smart Split Tunneling**: *Smart*, *All Traffic*, or *Selected Only*, automatic local network access, and 1-tap site route testing.
- **Android TV & QR Transfer**: native TV interface plus instant encrypted QR transfer of subscriptions from phone to TV.

---

## For Developers & Service Owners

Fetu works out of the box with standard links (`vless://`, `hysteria2://`, `ss://`, Base64) and unlocks rich server-driven capabilities via **[Fetu Subscription JSON v2](PROVIDERS_API.md)**:

- **Free Client Infrastructure**: host your own server lists, regional rule packs, and encrypted `vpn://subscribe` vouchers (`AES-256-GCM` + `HMAC-SHA256` / `Ed25519`) without building or maintaining client apps from scratch.
- **Harmonious Smart Selection & Health Checks**: supply backend scoring hints (`smart_selection`), network-aware protocol recommendations (`network_hints`), and custom `health_check_urls` that blend seamlessly with client-side real-delay probes.
- **Resilient Failover & Multi-Cascades**: automatic UDP → TCP stealth protocol fallback, live Zero-Drop switching (`reloadConfig`), and backup cascade relays.
- **Memory-Safe Binary Rule Packs (`.srs`)**: `ETag` + `SHA-256` verification, backup mirrors, strict RAM caps, and Last-Known-Good fallback.
- **White-Label Experience**: deliver your service name, links, account cabinet stats, device limits, and announcements straight inside the clean UI.

---

## Supported Protocols & Platforms

- **Active Protocols (`sing-box 1.14.7`)**: `AnyTLS`, `Hysteria 2`, `VLESS Reality` (Vision, XHTTP / SplitHTTP, TLS Fragment), `NaiveProxy`, `TUIC`, `Shadowsocks`, `ShadowTLS`, `VMess`, `WireGuard`, and `AmneziaWG` (WireGuard endpoint compatibility). *(Note: `Mieru` and extended AmneziaWG CPS parameters are already modeled in the failover/subscription contract for future core support and safely skipped at runtime on `sing-box 1.14.7`.)*
- **Platforms**: **Android & Android TV** (Released) · **Windows x64** (Released, installer + portable) · **Linux / macOS / iOS** (Native daemon / NetworkExtension foundation in progress).

---

## Build & Documentation

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

- **[ARCHITECTURE.md](ARCHITECTURE.md)** — modular architecture, SRP invariants, and developer guide
- **[PROVIDERS_API.md](PROVIDERS_API.md)** — JSON v2 subscription schema, `.srs` rule packs, and crypto vouchers
- **[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)** · **[SECURITY.md](SECURITY.md)** · **[LICENSE](LICENSE)** (`GPL v3` / Commercial) · **[llms.txt](llms.txt)**
