<div align="center">

# Fetu

Open-source client for sing-box subscriptions: Android, Android TV, Windows, Linux and macOS.

**English** · [Русский](README.ru.md) · [Providers API](PROVIDERS_API.md) · [Remnawave](PROVIDERS_REMNAWAVE.md)

[![CI](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![Release](https://img.shields.io/github/v/release/0xccbox/fetu?label=release&color=10B981)](https://github.com/0xccbox/fetu/releases/latest)
[![License](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)

</div>

## What this is

Fetu is a client application. It does not provide servers, subscriptions or payments: access and billing are handled by your VPN provider. The app connects to the subscription link or configuration you already have from your provider and runs it on top of **[sing-box-lx](https://github.com/Leadaxe/sing-box-lx) v1.14.9-lx.56**.

The project is a technical client with an open codebase (GPLv3). Issues and questions: [Discussions](https://github.com/0xccbox/fetu/discussions) and [Issues](https://github.com/0xccbox/fetu/issues). Please keep subscription URLs and keys private.

## Installation

Builds are published on the [Releases](https://github.com/0xccbox/fetu/releases/latest) page.

| Platform | Requirements |
| --- | --- |
| Android | 7.0+ (phone, tablet, Android TV), ARM64 |
| Windows | 10 / 11 (x64), installer or portable ZIP |
| Linux | x64 (Mint / Ubuntu, GTK 3) |
| macOS | 10.15+ (Apple Silicon), unsigned build |

Notes:

- Installation from an APK requires allowing installation from unknown sources — normal for builds distributed outside a store.
- The Windows portable ZIP must be extracted in full before running `fetu.exe`.
- Android auto-updates can be managed with [Obtainium](https://github.com/ImranR98/Obtainium) (`https://github.com/0xccbox/fetu`) or [Komi Store](https://github.com/komi-store/komi-store).
- Every release asset ships with a matching `.sha256` checksum. Android builds are signed with a permanent key, certificate SHA-256:
  `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`

## Features

Technical overview; a full description lives in [PROVIDERS_API.md](PROVIDERS_API.md).

- Subscription formats: URI lists, `sing-box` JSON, `Xray` JSON, `Clash/Mihomo` YAML, Base64; channels of one server are grouped automatically.
- Protocols: VLESS Reality, VMess, Shadowsocks, Hysteria 2, TUIC, AmneziaWG, AnyTLS, NaiveProxy, ShadowTLS, WireGuard, XHTTP, Vision, TLS Fragment.
- Server selection by measured delay and channel quality; failover between protocols of one server without dropping the session.
- Kill Switch, WebRTC/STUN blocking, encrypted DNS (DoH / DoT / DoQ), split tunneling and routing rules.
- Provider branding and announcements via Fetu Subscription JSON v2; QR transfer to Android TV.
- Interface languages: RU / EN; dark and light themes.
- Platform status: Android, Android TV, Windows, Linux and macOS are available; iOS is in development.

## For providers and developers

Fetu works out of the box with subscriptions from 3x-UI, S-UI and Marzban, and has an extended contract — **[Fetu Subscription JSON v2](PROVIDERS_API.md)**: dashboard tiles, announcements, branding, smart-selection hints, failover cascades and signed `.srs` rule packs.

- **[Providers API](PROVIDERS_API.md)** — full specification.
- **[Remnawave: one-command setup](PROVIDERS_REMNAWAVE.md)** — adds the Fetu card and rule to a Remnawave 3.x panel:

```bash
bash <(curl -fsSL \
  https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh)
```

Supports `--dry-run` (print the plan, change nothing) and `--remove` (roll back). The script saves a backup of the previous settings to `/root/fetu-remnawave-backup-<date>.json`.

## Build from source

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

Docs: [Providers API](PROVIDERS_API.md) · [Remnawave](PROVIDERS_REMNAWAVE.md) · [Security](SECURITY.md) · [Terms](TERMS.md) · [Privacy](PRIVACY.md).

## Forks and contributions

A fork is your own version of the project. When you distribute it, [GPLv3](LICENSE#L208) requires you to keep copyright and license notices and to mark your changes and their date. If you publish an installer or app package, provide the corresponding source code as described in [GPLv3 section 6](LICENSE#L245). Third-party components have their own terms, including [sing-box-lx](https://github.com/Leadaxe/sing-box-lx/blob/v1.14.9-lx.56/LICENSE).

For an independent build, please use your own name and logo and credit its origin with wording such as “based on Fetu”. Pull requests are welcome.

<div align="center">

Licensed under GPLv3 · see [LICENSE](LICENSE)

</div>
