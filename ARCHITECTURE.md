# Архитектура Fetu (Developer Guide)

Документ описывает внутреннее устройство **Fetu**, границы модулей, сетевые инварианты, потоки данных и правила внесения изменений. Предназначен для инженеров, подключающихся к проекту, и для автоматического анализа кодовой базы.

---

## 1. Технологический стек

| Слой | Технология | Назначение |
|------|------------|------------|
| UI / App | Flutter 3.24+, Dart 3.5+ | Кроссплатформенный интерфейс (Android, Windows; далее iOS/macOS/Linux) |
| State Management | `ChangeNotifier` + `provider` | Локальные контроллеры фич, гранулярные обновления |
| DI | `get_it` (`lib/core/di/service_locator.dart`) | Единый композиционный корень, связывание фич без прямых импортов |
| Сеть | `dio` через синглтон `HttpConnectionPool` | Keep-Alive пул для подписок, `.srs` и Real-Delay 204 зонда |
| Хранилище | `hive` + `flutter_secure_storage` | Обычные настройки в Hive; подписка и ключи `vpn://` — в `EncryptedSharedPreferences` / Keychain |
| Сетевое ядро | `sing-box 1.12+` (`libbox.aar` на Android, Go-служба + `sing-box.exe` на Windows) | Туннелирование, маршрутизация, `.srs` rule-set, Clash API метрики |
| Локализация | `flutter_localizations` + `gen-l10n` (`lib/l10n/app_ru.arb`, `app_en.arb`) | Русский (шаблон) и английский языки |

---

## 2. Структура репозитория и изоляция фич

```text
fetu/
├── lib/
│   ├── main.dart                     # Инициализация WidgetsBinding + setupDependencies()
│   ├── app.dart                      # Корневой MultiProvider + MaterialApp
│   ├── design_system/                # Цвета (AppColors), темы, типографика, базовые виджеты
│   ├── core/
│   │   ├── constants/                # app, protocol, server, service, settings, split_tunnel, subscription, diagnostics, windows_core
│   │   ├── di/service_locator.dart   # Единственное место, где контроллеры разных фич видят друг друга
│   │   ├── network/                  # HttpConnectionPool, NetworkChecker
│   │   ├── platform/                 # VpnMethodChannel + Android/Windows/Service адаптеры
│   │   └── storage/                  # KeyValueStorage, HiveStorage, SecureSubscriptionStorage, SerializedSecureStorage
│   ├── l10n/                         # ARB-словари и сгенерированный AppLocalizations
│   └── features/
│       ├── connection/               # Жизненный цикл туннеля и генерация конфига sing-box
│       ├── failover/                 # Детекция деградации и переключение протокола/каскада
│       ├── servers/                  # Пинг-кэш, скоринг узлов, память Wi-Fi/Cellular
│       ├── split_tunnel/             # Режимы маршрутизации, пакеты, URL-сервисы, проверка маршрута
│       ├── subscription/             # Парсеры, подписи, шифрование vpn://, .srs кэш, автообновление
│       ├── settings/                 # Режим UX (simple/advanced), терминология, ключи vpn://
│       ├── diagnostics/              # Real-Delay 204 зонд и обезличенный отчёт
│       └── onboarding/               # Первичный выбор режима интерфейса
├── android/                          # Kotlin-мост FetuPlatformBridge, FetuVpnService (libbox)
├── service/                          # Go-служба для Windows (elevated daemon без UAC при каждом коннекте)
├── tools/                            # architecture_check.dart, build_android_libbox.ps1, build_release.ps1
└── test/                             # Unit- и widget-тесты (зеркалят структуру lib/)
```

### Жёсткие архитектурные правила (проверяются CI и `tools/architecture_check.dart`)

