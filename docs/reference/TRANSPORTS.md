# Транспорты Fetu

Документ описывает внутреннюю архитектуру транспортов: паспорта, встроенные
протоколы `sing-box-lx` и контракт внешних модулей. Контракт провайдеров и
форматы подписок описаны в [PROVIDERS_API.md](../../PROVIDERS_API.md).

## Слои

| Слой | Файлы | Назначение |
|---|---|---|
| Модель протокола | `lib/features/connection/models/protocol_type.dart` | `ProtocolType`, приоритеты failover, UI-метки, доступ к паспорту |
| Паспорт транспорта | `lib/core/transports/transport_descriptor.dart` | Возможности (TCP/UDP/IPv6), платформы и ABI, жизненный цикл, политика безопасности, UI-метаданные |
| Реестр | `lib/core/transports/transport_registry.dart` | Поиск по `id`, доступность на платформе/ABI, сортировка по приоритету |
| Контракт модулей | `lib/core/transports/transport_module_runtime.dart` | Состояния `stopped/starting/warming/ready/degraded/failed/stopping`, loopback-эндпоинт, ошибки |
| Супервизор модулей | `lib/features/transports/services/` | Запуск sidecar, приватные файлы, SOCKS5-зонд, allowlist, редактирование логов |
| Парсеры | `lib/features/subscription/services/` | `tt://`, `masque://`, sing-box JSON outbounds, JSON v2 |
| Генераторы | `lib/features/connection/services/singbox_*_builder.dart` | Сборка outbound для `sing-box-lx`; генератор не раздувается новыми протоколами |

## Встроенные протоколы

`TrustTunnel` и `MASQUE` собираются закреплённым ядром `sing-box-lx
1.14.11-lx.62` без отдельного рантайма.

- **TrustTunnel** (`trusttunnel`): HTTP/2 поверх TLS (`quic: false`, по
  умолчанию) или HTTP/3 поверх QUIC (`quic: true`). Требует TLS,
  `username`/`password`, а для IP-сервера — `tls_sni`. `network` принимает
  только `tcp`/`udp`; с `quic` uTLS не передаётся. Поддерживаются
  `health_check`, `idle_timeout`, `tls_fragment`, `tls_record_fragment`,
  `alpn`, `certificate`/`certificate_path`, `disable_sni`, `ech`.
- **MASQUE** (`masque`): `profile: cloudflare` (WARP) требует
  `private_key`/`public_key` и `ip`/`ipv6`; `profile: standard` требует `uri`
  и не поддерживает `vhttp: h2` (Basic Auth в закреплённом ядре отсутствует).
  `vhttp: auto` у `cloudflare` может откатиться на h2, поэтому MTU > 16000
  допустим только для `h3` и для `standard` + `auto`.

Парсеры:

- `tt://?<base64url(TLV)>` — официальный `DEEP_LINK.md` v1/v2: varint TLV,
  повторяющиеся `addresses`, `custom_sni`, `has_ipv6`, `skip_verification`,
  `certificate` (DER → PEM), `upstream_protocol`, `anti_dpi`, `name`,
  `dns_upstreams`, `tls_profile`, `subscription_url`. Ссылки только с
  `subscription_url` без статических параметров отклоняются (нужна отдельная
  загрузка подписки).
- `masque://<privKey>@<host>:<port>?publickey=…&address=…` — формат WARP/LxBox;
  поддерживаются `profile`, `vhttp`/`network`, `address`/`ip`/`ipv6`, `sni`,
  `disable_sni`, `mtu`, `idle_timeout`, `keep_alive`. Для `standard` без `uri`
  подставляется `https://<host>/.well-known/masque/ip/*/*/`.
- `sing-box` JSON: outbounds `trusttunnel` и `masque`; JSON v2: `type:
  trusttunnel` (псевдоним `tt`/`trust-tunnel`) и `type: masque`.

## Внешние модули

Подключены два внешних sidecar-транспорта: **OlcRTC** (Ghostlane fork,
Apache-2.0) и **StormDNS** (MIT). Ядро `sing-box-lx` не знает о них: каждый
модуль поднимает локальный SOCKS5 на `127.0.0.1`, а генератор добавляет
обычный `socks`-outbound и bypass-правила только для исходящего трафика
самого sidecar (DNS, домены провайдера OlcRTC, WebRTC/STUN).

- **Desktop:** каждое правило `ip_cidr`/`domain_suffix → direct` содержит
  `process_name` только этого модуля (`olcrtc`/`olcrtc.exe`,
  `stormdns`/`stormdns.exe`/`StormDNS`). Голых правил по IP или домену без
  привязки к процессу нет.
- **Android:** каждое такое правило одновременно содержит
  `package_name: ['com.fetu.app']` и `process_name` извлечённого бинарника
  (`libolcrtc.so` или `libstormdns.so`), без ограничения `network`: правило
  покрывает TCP и UDP. Отдельного правила «всё UDP-приложение → direct» нет.
  Ядру нужны оба признака; если Android не сообщит процесс sidecar, правило
  не совпадёт (fail-closed), и модуль не выйдет мимо VPN. Собственные запросы
  Fetu из Dart-процесса под эти правила не попадают. Явные `bypassDomains`
  подписок и физические пробы остаются отдельными, ранее заданными путями.

