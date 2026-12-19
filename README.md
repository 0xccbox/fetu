<div align="center">

<img src="assets/brand/readme-banner.svg" alt="Fetu — calm VPN client for Android, Android TV, Windows, Linux and macOS" width="100%" />

<br />

**Open the app → tap a server → you're protected.**<br />
Free, open-source VPN client for Android, Android TV, Windows, Linux & macOS.

<br />

[![Download for Android](https://img.shields.io/badge/Download-Android%20%26%20TV-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-android-arm64.apk)&nbsp;
[![Download for Windows](https://img.shields.io/badge/Download-Windows-0078D4?style=for-the-badge&logo=windows11&logoColor=white)](https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-windows-x64-setup.exe)

[![Release](https://img.shields.io/github/v/release/0xccbox/fetu?label=latest&color=10B981)](https://github.com/0xccbox/fetu/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/0xccbox/fetu/total?color=0F766E)](https://github.com/0xccbox/fetu/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![License](https://img.shields.io/badge/license-GPLv3-blue)](LICENSE)

**English** · [Русский](README.ru.md) · [Website](https://0xccbox.github.io/fetu/) · [Support](#support) · [Providers API](PROVIDERS_API.md)

</div>

<br />

## 📥 Download

<table width="100%">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-android-arm64.apk"><img src="assets/brand/btn-android-en.svg" width="100%" alt="Download Fetu for Android (APK)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-windows-x64-setup.exe"><img src="assets/brand/btn-windows-en.svg" width="100%" alt="Download Fetu for Windows (installer)" /></a>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-macos-arm64.zip"><img src="assets/brand/btn-macos-en.svg" width="100%" alt="Download Fetu for macOS (Apple Silicon)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-linux-x64.tar.gz"><img src="assets/brand/btn-linux-en.svg" width="100%" alt="Download Fetu for Linux (x64)" /></a>
    </td>
  </tr>
</table>

> **Click a button and the download starts right away.** Android 7.0+ (phone, tablet, Android TV) · Windows 10 / 11 (64-bit) · Linux x64 · macOS 10.15+ (Apple Silicon).

<details>
<summary><b>💡 Tips & other ways to install</b></summary>

<br />

- **Android asks about "unknown apps"?** This is normal for apps installed outside Google Play. Allow your browser or file manager to install apps, then open the file again.
- **Windows without installation:** download the portable ZIP from the [releases page](https://github.com/0xccbox/fetu/releases/latest), **extract the whole archive**, then run `fetu.exe`.
- **Linux — install in two clicks:** on the Releases page pick the file for your system. **Ubuntu / Linux Mint / Debian:** download the `.deb`, double-click it and press “Install” (the password is asked once). **Fedora / RHEL / openSUSE:** download the `.rpm` and open it with a double-click (or run `sudo dnf install ./file.rpm`). **Arch Linux:** run one command in a terminal: `curl -fsSL https://github.com/0xccbox/fetu/releases/latest/download/setup_fetu_repo.sh | sudo bash` — it adds the pacman repository and installs Fetu by name (`sudo pacman -S fetu`); updates then arrive with `sudo pacman -Syu`. You can also install a downloaded file: `sudo pacman -U fetu-…-x86_64.pkg.tar.zst`. **Any other Linux, or not sure which one:** download the universal `.run`, right-click the file → Properties → Permissions → “Allow executing file as program”, then double-click it and enter the password. Everything the VPN needs is bundled inside — no extra downloads. After installation Fetu appears in the menu and on the desktop.
- **Auto-updates on Android:** add the app to **[Obtainium](https://github.com/ImranR98/Obtainium)** (`https://github.com/0xccbox/fetu`) or **[Komi Store](https://github.com/komi-store/komi-store)** (search `0xccbox/fetu`).
- **Check the file is genuine:** every release asset has a matching `.sha256` checksum. Android builds are signed with a permanent key — certificate SHA-256:<br />
  `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`
- **All versions and checksums:** in **[Releases](https://github.com/0xccbox/fetu/releases/latest)**.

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
🐧 Linux x64 (Mint / Ubuntu, GTK 3)<br />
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

### 👀 What users will see

```text
Your subscription page in a browser
   └─ The «Fetu» card — first in the list:
        ├─ «Download Fetu» — installs the app
        └─ «Open in Fetu» — adds the subscription in one tap

The Fetu app after adding the subscription (demo provider shown as an example)
   ├─ Service name — your own, e.g. «My VPN»
   ├─ Your announcement — right under the name
   ├─ Smart server selection — Connected: Server 01
   ├─ Buttons — Website · Bot · Support
   └─ Servers and protocols — from your subscription, e.g. Server 02 · Hysteria 2
```

### ⚡ Three steps — about two minutes

1. **Open your server's SSH console** where Remnawave is installed. It is the same console you used to install the panel (or the one your installer such as eGames showed you).
2. **Paste one command** and press Enter:

   ```bash
   bash <(curl -fsSL \
     https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh)
   ```

3. **Enter the panel administrator login and password** — the same you use to sign in to Remnawave. The script checks everything and configures it. If it asks for a service name, website or bot, support link or announcement — answer or just press Enter to skip.

Running it again is safe: the script does not create duplicates and does not overwrite what you have already configured.

<details>
<summary><b>🤖 What the script does, why it is safe, and how to undo</b></summary>

### 🤖 What the script does for you

- 🔎 **Finds your Remnawave installation** — standard, manual, eGames, with custom container names and ports.
- ⚙️ **Adds Fetu support** — a «Fetu» card on the subscription page (Android, Android TV, Windows) and a rule that gives the app the full server config. Other clients keep working as before.
- 🏷️ **Fills in your branding** — service name, website or Telegram bot, support link, announcement, update interval and logo. Anything already set in the panel stays as is; the rest is asked in simple questions.
- 💾 **Saves a backup** of the previous settings to `/root/fetu-remnawave-backup-<date>.json`.
- ✅ **Verifies the result** — restarts only the subscription page (VPN sessions stay up) and checks HTTPS on your subscription domain.

### 🛡️ Why it is safe

<table width="100%">
  <tr>
    <td width="250" valign="top"><b>📖 Open source</b></td>
    <td valign="top">The script lives in this repo: <a href="tools/remnawave/setup_fetu.sh"><code>tools/remnawave/setup_fetu.sh</code></a>. Read it or show it to a friend/AI before running.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>🎯 Only its own changes</b></td>
    <td valign="top">Adds the «Fetu» card, the rule for the app and your branding. Your servers, nodes, users, other apps and any Fetu card on iOS/macOS/Linux stay untouched.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>🔍 Check beforehand</b></td>
    <td valign="top">Add <code>--dry-run</code> at the end of the command — the script prints the plan and saves nothing.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>↩️ Backup and rollback</b></td>
    <td valign="top">Saves a backup of the previous settings before any changes. The command with <code>--remove</code> deletes the Fetu rule and card; your branding stays.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>⏱️ No downtime</b></td>
    <td valign="top">Only the subscription page restarts — a few seconds. The panel, nodes and active VPN connections are not restarted.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>🔐 Password is not stored</b></td>
    <td valign="top">It is used once to sign in to your own panel on your own server.</td>
  </tr>
</table>

**Undo if you change your mind:**

```bash
bash <(curl -fsSL \
  https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh) --remove
```

</details>

📖 **Full step-by-step guide, including the manual way:** [PROVIDERS_REMNAWAVE.md](PROVIDERS_REMNAWAVE.md) · **Another panel?** 3x-UI, S-UI and Marzban work with Fetu out of the box — see [PROVIDERS_API.md](PROVIDERS_API.md).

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

📚 **Docs:** [Providers API](PROVIDERS_API.md) · [Remnawave](PROVIDERS_REMNAWAVE.md) · [Security](SECURITY.md)

## 🤝 Forks and contributions

A fork is your own version of the project. When you distribute it, [GPLv3](LICENSE#L208) requires you to keep copyright and license notices and to mark your changes and their date. If you publish an installer or app package, provide the corresponding source code as described in [GPLv3 section 6](LICENSE#L245). Third-party components have their own terms, including [sing-box-lx](https://github.com/Leadaxe/sing-box-lx/blob/v1.14.9-lx.56/LICENSE).

For an independent release, please use your own name and logo and credit its origin with wording such as “based on Fetu”. To share an improvement with all Fetu users, open a [pull request](https://github.com/0xccbox/fetu/pulls).

<br />

<div align="center">

**[⬇️ Download](https://github.com/0xccbox/fetu/releases/latest)** · **[🌐 Website](https://0xccbox.github.io/fetu/)** · **[🐞 Report a bug](https://github.com/0xccbox/fetu/issues/new/choose)**

<sub>Licensed under GPLv3 · see [LICENSE](LICENSE) · [Terms of Use](TERMS.md) · [Privacy](PRIVACY.md)</sub>

</div>
