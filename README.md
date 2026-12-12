<div align="center">

<img src="assets/brand/readme-banner.svg" alt="Fetu — calm VPN client for Android, Android TV and Windows" width="100%" />

<br />

**Open the app → tap a server → you're protected.**<br />
Free, open-source VPN client for Android, Android TV & Windows.

<br />

[![Download for Android](https://img.shields.io/badge/Download-Android%20%26%20TV-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/0xccbox/fetu/releases/latest)&nbsp;
[![Download for Windows](https://img.shields.io/badge/Download-Windows-0078D4?style=for-the-badge&logo=windows11&logoColor=white)](https://github.com/0xccbox/fetu/releases/latest)

[![Release](https://img.shields.io/github/v/release/0xccbox/fetu?label=latest&color=10B981)](https://github.com/0xccbox/fetu/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/0xccbox/fetu/total?color=0F766E)](https://github.com/0xccbox/fetu/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![License](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)

**English** · [Русский](README.ru.md) · [Website](https://0xccbox.github.io/fetu/) · [Support](#support) · [Providers API](PROVIDERS_API.md)

</div>

<br />

## Official sources

- [Fetu repository](https://github.com/0xccbox/fetu) · [Official builds](https://github.com/0xccbox/fetu/releases/latest) · [Project website](https://0xccbox.github.io/fetu/)
- [Terms of Use](TERMS.md) · [Privacy Policy](PRIVACY.md)

If a third-party build presents itself as an official Fetu release, share a link in [Issues](https://github.com/0xccbox/fetu/issues). File checksums and the Android signing fingerprint are listed in the download section below.

## 📥 Download

> **Which file do I need?** &nbsp;Phone, tablet or TV → **Android**. &nbsp;Computer on Windows → **Windows installer**.

<table>
  <tr>
    <td align="center" width="33%" valign="top">
      <h3>📱 Phone & Tablet</h3>
      <b>Android 7.0+</b><br />
      <code>Fetu-v*-android-arm64.apk</code><br /><br />
      Open the file and tap <b>Install</b>.
    </td>
    <td align="center" width="33%" valign="top">
      <h3>📺 Android TV</h3>
      <b>Android TV · Google TV</b><br />
      <code>Fetu-v*-android-arm64.apk</code><br /><br />
      Same file as on a phone. Send the subscription from your phone by QR code.
    </td>
    <td align="center" width="33%" valign="top">
      <h3>💻 Windows</h3>
      <b>Windows 10 / 11 · 64-bit</b><br />
      <code>Fetu-v*-windows-x64-setup.exe</code><br /><br />
      Run the file and follow the wizard. <i>(Recommended)</i>
    </td>
  </tr>
</table>

### How to download from GitHub — 3 steps

| | Step |
|:-:|---|
| **1** | Click **[Latest release](https://github.com/0xccbox/fetu/releases/latest)**. |
| **2** | Scroll down to the **Assets** section (it's at the bottom of the page). |
| **3** | Click the file for your device (see the table above). The download starts. |

<details>
<summary><b>💡 Tips & other ways to install</b></summary>

<br />

- **Android asks about "unknown apps"?** This is normal for apps installed outside Google Play. Allow your browser or file manager to install apps, then open the file again.
- **Windows without installation:** download `Fetu-v*-windows-x64.zip`, **extract the whole archive**, then run `fetu.exe`.
- **Auto-updates on Android:** add the app to **[Obtainium](https://github.com/ImranR98/Obtainium)** (`https://github.com/0xccbox/fetu`) or **[Komi Store](https://github.com/komi-store/komi-store)** (search `0xccbox/fetu`).
- **Check the file is genuine:** every release file has a matching `.sha256` checksum. Android builds are signed with a permanent key — certificate SHA-256:<br />
  `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`

</details>

<br />

## 🚀 Get started in 3 taps

| | |
|:-:|---|
| **1** | **Add your subscription** — paste the link from your VPN provider or scan its QR code. |
| **2** | **Tap a server** — or pick *Smart server selection* and let Fetu choose the best one. |
| **3** | **Done.** The status turns green: *Protected*. |

<br />

## Support

- [Ask a question](https://github.com/0xccbox/fetu/discussions) about installing, connecting or using Fetu.
- [Report an app bug](https://github.com/0xccbox/fetu/issues/new/choose). Include your Fetu version, device and the steps to reproduce it. Keep subscription URLs and access keys out of public posts.

For payments or access to VPN servers, contact your VPN provider.

## 👀 What it looks like

<table>
  <tr>
    <td width="320" valign="top" align="center">
      <img src="assets/screenshots/first-launch.png" width="300" alt="Fetu home screen before adding a subscription" />
    </td>
    <td valign="middle">
      <b>🟢 Status</b><br />
      Protection state, timer, speed and traffic at a glance.<br /><br />
      <b>🔗 Provider buttons</b><br />
      Website, bot and support — one tap away, plus announcements.<br /><br />
      <b>✨ Smart server selection</b><br />
      Picks the best server for your current network.<br /><br />
      <b>🌍 Server list</b><br />
      Tap to connect. Each server shows its protocol (Auto, Hysteria 2, AnyTLS…).
    </td>
  </tr>
</table>

<br />

## ✨ Why Fetu

<table>
  <tr>
    <td width="50%" valign="top">
      <h4>🧘 Calm by design</h4>
      <b>Simple mode</b> hides technical terms. <b>Advanced mode</b> opens full telemetry. Dark & light themes, RU / EN.
    </td>
    <td width="50%" valign="top">
      <h4>⚡ Automatic best server</h4>
      Measures real latency and picks the fastest node and protocol for Wi-Fi or mobile data.
    </td>
  </tr>
  <tr>
    <td valign="top">
      <h4>🔁 Never drops quietly</h4>
      If one channel is blocked, Fetu switches protocol on the fly — without breaking your session.
    </td>
    <td valign="top">
      <h4>🛡️ Real leak protection</h4>
      <b>Kill Switch</b>, WebRTC/STUN blocking and encrypted DNS (DoH / DoT / DoQ). No real IP, no plain lookups.
    </td>
  </tr>
  <tr>
    <td valign="top">
      <h4>🔀 Split tunneling</h4>
      <i>Smart</i>, <i>All traffic</i> or <i>Selected apps only</i>. Local network (printer, router) keeps working.
    </td>
    <td valign="top">
      <h4>📶 Roaming & public Wi-Fi</h4>
      Seamless Wi-Fi ↔ mobile switching. Pauses politely on hotel and café sign-in pages, then protects again.
    </td>
  </tr>
  <tr>
    <td valign="top">
      <h4>🌐 35+ DNS presets</h4>
      AdGuard, Cloudflare, Quad9, Mullvad, NextDNS or your own — with automatic fallback.
    </td>
    <td valign="top">
      <h4>📺 Built for TV too</h4>
      Native Android TV interface and instant, encrypted QR transfer of your subscription.
    </td>
  </tr>
</table>

<br />

## 🧩 Protocols

Powered by **sing-box 1.14.7** and **[shoes](https://github.com/cfal/shoes) 0.3.8**. Fetu accepts any mix of protocols from your provider and falls back automatically.

| Type | Protocols |
|---|---|
| ⚡ **Fast** (UDP) | `Hysteria 2` · `TUIC` · `AmneziaWG` |
| 🥷 **Stealth** (TCP) | `VLESS Reality` (Vision, TLS Fragment; XHTTP is not supported by the sing-box core) · `AnyTLS` · `NaiveProxy` · `ShadowTLS` |
| 🧱 **Classic** | `Shadowsocks` · `VMess` · `WireGuard` |

<details>
<summary>Compatibility notes</summary>

<br />

`AmneziaWG` runs in WireGuard-endpoint compatibility mode. `Mieru` and extended AmneziaWG CPS parameters are already modeled in the subscription / failover contract for future core support and are safely skipped at runtime on `sing-box 1.14.7`.

</details>

<br />

## 🧪 The shoes core (beta)

Fetu ships two network engines. The goal is to keep only [shoes](https://github.com/cfal/shoes) v0.3.8; **sing-box 1.14.7** stays as the safety net until shoes catches up.

- **Windows (installer):** shoes is the default where it can handle the connection. Fetu quietly uses sing-box for a VLESS Reality node, for any routing mode other than "all traffic through VPN", for routing rules, and for AmneziaWG and WireGuard nodes — so with the default "smart" routing sing-box still carries the session.
- **Android:** sing-box is the default. To try shoes: **Settings → For pros → Tunnel core → shoes**, then reconnect. Switch back from the same menu.
- **See for yourself:** Diagnostics shows the engine of the current connection and, when sing-box was used as the fallback, the reason — plus a count of connected sessions per engine. The same numbers are in the copied report; nothing is sent anywhere.
- Limitations of shoes: no per-app blocking, no browser fingerprint emulation or TLS fragmentation, switching nodes may drop some connections on Android; AmneziaWG and WireGuard are unavailable on it. Mieru is not supported by Fetu yet.
- The portable ZIP and the macOS and iOS builds use sing-box only. On Linux sing-box is the default; the shoes path exists but has not been tested live.

If shoes misbehaves, please report it in [Issues](https://github.com/0xccbox/fetu/issues) and attach the diagnostics report — that helps make it stable.

<br />

## 🖥️ Platforms

| Platform | Status |
|---|---|
| 📱 Android 7.0+ · 📺 Android TV | ✅ Released |
| 💻 Windows 10 / 11 (x64) — installer & portable | ✅ Released |
| 🐧 Linux · 🍎 macOS · iOS | 🚧 In development |

<br />

## 🏢 For VPN providers & developers

Fetu works out of the box with standard links (`vless://`, `hysteria2://`, `ss://`, Base64) — and unlocks server-driven features through **[Fetu Subscription JSON v2](PROVIDERS_API.md)**:

- 🆓 **Free client for your service** — your server lists, rules and branding, no app to build or maintain.
- 🎯 **Smart-selection hints** — `smart_selection`, `network_hints`, `health_check_urls` blended with on-device real-delay probes.
- 🔁 **Failover & cascades** — UDP → TCP stealth fallback, live zero-drop reload, backup relays.
- 📦 **Safe rule packs** — binary `.srs` with `ETag` + `SHA-256` checks, mirrors, RAM caps and last-known-good fallback.
- 🏷️ **White-label** — service name, support links, plan, remaining traffic and announcements inside the app.

→ **[Read the Providers API](PROVIDERS_API.md)** · **[Discuss an integration](https://github.com/0xccbox/fetu/discussions)**

<br />

## 🛠️ Build from source

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

📚 **Docs:** [PROVIDERS_API.md](PROVIDERS_API.md) · [SECURITY.md](SECURITY.md)

## Forks and contributions

A fork is your own version of the project. When you distribute it, [GPLv3](LICENSE#L208) requires you to keep copyright and license notices and to mark your changes and their date. If you publish an installer or app package, provide the corresponding source code as described in [GPLv3 section 6](LICENSE#L245). Third-party components have their own terms, including [sing-box](https://github.com/SagerNet/sing-box/blob/v1.14.7/LICENSE) and [shoes](assets/licenses/shoes/LICENSE).

For an independent release, please use your own name and logo and credit its origin with wording such as “based on Fetu”. To share an improvement with all Fetu users, open a [pull request](https://github.com/0xccbox/fetu/pulls).

<br />

<div align="center">

**[⬇️ Download](https://github.com/0xccbox/fetu/releases/latest)** · **[🌐 Website](https://0xccbox.github.io/fetu/)** · **[🐞 Report a bug](https://github.com/0xccbox/fetu/issues/new/choose)**

<sub>Licensed under GPLv3 · see [LICENSE](LICENSE)</sub>

</div>
