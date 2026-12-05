<div align="center">

# Fetu

**Кроссплатформенный VPN-клиент на Flutter и sing-box 1.14+**

Подключение одной кнопкой по ссылке-подписке, автоматический failover протоколов и каскадов, умное раздельное туннелирование на бинарных `.srs`-пакетах и полная кастомизация со стороны VPN-провайдера.

[![Latest Release](https://img.shields.io/github/v/release/0xccbox/fetu?label=Download&color=1FCFA3&style=for-the-badge)](https://github.com/0xccbox/fetu/releases/latest)
[![Flutter](https://img.shields.io/badge/Flutter-3.24%2B-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.5%2B-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![sing-box](https://img.shields.io/badge/sing--box-1.14.7-F26419)](https://sing-box.sagernet.org/)
[![License](https://img.shields.io/badge/License-GPLv3%20%2F%20Commercial-green)](#лицензия)

[Скачать](#скачать) · [Возможности](#возможности) · [Архитектура](#архитектура-проекта) · [Для VPN-провайдеров](#для-vpn-провайдеров) · [Сборка и запуск](#установка-и-запуск) · [Спецификация API](PROVIDERS_API.md)

</div>

---

## Скачать

Готовые сборки публикуются на странице **[GitHub Releases](https://github.com/0xccbox/fetu/releases/latest)**.

| Платформа | Что скачать | Кому подходит и как установить |
|-----------|-------------|--------------------------------|
| **Android** | `Fetu-v*-android-arm64.apk` | Большинство современных телефонов (Android 7.0+, 64-bit ARM64). Скачайте `.apk` и откройте для установки. |
| **Windows (установщик)** | `Fetu-v*-windows-x64-setup.exe` | **Рекомендуется.** Windows 10/11 (64-bit). Обычный мастер установки с ярлыками на рабочий стол и в меню Пуск. |
| **Windows (portable)** | `Fetu-v*-windows-x64.zip` | Переносная версия без установки. Распакуйте весь архив в отдельную папку и запустите `fetu.exe`. |

<details>
<summary>Для разработчиков и проверки подлинности сборок</summary>

- К каждому файлу в релизе приложен `.sha256` с контрольной суммой.
- **Android APK**: релизная сборка с обфускацией (`--obfuscate`), `sing-box 1.14.7` (16 KB ELF page alignment), подписана постоянным релизным ключом:
  - SHA-256 сертификата подписи: `50:51:39:D7:22:64:F7:E4:30:94:6E:6E:BF:60:49:24:BD:39:10:C8:9C:36:07:44:80:EF:07:21:30:2E:AD:38`
- **Windows EXE / ZIP**: содержит `fetu.exe`, ядро `core/sing-box.exe` и службу `service/fetu-service.exe` со скриптами установки (`windows/packaging/fetu_setup.iss`).

</details>

---

## О проекте

**Fetu** — универсальный клиент без зашитых серверов в бинарнике. Пользователь вставляет ссылку-подписку (стандартный Base64/URI, расширенный JSON v2 или зашифрованный `vpn://subscribe?…`) и подключается одной кнопкой. Вся инфраструктурная логика — протоколы, каскадные цепочки, правила маршрутизации, `.srs`-пакеты, брендинг и объявления — управляется на стороне провайдера, а пользователь при этом сохраняет полный контроль над личными исключениями.

---

## Возможности

### Для пользователей
- **Два режима интерфейса** — *Простой* (понятные переключатели без сетевого жаргона) и *Расширенный* (протоколы, граф каскадов, Real-Delay 204, статус `.srs`, `developer_meta`, ручные `regex`/`ip_cidr`-правила).
- **Умное раздельное туннелирование (v2)** — 3 режима в 1 тап (*Умный доступ*, *Весь трафик через VPN*, *Только выбранные*), автообход домашней сети (`ip_is_private` для роутера/принтеров/умного дома), **Split-DNS**, мульти-региональный каталог (`RU`, `TR`, `IR`, `CN`, `KZ`, `BY`, `AE`, `GLOBAL`), 1-тап проверка маршрута сайта и умное добавление популярных сервисов со всеми их CDN-доменами.
- **Умная адаптация сетей и роуминг (Wi-Fi ↔ LTE)** — бесшовный хэндовер без зависания, автоматический переход на TCP-стелс на сотовых сетях (защита от глушения UDP), адаптивный MTU (1360 сотовая / 1500 Wi-Fi), детекция captive portal и пометка доверенных сетей в 1 тап.
- **Умный выбор сервера** — комбинированный скоринг по Real-Delay 204, джиттеру, потерям, памяти сети (Wi-Fi/мобильная) и опциональному endpoint провайдера.
- **Zero-Drop Live Reload** — смена правил маршрутизации, протокола или резервного релея применяется на лету без разрыва VPN-сессии.
- **Тёмная и светлая темы** + локализация **RU / EN**.

### Для VPN-провайдеров и инженеров
- **Эшелонированный failover протоколов:** `Hysteria 2` / `AmneziaWG (CPS I1..I5)` (UDP) → `VLESS Reality (Vision / XHTTP SplitHTTP + TLS Fragment)` (TCP) → `NaiveProxy` (TCP) → `Mieru` (TCP) → `Shadowsocks`.
- **Мульти-каскады (`auto_mesh` / `isolated` / `single`):** входные релеи, резервные `backup_relay_ids` и привязка `attached_exit_nodes`.
- **Бинарные `.srs`-пакеты с защитой памяти:** атомарный дисковый кэш (`.tmp` → `rename`, без Base64 в Hive), перебор резервных зеркал (`backup_urls`), проверка `ETag` и `sha256`, жёсткие лимиты размера (защита от OOM на слабых устройствах и iOS NetworkExtension), **Last-Known-Good (LKG)** fallback и **Bootstrap-through-Tunnel** (докачка заблокированных `.srs` сразу после подъёма VPN).
- **Сетевые подсказки (`features.network_hints`):** рекомендации провайдера по протоколам, портам и безопасному MTU под разные типы сетей и конкретных операторов.
- **Гибкий контракт подписки v2:** white-label брендинг, кабинет аккаунта (тариф, трафик, устройства, объявления), криптоподпись (`HMAC-SHA256` / `Ed25519`) и шифрование `AES-256-GCM` для `vpn://`-ваучеров.

> Подробная документация контракта с примерами JSON и рекомендациями по сборке `.srs` вынесена в **[PROVIDERS_API.md](PROVIDERS_API.md)**.

---

## Архитектура проекта

Кодовая база организована по принципу **Feature-First + SRP** с автоматической проверкой инвариантов (`dart run tools/architecture_check.dart`):

```text
lib/
├── main.dart                      # Точка входа и инициализация DI
├── app.dart                       # MaterialApp, провайдеры, темы, l10n
├── design_system/                 # Изолированная UI-система (AppColors, AppTypography, компоненты)
├── core/
│   ├── constants/                 # Все таймауты, лимиты, ключи хранилища (без magic numbers)
│   ├── di/                        # Service Locator (GetIt) — единственная точка связывания фич
│   ├── network/                   # Единый HttpConnectionPool (Dio Keep-Alive)
│   ├── platform/                  # Platform Channel (Android libbox, Windows service/sing-box.exe)
│   └── storage/                   # KeyValueStorage (Hive) + SerializedSecureStorage
├── l10n/                          # Словари app_ru.arb / app_en.arb и генерация gen-l10n
└── features/
    ├── connection/                # VpnConnectionService, SingBoxConfigGenerator, SingBoxRoutingBuilder, CascadeRelayResolver
    ├── failover/                  # ProtocolHealthMonitor (canary TCP / потери), FailoverOrchestrator
    ├── servers/                   # PingService (кэш 5 мин), SmartNodeScorer, NetworkProfileMemory, LastServerMemory
    ├── split_tunnel/              # Режимы (global/smart/selective), RoutingPack, RegionalPackCatalog, SmartServiceCatalog, RouteChecker
    ├── subscription/              # Парсер v2 в Isolate, URI/Base64 парсер, HMAC/Ed25519, AES-GCM, RuleSetCacheManager (.srs)
    ├── settings/                  # UiExperienceMode (simple/advanced), UxTerminologyTranslator, secure-ключи vpn://
    ├── diagnostics/               # Real-Delay 204 зонд и обезличенный диагностический отчёт
    └── onboarding/                # Стартовый выбор режима интерфейса
```

### Ключевые инженерные инварианты

| Область | Реализация и гарантия |
|---------|-----------------------|
| **Сетевое ядро** | `sing-box 1.12+`, конфиг передаётся в ядро in-memory; операции туннеля сериализуются через очередь (`_serialized`), переключения идут через `reloadConfig` (Zero-Drop). |
| **DNS без утечек** | `remote-dns` (`https://1.1.1.1`, `detour: proxy`) + `bootstrap-dns` (`type: local` без `detour: direct`); `strategy: ipv4_only`; Split-DNS для `direct`-наборов с сохранением приоритета пользовательских `proxy`-правил. |
| **Трёхслойная маршрутизация** | `Слой 1 (пользователь)` → `LAN (ip_is_private)` → `Слой 2 (пакеты и .srs)` → `Слой 3 (route.final по режиму)`. Личные исключения не затираются обновлением подписки. |
| **Защита памяти (`.srs`)** | Максимум `500` инлайн-правил; крупные базы подключаются только как `type: local, format: binary` `.srs`; потолок размера `15 MB` (`4 MB` по умолчанию); при любом сбое используется LKG-кэш. |
| **Приватность и Store-чистота** | Нет `QUERY_ALL_PACKAGES`, `AccessibilityService`, root-прав; нет хардкод-узлов в APK; подписка и ключи хранятся в `EncryptedSharedPreferences` / Keychain; пользовательские IP/DNS/URL не пишутся в логи. |

> Полная карта модулей, потоков данных, правил расширения и команд верификации — в **[ARCHITECTURE.md](ARCHITECTURE.md)**.

---

## Для VPN-провайдеров

Fetu принимает 3 формата подписок без дополнительной настройки со стороны пользователя:

1. **Стандартные URI / Base64** (`vless://`, `hysteria2://`, `ss://`) — работают сразу, включая встроенные региональные и глобальные пакеты маршрутизации.
2. **Fetu Subscription JSON v2** — полный контроль над протоколами, каскадами, `.srs`-пакетами с зеркалами, брендингом, кабинетом и объявлениями.
3. **Зашифрованные ваучеры `vpn://subscribe?data=...&sig=...`** — `AES-256-GCM` + подпись `HMAC-SHA256` или `Ed25519`.

Минимальный пример блока `features.split_tunnel` для провайдера:

```json
{
  "features": {
    "split_tunnel": {
      "enabled": true,
      "default_mode": "smart",
      "region": "RU",
      "bypass_local_network": true,
      "split_dns": true,
      "rule_sets": [
        {
          "id": "provider-unblock",
          "name": "Обход блокировок",
          "description": "Автообновляемый список ресурсов",
          "url": "https://cdn.example.com/rules/unblock.srs",
          "backup_urls": [
            "https://mirror.example.net/rules/unblock.srs"
          ],
          "action": "proxy",
          "sha256": "<optional-sha256-hex>",
          "max_size_kb": 4096,
          "enabled_by_default": true,
          "optional": true
        }
      ]
    }
  }
}
```

Все поля опциональны и обратно совместимы: сервис может включить только нужные возможности, а клиент подхватит их автоматически. Полная схема контракта — в **[PROVIDERS_API.md](PROVIDERS_API.md)**.

---

## Установка и запуск

### Требования
- **Flutter** `3.24+` / **Dart** `3.5+`
- Для **Android**: JDK 17 (`JAVA_HOME`), Android SDK Platform 36, Build Tools `36.0.0`, минимальная версия Android на устройстве — 7.0 (API 24)
- Для сборки **Android `libbox.aar`**: Git, Go `1.27.4` x64, Android SDK Platform 34, NDK `26.3.11579264`
- Для **Windows**: Visual Studio Build Tools (C++) и `sing-box.exe` (скрипт `tools/fetch_singbox_windows.ps1`)

### Быстрый старт

```bash
git clone https://github.com/0xccbox/fetu.git
cd fetu
flutter pub get
flutter run
```

### Проверка кода и тесты

```bash
flutter analyze
flutter test
dart run tools/architecture_check.dart
```

### Сборка VPN-ядра Android (`libbox.aar`)

Бинарник `android/app/libs/libbox.aar` не хранится в Git. Скрипт [tools/build_android_libbox.ps1](tools/build_android_libbox.ps1) собирает `sing-box 1.14.7` из фиксированного коммита и проверяет 16 KB page alignment для ARM64 и x64:

```powershell
git clone --depth 1 --branch v1.14.7 https://github.com/SagerNet/sing-box.git "$env:TEMP\fetu-sing-box"
.\tools\build_android_libbox.ps1 -SourceRepository "$env:TEMP\fetu-sing-box"
```

Артефакт сохраняется в `local-artifacts/android/` и подключается при сборке через переменную окружения `FETU_ANDROID_LIBBOX`:

```powershell
$env:FETU_ANDROID_LIBBOX = '<путь к libbox-….aar>'
flutter build apk --debug --target-platform android-arm64,android-x64
Remove-Item Env:FETU_ANDROID_LIBBOX
```

### Релизная сборка Android (Google Play)

Для подписанного AAB создайте локальный `android/key.properties` (не добавляйте в Git):

```properties
storeFile=/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

Запустите [tools/build_release.ps1](tools/build_release.ps1): скрипт прогоняет проверки, проверяет 16 KB выравнивание ARM64 и собирает обфусцированный релизный AAB (`--obfuscate --split-debug-info`). Флаг `-Universal` собирает неподписанный отладочный APK для ARM64 и x64.

---

## Статус платформ

| Платформа | Ядро | Статус |
|-----------|------|--------|
| **Android** | `libbox` (`sing-box 1.14.7`, 16 KB aligned) | Основная платформа |
| **Windows** | Нативная Go-служба (`service/`) + `sing-box.exe` + Clash API | В активной разработке |
| **iOS / macOS / Linux** | `Libbox` / `sing-box` | Запланировано |

---

## Документация в репозитории

- **[ARCHITECTURE.md](ARCHITECTURE.md)** — подробное описание архитектуры, модулей, потоков данных, инвариантов и правил разработки.
- **[PROVIDERS_API.md](PROVIDERS_API.md)** — спецификация формата подписок v2, протоколов, мульти-каскадов, `.srs`-пакетов и шифрования `vpn://`.

---

## Лицензия

Двойная лицензия: **GPL v3** для некоммерческого и открытого использования, коммерческая лицензия — для white-label и закрытых форков.

Локальные PNG-флаги для Windows: [Flagpedia](https://flagpedia.net/download/images), public domain ([архив `w80.zip`](https://flagcdn.com/w80.zip)).

Вопросы, предложения и баг-репорты — в [GitHub Issues](https://github.com/0xccbox/fetu/issues).
