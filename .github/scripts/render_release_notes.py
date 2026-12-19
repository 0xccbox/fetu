#!/usr/bin/env python3
"""Build the Fetu release page from the exact artifacts being published.

CI verifies every staging checksum before rendering. ``--assets-json`` is a
read-only preview option for re-rendering a release from GitHub's API metadata.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path

CORE_VERSION = "v1.14.9-lx.56"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", required=True)
    parser.add_argument("--assets-dir", type=Path)
    parser.add_argument("--assets-json", type=Path)
    parser.add_argument("--out", type=Path, default=Path("release-notes.md"))
    parser.add_argument("--android-cert-sha", required=True)
    parser.add_argument("--windows-signing-status", required=True)
    parser.add_argument("--aab-run-url", required=True)
    parser.add_argument("--repository", default="0xccbox/fetu")
    return parser.parse_args()


def asset_names(tag: str, version: str) -> dict[str, str]:
    return {
        "apk": f"Fetu-{tag}-android-arm64.apk",
        "win_setup": f"Fetu-{tag}-windows-x64-setup.exe",
        "win_zip": f"Fetu-{tag}-windows-x64.zip",
        "linux_deb": f"Fetu-{tag}-linux-x64.deb",
        "linux_rpm": f"Fetu-{tag}-linux-x64.rpm",
        "linux_arch": f"fetu-{version}-1-x86_64.pkg.tar.zst",
        "linux_db": "fetu.db",
        "linux_db_tgz": "fetu.db.tar.gz",
        "linux_repo": "setup_fetu_repo.sh",
        "linux_run": f"Fetu-{tag}-linux-x64.run",
        "linux_tar": f"Fetu-{tag}-linux-x64.tar.gz",
        "macos_zip": f"Fetu-{tag}-macos-arm64.zip",
    }


def verified_digests(names: dict[str, str], args: argparse.Namespace) -> dict[str, str]:
    if bool(args.assets_dir) == bool(args.assets_json):
        raise SystemExit("Pass exactly one of --assets-dir or --assets-json.")

    if args.assets_json:
        assets = json.loads(args.assets_json.read_text(encoding="utf-8-sig"))["assets"]
        available = {
            asset["name"]: asset["digest"].removeprefix("sha256:")
            for asset in assets
            if asset.get("digest", "").startswith("sha256:")
        }
        missing = [name for name in names.values() if name not in available]
        if missing:
            raise SystemExit("Missing asset digests: " + ", ".join(missing))
        return {name: available[name] for name in names.values()}

    digests: dict[str, str] = {}
    for name in names.values():
        path = args.assets_dir / name
        checksum_file = args.assets_dir / f"{name}.sha256"
        if not path.is_file() or not checksum_file.is_file():
            raise SystemExit(f"Missing release asset or checksum: {name}")
        expected = checksum_file.read_text(encoding="utf-8").split()[0]
        actual = hashlib.sha256(path.read_bytes()).hexdigest()
        if actual != expected:
            raise SystemExit(f"Checksum mismatch for {name}")
        digests[name] = actual
    return digests


def windows_note(tag: str, status: str) -> str:
    if status == "signed":
        return (
            "✅ Цифровая подпись Authenticode проверена для приложения, службы, "
            "установщика и программы удаления."
        )
    if status == "unsigned":
        allowed = os.environ.get("UNSIGNED_WINDOWS_TAGS", "").split()
        if tag not in allowed:
            raise SystemExit(
                f"Unsigned Windows assets are allowed only for: {' '.join(allowed)}."
            )
        return (
            "ℹ️ Сборка без цифровой подписи Authenticode — Windows может "
            "предупредить о неизвестном издателе."
        )
    raise SystemExit(f"Unknown Windows signing status: {status!r}")


def render(tag: str, names: dict[str, str], sha: dict[str, str], args: argparse.Namespace) -> str:
    repo = args.repository
    base = f"https://github.com/{repo}/releases/download/{tag}"
    docs = f"https://github.com/{repo}"
    main = f"https://raw.githubusercontent.com/{repo}/main"
    note = windows_note(tag, args.windows_signing_status)
    version = tag.removeprefix("v")
    android_cert = args.android_cert_sha
    run_url = args.aab_run_url

    return f"""<div align="center">
  <img src="{main}/assets/brand/readme-banner.svg" alt="Fetu — Calm VPN. One tap." width="100%" />
  <br /><br />
  <a href="{docs}/releases/latest"><img src="https://img.shields.io/badge/release-{tag}-10B981?style=flat-square" alt="Release {tag}" /></a>
  <a href="{docs}/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-GPLv3-blue?style=flat-square" alt="License GPLv3" /></a>