- `TransportDescriptor.backend == TransportBackend.module` + `moduleId`,
  платформы, Android ABI (`arm64-v8a`, `x86_64`), `TransportSafetyPolicy`
  (allowlist полей, запрет listen-полей, ключи для редактирования) и
  `TransportLifecycleProfile` (`startupBudget`: 45 с у OlcRTC и 120 с у
  StormDNS, `readyProbeTimeout`, `healthInterval`, `deadEndWindow`,
  `autoSelectable=false`). Модули запускаются только по ручному выбору
  канала или явному закреплению: failover, смена сети, «Авто»,
  автоподключение, умный выбор, трей и резервные релеи пропускают их.
- `TransportModuleRuntime` — платформенный контракт: `start` поднимает sidecar
  на loopback-порту и возвращает `TransportModuleEndpoint`, `stop`/`dispose`
  освобождают ресурсы, `watch`/`statusOf` отдают состояние.
- `LocalProcessModuleRuntime` — desktop-реализация через дочерний процесс:
  выделяет `127.0.0.1:<ephemeral>`, пишет файлы конфигурации с правами
  `0600` в приватную директорию, проверяет процесс, порт и SOCKS5-handshake,
  соблюдает `startupBudget`, при падении процесса переводит статус в `failed`
  с редактированным хвостом логов и удаляет временные файлы.
- `OlcRtcModuleAdapter` и `StormDnsModuleAdapter` — генерация YAML/TOML и
  resolver-файла, allowlist, проверка параметров (`OlcRtcConfig`,
  `StormDnsConfig`).
- `ModuleTransportController` (`lib/core/transports/transport_module_controller.dart`)
  — дедупликация запусков по канонической подписи конфига, перезапуск при
  смене конфига/DNS, остановка неиспользуемых модулей, ошибки и статусы.
- `ModuleConfigGuard` — проверка allowlist, запрет `listen`/`bind`-полей из
  профиля и редактирование секретов в ошибках; `ModuleLogRedactor` потоково
  удерживает возможные префиксы секретов между чанками stdout/stderr, чтобы
  секрет не попал в `logTail` при разделении TCP/pipe-потока.
- `TunnelModuleCoordinator` / `TunnelConfigComposer` — подготовка модулей до
  генерации конфига, DNS физической сети, бюджеты старта и остановка при
  переключении/отключении/ошибке.

### Сборка и упаковка

- `tools/build_transport_modules.sh` (Linux/macOS/CI) и
  `tools/build_transport_modules.ps1` (Windows/CI) собирают оба модуля из
  закреплённых коммитов upstream (`CGO_ENABLED=0`, `-trimpath`, `-s -w`):
  - desktop: `olcrtc` / `stormdns` (`.exe` на Windows) в `modules/` рядом с
    приложением;
  - Android arm64: `libolcrtc.so` / `libstormdns.so` в `jniLibs/arm64-v8a`;
    для Android `x86_64`/`armeabi-v7a` нужен NDK (CGO), скрипт находит его
    через `ANDROID_NDK_ROOT`/`ANDROID_NDK_HOME` или `--android-ndk`.
- Linux `.deb`/`.rpm`/Arch/`.run`/tar.gz и портативный комплект кладут модули
  в `/opt/fetu/app/modules` (или `app/modules`), Windows — в `modules/`
  рядом с `fetu.exe`, macOS — в `Fetu.app/Contents/Resources/modules`.
  `ModuleExecutableResolver` на desktop также ищет `FETU_MODULES_DIR` и
  `FETU_<MODULE>_BIN`. На Android разрешён только
  `nativeLibraryDir/lib<module>.so`: env и записываемые каталоги игнорируются,
  чтобы не нарушать запрет Android 10+ на запуск кода из app data.
- Play AAB собирается с `useLegacyPackaging = true`: merged manifest содержит
  `extractNativeLibs="true"`, поэтому `libolcrtc.so` и `libstormdns.so`
  извлекаются в `nativeLibraryDir`, а конфигурация бандла сохраняет
  `PAGE_ALIGNMENT_16K`. `verify_android_release.ps1` отклоняет AAB без
  `extractNativeLibs=true`, без обоих модулей или без 16-КБ выравнивания.
- В пакеты и приложение включены `NOTICE` и тексты лицензий
  (`assets/licenses/`), они же зарегистрированы на странице открытых
  лицензий Flutter.

### Ограничения

- Android `armeabi-v7a` (32-битные TV): бинарники модулей не собираются,
  модульные протоколы недоступны; встроенные протоколы работают.
- Android cold restore: если в vault сохранён конфиг с loopback `socks`
  outbound модуля, `FetuVpnService.restartFromVaultLocked` не поднимает TUN
  вслепую (sidecar-процесс мог умереть после перезагрузки) и возвращает
  `VPN_RESTORE_MODULE_REQUIRED`; пользователь открывает Fetu и подключается
  заново.
- macOS-приложение в релизе не подписано; при переходе на подпись/нотаризацию
  вложенные бинарники модулей в `Contents/Resources/modules` нужно подписывать
  вместе с приложением.
- XDRIVE/S3 не реализуется в рамках одного ядра `sing-box-lx`.
- **Ручная проверка на реальном Android-устройстве:** локальные unit-тесты,
  `sing-box check` и проверка собранного AAB подтверждают структуру правил и
  наличие извлечённых библиотек. Запуск `Process.start(nativeLibraryDir/...)`
  и фактическое сопоставление `process_name`/`package_name` на телефоне
  Android 10+ ещё нужно проверить (см. `docs/BACKLOG.md`).
