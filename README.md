<div align="center">

<img src="assets/brand/fetu-icon.png" width="96" height="96" alt="Fetu VPN Logo" />

# Fetu VPN

**Clean, adaptive cross-platform `sing-box` 1.14+ VPN client for Android, Android TV & Windows**

Minimal calm UI · `AnyTLS`, `Hysteria 2`, `VLESS Reality`, `NaiveProxy`, `TUIC`, `Shadowsocks`, `WireGuard/AmneziaWG`, `ShadowTLS`, `VMess` · Real Kill Switch · 35+ Encrypted DNS · Captive Portal · Zero-Drop failover

**English** · **[Русский](README.ru.md)**

[![Latest Release](https://img.shields.io/github/v/release/0xccbox/fetu?label=Download&color=10B981&style=for-the-badge)](https://github.com/0xccbox/fetu/releases/latest)
[![Quality Check](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI&style=for-the-badge)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![GitHub Downloads](https://img.shields.io/github/downloads/0xccbox/fetu/total?color=0F766E&style=for-the-badge)](https://github.com/0xccbox/fetu/releases)

[![Android](https://img.shields.io/badge/Android-7.0%2B%20(ARM64)-3DDC84?logo=android&logoColor=white)](#download)
[![Windows](https://img.shields.io/badge/Windows-10%20%2F%2011%20x64-0078D4?logo=windows&logoColor=white)](#download)
[![sing-box](https://img.shields.io/badge/sing--box-1.14.7-F26419)](#key-capabilities)
[![Flutter](https://img.shields.io/badge/Flutter-3.24%2B-02569B?logo=flutter&logoColor=white)](#build--verify)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3%20%2F%20Commercial-blue.svg)](LICENSE)

[Download](#download) · [Website](https://0xccbox.github.io/fetu/) · [Capabilities](#key-capabilities) · [App Store Clients](#install--auto-update-via-github-app-stores) · [Architecture](#architecture) · [Providers API](PROVIDERS_API.md)

</div>

---

## Download

Official signed releases and SHA-256 checksums are published automatically via GitHub Actions on **[GitHub Releases](https://github.com/0xccbox/fetu/releases/latest)** and on the **[project landing page](https://0xccbox.github.io/fetu/)**.

| Platform | Release Asset | Target & Installation |
|----------|---------------|-----------------------|
| **Android & Android TV** | `Fetu-v*-android-arm64.apk` | Android 7.0+ (`arm64-v8a`), phones, tablets & Android TV (Leanback). Download and open the `.apk` to install. |
| **Windows (Installer)** | `Fetu-v*-windows-x64-setup.exe` | **Recommended.** Windows 10/11 (64-bit) Inno Setup installer with desktop/Start Menu shortcuts and native service scripts. |
| **Windows (Portable)** | `Fetu-v*-windows-x64.zip` | Zero-install portable bundle containing `fetu.exe`, `core/sing-box.exe`, and `service/fetu-service.exe`. Extract all files and run `fetu.exe`. |

### Install & Auto-Update via GitHub App Stores

Fetu follows standard GitHub Release asset naming so open-source release managers detect `.apk` builds cleanly:

- **[Komi Store (GitHub Store)](https://github.com/komi-store/komi-store)** — search for `0xccbox/fetu` or `Fetu VPN` to browse releases, verify APK assets, and track updates directly from GitHub.
- **[Obtainium](https://github.com/ImranR98/Obtainium)** — add `https://github.com/0xccbox/fetu` as an app source (`Fetu-v.*-android-arm64\.apk`) for direct background update checks from GitHub Releases.

<details>
<summary>Verify release integrity & Android signing certificate (SHA-256)</summary>

Every release artifact ships with a matching `.sha256` checksum file.

- **Android APK (`arm64-v8a`)**: built with Dart `--obfuscate --split-debug-info`, `sing-box 1.14.7` (16 KB ELF page alignment), signed consistently with the release certificate:
  - Signing certificate SHA-256: `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`
- **Windows x64**: bundles `fetu.exe`, `core/sing-box.exe`, and privileged helper `service/fetu-service.exe` (`windows/packaging/fetu_setup.iss`).

</details>

---

## About Fetu VPN

**Fetu** is a universal, zero-hardcoded-server VPN client designed for maximum connection resilience and zero traffic leaks. Paste any subscription link (`vless://`, `hysteria2://`, `ss://`, Base64, Fetu Subscription JSON v2, or encrypted `vpn://subscribe?…` vouchers) and connect in one tap.

- **Two UX modes**: **Simple** offers a calm, clutter-free interface that translates networking internals into plain human language; **Advanced** exposes protocol stacks, cascade graphs, Real-Delay 204 telemetry, `.srs` rule-set status, custom routing rules, and diagnostics.
- **Privacy by design**: zero user IP addresses, DNS queries, or URLs logged in production; zero dangerous permissions (`QUERY_ALL_PACKAGES`, `AccessibilityService`, or root); credentials stored in `EncryptedSharedPreferences` / Keychain.

---

## Key Capabilities

### Zero-Leak Kill Switch & WebRTC Protection
- **Configurable Kill Switch** in Settings (with clear explanations in Simple and Advanced modes plus an in-app help dialog).
- **Android**: locks traffic via a dedicated unrestricted blackhole TUN (`0.0.0.0/0` and `::/0`) when verification fails or the tunnel drops unexpectedly while Kill Switch is enabled; restores lock hold state on app restart.
- **Windows (System Service)**: installs dynamic Windows Filtering Platform (`FWPM_SESSION_FLAG_DYNAMIC`) rules inside Go daemon `fetu-service.exe`, keeping direct traffic blocked even if `sing-box.exe` exits unexpectedly.
- **Windows Direct (no service)**: honestly reports when kernel/WFP crash-hold is unavailable instead of simulating a fake lock.
- **Home Unlock Banner**: unlocks or reconnects in one tap from the Home screen when Kill Switch lockdown is active.
- **WebRTC / STUN Leak Prevention**: blocks STUN discovery packets (`protocol: "stun" -> action: "reject"`), preventing real-IP exposure even in selective routing mode.

### Encrypted Multi-DNS & 35+ Preset Catalog
- **Dual-Resolver Failover**: primary `remote-dns` paired with `remote-dns-fallback` via `sing-box` 1.14 `evaluate` / `respond` rules, keeping domain lookups encrypted over `tunnel-resolver` (`detour: proxy`) without leaking plaintext DNS to your ISP.
- **35+ Built-In DNS Presets**: categorized cards inspired by the AdGuard DNS Knowledge Base (Privacy / No Filtering, Ad Blocking, Family Protection, Security / Malware, NextDNS custom profiles, plus custom DoH / DoT / DoQ / DoH3 / IP endpoints).
- **Explicit Subscription Conflict Policy**: choose between **Always use selected DNS** (`alwaysSelected`) and **Subscription DNS first** (`subscriptionFirst` with your selected preset as automatic fallback); the UI banner always shows which resolver is currently active, and tapping a catalog card automatically prioritizes your choice.
- **IP-Only `.srs` Guard**: automatically skips pure-IP `.srs` rule sets in `dns.rules` when using `evaluate` / `respond` while keeping them active in `route.rules`.

### Smart Captive Portal Handling
- **Continuous Roaming Detection**: checks for hotel/airport/cafe Wi-Fi login portals on network transitions via `NetworkChangeWatcher` + native platform checks.
- **Kill Switch Off**: pauses VPN automatically so the Wi-Fi portal opens cleanly, then resumes protection once signed in.
- **Kill Switch On**: keeps protection active until you confirm via a one-tap Home banner (`Pause VPN & sign in`), temporarily suspending the Kill Switch lock and restoring both VPN and Kill Switch afterward.

### Resilient Protocol & Cascade Failover
- **Offline-Aware Health Monitor**: pauses `ProtocolHealthMonitor` when physical connectivity drops (`NetworkKind.none`) so subway/elevator dead zones never burn backup protocols or relays, and clears failure history upon network recovery.
- **Multi-URL Health Probes**: checks a pool of independent probe endpoints plus optional provider `health_check_urls`, isolated from active captive bypass domains.
- **Bypass-TUN Physical Canary & Core Telemetry**: native `probeTcpBypass` sockets (`PhysicalNetworkProbe.kt` / `service/probe_windows.go`) probe physical interfaces outside the TUN; sanitized `core_warn:` telemetry from native cores triggers failover after repeated failures within a 15-second window; `verifyActiveConnection()` confirms real traffic flow after every live switch.
- **Supported Protocols (`sing-box 1.14.7`)**: `Hysteria 2`, `VLESS Reality` (Vision / XHTTP SplitHTTP + TLS Fragment), `AnyTLS`, `NaiveProxy`, `TUIC`, `Shadowsocks`, `ShadowTLS`, `VMess`, `WireGuard`, `AmneziaWG` (WireGuard endpoint compatibility), and multi-cascade graphs (`auto_mesh` / `isolated` / `single` with `backup_relay_ids`). *(Note: `mieru` and extended AmneziaWG CPS `jc/jmin/jmax/s1/s2/i1..i5` outbounds are defined in the failover contract/UI, while `canGenerate` cleanly excludes them on upstream `sing-box 1.14.7` where core support is absent.)*

### Split Tunneling v2, `.srs` Memory Safety & Android TV
- **3-Layer Routing**: user exceptions → local network bypass (`ip_is_private`) → regional/provider `.srs` rule sets → mode final (`global` / `smart` / `selective`).
- **Atomic `.srs` Disk Cache**: `ETag` + `SHA-256` verification, backup mirrors, strict size caps (protecting iOS/desktop daemon memory), **Last-Known-Good (LKG)** fallback, and bootstrap-through-tunnel downloads.
- **Android TV & QR Sync**: Leanback TV launcher support, built-in QR scanner (`mobile_scanner` / `qr_flutter`), encrypted local TV transfer (`TvShareProtocol`), and optional family/device key issuance.
- **Zero-Drop Live Reload**: rule edits, DNS changes, and protocol/relay switches apply via `reloadConfig` without dropping the tunnel.

---

## Platform Status

| Platform | Core & Transport | Status |
|----------|------------------|--------|
| **Android & Android TV** | `libbox` (`sing-box 1.14.7`, 16 KB aligned, blackhole TUN Kill Switch) | **Released** (`Fetu-v*-android-arm64.apk`) |
| **Windows x64** | Go daemon (`fetu-service.exe`) + `sing-box.exe` + WFP Kill Switch | **Released** (`setup.exe` & portable `.zip`) |
| **Linux / macOS / iOS** | Go service daemon (`service/`), Apple NetworkExtension foundation (`ios/`) | **In Development** |

---

## Architecture

Fetu follows **Feature-First + Strict SRP** (`<= 500` lines per Dart source file, zero cross-feature service imports except `models/`, unified `HttpConnectionPool`, strict UI/controller separation, automated guard in `tools/architecture_check.dart`):

```text
lib/
├── main.dart, app.dart        # DI bootstrap & MultiProvider root
├── design_system/             # Theme tokens (AppColors), typography, reusable UI components
├── core/                      # Constants, GetIt DI modules, Dio Keep-Alive pool, Platform channels, Hive/SecureStorage
├── l10n/                      # RU / EN ARB catalogs + generated AppLocalizations
└── features/
    ├── connection/            # VpnConnectionService, SingBoxConfigGenerator, SingBoxRoutingBuilder, Cascade/Switch coordinators
    ├── failover/              # ProtocolHealthMonitor (bypass canary & core_warn), FailoverOrchestrator
    ├── servers/               # PingService, SmartNodeScorer, NetworkProfileMemory, NetworkProbeService
    ├── split_tunnel/          # Global/Smart/Selective routing, regional packs, RouteChecker
    ├── subscription/          # Isolate JSON v2 / URI / Base64 parsers, AES-256-GCM / Ed25519 / HMAC, .srs cache, TV QR sharing
    ├── settings/              # DnsCatalog (35+ presets), DnsResolutionService, UiExperienceMode, Kill Switch state
    ├── diagnostics/           # Real-Delay 204 probe & privacy-safe diagnostic report builder
    └── onboarding/            # Initial UX mode selector
service/                       # Cross-platform Go privileged service, Windows WFP Kill Switch, SSE events, bypass probes
android/                       # Kotlin VPN service, libbox bridge, PhysicalNetworkProbe, QuickTile & widget
```

Deep dives: **[ARCHITECTURE.md](ARCHITECTURE.md)** · **[PROVIDERS_API.md](PROVIDERS_API.md)** · **[llms.txt](llms.txt)**

---

## Build & Verify

### Prerequisites
- **Flutter** `3.24+` / **Dart** `3.5+`
- **Android**: JDK 17, Android SDK 36 (`build-tools;36.0.0`, NDK `26.3.11579264` for `libbox.aar`)
- **Windows**: Visual Studio C++ Build Tools, **Go** `1.22+` (`service/go.mod`), `sing-box.exe` via [tools/fetch_singbox_windows.ps1](tools/fetch_singbox_windows.ps1)

### Commands

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get

# Automated quality gates (also enforced on CI and git pre-commit)
dart format --output=none --set-exit-if-changed lib/ test/ tools/
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

```powershell
# Go service unit tests (Windows service & cross-platform core)
Push-Location service; go test -v ./...; Pop-Location

# Android Kotlin unit tests
Push-Location android; .\gradlew.bat :app:testDebugUnitTest --no-daemon; Pop-Location

# Local signed Android ARM64 APK / Windows Release build
.\tools\fetch_singbox_windows.ps1
.\tools\build_service.ps1 -Os windows -Arch amd64
flutter build windows --release
.\tools\build_release.ps1 -Apk
```

---

## Contributing, Security & License

- **Contributing**: see [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.
- **Security**: report vulnerabilities privately via [SECURITY.md](SECURITY.md) / GitHub Security Advisories.
- **License**: dual-licensed under **[GNU GPL v3](LICENSE)** for open-source and non-commercial use; commercial licensing is available for proprietary / white-label distributions.
- Country flag PNG assets for Windows originate from public-domain [Flagpedia](https://flagpedia.net/download/images).
