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
1.14.10-lx.60` без отдельного рантайма.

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

Каркас рантайма реализован в `lib/core/transports/` и
`lib/features/transports/services/`:

- `TransportDescriptor.backend == TransportBackend.module` + `moduleId`,
  платформы, Android ABI, `TransportSafetyPolicy` (allowlist полей, запрет
  listen-полей, ключи для редактирования) и `TransportLifecycleProfile`
  (`startupBudget`, `readyProbeTimeout`, `healthInterval`, `deadEndWindow`).
- `TransportModuleRuntime` — платформенный контракт: `start` поднимает sidecar
  на loopback-порту и возвращает `TransportModuleEndpoint`, `stop`/`dispose`
  освобождают ресурсы, `watch`/`statusOf` отдают состояние.
- `LocalProcessModuleRuntime` — desktop-реализация через дочерний процесс:
  выделяет `127.0.0.1:<ephemeral>`, пишет файлы конфигурации с правами
  `0600` в приватную директорию, проверяет процесс, порт и SOCKS5-handshake,
  соблюдает `startupBudget`, при падении процесса переводит статус в `failed`
  с редактированным хвостом логов и удаляет временные файлы.
- `ModuleConfigGuard` — проверка allowlist, запрет `listen`/`bind`-полей из
  профиля и редактирование секретов в ошибках; `ModuleLogRedactor` потоково
  удерживает возможные префиксы секретов между чанками stdout/stderr, чтобы
  секрет не попал в `logTail` при разделении TCP/pipe-потока.

Что ещё не подключено: конкретные адаптеры OlcRTC/StormDNS, упаковка их
бинарников в Android/desktop-сборки и платформенный супервизор в
`FetuVpnService`/Go-службе. XDRIVE/S3 не реализуется в рамках одного ядра
`sing-box-lx`.
