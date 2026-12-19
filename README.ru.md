<div align="center">

<img src="assets/brand/readme-banner.svg" alt="Fetu — спокойный VPN-клиент для Android, Android TV, Windows, Linux и macOS" width="100%" />

<br />

**Откройте приложение → нажмите на сервер → вы под защитой.**<br />
Бесплатный VPN-клиент с открытым кодом для Android, Android TV, Windows, Linux и macOS.

<br />

[![Скачать для Android](https://img.shields.io/badge/%D0%A1%D0%BA%D0%B0%D1%87%D0%B0%D1%82%D1%8C-Android%20%26%20TV-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-android-arm64.apk)&nbsp;
[![Скачать для Windows](https://img.shields.io/badge/%D0%A1%D0%BA%D0%B0%D1%87%D0%B0%D1%82%D1%8C-Windows-0078D4?style=for-the-badge&logo=windows11&logoColor=white)](https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-windows-x64-setup.exe)

[![Релиз](https://img.shields.io/github/v/release/0xccbox/fetu?label=%D0%BF%D0%BE%D1%81%D0%BB%D0%B5%D0%B4%D0%BD%D1%8F%D1%8F&color=10B981)](https://github.com/0xccbox/fetu/releases/latest)
[![Загрузки](https://img.shields.io/github/downloads/0xccbox/fetu/total?label=%D0%B7%D0%B0%D0%B3%D1%80%D1%83%D0%B7%D0%BA%D0%B8&color=0F766E)](https://github.com/0xccbox/fetu/releases)
[![CI](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![Лицензия](https://img.shields.io/badge/%D0%BB%D0%B8%D1%86%D0%B5%D0%BD%D0%B7%D0%B8%D1%8F-GPLv3-blue)](LICENSE)

[English](README.md) · **Русский** · [Сайт](https://0xccbox.github.io/fetu/) · [Поддержка](#поддержка) · [API провайдеров](PROVIDERS_API.md)

</div>

<br />

## 📥 Скачать

<table width="100%">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-android-arm64.apk"><img src="assets/brand/btn-android-ru.svg" width="100%" alt="Скачать Fetu для Android (APK)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-windows-x64-setup.exe"><img src="assets/brand/btn-windows-ru.svg" width="100%" alt="Скачать Fetu для Windows (установщик)" /></a>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-macos-arm64.zip"><img src="assets/brand/btn-macos-ru.svg" width="100%" alt="Скачать Fetu для macOS (Apple Silicon)" /></a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="https://github.com/0xccbox/fetu/releases/download/v1.6.0/Fetu-v1.6.0-linux-x64.tar.gz"><img src="assets/brand/btn-linux-ru.svg" width="100%" alt="Скачать Fetu для Linux (x64)" /></a>
    </td>
  </tr>
</table>

> **Нажмите на кнопку — файл скачается сразу.** Android 7.0+ (телефон, планшет, Android TV) · Windows 10 / 11 (64-bit) · Linux x64 · macOS 10.15+ (Apple Silicon).

<details>
<summary><b>💡 Полезные советы и способы установки</b></summary>

<br />

- **Android спрашивает про «неизвестные приложения»?** Это нормально для установки не из Google Play. Разрешите браузеру или файловому менеджеру устанавливать приложения и откройте файл ещё раз.
- **Linux — как установить в два клика:** на странице релизов выберите файл для своей системы. **Ubuntu / Linux Mint / Debian:** скачайте `.deb`, дважды кликните по файлу и нажмите «Установить» — пароль спросится один раз. **Fedora / RHEL / openSUSE:** скачайте `.rpm` и откройте его двойным кликом (или `sudo dnf install ./файл.rpm`). **Arch Linux:** выполните в терминале одну команду `curl -fsSL https://github.com/0xccbox/fetu/releases/latest/download/setup_fetu_repo.sh | sudo bash` — она подключит pacman-репозиторий и установит Fetu по названию (`sudo pacman -S fetu`), дальше обновления приходят вместе с `sudo pacman -Syu`. Можно и скачанным файлом: `sudo pacman -U fetu-…-x86_64.pkg.tar.zst`. **Любой другой Linux или не знаете какой:** скачайте универсальный `.run`, нажмите на файл правой кнопкой → «Свойства» → «Права» → включите «Разрешить выполнение файла как программы», затем дважды кликните и введите пароль. Всё, что нужно для VPN, уже внутри файлов — ничего дополнительно скачивать не надо. После установки Fetu появится в меню и на рабочем столе.
- **Windows без установки:** скачайте portable ZIP на [странице релизов](https://github.com/0xccbox/fetu/releases/latest), **распакуйте архив целиком** и запустите `fetu.exe`.
- **Автообновления на Android:** добавьте приложение в **[Obtainium](https://github.com/ImranR98/Obtainium)** (`https://github.com/0xccbox/fetu`) или **[Komi Store](https://github.com/komi-store/komi-store)** (поиск `0xccbox/fetu`).
- **Проверка подлинности:** в каждом релизе рядом с файлами лежит контрольная сумма `.sha256`. Android-сборки подписаны постоянным ключом — SHA-256 сертификата:<br />
  `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`
- **Все версии и контрольные суммы:** в разделе **[релизов](https://github.com/0xccbox/fetu/releases/latest)**.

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
🐧 Linux x64 (Mint / Ubuntu, GTK 3)<br />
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

### 👀 Что увидит пользователь

```text
Страница подписки в браузере
   └─ Карточка «Fetu» — первая в списке:
        ├─ «Скачать Fetu» — установка приложения
        └─ «Открыть в Fetu» — подписка в один тап

Приложение Fetu после добавления подписки (для примера — демо-провайдер)
   ├─ Название сервиса — ваше, например «Мой VPN»
   ├─ Ваше объявление — сразу под названием
   ├─ Умный выбор сервера — «Подключено: Сервер 01»
   ├─ Кнопки — «Сайт» · «Бот» · «Поддержка»
   └─ Серверы и протоколы — из вашей подписки, например Сервер 02 · Hysteria 2
```

### ⚡ Что нужно сделать — 3 шага

1. **Откройте SSH-консоль сервера**, где установлена Remnawave. Это та же консоль, в которой вы ставили панель (или которую показал установщик вроде eGames).
2. **Вставьте команду** и нажмите Enter:

   ```bash
   bash <(curl -fsSL \
     https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh)
   ```

3. **Введите логин и пароль администратора панели** — те же, что для входа в Remnawave. Скрипт всё проверит и настроит. На вопросы про название сервиса, сайт или бота, поддержку и объявление можно ответить или просто нажать Enter, чтобы пропустить.

Повторный запуск безопасен: скрипт не создаёт дубликатов и не перезаписывает то, что вы уже настроили.

<details>
<summary><b>🤖 Что скрипт делает, почему это безопасно и как откатить</b></summary>

### 🤖 Что скрипт сделает сам

- 🔎 **Найдёт вашу установку Remnawave** — стандартную, ручную, eGames, с нестандартными именами контейнеров и портов.
- ⚙️ **Добавит поддержку Fetu** — карточку «Fetu» на странице подписки (Android, Android TV, Windows) и правило, по которому приложение получает полный конфиг серверов. Другие клиенты продолжат работать как раньше.
- 🏷️ **Заполнит оформление** — название, сайт или Telegram-бота, поддержку, объявление, интервал обновления и логотип. Что уже настроено в панели — оставит как есть; остальное спросит простыми вопросами.
- 💾 **Сохранит резервную копию** прежних настроек в `/root/fetu-remnawave-backup-<дата>.json`.
- ✅ **Проверит результат** — перезапустит только страницу подписки (VPN-соединения не прервутся) и проверит HTTPS домена подписки.

### 🛡️ Почему это безопасно

<table width="100%">
  <tr>
    <td width="250" valign="top"><b>📖 Открытый код</b></td>
    <td valign="top">Скрипт лежит в репозитории: <a href="tools/remnawave/setup_fetu.sh"><code>tools/remnawave/setup_fetu.sh</code></a>. Его можно прочитать или показать знакомому/ИИ до запуска.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>🎯 Только своё</b></td>
    <td valign="top">Добавляет карточку «Fetu», правило для приложения и оформление. Ваши серверы, ноды, пользователи, чужие приложения и карточка Fetu на iOS/macOS/Linux не трогаются.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>🔍 Проверить заранее</b></td>
    <td valign="top">Добавьте <code>--dry-run</code> в конец команды — скрипт покажет план и ничего не сохранит.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>↩️ Резервная копия и откат</b></td>
    <td valign="top">Перед изменениями сохраняет копию настроек. Команда с <code>--remove</code> убирает правило и карточку Fetu, оформление при этом остаётся.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>⏱️ Без простоя</b></td>
    <td valign="top">Перезапускается только страница подписки — несколько секунд. Панель, ноды и активные VPN-подключения не перезапускаются.</td>
  </tr>
  <tr>
    <td width="250" valign="top"><b>🔐 Пароль не сохраняется</b></td>
    <td valign="top">Он нужен один раз для входа в вашу панель на вашем сервере.</td>
  </tr>
</table>

**Откатить, если что-то не понравилось:**

```bash
bash <(curl -fsSL \
  https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh) --remove
```

</details>

📖 **Подробная инструкция, включая ручной способ:** [PROVIDERS_REMNAWAVE.md](PROVIDERS_REMNAWAVE.md) · **Другая панель?** 3x-UI, S-UI и Marzban работают с Fetu без настройки — см. [PROVIDERS_API.md](PROVIDERS_API.md).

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

📚 **Документация:** [API провайдеров](PROVIDERS_API.md) · [Remnawave](PROVIDERS_REMNAWAVE.md) · [Безопасность](SECURITY.md)

## 🤝 Форки и вклад

Форк — это ваша версия проекта. При её распространении [GPLv3](LICENSE#L208) требует сохранять уведомления об авторстве и лицензиях и указывать изменения и их дату. Если публикуете установочный файл, предоставьте соответствующий исходный код по правилам [раздела 6 GPLv3](LICENSE#L245). У сторонних компонентов есть собственные условия, в том числе у [sing-box-lx](https://github.com/Leadaxe/sing-box-lx/blob/v1.14.9-lx.56/LICENSE).

Для самостоятельного релиза просим выбрать своё название и логотип и обозначить происхождение, например «на основе Fetu». Чтобы улучшением могли пользоваться все, предложите его в [основной репозиторий](https://github.com/0xccbox/fetu/pulls).

<br />

<div align="center">

**[⬇️ Скачать](https://github.com/0xccbox/fetu/releases/latest)** · **[🌐 Сайт](https://0xccbox.github.io/fetu/)** · **[🐞 Сообщить об ошибке](https://github.com/0xccbox/fetu/issues/new/choose)**

<sub>Лицензия GPLv3 · см. [LICENSE](LICENSE) · [Условия использования](TERMS.md) · [Конфиденциальность](PRIVACY.md)</sub>

</div>