</div>

**Fetu** — спокойный VPN-клиент с открытым кодом для ваших подписок. Работает на ядре **sing-box-lx** {CORE_VERSION}: XHTTP, AmneziaWG 2.0/3.x, NaiveProxy, VLESS Reality. Приложение в бета-тесте; своих серверов и оплаты нет — подключите ссылку или QR-код своего провайдера.

## 📥 Скачать

<table width="100%">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="{base}/Fetu-android-arm64.apk"><img src="{main}/assets/brand/btn-android-ru.svg" width="100%" alt="Скачать Fetu для Android (APK)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="{base}/Fetu-windows-x64-setup.exe"><img src="{main}/assets/brand/btn-windows-ru.svg" width="100%" alt="Скачать Fetu для Windows (установщик)" /></a>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="{base}/Fetu-linux-x64.run"><img src="{main}/assets/brand/btn-linux-ru.svg" width="100%" alt="Скачать Fetu для Linux (универсальный установщик)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="{base}/Fetu-macos-arm64.zip"><img src="{main}/assets/brand/btn-macos-ru.svg" width="100%" alt="Скачать Fetu для macOS (Apple Silicon)" /></a>
    </td>
  </tr>
</table>

<p align="center"><sub>Android 7.0+ · Windows 10 / 11 (x64) · Linux x64 · macOS 10.15+ (Apple Silicon)</sub></p>

## ⚡ Установка за минуту

### 📱 Android и Android TV

Скачайте APK кнопкой выше → разрешите установку из браузера или проводника → откройте Fetu → добавьте ссылку подписки или QR-код провайдера.

<sub>Для стабильной работы в фоне на Xiaomi, Huawei и Samsung разрешите автозапуск и снимите ограничения батареи.</sub>

### 🪟 Windows 10 / 11 (x64)

Запустите **`Fetu-windows-x64-setup.exe`** и следуйте мастеру установки. **Portable-версия:** [Fetu-windows-x64.zip]({base}/Fetu-windows-x64.zip) — распакуйте архив целиком и запустите `fetu.exe`; сам архив не устанавливает службу VPN.

{note}

### 🐧 Linux (x64)

**Рекомендуем универсальный установщик `.run`.** Скачайте **Fetu-linux-x64.run** кнопкой выше и вставьте в терминал:

```bash
chmod +x ~/Downloads/Fetu-linux-x64.run
~/Downloads/Fetu-linux-x64.run
```

Пароль администратора спросится один раз. После установки Fetu появится в меню и на рабочем столе; всё необходимое уже внутри файла.

<details>
<summary><b>🐧 Другие пакеты Linux: .deb, .rpm, Arch и .tar.gz</b></summary>

<br />

**Ubuntu / Debian / Linux Mint** — [`Fetu-linux-x64.deb`]({base}/Fetu-linux-x64.deb):

```bash
sudo apt install ~/Downloads/Fetu-linux-x64.deb
```

**Fedora / RHEL** — [`Fetu-linux-x64.rpm`]({base}/Fetu-linux-x64.rpm):

```bash
sudo dnf install ~/Downloads/Fetu-linux-x64.rpm
```

В openSUSE: `sudo zypper install ~/Downloads/Fetu-linux-x64.rpm` или откройте файл в графическом установщике пакетов.

