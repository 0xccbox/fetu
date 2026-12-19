<div align="center">

<img src="assets/brand/readme-banner.svg" alt="Fetu — calm VPN client for Android, Android TV, Windows, Linux and macOS" width="100%" />

<br />

**Open the app → tap a server → you're protected.**<br />
Free, open-source VPN client for Android, Android TV, Windows, Linux & macOS.

[![Latest release](https://img.shields.io/github/v/release/0xccbox/fetu?style=flat-square&label=release&color=10B981)](https://github.com/0xccbox/fetu/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/0xccbox/fetu/total?style=flat-square&color=0F766E)](https://github.com/0xccbox/fetu/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&style=flat-square&label=CI)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![License](https://img.shields.io/badge/license-GPLv3-blue?style=flat-square)](LICENSE)

**English** · [Русский](README.ru.md) · [Website](https://0xccbox.github.io/fetu/) · [Providers API](PROVIDERS_API.md) · [Support](#support)

</div>

<br />

## 📥 Download

<table width="100%">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/latest/download/Fetu-android-arm64.apk"><img src="assets/brand/btn-android-en.svg" width="100%" alt="Download Fetu for Android (APK)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/latest/download/Fetu-windows-x64-setup.exe"><img src="assets/brand/btn-windows-en.svg" width="100%" alt="Download Fetu for Windows (installer)" /></a>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/latest/download/Fetu-linux-x64.run"><img src="assets/brand/btn-linux-en.svg" width="100%" alt="Download Fetu for Linux (universal installer)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/latest/download/Fetu-macos-arm64.zip"><img src="assets/brand/btn-macos-en.svg" width="100%" alt="Download Fetu for macOS (Apple Silicon)" /></a>
    </td>
  </tr>
</table>

> **One click starts the download.** Android 7.0+ (phone, tablet, Android TV) · Windows 10 / 11 (64-bit) · Linux x64 · macOS 10.15+ (Apple Silicon).
>
> **Before you start:** Fetu is a VPN client, not a VPN service. You need a subscription from your provider — its link or QR code. Fetu includes no servers and takes no payments.

<br />

## ⚡ Install in a minute

### 📱 Android & Android TV

1. Tap **Download for Android** above and open the APK.
2. If Android asks, allow your browser or file manager to install apps from this source.
3. Open Fetu, add your provider's subscription link or QR code, and connect.

<sub>Android 7.0+ · ARM64. On Xiaomi, Huawei and Samsung, allow autostart and unrestricted battery use for reliable background protection.</sub>

<details>
<summary><b>Automatic updates on Android</b></summary>

<br />

Add `https://github.com/0xccbox/fetu` in **[Obtainium](https://github.com/ImranR98/Obtainium)** or search for `0xccbox/fetu` in **[Komi Store](https://github.com/komi-store/komi-store)**.

</details>

### 🪟 Windows 10 / 11 (x64)

1. Run **`Fetu-windows-x64-setup.exe`** above and follow the setup wizard.
2. Open Fetu, add your subscription, and connect.

**Portable version:** download [Fetu-windows-x64.zip](https://github.com/0xccbox/fetu/releases/latest/download/Fetu-windows-x64.zip), extract the **whole** archive, then run `fetu.exe`. The portable archive does not install the VPN service by itself — use the installer for normal setup.

<sub>If Windows warns about an unknown publisher, the build is unsigned. Verify your download with the checksums below.</sub>

### 🐧 Linux (x64)

**Recommended: the universal `.run` installer.** It includes everything Fetu needs, asks for administrator rights once and adds the app to your menu and desktop.

Download **Fetu-linux-x64.run** above, then paste both lines into a terminal:

```bash
chmod +x ~/Downloads/Fetu-linux-x64.run
~/Downloads/Fetu-linux-x64.run
```

<sub>If your browser saves downloads elsewhere, replace <code>~/Downloads</code> with that folder.</sub>

<details>
<summary><b>Ubuntu, Fedora, Arch and other Linux packages</b></summary>

<br />

**Ubuntu / Debian / Linux Mint** — download [`Fetu-linux-x64.deb`](https://github.com/0xccbox/fetu/releases/latest/download/Fetu-linux-x64.deb), then:

```bash
sudo apt install ~/Downloads/Fetu-linux-x64.deb
```

Or double-click the downloaded file and choose **Install**.

**Fedora / RHEL** — download [`Fetu-linux-x64.rpm`](https://github.com/0xccbox/fetu/releases/latest/download/Fetu-linux-x64.rpm), then:

```bash
sudo dnf install ~/Downloads/Fetu-linux-x64.rpm
```

On openSUSE use `sudo zypper install ~/Downloads/Fetu-linux-x64.rpm` or open the file in the graphical package installer.

**Arch Linux** — one command adds the Fetu repository and installs the app; future updates arrive with `sudo pacman -Syu`:

```bash
curl -fsSL https://github.com/0xccbox/fetu/releases/latest/download/setup_fetu_repo.sh | sudo bash
```

The bootstrap script is open source: [`setup_fetu_repo.sh`](packaging/linux/arch/setup_fetu_repo.sh).

**Advanced: `.tar.gz` bundle** — for manual or custom installs, download [`Fetu-linux-x64.tar.gz`](https://github.com/0xccbox/fetu/releases/latest/download/Fetu-linux-x64.tar.gz), extract the archive, then run `./install_fetu_linux.sh` inside its folder. Manual notes are in `INSTALL.txt` inside the archive.

</details>

### 🍎 macOS (Apple Silicon)

Download **Fetu-macos-arm64.zip** above. To install the VPN service, paste these lines into Terminal:

```bash
cd ~/Downloads
unzip -q -o Fetu-macos-arm64.zip -d fetu-macos
cd fetu-macos/Fetu-*/
sudo ./install_service_macos.sh "$PWD/service" "$USER"
```

Then open the extracted folder in Finder, right-click **Fetu.app** → **Open** (first launch only), confirm, add your subscription and connect.

<sub>Unsigned build · Apple Silicon (arm64) · macOS 10.15+. The installer asks for your administrator password.</sub>

<details>
<summary><b>🔐 Verify your download</b></summary>

<br />

- The **SHA-256** of every asset is shown next to it on the [Releases page](https://github.com/0xccbox/fetu/releases/latest). `SHA256SUMS` and its `.sig` signature are attached to each release; stable download names are byte-identical copies of the same build.
- **Android signing certificate** SHA-256:<br />
  `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`
- **Core:** [sing-box-lx](https://github.com/Leadaxe/sing-box-lx) `v1.14.9-lx.56` on every platform. Fetu does not fork or patch the core.
- **License:** GPLv3 — you can inspect, modify and redistribute the source under its terms.

</details>

<br />

## Support

<table width="100%">
  <tr>
    <td width="50%" valign="top">
      <b>💬 Ask a question</b><br />
      <a href="https://github.com/0xccbox/fetu/discussions">Fetu Discussions</a> — installing, connecting and settings.
    </td>
    <td width="50%" valign="top">
      <b>🐞 Report a bug</b><br />
      <a href="https://github.com/0xccbox/fetu/issues/new/choose">Issues</a> — Fetu version, device and steps. Keep subscription URLs and keys private.
    </td>
  </tr>
</table>

For payments or access to VPN servers, contact your VPN provider.

<br />

## ✨ Calm by design

*From the first link to a live connection — everything in its place. Solis is shown as an example provider; you connect your own subscription.*

<table width="100%">
  <tr>
    <td width="300" valign="top" align="center">
      <img src="assets/screenshots/first-launch-en.png" width="250" alt="Fetu first launch: add your first subscription by URL or QR code" />
    </td>
    <td valign="top">
      <img src="assets/brand/showcase-start-header-en.svg" width="100%" alt="Fetu — One link. Zero fuss. From your provider to Fetu — calm in seconds." />
      <p><b>🔗 One link or a QR code</b><br />
      Paste your subscription URL or bring it from your phone in a tap.</p>
      <p><b>🏷️ Your provider, already built in</b><br />
      Name, logo, website, bot and support appear automatically — announcements live right on the home screen.</p>
      <p><b>🧘 Calm from the first tap</b><br />
      Protection, routing and split tunneling in plain language. Light or dark, in your language.</p>
      <p><b>📺 At home on every screen</b><br />
      The same calm experience on Android TV.</p>
      <img src="assets/brand/showcase-start-footer-en.svg" width="100%" alt="You're one step from calm. Add your subscription — Fetu takes it from here." />
    </td>
  </tr>
</table>

<br />

<table width="100%">
  <tr>
    <td valign="top">
      <img src="assets/brand/showcase-main-header-en.svg" width="100%" alt="Fetu — Everything you need. Nothing extra. Smart choices, clear protocols, quiet protection." />
      <p><b>🎯 Smart server selection</b><br />
      Reads real latency and channel quality — not just ping — and picks the right server for your network.</p>
      <p><b>🌍 Protocols at a glance</b><br />
      Each server shows its ready protocol: Auto, Hysteria 2, AnyTLS… Switch in one tap.</p>
      <p><b>🔁 Switch without dropping</b><br />
      If a channel fails, Fetu moves to a working one on the fly and keeps your session alive.</p>
      <p><b>🛡️ Protection you can see</b><br />
      Status, timer, speed and traffic at a glance — plus Kill Switch, WebRTC/STUN blocking and encrypted DNS (DoH / DoT / DoQ).</p>
      <img src="assets/brand/showcase-main-footer-en.svg" width="100%" alt="Glad you're here. Thank you for choosing Fetu. Stay connected — we'll keep it calm." />
    </td>
    <td width="300" valign="top" align="center">
      <img src="assets/screenshots/solis-main-en.png" width="250" alt="Fetu home screen with Solis as an example provider: Smart server selection connected to Latvia, with Latvia Auto, Netherlands Hysteria 2 and USA AnyTLS" />
    </td>
  </tr>
</table>

<br />

## 🧩 Protocols

Core — **[sing-box-lx](https://github.com/Leadaxe/sing-box-lx) v1.14.9-lx.56**. Fetu accepts any mix of protocols from your provider.

<p align="center">
  <code>VLESS Reality</code>&nbsp; <code>VMess</code>&nbsp; <code>Shadowsocks</code>&nbsp; <code>Hysteria 2</code>&nbsp; <code>TUIC</code>&nbsp; <code>AmneziaWG</code><br />
  <code>AnyTLS</code>&nbsp; <code>NaiveProxy</code>&nbsp; <code>ShadowTLS</code>&nbsp; <code>WireGuard</code>&nbsp; <code>XHTTP</code>&nbsp; <code>Vision</code>&nbsp; <code>TLS Fragment</code>
</p>

<br />

## 🖥️ Platforms

**✅ Available now**<br />
📱 Android 7.0+ · 📺 Android TV (Google TV)<br />
💻 Windows 10 / 11 (x64) — installer and portable version<br />
🐧 Linux x64 (universal `.run`, `.deb`, `.rpm`, Arch, `.tar.gz`)<br />
🍎 macOS 10.15+ (Apple Silicon) — unsigned build

**🚧 In development** — iOS

<br />

## 🏢 For VPN providers & developers

Fetu works out of the box with panel subscriptions (URI lists, `sing-box` JSON, `Xray` JSON, `Clash/Mihomo` YAML, Base64 — automatically grouping a server's channels under one row) and unlocks server-driven features through **[Fetu Subscription JSON v2](PROVIDERS_API.md)**. Below is a demo provider, My VPN, showing how your brand can look in Fetu. The servers and protocols come from the subscription, not from the app:

<p align="center">
  <img src="assets/brand/providers-preview-en.png" width="100%" alt="Demo provider My VPN branded in Fetu: its own announcement, Website, Bot and Support links, and example servers with protocols supplied by the subscription" />
</p>

- 🆓 **Free client for your service** — your server lists, rules and branding, no app to build or maintain.
- 🎯 **Smart-selection hints** — `smart_selection`, `network_hints`, `health_check_urls` blended with on-device real-delay probes.
- 🔁 **Failover & cascades** — UDP → TCP stealth fallback, live zero-drop reload, backup relays.
- 📦 **Safe rule packs** — binary `.srs` with `ETag` + `SHA-256` checks, mirrors, RAM caps and last-known-good fallback.
- 🏷️ **White-label** — service name, support links, plan, remaining traffic and announcements inside the app.

→ **[Read the Providers API](PROVIDERS_API.md)** · **[Remnawave: one-command setup](PROVIDERS_REMNAWAVE.md)** · **[Discuss an integration](https://github.com/0xccbox/fetu/discussions)**

<br />

## 🚀 Remnawave: connect Fetu with one command

> **Who it is for:** owners of a **Remnawave 3.x** panel — standard installs, manual setups and auto-installers like eGames are all supported: the script finds the panel itself.
>
> **Why:** users install Fetu in one tap from your subscription page, while the app shows your service name, buttons and announcement. Free, with no app to build.

On your Remnawave server, run:

```bash
bash <(curl -fsSL \
  https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh)
```

Sign in with your panel administrator credentials when asked; press Enter to skip optional branding questions. The script adds the Fetu card and subscription rule, saves a backup in `/root/fetu-remnawave-backup-<date>.json`, and restarts only the subscription page. Re-running is safe; add `--dry-run` to preview or `--remove` to remove the Fetu card and rule.

📖 **Full step-by-step guide, manual setup and rollback:** [PROVIDERS_REMNAWAVE.md](PROVIDERS_REMNAWAVE.md) · **Another panel?** 3x-UI, S-UI and Marzban work with Fetu out of the box — see [PROVIDERS_API.md](PROVIDERS_API.md).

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

📚 **Docs:** [Contributing](CONTRIBUTING.md) · [Providers API](PROVIDERS_API.md) · [Remnawave](PROVIDERS_REMNAWAVE.md) · [Security](SECURITY.md)

## 🤝 Forks and contributions

A fork is your own version of the project. When you distribute it, [GPLv3](LICENSE#L208) requires you to keep copyright and license notices and to mark your changes and their date. If you publish an installer or app package, provide the corresponding source code as described in [GPLv3 section 6](LICENSE#L245). Third-party components have their own terms, including [sing-box-lx](https://github.com/Leadaxe/sing-box-lx/blob/v1.14.9-lx.56/LICENSE).

For an independent release, please use your own name and logo and credit its origin with wording such as “based on Fetu”. To share an improvement with all Fetu users, read [CONTRIBUTING.md](CONTRIBUTING.md) and open a [pull request](https://github.com/0xccbox/fetu/pulls).

<br />

<div align="center">

**[⬇️ Download](https://github.com/0xccbox/fetu/releases/latest)** · **[🌐 Website](https://0xccbox.github.io/fetu/)** · **[🐞 Report a bug](https://github.com/0xccbox/fetu/issues/new/choose)**

<sub>Licensed under GPLv3 · see [LICENSE](LICENSE) · [Terms of Use](TERMS.md) · [Privacy](PRIVACY.md)</sub>

</div>
