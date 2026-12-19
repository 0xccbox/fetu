<div align="center">

<img src="assets/brand/readme-banner.svg" alt="Fetu — спокойный VPN-клиент для Android, Android TV, Windows, Linux и macOS" width="100%" />

<br />

**Откройте приложение → нажмите на сервер → вы под защитой.**<br />
Бесплатный VPN-клиент с открытым кодом для Android, Android TV, Windows, Linux и macOS.

[![Последний релиз](https://img.shields.io/github/v/release/0xccbox/fetu?style=flat-square&label=%D1%80%D0%B5%D0%BB%D0%B8%D0%B7&color=10B981)](https://github.com/0xccbox/fetu/releases/latest)
[![Загрузки](https://img.shields.io/github/downloads/0xccbox/fetu/total?style=flat-square&label=%D0%B7%D0%B0%D0%B3%D1%80%D1%83%D0%B7%D0%BA%D0%B8&color=0F766E)](https://github.com/0xccbox/fetu/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&style=flat-square&label=CI)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![Лицензия](https://img.shields.io/badge/%D0%BB%D0%B8%D1%86%D0%B5%D0%BD%D0%B7%D0%B8%D1%8F-GPLv3-blue?style=flat-square)](LICENSE)

[English](README.md) · **Русский** · [Сайт](https://0xccbox.github.io/fetu/) · [API провайдеров](PROVIDERS_API.md) · [Поддержка](#поддержка)

</div>

<br />

## 📥 Скачать

<table width="100%">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/latest/download/Fetu-android-arm64.apk"><img src="assets/brand/btn-android-ru.svg" width="100%" alt="Скачать Fetu для Android (APK)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/latest/download/Fetu-windows-x64-setup.exe"><img src="assets/brand/btn-windows-ru.svg" width="100%" alt="Скачать Fetu для Windows (установщик)" /></a>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/latest/download/Fetu-linux-x64.run"><img src="assets/brand/btn-linux-ru.svg" width="100%" alt="Скачать Fetu для Linux (универсальный установщик)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/latest/download/Fetu-macos-arm64.zip"><img src="assets/brand/btn-macos-ru.svg" width="100%" alt="Скачать Fetu для macOS (Apple Silicon)" /></a>
    </td>
  </tr>
</table>

> **Нажмите на кнопку — файл скачается сразу.** Android 7.0+ (телефон, планшет, Android TV) · Windows 10 / 11 (64-bit) · Linux x64 · macOS 10.15+ (Apple Silicon).
>
> **Перед началом:** Fetu — это VPN-клиент, а не VPN-сервис. Понадобится подписка вашего провайдера — её ссылка или QR-код. Своих серверов и оплаты в Fetu нет.

<br />

## ⚡ Установка за минуту

### 📱 Android и Android TV

1. Нажмите **«Скачать для Android»** выше и откройте APK.
2. Если Android спросит, разрешите браузеру или файловому менеджеру установку приложений из этого источника.
3. Откройте Fetu, добавьте ссылку подписки или QR-код провайдера и подключитесь.

<sub>Android 7.0+ · ARM64. Для стабильной защиты в фоне на Xiaomi, Huawei и Samsung разрешите автозапуск и снимите ограничения батареи для Fetu.</sub>

<details>
<summary><b>Автообновления на Android</b></summary>

<br />

Добавьте `https://github.com/0xccbox/fetu` в **[Obtainium](https://github.com/ImranR98/Obtainium)** или найдите `0xccbox/fetu` в **[Komi Store](https://github.com/komi-store/komi-store)**.

</details>

### 🪟 Windows 10 / 11 (x64)

1. Запустите **`Fetu-windows-x64-setup.exe`** выше и следуйте мастеру установки.
2. Откройте Fetu, добавьте подписку и подключитесь.

**Без установки:** скачайте [Fetu-windows-x64.zip](https://github.com/0xccbox/fetu/releases/latest/download/Fetu-windows-x64.zip), **распакуйте архив целиком** и запустите `fetu.exe`. Сам архив не устанавливает службу VPN — для обычной работы используйте установщик.

<sub>Если Windows предупреждает о неизвестном издателе, значит сборка без цифровой подписи. Проверьте загрузку по контрольным суммам ниже.</sub>

### 🐧 Linux (x64)

**Рекомендуем универсальный установщик `.run`.** Внутри всё необходимое, пароль администратора спросится один раз, а после установки Fetu появится в меню и на рабочем столе.

Скачайте **Fetu-linux-x64.run** выше и вставьте обе строки в терминал:

```bash
chmod +x ~/Downloads/Fetu-linux-x64.run
~/Downloads/Fetu-linux-x64.run
```

<sub>Если браузер сохраняет загрузки в другую папку, замените <code>~/Downloads</code> на неё.</sub>

<details>
<summary><b>Ubuntu, Fedora, Arch и другие пакеты Linux</b></summary>

<br />

**Ubuntu / Debian / Linux Mint** — скачайте [`Fetu-linux-x64.deb`](https://github.com/0xccbox/fetu/releases/latest/download/Fetu-linux-x64.deb), затем:

```bash
sudo apt install ~/Downloads/Fetu-linux-x64.deb
```

Или дважды кликните по скачанному файлу и нажмите **«Установить»**.

**Fedora / RHEL** — скачайте [`Fetu-linux-x64.rpm`](https://github.com/0xccbox/fetu/releases/latest/download/Fetu-linux-x64.rpm), затем:

```bash
sudo dnf install ~/Downloads/Fetu-linux-x64.rpm
```

В openSUSE используйте `sudo zypper install ~/Downloads/Fetu-linux-x64.rpm` или откройте файл в графическом установщике пакетов.

**Arch Linux** — одна команда подключит репозиторий Fetu и установит приложение; дальше обновления приходят с `sudo pacman -Syu`:

```bash
curl -fsSL https://github.com/0xccbox/fetu/releases/latest/download/setup_fetu_repo.sh | sudo bash
```

Скрипт подключения открыт: [`setup_fetu_repo.sh`](packaging/linux/arch/setup_fetu_repo.sh).

**Для опытных: архив `.tar.gz`** — для ручной или нестандартной установки скачайте [`Fetu-linux-x64.tar.gz`](https://github.com/0xccbox/fetu/releases/latest/download/Fetu-linux-x64.tar.gz), распакуйте архив и запустите `./install_fetu_linux.sh` в его папке. Заметки об установке — в `INSTALL.txt` внутри архива.

</details>

### 🍎 macOS (Apple Silicon)

Скачайте **Fetu-macos-arm64.zip** выше. Чтобы установить службу VPN, вставьте строки в Терминал:

```bash
cd ~/Downloads
unzip -q -o Fetu-macos-arm64.zip -d fetu-macos
cd fetu-macos/Fetu-*/
sudo ./install_service_macos.sh "$PWD/service" "$USER"
```

Затем откройте распакованную папку в Finder, нажмите правой кнопкой по **Fetu.app** → **«Открыть»** (только при первом запуске), подтвердите, добавьте подписку и подключитесь.

<sub>Сборка без подписи · Apple Silicon (arm64) · macOS 10.15+. Установщик попросит пароль администратора.</sub>

<details>
<summary><b>🔐 Проверка загрузки</b></summary>

<br />

- **SHA-256** каждого файла показан рядом с ним на [странице релизов](https://github.com/0xccbox/fetu/releases/latest). К релизу приложены `SHA256SUMS` и его подпись `.sig`; постоянные имена загрузок — побайтовые копии тех же сборок.
- **Сертификат подписи Android** SHA-256:<br />
  `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`
- **Ядро:** [sing-box-lx](https://github.com/Leadaxe/sing-box-lx) `v1.14.9-lx.56` на всех платформах. Fetu не форкает и не патчит ядро.
- **Лицензия:** GPLv3 — исходный код можно изучать, изменять и распространять на её условиях.

</details>

<br />

## Поддержка

<table width="100%">
  <tr>
    <td width="50%" valign="top">
      <b>💬 Задать вопрос</b><br />
      <a href="https://github.com/0xccbox/fetu/discussions">Обсуждения Fetu</a> — установка, подключение и настройка.
    </td>
    <td width="50%" valign="top">
      <b>🐞 Сообщить об ошибке</b><br />
      <a href="https://github.com/0xccbox/fetu/issues/new/choose">Issues</a> — версия Fetu, устройство и шаги ошибки. Ссылки подписок и ключи не публикуйте.
    </td>
  </tr>
</table>

Оплата и доступ к серверам — к вашему VPN-провайдеру.

<br />

## ✨ Спокойствие в деталях

*От первой ссылки до защищённого соединения — всё на своих местах. На экранах — Solis как пример провайдера; вы подключаете свою подписку.*

<table width="100%">
  <tr>
    <td width="300" valign="top" align="center">
      <img src="assets/screenshots/first-launch-ru.png" width="250" alt="Первый запуск Fetu: добавьте первую подписку по ссылке или QR-коду" />
    </td>
    <td valign="top">
      <img src="assets/brand/showcase-start-header-ru.svg" width="100%" alt="Fetu — Одна ссылка. Ноль хлопот. От ссылки провайдера до Fetu — спокойно и за секунды." />
      <p><b>🔗 Одна ссылка или QR-код</b><br />
      Вставьте URL подписки или перенесите её с телефона одним касанием.</p>
      <p><b>🏷️ Провайдер уже внутри</b><br />
      Название, логотип, сайт, бот и поддержка появляются сами — объявления видны прямо на главном экране.</p>
      <p><b>🧘 Спокойно с первого касания</b><br />
      Защита, маршрутизация и раздельное туннелирование простыми словами. Светлая или тёмная тема, ваш язык.</p>
      <p><b>📺 Комфортно на любом экране</b><br />
      Полноценный интерфейс для Android TV — то же спокойствие на большом экране.</p>
      <img src="assets/brand/showcase-start-footer-ru.svg" width="100%" alt="Вы в одном шаге от спокойствия. Добавьте подписку — дальше всё сделает Fetu." />
    </td>
  </tr>
</table>

<br />

<table width="100%">
  <tr>
    <td valign="top">
      <img src="assets/brand/showcase-main-header-ru.svg" width="100%" alt="Fetu — Всё нужное. Ничего лишнего. Умный выбор, понятные протоколы, тихая защита." />
      <p><b>🎯 Умный выбор сервера</b><br />
      Оценивает реальную задержку и качество канала, а не только ping, и выбирает подходящий сервер для вашей сети.</p>
      <p><b>🌍 Протоколы как на ладони</b><br />
      У каждого сервера виден готовый протокол: Авто, Hysteria 2, AnyTLS… Смена — одним касанием.</p>
      <p><b>🔁 Переключение без обрыва</b><br />
      Если канал перестал работать, Fetu на лету переходит на рабочий и сохраняет соединение.</p>
      <p><b>🛡️ Защита, которую видно</b><br />
      Статус, таймер, скорость и трафик на одном экране — плюс Kill Switch, блокировка WebRTC/STUN и шифрованный DNS (DoH / DoT / DoQ).</p>
      <img src="assets/brand/showcase-main-footer-ru.svg" width="100%" alt="Рады, что вы с нами. Спасибо, что выбрали Fetu. Оставайтесь на связи — об остальном позаботимся мы." />
    </td>
    <td width="300" valign="top" align="center">
      <img src="assets/screenshots/solis-main-ru.png" width="250" alt="Главный экран Fetu с Solis как примером провайдера: умный выбор сервера подключён к Латвии, у серверов доступны Авто, Hysteria 2 и AnyTLS" />
    </td>
  </tr>
</table>

<br />

## 🧩 Протоколы

Ядро — **[sing-box-lx](https://github.com/Leadaxe/sing-box-lx) v1.14.9-lx.56**. Fetu принимает любой набор протоколов от вашего провайдера.

<p align="center">
  <code>VLESS Reality</code>&nbsp; <code>VMess</code>&nbsp; <code>Shadowsocks</code>&nbsp; <code>Hysteria 2</code>&nbsp; <code>TUIC</code>&nbsp; <code>AmneziaWG</code><br />
  <code>AnyTLS</code>&nbsp; <code>NaiveProxy</code>&nbsp; <code>ShadowTLS</code>&nbsp; <code>WireGuard</code>&nbsp; <code>XHTTP</code>&nbsp; <code>Vision</code>&nbsp; <code>TLS Fragment</code>
</p>

<br />

## 🖥️ Платформы

**✅ Уже доступно**<br />
📱 Android 7.0+ · 📺 Android TV (Google TV)<br />
💻 Windows 10 / 11 (x64) — установщик и portable-версия<br />
🐧 Linux x64 (универсальный `.run`, `.deb`, `.rpm`, Arch, `.tar.gz`)<br />
🍎 macOS 10.15+ (Apple Silicon) — сборка без подписи

**🚧 В разработке** — iOS

<br />

## 🏢 Для VPN-сервисов и разработчиков

Fetu сразу работает с подписками готовых панелей (URI-списки, `sing-box` JSON, `Xray` JSON, `Clash/Mihomo` YAML, Base64 — автоматически группируя каналы одного сервера в общую карточку) и раскрывает серверные возможности через контракт **[Fetu Subscription JSON v2](PROVIDERS_API.md)**. Ниже — демо-провайдер «Мой VPN»: так ваш бренд может выглядеть в Fetu. Серверы и протоколы приходят из подписки, а не встроены в приложение:

<p align="center">
  <img src="assets/brand/providers-preview-ru.png" width="100%" alt="Демо-провайдер «Мой VPN» в Fetu: собственное объявление, ссылки Сайт, Бот, Поддержка и примеры серверов с протоколами из подписки" />
</p>

- 🆓 **Бесплатный клиент для вашего сервиса** — свои списки серверов, правила и брендинг, без разработки собственного приложения.
- 🎯 **Подсказки для автоподбора** — `smart_selection`, `network_hints`, `health_check_urls` в сочетании с замерами на устройстве.
- 🔁 **Failover и каскады** — переход с UDP на TCP-стелс, смена узла без обрыва сессии, резервные релеи.
- 📦 **Безопасные пакеты правил** — бинарные `.srs` с проверкой `ETag` + `SHA-256`, зеркала, лимиты памяти и откат на последний рабочий кэш.
- 🏷️ **Белая этикетка** — название сервиса, ссылки поддержки, тариф, остаток трафика и объявления прямо в приложении.

→ **[Открыть API провайдеров](PROVIDERS_API.md)** · **[Remnawave: подключение за 1 команду](PROVIDERS_REMNAWAVE.md)** · **[Обсудить интеграцию](https://github.com/0xccbox/fetu/discussions)**

<br />

## 🚀 Remnawave: подключить Fetu за одну команду

> **Кому:** владельцам панели **Remnawave 3.x** — подойдёт стандартная установка, ручная настройка и автоустановщики вроде eGames: скрипт сам найдёт панель.
>
> **Зачем:** пользователи ставят Fetu в один тап с вашей страницы подписки, а приложение показывает название вашего сервиса, кнопки и объявление. Бесплатно и без разработки приложения.

На сервере с Remnawave выполните:

```bash
bash <(curl -fsSL \
  https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh)
```

Войдите с логином и паролем администратора панели, когда скрипт спросит; необязательные вопросы об оформлении можно пропустить клавишей Enter. Скрипт добавит карточку Fetu и правило для подписки, сохранит резервную копию в `/root/fetu-remnawave-backup-<date>.json` и перезапустит только страницу подписки. Повторный запуск безопасен; `--dry-run` покажет план, `--remove` уберёт карточку и правило Fetu.

📖 **Подробная инструкция, ручная настройка и откат:** [PROVIDERS_REMNAWAVE.md](PROVIDERS_REMNAWAVE.md) · **Другая панель?** 3x-UI, S-UI и Marzban работают с Fetu без настройки — см. [PROVIDERS_API.md](PROVIDERS_API.md).

<br />

## 🛠️ Сборка из исходников

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

📚 **Документация:** [Как помочь проекту](CONTRIBUTING.md) · [API провайдеров](PROVIDERS_API.md) · [Remnawave](PROVIDERS_REMNAWAVE.md) · [Безопасность](SECURITY.md)

## 🤝 Форки и вклад

Форк — это ваша версия проекта. При её распространении [GPLv3](LICENSE#L208) требует сохранять уведомления об авторстве и лицензиях и указывать изменения и их дату. Если публикуете установочный файл или пакет приложения, предоставьте соответствующий исходный код по правилам [раздела 6 GPLv3](LICENSE#L245). У сторонних компонентов есть собственные условия, в том числе у [sing-box-lx](https://github.com/Leadaxe/sing-box-lx/blob/v1.14.9-lx.56/LICENSE).

Для самостоятельного релиза просим выбрать своё название и логотип и обозначить происхождение, например «на основе Fetu». Чтобы улучшением могли пользоваться все, прочитайте [CONTRIBUTING.md](CONTRIBUTING.md) и предложите его в [основной репозиторий](https://github.com/0xccbox/fetu/pulls).

<br />

<div align="center">

**[⬇️ Скачать](https://github.com/0xccbox/fetu/releases/latest)** · **[🌐 Сайт](https://0xccbox.github.io/fetu/)** · **[🐞 Сообщить об ошибке](https://github.com/0xccbox/fetu/issues/new/choose)**

<sub>Лицензия GPLv3 · см. [LICENSE](LICENSE) · [Условия использования](TERMS.md) · [Конфиденциальность](PRIVACY.md)</sub>

</div>