1. **Лимит размера файла:** любой Dart-файл в `lib/` (кроме генерируемых `*.g.dart`, `app_localizations*`) — **не более 500 строк** (принцип SRP).
2. **Изоляция фич:** код внутри `lib/features/<A>/` не импортирует чужие фичи `lib/features/<B>/`, **кроме `models/`**. Композиция и подписки между контроллерами выполняются только в `lib/core/di/service_locator.dart`.
3. **Разделение UI и сервисов:** `screens/` и `widgets/` не инстанциируют сервисы напрямую и не содержат бизнес-логики — работают через контроллеры.
4. **Дизайн-система:** в `lib/features/` запрещены хардкод-цвета `Color(0x...)` и `Colors.*` — используются только токены из `design_system/theme/app_colors.dart`.
5. **Единый HTTP-пул:** запрещено прямое создание `HttpClient()` — все HTTP-запросы идут через `HttpConnectionPool.instance.client`.
6. **Иммутабельность моделей:** все модели в `models/` помечены `@immutable`, имеют `final`-поля и `copyWith()`.
7. **Локализация и A11y:** все пользовательские строки выносятся в `lib/l10n/app_ru.arb` и `app_en.arb`; интерактивные контролы снабжаются `Semantics`.
8. **Чистый манифест и приватность:** без `QUERY_ALL_PACKAGES`, `AccessibilityService`, root-прав; без логирования IP/DNS/URL пользователя в release.

---

## 3. Ключевые подсистемы и потоки данных

### 3.1. Подключение и сетевое ядро (`features/connection`)

| Модуль | Ответственность |
|--------|-----------------|
| `vpn_connection_service.dart` | Сериализованная очередь операций (`_serialized`), connect/disconnect, Zero-Drop `reloadConfig` при смене правил/протокола/релея |
| `singbox_config_generator.dart` | Сборка JSON-конфигурации `sing-box 1.12+` (Hysteria2, AmneziaWG/WG endpoints, VLESS Reality/XHTTP, Naive/HTTP+TLS, Mieru, Shadowsocks, `detour` для каскадов) |
| `singbox_routing_builder.dart` | Построение секций `dns` (Split-DNS) и `route` (3-слойный приоритет, `ip_is_private`, `.srs` `rule_set`, `route.final`) |
| `cascade_relay_resolver.dart` | Построение планов с входным релеем и переключение на резервные каскады |
| `latency_sampler.dart` | Фоновые замеры реальной задержки через активный туннель |

**Сетевые инварианты (нарушать запрещено):**
- Любое изменение конфигурации работающего VPN выполняется через `reloadConfig` (Zero-Drop Live Reload), а не `disconnect() -> connect()`.
- `bootstrap-dns` (`type: local`) **никогда** не получает `'detour': 'direct'` (в `sing-box 1.12+` это фатальная ошибка конфигурации).
- Первые 3 правила `route.rules` фиксированы: `sniff` → `hijack-dns` → `reject` для multicast (`224.0.0.0/4`, `ff00::/8`).
- Конфигурация передаётся в нативное ядро in-memory без сохранения открытого `config.json` на диск.

### 3.2. Failover протоколов и мульти-каскады (`features/failover`)

- **Приоритет протоколов:** `Hysteria 2` / `AmneziaWG (CPS I1..I5)` → `VLESS Reality` → `NaiveProxy` → `Mieru` → `Shadowsocks`.
- Состав протоколов узла определяет провайдер: клиент принимает любой набор (UDP, TCP или смешанный) и не требует обязательного TCP-канала.
- `ProtocolHealthMonitor` отслеживает деградацию канала (потери пакетов, canary TCP, ошибки ядра). `FailoverOrchestrator` переключает протокол по цепочке, а при исчерпании протоколов текущего релея вызывает `switchToBackupRelay`.

### 3.3. Раздельное туннелирование v2 (`features/split_tunnel`)

Маршрутизация построена как **3-слойная модель приоритетов**:

