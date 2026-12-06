<div align="center">

<img src="assets/brand/fetu-icon.png" width="96" height="96" alt="Логотип Fetu VPN" />

# Fetu VPN

**Удобный адаптивный `sing-box` 1.14+ VPN-клиент для Android, Android TV и Windows с чистым, спокойным интерфейсом**

`AnyTLS`, `Hysteria 2`, `VLESS Reality`, `NaiveProxy`, `TUIC`, `Shadowsocks`, `WireGuard/AmneziaWG`, `ShadowTLS`, `VMess` · Настоящий Kill Switch · Каталог из 35+ DNS · Captive Portal · Zero-Drop failover

**[English](README.md)** · **Русский**

[![Latest Release](https://img.shields.io/github/v/release/0xccbox/fetu?label=Скачать&color=10B981&style=for-the-badge)](https://github.com/0xccbox/fetu/releases/latest)
[![Quality Check](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI&style=for-the-badge)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![GitHub Downloads](https://img.shields.io/github/downloads/0xccbox/fetu/total?color=0F766E&style=for-the-badge)](https://github.com/0xccbox/fetu/releases)

[Скачать](#скачать) · [Сайт проекта](https://0xccbox.github.io/fetu/) · [Возможности](#возможности) · [Магазины GitHub](#установка-и-автообновление-через-клиенты-github) · [Архитектура](#архитектура-и-сборка) · [API провайдеров](PROVIDERS_API.md)

</div>

---

## Скачать

Официальные сборки и контрольные суммы `.sha256` публикуются на странице **[GitHub Releases](https://github.com/0xccbox/fetu/releases/latest)** и на **[сайте проекта](https://0xccbox.github.io/fetu/)**.

| Платформа | Файл в релизе | Кому подходит и как установить |
|-----------|---------------|--------------------------------|
| **Android и Android TV** | `Fetu-v*-android-arm64.apk` | Android 7.0+ (`arm64-v8a`), смартфоны, планшеты и Android TV (Leanback). Скачайте `.apk` и откройте для установки. |
| **Windows (установщик)** | `Fetu-v*-windows-x64-setup.exe` | **Рекомендуется.** Windows 10/11 (64-bit), мастер установки Inno Setup с ярлыками и скриптами системной службы. |
| **Windows (portable)** | `Fetu-v*-windows-x64.zip` | Переносная сборка с `fetu.exe`, `core/sing-box.exe` и `service/fetu-service.exe`. Распакуйте весь архив в папку и запустите `fetu.exe`. |

### Установка и автообновление через клиенты GitHub

- **[Komi Store (GitHub Store)](https://github.com/komi-store/komi-store)** — найдите репозиторий `0xccbox/fetu` или `Fetu VPN`, чтобы следить за релизами и устанавливать `.apk` прямо из GitHub.
- **[Obtainium](https://github.com/ImranR98/Obtainium)** — добавьте ссылку `https://github.com/0xccbox/fetu` (фильтр `Fetu-v.*-android-arm64\.apk`) для автоматических обновлений в фоне.

<details>
<summary>Проверка подлинности и сертификат подписи Android (SHA-256)</summary>

К каждому файлу в релизе приложен `.sha256` с контрольной суммой.

- **Android APK (`arm64-v8a`)**: релизная сборка с обфускацией (`--obfuscate --split-debug-info`), ядро `sing-box 1.14.7` (16 KB ELF alignment), постоянный сертификат подписи:
  - SHA-256 сертификата: `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`
- **Windows x64**: содержит `fetu.exe`, `core/sing-box.exe` и системную службу `service/fetu-service.exe`.

</details>

---

## О проекте

**Fetu VPN** — универсальный клиент без зашитых серверов. Поддерживает ссылки `vless://`, `hysteria2://`, `ss://`, Base64-подписки, расширенный контракт Fetu Subscription JSON v2 и зашифрованные ваучеры `vpn://subscribe?…`.

- **Два режима интерфейса**: *Простой* — спокойный минималистичный интерфейс без сетевого жаргона; *Расширенный* открывает протоколы, граф каскадов, Real-Delay 204, статус `.srs`, собственные правила маршрутизации и диагностику.
- **Приватность и Store-чистота**: без логирования пользовательских IP/DNS/URL, без опасных разрешений (`QUERY_ALL_PACKAGES`, `AccessibilityService`, root); ключи и подписки хранятся в `EncryptedSharedPreferences` / Keychain.

---

## Возможности

### Настоящий Kill Switch и защита от WebRTC/DNS-утечек
- **Настраиваемый Kill Switch** в настройках (понятное объяснение в обоих режимах + встроенная справка) и быстрая разблокировка через баннер на главном экране.
- **Android**: поднимает изолированный blackhole TUN (`0.0.0.0/0` и `::/0`) при сбое проверки трафика или падении ядра и сохраняет удержание блокировки после перезапуска приложения.
- **Windows (системная служба)**: динамические правила Windows Filtering Platform (`FWPM_SESSION_FLAG_DYNAMIC`) в Go-службе `fetu-service.exe` блокируют прямой трафик даже при падении `sing-box.exe`. В Direct-режиме без службы клиент честно сообщает об отсутствии WFP-удержания, не имитируя защиту.
- **Блокировка WebRTC/STUN**: отсечение STUN (`protocol: "stun" -> action: "reject"`) не даёт браузеру светить реальный IP даже в выборочном режиме маршрутизации.

### Отказоустойчивый DNS и каталог из 35+ шаблонов
- **Двойной DNS с резервом**: `remote-dns` + `remote-dns-fallback` на правилах `sing-box` 1.14 `evaluate` / `respond` и шифрованный `tunnel-resolver` (`detour: proxy`) без утечки открытых запросов к провайдеру.
- **Каталог пресетов**: 35+ готовых конфигураций по базе знаний AdGuard DNS (приватность, блокировка рекламы, семейная защита, безопасность), собственный профиль **NextDNS** и произвольный DoH / DoT / DoQ / DoH3 / IP.
- **Разрешение конфликта с DNS подписок**: явная политика приоритета — *Всегда выбранный здесь DNS* или *Сначала DNS подписки* (с автоматическим переключением в явный режим при выборе карточки пользователем и отображением активного источника).

### Captive Portal (Wi-Fi в отелях, кафе, транспорте)
- Определение портала авторизации при любой смене сети в `NetworkChangeWatcher`.
- При выключенном Kill Switch — автоматическая временная пауза VPN с возвратом после авторизации; при включённом Kill Switch — баннер с подтверждением паузы в 1 тап и последующим восстановлением блокировки и туннеля.

### Устойчивый Failover и роуминг сетей
- Пауза `ProtocolHealthMonitor` при пропаже физической сети (`NetworkKind.none`) и сброс счётчиков отказов при возврате интернета.
- Пул независимых check-URL (и `health_check_urls` из подписки), обходной физический TCP canary (`PhysicalNetworkProbe.kt` / `probe_windows.go`), порог 2 санитизированных `core_warn:` за 15 сек и обязательная проверка трафика `verifyActiveConnection()` после живого переключения.
- **Поддерживаемые протоколы (`sing-box 1.14.7`)**: `Hysteria 2`, `VLESS Reality` (Vision / XHTTP SplitHTTP + TLS Fragment), `AnyTLS`, `NaiveProxy`, `TUIC`, `Shadowsocks`, `ShadowTLS`, `VMess`, `WireGuard`, `AmneziaWG` (как WireGuard endpoint), мульти-каскады (`auto_mesh` / `isolated` / `single`). *(Примечание: `mieru` и расширенные CPS-параметры AWG описаны в контракте подписок и цепочке failover, но на текущем upstream-ядре `sing-box 1.14.7` не поддерживаются и аккуратно отфильтровываются через `canGenerate` без поломки остальных каналов.)*

### Умное разделение трафика (`.srs`) и Android TV
- 3-слойная маршрутизация, автообход локальной сети (`ip_is_private`), атомарный `.srs`-кэш с `ETag` / `SHA-256` и LKG-фолбэком, **Zero-Drop Live Reload**.
- Поддержка **Android TV** (Leanback) и безопасный обмен подпиской по QR-коду с телефона на ТВ.

---

## Статус платформ

| Платформа | Ядро и транспорт | Статус |
|-----------|------------------|--------|
| **Android и Android TV** | `libbox` (`sing-box 1.14.7`, 16 KB aligned, blackhole TUN Kill Switch) | **Готово (релиз APK)** |
| **Windows x64** | Go-служба (`fetu-service.exe`) + `sing-box.exe` + WFP Kill Switch | **Готово (`.exe` и `.zip`)** |
| **Linux / macOS / iOS** | База демона `service/` и Apple NetworkExtension (`ios/`) | **В разработке** |

---

## Архитектура и сборка

Проект построен по схеме **Feature-First + SRP** (`<= 500` строк на файл в `lib/`, изоляция фич через `GetIt`, единый `HttpConnectionPool`). Подробности — в **[ARCHITECTURE.md](ARCHITECTURE.md)**, контракт подписок — в **[PROVIDERS_API.md](PROVIDERS_API.md)**, структурированная сводка для ИИ — в **[llms.txt](llms.txt)**.

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
dart format --output=none --set-exit-if-changed lib/ test/ tools/
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

---

## Участие, безопасность и лицензия

- **Вклад в проект**: [CONTRIBUTING.md](CONTRIBUTING.md)
- **Уязвимости и безопасность**: [SECURITY.md](SECURITY.md)
- **Лицензия**: двойная лицензия — **[GNU GPL v3](LICENSE)** для открытого и некоммерческого использования, коммерческая лицензия — для white-label и закрытых форков.
