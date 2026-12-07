<div align="center">

<img src="assets/brand/fetu-icon.png" width="96" height="96" alt="Логотип Fetu VPN" />

# Fetu VPN

**Спокойный, понятный `sing-box` 1.14+ VPN-клиент для Android, Android TV и Windows — максимальная автоматизация для пользователей и бесплатная открытая платформа для разработчиков.**

**[English](README.md)** · **Русский**

[![Latest Release](https://img.shields.io/github/v/release/0xccbox/fetu?label=Скачать&color=10B981&style=for-the-badge)](https://github.com/0xccbox/fetu/releases/latest)
[![Quality Check](https://img.shields.io/github/actions/workflow/status/0xccbox/fetu/quality_check.yml?branch=main&label=CI&style=for-the-badge)](https://github.com/0xccbox/fetu/actions/workflows/quality_check.yml)
[![GitHub Downloads](https://img.shields.io/github/downloads/0xccbox/fetu/total?color=0F766E&style=for-the-badge)](https://github.com/0xccbox/fetu/releases)

[![Android](https://img.shields.io/badge/Android-7.0%2B%20%7C%20TV-3DDC84?logo=android&logoColor=white)](#скачать)
[![Windows](https://img.shields.io/badge/Windows-10%20%2F%2011%20x64-0078D4?logo=windows&logoColor=white)](#скачать)
[![sing-box](https://img.shields.io/badge/sing--box-1.14.7-F26419)](#протоколы-и-платформы)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3%20%2F%20Commercial-blue.svg)](LICENSE)

[Скачать](#скачать) · [Сайт](https://0xccbox.github.io/fetu/) · [О проекте](#о-проекте) · [Для разработчиков](#для-разработчиков-и-сервисов) · [Протоколы](#протоколы-и-платформы) · [API провайдеров](PROVIDERS_API.md)

</div>

---

## Скриншот

<div align="center">
<img src="assets/screenshots/main-screen.png" width="300" alt="Главный экран Fetu VPN: статус защиты, скорость и таймер сессии, ссылки провайдера и список серверов с протоколами" />
</div>

- **Статус защиты и статистика** — таймер сессии, скорость загрузки/отдачи и трафик на одном экране.
- **Ссылки провайдера** — сайт, бот и поддержка, а также объявления сервиса.
- **Умный выбор сервера** — лучший сервер подбирается автоматически, либо подключайтесь тапом по любому серверу.
- **Протокол для каждого сервера** — Авто, AnyTLS, Hysteria 2 и др., с автоматическим failover.

---

## Скачать

Готовые подписанные сборки и контрольные суммы `.sha256` публикуются на **[GitHub Releases](https://github.com/0xccbox/fetu/releases/latest)** и на **[0xccbox.github.io/fetu](https://0xccbox.github.io/fetu/)**.

| Платформа | Файл | Примечание |
|-----------|------|------------|
| **Android и Android TV** | `Fetu-v*-android-arm64.apk` | Android 7.0+ (`arm64-v8a`), смартфоны, планшеты и ТВ (Leanback). Откройте `.apk` для установки. |
| **Windows (установщик)** | `Fetu-v*-windows-x64-setup.exe` | **Рекомендуется.** Windows 10/11 (64-bit), мастер установки с ярлыками и службой Windows. |
| **Windows (portable)** | `Fetu-v*-windows-x64.zip` | Переносной архив (`fetu.exe`, `sing-box.exe`, `fetu-service.exe`). Распакуйте и запустите `fetu.exe`. |

**Каталоги приложений:** автообновления Android-сборки работают через **[Komi Store](https://github.com/komi-store/komi-store)** (`0xccbox/fetu`) и **[Obtainium](https://github.com/ImranR98/Obtainium)** (`https://github.com/0xccbox/fetu`).

<details>
<summary>Проверка подлинности и сертификат Android (SHA-256)</summary>

К каждому файлу релиза приложен `.sha256`. Релизный APK собран с обфускацией, 16 KB выравниванием и подписан постоянным ключом (SHA-256: `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`).

</details>

---

## О проекте

Главная цель **Fetu VPN** — сделать соединение простым, надёжным и незаметным:
1. **Минимум действий для пользователя** — чистый, спокойный интерфейс без сложных настроек. Достаточно вставить ссылку или отсканировать QR-код: приложение само подберёт подходящий узел, удержит связь при переходе между Wi-Fi и мобильной сетью и защитит от утечек.
2. **Бесплатная полноценная база для разработчиков и сервисов** — открытая клиентская платформа без ограничений на размещение своих списков серверов, каскадов, правил маршрутизации и брендинга. Серверная и клиентская логика (включая автоподбор лучшего узла) работают согласованно и гармонично.

---

## Для пользователей

- **Чистый и мягкий интерфейс**: *Простой режим* убирает технические термины и оставляет только понятные действия, а *Расширенный режим* при желании открывает детальную статистику и ручные правила. Тёмная и светлая темы, RU / EN.
- **Умный автоподбор серверов**: приложение автоматически оценивает качество канала, задержку и тип текущей сети (Wi-Fi / LTE), выбирая лучший узел без ручного перебора.
- **Надёжная защита от утечек**: настраиваемый **Kill Switch** (изоляция трафика на Android и фильтры WFP через системную службу на Windows), блокировка утечек WebRTC/STUN и шифрованный DNS без отправки открытых запросов провайдеру.
- **Каталог из 35+ DNS с резервированием**: готовые карточки (AdGuard DNS Knowledge Base, Cloudflare, Quad9, Mullvad, NextDNS, свой DoH/DoT/DoQ), автоматический фолбэк при сбое и понятный выбор приоритета относительно DNS вашей подписки.
- **Роуминг и Wi-Fi с авторизацией (Captive Portal)**: плавная адаптация при смене сети и аккуратная временная пауза на порталах входа в отелях и кафе с последующим автоматическим возвратом защиты.
- **Умное разделение трафика**: режимы *Умный*, *Весь трафик* и *Только выбранные*, доступ к домашней сети (принтеры/роутер) и проверка маршрута сайта в один тап.
- **Android TV и перенос по QR**: полноценный режим для телевизора и быстрая защищённая передача подписки с телефона на ТВ.

---

## Для разработчиков и владельцев сервисов

Fetu сразу работает с обычными ссылками (`vless://`, `hysteria2://`, `ss://`, Base64) и раскрывает полный набор возможностей через контракт **[Fetu Subscription JSON v2](PROVIDERS_API.md)**:

- **Свободное размещение инфраструктуры**: подключайте свои списки серверов, региональные списки маршрутизации и зашифрованные ваучеры `vpn://subscribe` (`AES-256-GCM` + `HMAC-SHA256` / `Ed25519`) без затрат на создание собственного клиента.
- **Гармоничный автоподбор серверов и health-checks**: передавайте серверные приоритеты (`smart_selection`), сетевые рекомендации (`network_hints`) и собственные `health_check_urls`, которые органично сочетаются с замерами на стороне устройства.
- **Живой failover и мульти-каскады**: автоматический переход с UDP на TCP-стелс при глушении, смена узла/протокола на лету без обрыва сессии и резервные релеи.
- **Быстрые и безопасные правила `.srs`**: загрузка по `ETag` с проверкой `SHA-256`, резервными зеркалами, лимитами памяти и откатом на последний рабочий кэш.
- **Брендинг и кабинет**: отображение названия сервиса, ссылок поддержки, тарифа, остатка трафика и важных объявлений прямо внутри аккуратного интерфейса.

---

## Протоколы и платформы

- **Активные протоколы (`sing-box 1.14.7`)**: `AnyTLS`, `Hysteria 2`, `VLESS Reality` (`Vision`, `XHTTP / SplitHTTP`, `TLS Fragment`), `NaiveProxy`, `TUIC`, `Shadowsocks`, `ShadowTLS`, `VMess`, `WireGuard` и `AmneziaWG` (совместимый режим WireGuard endpoint). *(Примечание: `Mieru` и расширенные CPS-параметры AmneziaWG уже заложены в контракт подписок и логику failover на перспективу, но на текущем ядре `sing-box 1.14.7` не поддерживаются и безопасно пропускаются.)*
- **Платформы**: **Android и Android TV** (релиз APK) · **Windows x64** (релиз `.exe` и `.zip`) · **Linux / macOS / iOS** (в разработке).

---

## Сборка и документация

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
dart run tools/architecture_check.dart
dart run tools/l10n_check.dart
flutter analyze
flutter test
```

- **[ARCHITECTURE.md](ARCHITECTURE.md)** — архитектура, модули и инженерные правила
- **[PROVIDERS_API.md](PROVIDERS_API.md)** — спецификация подписок v2, `.srs`-пакетов и ваучеров `vpn://`
- **[CONTRIBUTING.md](CONTRIBUTING.md)** · **[SECURITY.md](SECURITY.md)** · **[LICENSE](LICENSE)** (`GPL v3` / коммерческая) · **[llms.txt](llms.txt)**