```text
1. Пользовательские правила (Слой 1 — высший приоритет, не затираются подпиской)
2. Локальная сеть: ip_is_private = true → direct (роутер, принтеры, умный дом)
3. Активные пакеты провайдера и каталога (Слой 2 — инлайн + бинарные .srs)
4. Режим маршрутизации (Слой 3 — route.final: proxy для global/smart, direct для selective)
```

| Модуль | Ответственность |
|--------|-----------------|
| `models/routing_mode.dart` | `RoutingMode`: `global` (весь трафик в VPN), `smart` (локальные ресурсы напрямую), `selective` (всё напрямую, кроме выбранного) |
| `models/routing_pack.dart` | Унифицированный пакет маршрутизации (каталог или провайдер, список зеркал `.srs`, `sha256`, статус кэша) |
| `models/routing_snapshot.dart` | Иммутабельный снимок всех 3 слоёв + флаги `bypassLocalNetwork` и `splitDnsEnabled` |
| `services/regional_pack_catalog.dart` | Мульти-региональный каталог (`RU`, `TR`, `IR`, `CN`, `KZ`, `BY`, `AE`, `GLOBAL`) + глобальные пакеты (реклама, AI, видео/соцсети) |
| `services/smart_service_catalog.dart` | Очистка произвольных URL (`https://m.youtube.com/watch?v=...` → `youtube.com`) и справочник сервисов с CDN-доменами |
| `services/route_checker.dart` | Локальная симуляция 3 слоёв для функции «Куда пойдёт сайт?» |
| `services/routing_snapshot_builder.dart` | Сборка `RoutingSnapshot` с контролем лимита инлайн-правил (`maxInlineRules = 500`) |
| `services/split_rule_validator.dart` | Per-type валидация (`domain`, `suffix`, `keyword`, `regex`, `ip_cidr`, `geoip`, `package_name`) |
| `services/split_tunnel_storage.dart` | Персистентность правил и настроек режима/региона/пакетов |
| `widgets/split_tunnel_body.dart` | Единый UI для экрана и шторки с адаптацией к `UiExperienceMode` (`simple` / `advanced`) |

**Split-DNS:**
- В режимах `smart`/`global`: `dns.final = remote-dns`; пользовательские `proxy`-правила идут первыми в `dns.rules` (исключая DNS-утечки поверх `direct`-пакетов), далее `direct`-правила и `direct`-наборы `.srs` направляются в `bootstrap-dns`.
- В режиме `selective`: `dns.final = bootstrap-dns`; `proxy`-правила и `proxy`-наборы `.srs` направляются в `remote-dns`.

### 3.4. Подписки и дисковый кэш `.srs` (`features/subscription`)

| Модуль | Ответственность |
|--------|-----------------|
| `services/subscription_parser.dart` | Парсинг JSON v2 в фоновом `Isolate` (не блокирует UI), валидация версии, срока, лимита узлов и наличия TCP fallback |
| `services/uri_subscription_parser.dart` | Разбор стандартных Base64/URI подписок (`vless://`, `hysteria2://`, `ss://`) |
| `services/vpn_subscription_url.dart` | Очистка URL от невидимых/NUL-символов, расшифровка `AES-256-GCM` |
| `services/subscription_signature.dart` | Проверка подписи `HMAC-SHA256` (constant-time) и `Ed25519` |
| `services/ruleset_cache_manager.dart` | Атомарное дисковое хранение `.srs` (`.tmp` → `rename`), перебор `backupUrls` (до 6 зеркал), `If-None-Match` (`ETag`), `sha256`, `max_size_kb` (hard-cap 15 MB), LKG-fallback |
| `services/ruleset_sync_service.dart` | Оркестрация синхронизации `.srs`-наборов подписки и сбор статусов для UI |
| `services/subscription_updater.dart` | Фоновое автообновление по `update.interval` с сохранением LKG при сбое |