**Arch Linux** — одна команда подключит репозиторий Fetu и установит приложение; обновления потом приходят с `sudo pacman -Syu`:

```bash
curl -fsSL {base}/setup_fetu_repo.sh | sudo bash
```

**Для опытных: `.tar.gz`** — [`Fetu-linux-x64.tar.gz`]({base}/Fetu-linux-x64.tar.gz): распакуйте архив и запустите `./install_fetu_linux.sh` в его папке. Заметки — в `INSTALL.txt` внутри архива.

</details>

### 🍎 macOS (Apple Silicon)

Скачайте ZIP кнопкой выше и вставьте строки в Терминал:

```bash
cd ~/Downloads
unzip -q -o Fetu-macos-arm64.zip -d fetu-macos
cd fetu-macos/Fetu-*/
sudo ./install_service_macos.sh "$PWD/service" "$USER"
```

Затем откройте распакованную папку в Finder → правой кнопкой по **Fetu.app** → **«Открыть»** (только при первом запуске; сборка без подписи). Подтвердите, добавьте подписку и подключитесь.

<sub>Сборка без подписи · Apple Silicon (arm64) · macOS 10.15+. Установщик попросит пароль администратора.</sub>

<details>
<summary><b>🔐 Контрольные суммы и технические детали</b></summary>

<br />

| Файл | Архитектура | SHA-256 |
|------|-------------|---------|
| `{names['apk']}` | `arm64-v8a` (obfuscated, 16 KB aligned) | `{sha[names['apk']]}` |
| `{names['win_setup']}` | `windows-amd64` (Inno Setup installer) | `{sha[names['win_setup']]}` |
| `{names['win_zip']}` | `windows-amd64` (portable bundle) | `{sha[names['win_zip']]}` |
| `{names['linux_deb']}` | `linux-amd64` (Ubuntu/Debian/Mint package) | `{sha[names['linux_deb']]}` |
| `{names['linux_rpm']}` | `linux-amd64` (Fedora/RHEL/openSUSE package) | `{sha[names['linux_rpm']]}` |
| `{names['linux_arch']}` | `linux-amd64` (Arch Linux package) | `{sha[names['linux_arch']]}` |
| `{names['linux_repo']}` | `arch-linux` (pacman repository bootstrap) | `{sha[names['linux_repo']]}` |
| `{names['linux_run']}` | `linux-amd64` (universal installer, bundled GTK) | `{sha[names['linux_run']]}` |
| `{names['linux_tar']}` | `linux-amd64` (Flutter bundle + service) | `{sha[names['linux_tar']]}` |
| `{names['macos_zip']}` | `macos-arm64` (Fetu.app + service, unsigned) | `{sha[names['macos_zip']]}` |

- **Контрольные суммы:** `SHA256SUMS` и подпись `SHA256SUMS.sig` приложены к релизу; SHA-256 каждого файла также показан в списке Assets ниже. Постоянные имена загрузок — побайтовые копии тех же сборок.
- **Ядро:** `sing-box-lx {CORE_VERSION}` на всех платформах. Android: `libbox.aar` (NaiveProxy/Cronet, XHTTP, AmneziaWG); Windows: `libcronet.dll`.
- **Подпись Android:** APK и AAB подписаны одним ключом. SHA-256 сертификата — `{android_cert}`.
- **AAB для Google Play:** артефакт `google-play-aab` доступен на [странице сборки]({run_url}).

</details>
"""


def main() -> None:
    args = parse_args()
    tag = args.tag.strip()
    if not tag.startswith("v") or any(ch.isspace() or ch in "/\\\"" for ch in tag):
        raise SystemExit(f"Unexpected tag: {tag!r}")
    names = asset_names(tag, tag.removeprefix("v"))
    sha = verified_digests(names, args)
    args.out.write_text(render(tag, names, sha, args), encoding="utf-8", newline="\n")
    print(f"Wrote {args.out} for {tag} ({len(sha)} artifacts)")


if __name__ == "__main__":
    main()
