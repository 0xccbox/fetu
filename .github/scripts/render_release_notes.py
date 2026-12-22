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

CORE_VERSION = "v1.14.10-lx.57"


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
        "apk_tv": f"Fetu-{tag}-android-tv.apk",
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
    android_cert = args.android_cert_sha
    run_url = args.aab_run_url

    return f"""<div align="center">
  <img src="{main}/assets/brand/readme-banner.svg" alt="Fetu — Calm VPN. One tap." width="100%" />
  <br /><br />
  <a href="{docs}/releases/latest"><img src="https://img.shields.io/badge/release-{tag}-10B981?style=flat-square" alt="Release {tag}" /></a>
  <a href="{docs}/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-GPLv3-blue?style=flat-square" alt="License GPLv3" /></a>
</div>

**Fetu** — спокойный VPN-клиент с открытым кодом для ваших подписок. Работает на ядре **sing-box-lx** {CORE_VERSION}: XHTTP, AmneziaWG 2.0/3.x, NaiveProxy, VLESS Reality. Приложение в бета-тесте; своих серверов и оплаты нет — подключите подписку своего провайдера.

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

<p align="center"><sub>📺 Android TV и 32-битные ARM-устройства: <a href="{base}/Fetu-android-tv.apk">универсальный APK (ARM64 + ARM32)</a></sub></p>

<p align="center"><sub>Android 7.0+ · Windows 10 / 11 (x64) · Linux x64 · macOS (Apple Silicon)</sub></p>

## 🧭 Установка

Нажмите на название своей платформы — откроется короткая инструкция.

<details>
<summary><b>📱 Android — телефон или планшет</b></summary>

<br />

**1. Скачайте APK.** Нажмите **«Скачать для Android»** выше. Файл `Fetu-android-arm64.apk` сохранится в папке «Загрузки».

**2. Откройте файл.** Если Android запретит установку, нажмите **«Настройки»** → разрешите установку из этого источника → вернитесь и нажмите **«Установить»**.

**3. Откройте Fetu** и разрешите подключение VPN, когда система спросит.

**4. Добавьте подписку.** Вставьте ссылку от провайдера или отсканируйте его QR-код и подключитесь.

<sub>Android 7.0+, ARM64. Для 32-битных ARM-устройств (старые телефоны и Android TV) есть универсальный `Fetu-android-tv.apk` с ARM64 и ARM32. Если APK скачан на компьютере, сначала перешлите файл на телефон. Для стабильной работы в фоне на Xiaomi, Huawei и Samsung разрешите автозапуск и снимите ограничения батареи.</sub>

<sub>Автообновления: добавьте `https://github.com/0xccbox/fetu` в Obtainium или найдите `0xccbox/fetu` в Komi Store.</sub>

</details>

<details>
<summary><b>📺 Android TV / Google TV</b></summary>

<br />

**1. Установите Downloader.** На телевизоре откройте Google Play Store, найдите **Downloader by AFTVnews** и установите его.

**2. Введите адрес в Downloader:**

```text
https://0xccbox.github.io/fetu/tv/
```

Нажмите **Go** (на пульте — OK/Enter). Начнётся загрузка универсального APK `Fetu-android-tv.apk` — он подходит для 32- и 64-битных ARM-телевизоров.

**3. Разрешите установку.** Когда Downloader предложит открыть настройки, включите для него **«Установить неизвестные приложения»** (в старых версиях — **«Неизвестные источники»**).

<sub>Если такого пункта нет: откройте **Настройки → Система → О телевизоре**, прокрутите вниз и 7 раз нажмите на **«Сборка Android TV OS»** (Android TV OS build). Затем вернитесь в Downloader.</sub>

**4. Установите Fetu.** Нажмите **«Установить»**. Если окно установки не появилось, откройте в Downloader вкладку **Files** и выберите скачанный APK.

**5. Добавьте подписку.** На телевизоре нажмите **«Принять с телефона по QR»**. На телефоне откройте Fetu → **«Сканировать QR-код»** → выберите подписку и нажмите **«Отправить на ТВ»**. Телефон и телевизор должны быть в одной сети Wi‑Fi. Ссылку также можно вставить на телевизоре вручную.

<sub>Если Fetu ещё не установлен на телефон, сначала выполните шаги для Android выше. Страница `/tv/` сама отдаёт универсальный APK `Fetu-android-tv.apk` с ARM64 и ARM32 — угадывать архитектуру телевизора не нужно.</sub>

</details>

<details>
<summary><b>🪟 Windows 10 / 11 (64-bit)</b></summary>

<br />

**1. Скачайте установщик.** Нажмите **«Скачать для Windows»** выше. Файл `Fetu-windows-x64-setup.exe` сохранится в папке «Загрузки».

**2. Запустите установщик** двойным кликом. Если появится предупреждение Windows, нажмите **«Подробнее» → «Выполнить в любом случае»**. Подтвердите запрос администратора.

{note}

**3. Следуйте мастеру установки.** После завершения Fetu появится на рабочем столе и в меню «Пуск».

**4. Откройте Fetu**, добавьте подписку (ссылка или QR-код провайдера) и подключитесь.

**Без установки:** скачайте [Fetu-windows-x64.zip]({base}/Fetu-windows-x64.zip), распакуйте архив целиком и запустите `fetu.exe`. Portable-версия не устанавливает службу VPN — для обычной работы используйте установщик.

</details>

<details>
<summary><b>🐧 Linux (x64) — выберите свой дистрибутив</b></summary>

<br />

**Самый простой способ — универсальный `.run`.** Подходит для любого современного x64-дистрибутива, всё необходимое уже внутри. Команды ниже рассчитаны на стандартную папку загрузок `~/Downloads`.

**1. Скачайте файл.** Нажмите **«Скачать для Linux»** выше — сохранится `Fetu-linux-x64.run`.

**2. Откройте терминал** (обычно Ctrl+Alt+T) и вставьте команды:

```bash
chmod +x ~/Downloads/Fetu-linux-x64.run
~/Downloads/Fetu-linux-x64.run
```

**3. Введите пароль администратора.** При вводе он не отображается — это нормально. Установщик сам добавит Fetu в меню и на рабочий стол.

**4. Откройте Fetu**, добавьте подписку и подключитесь.

<sub>Если браузер сохранил файл в другую папку, замените <code>~/Downloads</code> на неё.</sub>

**Или установите готовый пакет для своей системы.** Скачайте файл по ссылке и выполните одну команду:

**Ubuntu / Debian / Linux Mint** · [`Fetu-linux-x64.deb`]({base}/Fetu-linux-x64.deb)

```bash
sudo apt install ~/Downloads/Fetu-linux-x64.deb
```

**Fedora / RHEL** · [`Fetu-linux-x64.rpm`]({base}/Fetu-linux-x64.rpm)

```bash
sudo dnf install ~/Downloads/Fetu-linux-x64.rpm
```

**openSUSE** · [`Fetu-linux-x64.rpm`]({base}/Fetu-linux-x64.rpm)

```bash
sudo zypper install ~/Downloads/Fetu-linux-x64.rpm
```

**Arch Linux** · скачивать пакет не нужно. Одна команда подключит репозиторий Fetu и установит приложение:

```bash
curl -fsSL {base}/setup_fetu_repo.sh | sudo bash
```

Обновления потом приходят с `sudo pacman -Syu`.

**Для ручной установки:** [`Fetu-linux-x64.tar.gz`]({base}/Fetu-linux-x64.tar.gz) → распакуйте архив → запустите `./install_fetu_linux.sh` в его папке. Подсказки лежат в `INSTALL.txt` внутри архива.

</details>

<details>
<summary><b>🍎 macOS (Apple Silicon)</b></summary>

<br />

**1. Скачайте ZIP.** Нажмите **«Скачать для macOS»** выше. Обычно Finder распаковывает архив сам; если нет — дважды кликните по `Fetu-macos-arm64.zip` в папке «Загрузки».

**2. Откройте «Терминал»** (Программы → Утилиты → Терминал) и вставьте:

```bash
cd ~/Downloads/Fetu-{tag}-macos-arm64
sudo ./install_service_macos.sh "$PWD/service" "$USER"
```

**3. Введите пароль администратора.** При вводе он не отображается — это нормально. Служба VPN установится и запустится сама.

**4. Запустите Fetu.** В Finder откройте папку `Fetu-{tag}-macos-arm64` → нажмите правой кнопкой по **Fetu.app** → **«Открыть»** → **«Открыть»**. Это нужно только при первом запуске, потому что сборка без цифровой подписи.

**5. Добавьте подписку** (ссылка или QR-код провайдера) и подключитесь.

<sub>Только Mac на Apple Silicon (arm64), macOS 10.15+. Если папка загрузок другая, замените <code>~/Downloads</code> на неё.</sub>

</details>

<details>
<summary><b>🔐 Контрольные суммы и технические детали</b></summary>

<br />

| Файл | Архитектура | SHA-256 |
|------|-------------|---------|
| `{names['apk']}` | `arm64-v8a` (obfuscated, 16 KB aligned) | `{sha[names['apk']]}` |
| `{names['apk_tv']}` | `arm64-v8a + armeabi-v7a` (Android TV, 16 KB aligned) | `{sha[names['apk_tv']]}` |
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