**Bootstrap-through-Tunnel:** если при загрузке подписки до подключения VPN хост `.srs` (например, GitHub) заблокирован, клиент запускает туннель с LKG-кэшем или без опционального набора, а сразу после `ConnectionState.connected` в `service_locator.dart` автоматически повторяет `syncRuleSets()` через туннель и применяет загруженные `.srs` через Zero-Drop Live Reload.

### 3.5. Адаптация сетей и умный роуминг Wi-Fi ↔ LTE (`features/servers`, `features/connection`)

| Модуль | Ответственность |
|--------|-----------------|
| `models/network_kind.dart` | Категории интерфейсов (`wifi`, `cellular`, `ethernet`, `none`) |
| `models/network_snapshot.dart` | Снимок текущего интерфейса (отпечаток, MTU, признак captive portal) |
| `models/protocol_network_stats.dart` | Статистика по протоколам со сбоями и затуханием штрафов по времени (decay) |
| `models/network_profile.dart` | Профиль сети: отпечаток, доверенный статус, индивидуальный MTU, выбор лучшего протокола |
| `services/network_probe_service.dart` | Обезличенный отпечаток подсети без опасных разрешений геолокации и детекция captive portal |
| `services/network_change_watcher.dart` | Дебаунс (2.5 с), защита от флаппинга (до 3 переключений/мин) и координация Zero-Drop хэндовера |
| `controllers/network_roaming_controller.dart` | Управление роумингом, доверенными сетями и MTU для UI |
| `widgets/network_roaming_sheet.dart` | Нижняя шторка управления сетями и историей профилей |

**Принципы работы роуминга сетей:**
- **Store-чистота:** отпечаток сети вычисляется хешированием IPv4-подсети локального интерфейса без использования `ACCESS_FINE_LOCATION` (правило 7).
- **Защита сотовой связи:** при переходе на Cellular туннель отдаёт приоритет TCP-стелсу (VLESS Reality), защищая пользователя от агрессивного глушения UDP мобильными операторами.
- **Адаптивный MTU:** для сотовой сети ядро использует безопасный MTU 1360 (передаётся в sing-box `tun-in`), исключая «чёрные дыры» пакетов и фрагментацию GTP-U.
- **Экономия батареи:** на сотовой связи фоновый замер задержки `LatencySampler` автоматически переключается с 15 с на 60 с, позволяя радиомодему смартфона спать.

---

## 4. Как добавлять новую функциональность

1. **Новая фича или подмодуль:**
   - Размещайте код в `lib/features/<feature>/{models,services,controllers,screens,widgets}/`.
   - Константы и таймауты добавляйте в `lib/core/constants/`.
   - Все строки UI добавляйте одновременно в `lib/l10n/app_ru.arb` и `lib/l10n/app_en.arb`, затем выполняйте `flutter gen-l10n`.
2. **Связывание между фичами:**
   - Не импортируйте сервисы или контроллеры другой фичи напрямую — прокидывайте колбэки/провайдеры в `lib/core/di/service_locator.dart`.
3. **Обязательные проверки перед коммитом (дублируются pre-commit хуком):**

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
dart run tools/architecture_check.dart
```

---

## 5. Вспомогательные скрипты (`tools/`)

| Скрипт | Назначение |
|--------|------------|
| `tools/architecture_check.dart` | Проверка 500-строчного лимита, изоляции фич, отсутствия сервисов в UI, хардкод-цветов и `HttpClient()` |
| `tools/build_android_libbox.ps1` | Сборка `libbox.aar` (`sing-box 1.12.12`) с проверкой 16 KB page alignment |
| `tools/build_release.ps1` | Полная проверка + обфусцированная сборка AAB для Google Play (`-Universal` для отладочного APK) |
| `tools/fetch_singbox_windows.ps1` | Загрузка `sing-box.exe` для локального запуска на Windows |
| `tools/build_service.ps1` | Сборка нативной Go-службы Windows (`service/`) |
