# Fetu Providers API

**Спецификация подписок Fetu · Contract v2**

Руководство для владельцев VPN-сервисов и разработчиков панелей: как отдать клиенту **Fetu** список серверов, правила маршрутизации, брендинг и личный кабинет.

> [!NOTE]
> Все расширенные блоки **необязательны**. Минимальная подписка — это название и список узлов. Остальное провайдер включает по мере необходимости, а отсутствующие поля клиент заполняет безопасными значениями по умолчанию. Новые поля только добавляются, старые не удаляются: подписка версии 2 остаётся рабочей.

---

## Содержание

1. [Быстрый старт](#1-быстрый-старт)
2. [Как клиент получает подписку](#2-как-клиент-получает-подписку)
3. [Структура JSON v2](#3-структура-json-v2)
4. [Узлы и протоколы](#4-узлы-и-протоколы-nodes)
5. [Раздельное туннелирование и `.srs`](#5-раздельное-туннелирование-и-srs-featuressplit_tunnel)
6. [Каскады](#6-каскады-featurescascade)
7. [Сеть, DNS и проверка связи](#7-сеть-dns-и-проверка-связи)
8. [Брендинг и умный выбор](#8-брендинг-и-умный-выбор-branding)
9. [Личный кабинет (`cabinet`)](#9-личный-кабинет-cabinet)
10. [Cabinet API: управление устройствами](#10-cabinet-api-управление-устройствами)
11. [Готовые панели: заголовки ответа](#11-готовые-панели-заголовки-ответа)
12. [Готовые панели и URI-списки](#12-готовые-панели-и-uri-списки)
13. [Лимиты и безопасность](#13-лимиты-и-безопасность)
14. [Что не поддерживается](#14-что-не-поддерживается)
15. [Чек-лист провайдера](#15-чек-лист-провайдера)

---

## 1. Быстрый старт

Fetu понимает два класса форматов подписки:

| Формат | Для чего | Возможности |
|---|---|---|
| **JSON v2** (рекомендуется) | Свой бэкенд или адаптер к панели | Failover, каскады, разные адреса на канал, `.srs`-пакеты, брендинг, кабинет |
| **Готовые форматы панелей** (`sing-box` JSON, `Xray` JSON, `Clash/Mihomo` YAML, **URI-список** `vless://` / `hysteria2://` и др., в том числе в Base64) | Мгновенная совместимость с Remnawave, 3x-UI, S-UI, Marzban | Серверы, автоматическая склейка каналов одного сервера + профиль из HTTP-заголовков (без `.srs`, каскадов и `cabinet`) |

Минимальная рабочая подписка JSON v2:

```json
{
  "version": 2,
  "name": "MyVPN",
  "nodes": [
    {
      "id": "nl-1",
      "name": "Нидерланды",
      "country": "NL",
      "domains": [{ "address": "nl1.example.com" }],
      "protocols": [
        { "type": "hysteria2", "port": 443, "password": "secret", "tls_sni": "nl1.example.com" }
      ]
    }
  ]
}
```

Отдайте этот JSON по `https://`-адресу, пользователь вставит ссылку (или отсканирует QR-код), и серверы появятся в списке.

---

## 2. Как клиент получает подписку

### Запрос

Клиент делает `GET` на ссылку подписки и добавляет заголовки устройства (формат совместим с панелями Remnawave/Happ):

| Заголовок | Значение |
|---|---|
| `x-hwid` | Случайный идентификатор установки приложения (не привязан к железу) |
| `x-device-os` | `Android`, `Windows`, `iOS`, `macOS`, `Linux` |
| `x-ver-os` | Версия операционной системы |
| `x-device-model` | `Fetu` |

Идентификатор позволяет панели считать устройства и применять лимиты тарифа.

### Ответ

- Допустим только `https://` (`http://` разрешён лишь в отладочных сборках).
- Размер ответа не более **8 МБ**.
- До **3 попыток** с короткой паузой; при `429`/`503` клиент уважает `Retry-After` (не более 5 секунд).
- Таймаут подключения 10 с, таймаут загрузки 20 с.
- Если задан `update.fallback_urls`, клиент пробует резервные адреса, когда основной домен недоступен.

### Автообновление

| Параметр | Откуда берётся | По умолчанию |
|---|---|---|
| Интервал | `update.interval` (секунды) или заголовок `Profile-Update-Interval` (часы) | 3600 с |
| Минимум | Меньшие значения поднимаются до 300 с | 300 с |
| После сбоя | Повтор через 2 → 5 → 15 → 30 минут | — |

Ручной интервал, выбранный пользователем в настройках, важнее значения провайдера.

---

## 3. Структура JSON v2

```json
{
  "version": 2,
  "name": "MyVPN",
  "description": "Fast & Private VPN",
  "created_at": "2026-11-30T08:00:00Z",
  "expire_at": "2027-01-01T00:00:00Z",
  "update": {
    "url": "https://sub.example.com/u/token",
    "fallback_urls": ["https://sub-b.example.net/u/token"],
    "interval": 3600
  },
  "nodes": [],
  "features": {
    "split_tunnel": {},
    "cascade": {},
    "network_hints": {},
    "dns": {},
    "health_check_urls": []
  },
  "branding": {},
  "cabinet": {}
}
```

### Корневые поля

| Поле | Тип | Обязательно | Описание |
|---|---|:---:|---|
| `version` | `int` | да | Не меньше `2` |
| `name` | `string` | да | Название подписки |
| `nodes` | `array` | да | Узлы (от 1 до 200) |
| `description` | `string` | нет | Описание |
| `created_at` | `ISO 8601` | нет | Дата создания |
| `expire_at` | `ISO 8601` | нет | Срок действия. Истёкшая подписка отклоняется |
| `update` | `object` | нет | Настройки автообновления (см. ниже) |
| `features` | `object` | нет | Маршрутизация, каскады, DNS, подсказки сети |
| `branding` | `object` | нет | Название, логотип, ссылки, умный выбор |
| `cabinet` | `object` | нет | Дашборд профиля (рекомендуется, раздел 9) |
| `account`, `announcements`, `provider_custom_cards`, `node_badges_catalog`, `developer_meta` | `object` / `array` | нет | Прежние блоки кабинета (раздел 9.7) |

### Блок `update`

| Поле | Тип | Описание |
|---|---|---|
| `url` | `string` | Адрес обновления подписки |
| `fallback_urls` (или `mirrors`) | `string[]` | Резервные адреса |
| `interval` | `int` | Интервал автообновления, секунды |
| `signature_public_key` | `string` | Публичный ключ Ed25519 (Base64). Зарезервирован: поле читается и сохраняется, но проверка подписи пока не включена |

> [!IMPORTANT]
> Клиент **универсален**: состав протоколов определяет провайдер. Узел может содержать один протокол или несколько, только UDP или только TCP. Узлы без единого протокола пропускаются; если пригодных узлов не осталось, подписка отклоняется. В приложении нет зашитых серверов: узлы приходят только из вашей подписки.

---

## 4. Узлы и протоколы (`nodes[]`)

### Поля узла

| Поле | Тип | Описание |
|---|---|---|
| `id` | `string` | Стабильный идентификатор (для каскадов и привязок) |
| `name` | `string` | Отображаемое имя |
| `country` | `string` | Код страны, например `DE` |
| `city` | `string` | Город |
| `domains[]` | `array` | Адреса входа (домены и IP) |
| `entries[]` | `array` | Входы узла: основной каскад, резервный, прямой (см. ниже) |
| `protocols[]` | `array` | Протоколы узла (до 8) |
| `badges` | `string[]` | Идентификаторы бейджей из `node_badges_catalog` |
| `load_percent` (или `load`) | `number` | Загрузка сервера, 0–100. Учитывается в умном выборе |
| `weight` | `number` | Вес узла в балансировке, больше 0 |
| `ip_type` | `string` | Тип выходного IP: `residential`, `isp`, `datacenter` |
| `domain_rotation` | `object` | Настройки ротации доменов |

Метрики можно передавать и вложенным объектом `metrics: { load_percent, weight, ip_type }`.

> [!IMPORTANT]
> **Один физический сервер — один узел.** Все протоколы и транспорты этого сервера перечисляются в
> его `protocols[]` — клиент покажет одну строку сервера и выпадающий выбор канала (**Канал подключения**)
> одинаково и в простом, и в расширенном режиме. Не отдавайте один сервер несколькими узлами с суффиксами
> в `name` («• REALITY», «• TCP»): иначе пользователь увидит дубли в списке вместо переключателя каналов.
> Если у одного канала свой адрес входа (например, CDN-домен для XHTTP или WebSocket при прямом IP
> для Hysteria 2 / Reality TCP), задайте поле `address` прямо внутри элемента `protocols[]`.
> Название узла должно описывать локацию сервера (страна, город), а не протокол.

### Входы узла (`entries[]`)

Если один выходной узел доступен через несколько входов (каскады, мосты, прямой вход),
перечислите их в `entries[]`. У разных входов обычно разные порты, поэтому вход — это
пара «адрес + порты по протоколам».

```json
"entries": [
  { "id": "cascade-a", "address": "entry1.example.com", "priority": 1, "status": "active",
    "ports": { "hysteria2": 8448, "anytls": 8448 } },
  { "id": "cascade-b", "address": "entry2.example.com", "priority": 2, "status": "backup",
    "ports": { "hysteria2": 9448, "anytls": 9448 } },
  { "id": "direct",    "address": "exit.example.com",   "priority": 3, "status": "fallback",
    "ports": { "hysteria2": 8443, "anytls": 8443 } }
]
```

| Поле | Описание |
|---|---|
| `id` | Идентификатор входа — для диагностики и памяти клиента |
| `address` | Адрес входа (домен или IP) |
| `priority` | Чем меньше число, тем раньше вход внутри статуса |
| `status` | `active` (основной) → `backup` → `fallback` (последний рубеж) |
| `ports` | Порт каждого протокола на этом входе; ключ — `type` протокола. Нет ключа — берётся `protocols[].port` |

- `protocols[]`, `sni`, пароли и ключи **не дублируйте**: они общие для всех входов.
- `domains[]` оставляйте как есть — это основной адрес входа.
- Битые записи (пустой адрес, порт вне 1–65535) клиент отбрасывает.
- **SNI должен быть одинаковым на всех входах узла.** Если SNI зависит от входа, не
  передавайте `entries[]`: клиент пока не умеет менять SNI при смене входа.

> [!NOTE]
> `entries[]` **не заменяет** `features.cascade.relays`. Если вход пересылает трафик
> прозрачно (DNAT, мост, WireGuard-звено на сервере), не заполняйте `relays`: клиент
> построит лишнюю прокси-цепочку, которой на сервере нет. `relays` — только для
> настоящих прокси-каскадов, где клиент сам подключается ко входному прокси.

### Адреса (`domains[]`)

```json
"domains": [
  { "address": "fra1.example.com",   "priority": 1, "type": "domain", "status": "active" },
  { "address": "fra1-b.example.com", "priority": 2, "type": "domain", "status": "backup" },
  { "address": "203.0.113.10",       "priority": 3, "type": "ip",     "status": "fallback" }
]
```

| Поле | Значения |
|---|---|
| `status` | `active` (основной) → `backup` → `fallback` (последний шанс, обычно IP) |
| `type` | `domain` или `ip` |
| `priority` | Чем меньше число, тем выше приоритет внутри статуса |

### Протоколы (`protocols[]`)

```json
[
  {
    "type": "hysteria2",
    "port": 443,
    "priority": 1,
    "password": "secret",
    "tls_sni": "nl1.example.com"
  },
  {
    "type": "vless",
    "port": 443,
    "priority": 2,
    "uuid": "11111111-2222-3333-4444-555555555555",
    "flow": "xtls-rprx-vision",
    "reality": {
      "server_name": "www.microsoft.com",
      "public_key": "<reality-public-key>",
      "short_id": "a1b2c3d4",
      "fingerprint": "chrome"
    }
  },
  {
    "type": "vless",
    "address": "nl1-cdn.example.com",
    "port": 443,
    "priority": 3,
    "uuid": "11111111-2222-3333-4444-555555555555",
    "transport": "xhttp",
    "mode": "auto",
    "path": "/xhttp",
    "host": "nl1-cdn.example.com",
    "tls_sni": "nl1-cdn.example.com"
  }
]
```

Канал внутри узла определяется парой **`type` + `transport`**: например, `vless` (`tcp`/Vision) и `vless` (`xhttp`) в одном `protocols[]` отображаются как два отдельных канала (`VLESS Reality` и `VLESS XHTTP`) и имеют независимые настройки адреса.

Общие поля элемента `protocols[]`:

| Поле | Тип | Описание |
|---|---|---|
| `type` | `string` | Идентификатор протокола (см. таблицу ниже) |
| `port` | `int` | Порт канала (`1–65535`) |
| `priority` | `int` | Приоритет в failover (меньше = выше; ниже приоритета идут каналы вроде TLS/CDN, выше — UDP и прямой Reality) |
| `address` | `string` | Необязательный домен/IP только для этого канала (например, CDN-вход для `xhttp` или `ws`). Если не указан — используется `domains[]` / `entries[]` узла |

Остальные поля (пароли, ключи, SNI, параметры транспорта и т.д.) можно класть рядом с `type` либо внутрь объекта `credentials`. Блоки `reality` и `obfuscation` задаются отдельными объектами.

| `type` | Транспорт | Роль в failover | Ключевые поля |
|---|---|---|---|
| `hysteria2` | UDP / QUIC | 1-й эшелон, скорость | `password`, `tls_sni`, `up_mbps`, `down_mbps`, `server_ports`, `hop_interval`, `alpn`, `tls_insecure`; обфускация: `"obfuscation": { "type": "salamander", "password": "…" }` |
| `amneziawg` | UDP | 1-й эшелон | `private_key`/`client_private_key`, `peer_public_key`/`server_public_key`, `local_address`, `jc`, `jmin`, `jmax`, `s1`–`s4`, `h1`–`h4`, `i1`–`i5`, `id`, `ip`, `ib`, `header_protection_key` |
| `vless` | TCP | 2-й эшелон, стелс | `uuid`, `flow`, `transport` (`tcp`/`raw`/`ws`/`grpc`/`http`/`httpupgrade`/`xhttp`), `mode`, `xmux`, `x_padding_bytes`, `path`, `host`, `service_name`, `tls_sni`, `utls_fingerprint`, `tls_fragment`, `tls_record_fragment`; с блоком `reality` (`key_share`, `client_version`) работает как **VLESS Reality** |
| `anytls` | TCP | Стелс | `password`, `tls_sni`, `idle_session_check_interval`, `idle_session_timeout`, `min_idle_session` |
| `naive` | TCP / QUIC (HTTP/2–3, Cronet) | 3-й эшелон | `username`, `password`, `tls_sni`, `quic`, `quic_congestion_control`, `insecure_concurrency` |
| `mieru` | TCP | 4-й эшелон | `username`, `password`, `transport` |
| `tuic` | UDP / QUIC | Скорость | `uuid`, `password`, `congestion_control`, `udp_relay_mode`, `zero_rtt_handshake` |
| `shadowtls` | TCP | Стелс | `shadowtls_password`, `shadowtls_version`, `tls_sni` |
| `shadowsocks` | TCP / UDP | Совместимость | `method`, `password`, `plugin`, `plugin_opts` |
| `vmess` | TCP | Совместимость | `uuid`, `alter_id`, `security`, `transport` (включая `xhttp`), `tls_enabled` |
| `wireguard` | UDP | Совместимость | `private_key`, `peer_public_key`, `pre_shared_key`, `local_address`, `mtu`, `reserved` |

> [!NOTE]
> Рекомендуемый порядок эшелонов: UDP (`hysteria2` / `amneziawg`) → `vless` Reality → `anytls` → `naive` → `mieru`. Если у узла несколько протоколов/транспортов, пользователь выбирает нужный канал в списке, а режим **«Авто»** делает failover по доступным (с приоритетом прямого `vless` Reality перед обычным `vless` TLS/CDN). В текущем ядре `sing-box-lx v1.14.9-lx.56` поддержаны `amneziawg` 2.0/3.x, `xhttp` и нативный `naive` (Cronet); `mieru` заложен в контракт заранее (при генерации конфига отклоняется и пропускается при failover). Протокол **`trojan` не поддерживается** и при разборе сторонних подписок игнорируется.

---

## 5. Раздельное туннелирование и `.srs` (`features.split_tunnel`)

Провайдер может задать маршрутизацию по умолчанию и поставлять автообновляемые бинарные наборы правил (`sing-box-lx` / `sing-box rule-set`, формат `.srs`).

```json
{
  "features": {
    "split_tunnel": {
      "enabled": true,
      "default_mode": "smart",
      "default_action": "proxy",
      "region": "RU",
      "bypass_local_network": true,
      "split_dns": true,
      "rule_sets": [
        {
          "id": "provider-unblock",
          "name": "Обход блокировок",
          "url": "https://cdn.example.com/rules/unblock.srs",
          "backup_urls": ["https://mirror.example.net/rules/unblock.srs"],
          "action": "proxy",
          "region": "RU",
          "sha256": "<optional-hex-sha256>",
          "max_size_kb": 4096,
          "update_interval_sec": 86400,
          "enabled_by_default": true,
          "optional": true
        }
      ],
      "rules": [
        { "name": "Точечные исключения", "type": "domain_suffix", "patterns": ["example-bank.com"], "action": "direct" }
      ]
    }
  }
}
```

### Поля `split_tunnel`

| Поле | Тип | Описание |
|---|---|---|
| `enabled` | `bool` | Включает правила провайдера по умолчанию |
| `default_mode` | `string` | Подсказка режима: `smart`, `global`, `selective` |
| `default_action` | `string` | `proxy` или `direct` |
| `region` | `string` | Регион: `RU`, `TR`, `IR`, `CN`, `KZ`, `BY`, `AE`, `GLOBAL` |
| `bypass_local_network` | `bool` | Не заворачивать в туннель локальную сеть |
| `split_dns` | `bool` | Split-DNS для ресурсов с `direct` |
| `rule_sets[]` | `array` | Бинарные `.srs`-пакеты (рекомендуются для списков более 50 записей) |
| `rules[]` | `array` | Компактные инлайн-правила |

### Поля `rule_sets[]`

| Поле | Описание |
|---|---|
| `id` | Идентификатор набора (также принимается `tag`) |
| `url` | Основной адрес `.srs`, только `https://` |
| `backup_urls` (или `mirrors`) | Зеркала, до 6 адресов вместе с основным |
| `action` | `proxy` или `direct` (также принимается `outbound`) |
| `region` | Подсказка региона |
| `sha256` | Контрольная сумма файла (проверяется, если передана) |
| `max_size_kb` | Лимит размера. По умолчанию 4096, потолок 15360 |
| `update_interval_sec` | Период обновления |
| `enabled_by_default` | Включён ли набор по умолчанию (по умолчанию `true`) |
| `optional` | Может ли пользователь отключить набор (по умолчанию `true`) |
| `name`, `description` | Подписи в интерфейсе |

### Инлайн-правила (`rules[]`)

| Поле | Значения |
|---|---|
| `type` | `domain_exact` (или `domain`), `domain_suffix`, `domain_keyword`, `ip_cidr`, `geoip`, `process` (или `package_name`) |
| `patterns` | Массив значений |
| `action` | `proxy` или `direct` |

Инлайн-правил не более **500**. Для больших списков используйте `.srs`.

### Как клиент обрабатывает `.srs`

1. **Зеркала.** Пробуется `url`, затем по очереди `backup_urls`.
2. **Кэш и целостность.** `If-None-Match` (`ETag`), проверка `sha256`, поток с обрывом при превышении лимита, атомарная запись (`.tmp`, затем `rename`). `http://` отклоняется.
3. **Защита памяти.** Лимит размера ограничивает набор; на iOS потолок ещё ниже (2048 КБ).
4. **Last-Known-Good.** При сбое сети или блокировке CDN работает последний удачный кэш. Как только VPN подключился, неудавшиеся наборы докачиваются через туннель и применяются без разрыва соединения.
5. **Приоритет пользователя.** Подсказки `default_mode` и `region` действуют до первого ручного изменения; личные исключения пользователя всегда выше правил провайдера.

### Сборка `.srs` на стороне провайдера

```bash
sing-box rule-set compile unblock.json -o unblock.srs
sha256sum unblock.srs
```

> [!TIP]
> Настройте сервер или CDN так, чтобы он отдавал заголовок `ETag`. Тогда при отсутствии изменений клиент получает `304 Not Modified` и не скачивает ни байта.

---

## 6. Каскады (`features.cascade`)

Каскад — это входные релеи, через которые пользователь попадает на выходные узлы. Клиент сам переключается на резервный релей, если текущий упал.

> [!WARNING]
> Этот блок — только для **настоящих прокси-каскадов**: клиент подключается ко
> входному прокси, а выходной узел указывает через `detour` (цепочка outbounds в
> `sing-box-lx`). Если вход пересылает трафик прозрачно (DNAT, мост, WireGuard-звено на
> сервере, отдельный IP на входе) — **не заполняйте `relays`**. Клиент построит
> лишнюю цепочку через прокси, которой на сервере нет. Для прозрачных входов
> используйте `nodes[].entries[]`.

```json
{
  "features": {
    "cascade": {
      "enabled": true,
      "topology_mode": "auto_mesh",
      "client_auto_failover": true,
      "relays": [
        {
          "id": "entry-1",
          "name": "Entry 1",
          "country": "SE",
          "priority": 1,
          "domains": ["entry1.example.com"],
          "backup_relay_ids": ["entry-2"],
          "attached_exit_nodes": ["de-fra-1"],
          "protocols": [{ "type": "vless", "port": 443 }]
        }
      ]
    }
  }
}
```

| Поле | Описание |
|---|---|
| `enabled` | Включает каскады (по умолчанию `false`) |
| `topology_mode` | `auto_mesh`, `isolated` или `single` |
| `client_auto_failover` | Разрешить клиенту самому переключаться на резервный релей (по умолчанию `true`) |
| `relays[]` | Входные релеи |
| `relays[].backup_relay_ids` | Резервные релеи для переключения |
| `relays[].attached_exit_nodes` | Идентификаторы выходных узлов, привязанных к релею |
| `relays[].protocols` | Любой набор поддерживаемых протоколов |

Режимы `topology_mode`:

| Режим | Поведение |
|---|---|
| `auto_mesh` | Автоматический failover по `backup_relay_ids` и доступным релеям |
| `isolated` | Строгая привязка выходных узлов к указанным релеям |
| `single` | Один входной релей |

---

## 7. Сеть, DNS и проверка связи

### 7.1 Подсказки сети (`features.network_hints`)

Рекомендации по протоколу и MTU для разных условий подключения.

```json
{
  "features": {
    "network_hints": {
      "enabled": true,
      "rules": [
        { "network_type": "cellular", "recommended_protocol": "vless", "port": 443, "mtu": 1360 },
        { "network_type": "cellular", "carrier": "turkcell", "recommended_protocol": "naive", "port": 8443, "mtu": 1380 },
        { "network_type": "wifi", "recommended_protocol": "hysteria2", "port": 443, "mtu": 1500 }
      ]
    }
  }
}
```

| Поле | Значения |
|---|---|
| `network_type` | `wifi`, `cellular`, `ethernet` |
| `carrier` | Шаблон названия оператора |
| `recommended_protocol` | Тип протокола из таблицы раздела 4 |
| `port`, `mtu` | Рекомендуемые значения |

Подсказки применяются при смене сети без разрыва соединения. Если пользователь закрепил протокол или MTU вручную, его выбор **всегда приоритетнее**.

### 7.2 DNS подписки (`features.dns`)

```json
{
  "features": {
    "dns": {
      "primary": "https://dns.example.com/dns-query",
      "fallback": "https://dns.quad9.net/dns-query",
      "label": "Provider Shield DNS"
    }
  }
}
```

- Режим пользователя **«Всегда мой DNS»** переопределяет DNS подписки.
- В режиме **«Из подписки (если задан)»** применяются `primary` и `fallback`; если `fallback` не указан, клиент подставляет резерв из встроенного каталога.

### 7.3 Проверка связи (`features.health_check_urls`)

```json
{
  "features": {
    "health_check_urls": [
      "https://probe.example.com/generate_204"
    ]
  }
}
```

Адреса работают в двух ролях.

**1. Своя точка «жив ли интернет».** Когда все каналы узла перестали отвечать, клиент должен понять: умер сервер или у пользователя пропал интернет. От этого зависит, показать ошибку или ждать. Проверка идёт в три слоя по порядку:

| Слой | Что проверяется | Кто отвечает |
|---|---|---|
| 1 | Независимые сетевые точки: три российских сайта из разных сетей (Яндекс, VK, Ozon) и два зарубежных резолвера (Cloudflare, Google), TCP 443 | клиент |
| 2 | Состояние ОС Android на физической сети: подтверждён ли выход в интернет | система |
| 3 | Ваша точка: `health_check_urls`, а если их нет — домен подписки и его зеркала | вы |

Интернет считается живым, если ответил хотя бы один слой. Блокировка одного домена больше не выглядит как «интернета нет». Слой 1 собран так, чтобы работать в России: российские сайты из разных сетей отвечают, когда зарубежный адрес недоступен, а два зарубежных резолвера страхуют пользователей вне РФ. Проверка идёт только по IP-адресам: имя домена пришлось бы разрешать через DNS, а при мёртвом туннеле DNS уходит в туннель и молчит.

Если сеть требует авторизации на портале (Captive Portal — гостиница, аэропорт, метро), клиент считает, что интернета нет, и не рвёт туннель: до входа в сеть интернета действительно нет. Порталом в этом случае занимается отдельный механизм приложения.

Что важно для слоя 3: клиент открывает **TCP-соединение** к хосту и порту адреса в обход туннеля. Порт берётся из самого адреса: `https://` → 443, `http://` → 80, явный порт — как указано. Содержимое ответа не требуется — достаточно, чтобы порт принимал соединения. Домен должен быть доступен из сетей, где находятся ваши пользователи.

Ваша точка может только подтвердить интернет, но не опровергнуть: если она не ответила, клиент не считает это отсутствием интернета — домен может быть заблокирован или панель может лежать. На Android имя домена разрешается через DNS физической сети в обход туннеля; на iOS и настольных ОС — системным резолвером, то есть через туннель, поэтому при мёртвом туннеле ваша точка там может не ответить.

Если `health_check_urls` не заданы, клиент берёт домен, по которому пользователь получил подписку (основной и резервные из `update.fallback_urls`) — дополнительно ничего делать не нужно. Клиент использует не больше трёх точек: сначала `health_check_urls`, затем домены подписки.

**2. Проверка трафика через туннель.** Те же адреса клиент запрашивает через работающий туннель — ответ должен быть `200` или `204`.

Рекомендации:

- укажите 1–2 адреса на своём домене или на домене, который не блокируется в странах ваших пользователей;
- не указывайте только зарубежные домены: если они заблокированы у пользователя, слои 1–2 останутся в силе, но своя точка работать не будет;
- адрес должен отвечать быстро: на Android у клиента 3 секунды на точку целиком, включая разрешение имени; на других платформах — 3 секунды на соединение.

### 7.4 Тяжёлая проверка связи (`features.heavy_check_urls`)

```json
{
  "features": {
    "heavy_check_urls": [
      "https://probe.example.com/heavy?bytes=32768"
    ]
  }
}
```

Адрес должен отдавать **не меньше 32 КБ** случайных байт с заголовком
`Cache-Control: no-store`.

**Зачем.** В России соединение проходит рукопожатие, отдаёт первые 14–24 КБ и замирает
без обрыва. Пустой проверочный запрос (204) через такой канал проходит — клиент
показывает «Подключено», а трафика нет. Тяжёлая проверка скачивает объём и отличает
живой канал от замершего.

- Клиент делает тяжёлую проверку при подключении и редко во время работы (примерно раз
  в 5 минут), а не постоянно: 32 КБ на каждую проверку — это сотни мегабайт в сутки.
- Если адресов нет, работает обычная лёгкая проверка — как раньше.
- Адреса должны быть `https`, отдавать тело без сжатия и не требовать авторизации.
- Не используйте адреса, которые CDN отдаёт с `Content-Encoding: gzip`: сжатые 32 КБ
  на проводе могут оказаться меньше порога.

---

## 8. Брендинг и умный выбор (`branding`)

```json
{
  "branding": {
    "app_name": "MyVPN",
    "company_name": "MyVPN Ltd",
    "description": "Fast & Private VPN",
    "message": "Плановые работы завершены",
    "logo": {
      "url": "https://cdn.example.com/logo-light.png",
      "dark_url": "https://cdn.example.com/logo-dark.png"
    },
    "links": {
      "telegram": "https://t.me/myvpn_news",
      "bot": "https://t.me/myvpn_bot",
      "website": "https://example.com",
      "support": "https://t.me/myvpn_support",
      "buy": "https://example.com/billing",
      "custom": [{ "icon": "discord", "label": "Discord", "url": "https://discord.gg/myvpn" }]
    },
    "terms_url": "https://example.com/terms",
    "privacy_url": "https://example.com/privacy",
    "features": {
      "smart_selection": {
        "enabled": true,
        "url": "https://api.example.com/v1/best-node",
        "hide_node_ids": ["autopilot"]
      }
    }
  }
}
```

| Поле | Описание |
|---|---|
| `app_name`, `company_name`, `description` | Названия и описание сервиса |
| `message` | Короткое сообщение провайдера |
| `logo.url`, `logo.dark_url` | Логотипы для светлой и тёмной темы |
| `links.telegram`, `bot`, `website`, `support`, `buy` | Кнопки на главном экране |
| `links.custom[]` | Дополнительные ссылки: `icon`, `label`, `url` |
| `terms_url`, `privacy_url` | Юридические документы |
| `features.smart_selection` | Умный выбор сервера (ниже) |

### Умный выбор сервера

`branding.features.smart_selection` может быть объектом или прежним коротким видом (`"smart_selection": true` плюс `"smart_selection_url"`; при `true` без адреса работает встроенный локальный скоринг).

| Поле | Тип | Описание |
|---|---|---|
| `enabled` | `bool` | Показывать ли кнопку «Умный выбор» (по умолчанию `true`) |
| `url` | `string` | Endpoint рекомендации провайдера |
| `hide_node_ids` | `string[]` | Узлы-заглушки (например, «Автопилот»), которые нужно скрыть из ручного списка |

Если `hide_node_ids` не указан, клиент сам прячет узел-заглушку по служебному `id` (`auto`, `autopilot`, `smart`, `best`, `best_node`), бейджу или названию («Автопилот», «Умный выбор», «Лучший сервер» и т.п.). Явный список надёжнее, поэтому лучше указывать его.

**Обмен с endpoint.** Клиент отправляет `POST` (при ответе 4xx повторяет запрос как `GET`):

```json
{
  "candidates": [
    { "id": "de-1", "host": "de1.example.com", "country": "DE",
      "protocols": ["hysteria2", "vlessReality"], "rtt_ms": 32 }
  ],
  "network": { "kind": "cellular" },
  "app": { "version": "1.0.0" }
}
```

Ответ:

```json
{
  "server_id": "de-1",
  "protocol": "vlessReality",
  "reason_text": "Свободнее на 40%",
  "ttl_sec": 120
}
```

- `server_id` должен быть одним из `candidates[].id`.
- `protocol` — **подсказка, а не приказ**: клиент ставит этот канал первым, но вправе отступить при блокировке.
- `reason_text` показывается на кнопке умного выбора.
- `ttl_sec` — время кэша рекомендации: внутри TTL запросов нет.
- Если endpoint недоступен, клиент молча использует локальный скоринг (Real-Delay, потери, состояние сети).

---

## 9. Личный кабинет (`cabinet`)

Блок `cabinet` описывает экран профиля. Провайдер говорит, **что** показать (статус, плитки, сообщения, ссылки, кнопки), а приложение само решает, **как** это нарисовать. Цвета, картинки и код от провайдера не принимаются.

> [!TIP]
> Любой элемент с ошибкой молча отбрасывается, остальные остаются. Кривой блок не ломает подписку.

> [!NOTE]
> Полная спецификация (таблица каждого поля, лимиты, чек-лист, типичные ошибки): [docs/reference/ФОРМАТ_КАБИНЕТА.md](docs/reference/ФОРМАТ_КАБИНЕТА.md). Машинная схема: [docs/schemas/fetu-cabinet.schema.json](docs/schemas/fetu-cabinet.schema.json). Готовые примеры: [минимальный](docs/examples/cabinet.minimal.json), [полный](docs/examples/cabinet.full.json), [заголовки панелей](docs/examples/cabinet.panel-headers.md).

```json
{
  "cabinet": {
    "schema": 1,
    "title": { "ru": "Тариф Pro", "en": "Pro plan" },
    "status": { "code": "active" },
    "expire_at": "2027-01-01T00:00:00Z",
    "metrics": [
      { "id": "traffic", "type": "traffic", "used_bytes": 10737418240, "limit_bytes": 107374182400, "reset_at": "2027-01-01T00:00:00Z" },
      { "id": "devices", "type": "devices", "used": 2, "limit": 5 },
      { "id": "balance", "type": "text", "label": "Баланс", "value": "$12.00", "icon": "wallet" },
      { "id": "ref", "type": "text", "label": "Реферальный код", "value": "MYVPN-42", "copy_value": "MYVPN-42", "icon": "gift" }
    ],
    "messages": [
      {
        "id": "ann-1",
        "tone": "info",
        "title": "Новые узлы",
        "text": "Добавлен Франкфурт с поддержкой Hysteria 2.",
        "placement": ["home", "profile"],
        "dismissible": true,
        "expires_at": "2027-02-01T00:00:00Z",
        "action": { "label": "Подробнее", "url": "https://example.com/news" }
      }
    ],
    "links": [
      { "id": "site", "label": "Личный кабинет", "url": "https://example.com/account", "icon": "site" },
      { "id": "tg", "label": "Telegram", "url": "https://t.me/myvpn_news", "icon": "telegram" }
    ],
    "actions": [
      { "id": "renew", "type": "open_url", "label": "Продлить", "url": "https://example.com/billing", "style": "primary", "icon": "renew" },
      { "id": "devices", "type": "api", "label": "Устройства", "capability": "devices.list", "icon": "devices" }
    ],
    "api": {
      "base_url": "https://example.com/cabinet/v1",
      "capabilities": ["devices.list", "devices.rename", "devices.remove", "devices.issue"]
    }
  }
}
```

### 9.1 Корневые поля `cabinet`

| Поле | Описание |
|---|---|
| `schema` | Версия схемы (сейчас `1`). Более новая схема читается «как получится» |
| `title` | Заголовок плашки (название тарифа) |
| `status` | Статус аккаунта (9.2) |
| `expire_at` | Дата окончания |
| `metrics[]` | Плитки, до 8 |
| `messages[]` | Сообщения, до 5 |
| `links[]` | Ссылки, до 16 (повторы одного адреса убираются) |
| `actions[]` | Кнопки, до 6 |
| `api` | Cabinet API (раздел 10) |

### 9.2 Статус

Можно передать строкой (`"status": "active"`) или объектом `{ "code": "active", "label": "...", "tone": "success" }`. Если `tone` не указан, он выводится из кода:

| Код | Тон |
|---|---|
| `active`, `ok`, `paid` | `success` |
| `trial`, `pending` | `info` |
| `limited`, `expiring`, `grace` | `warning` |
| `expired`, `disabled`, `blocked`, `suspended`, `banned` | `danger` |
| прочие | `neutral` |

### 9.3 Плитки (`metrics[]`)

| `type` | Поля | Описание |
|---|---|---|
| `traffic` | `used_bytes`, `limit_bytes` (0 — безлимит), `reset_at`, `node_ids` (необяз.) | Полоса расхода трафика; отдельная плитка со своим `label` — отдельный лимит группы серверов (`node_ids` — справочная привязка к узлам, на отображение не влияет) |
| `devices` | `used`, `limit` (0 — без лимита) | Занятые устройства |
| `date` | `value` (ISO 8601) | Дата (срок, следующий платёж) |
| `text` | `value`, `copy_value` | Произвольный текст; по нажатию копируется `copy_value` |

Общие поля: `id`, `label`, `icon`, `tone`, `hint` (короткое пояснение под плиткой, ≤ 120 символов).

> **Отдельный трафик для белых списков («волшебные серверы»).** Отдельная плитка `traffic` с `label`, `icon: "magic"` и `hint` показывает расход, остаток и дату сброса **только в профиле** (главный экран не меняется); необязательный `node_ids` — справочная привязка к узлам, на отображение не влияет. Подробности и пример: [docs/reference/ФОРМАТ_КАБИНЕТА.md, раздел м](docs/reference/ФОРМАТ_КАБИНЕТА.md).

### 9.4 Сообщения (`messages[]`)

| Поле | Описание |
|---|---|
| `id` | Идентификатор: по нему запоминается скрытие пользователем |
| `title`, `text` | Заголовок и текст (нужен хотя бы один) |
| `tone` | `neutral`, `info`, `success`, `warning`, `danger` |
| `placement` | Где показывать: `home`, `profile` (по умолчанию оба) |
| `dismissible` | Можно ли скрыть (по умолчанию `true`) |
| `expires_at` | После этой даты сообщение не показывается |
| `action` | Кнопка-ссылка: `label`, `url` |

### 9.5 Ссылки и кнопки

**Ссылки** (`links[]`): `id`, `label`, `subtitle`, `url`, `icon`, `group`. Группы: `cabinet`, `support`, `social`, `docs`, `other`; если `group` не указана, она выводится из иконки.

**Кнопки** (`actions[]`):

| `type` | Поля | Действие |
|---|---|---|
| `open_url` | `url` | Открывает адрес во внешнем браузере (оплата, кабинет) |
| `api` | `capability` | Вызывает Cabinet API (сейчас: управление устройствами) |

Общие поля: `id`, `label`, `icon`, `style` (`primary` делает кнопку акцентной).

### 9.6 Тексты на нескольких языках

Любой текст (`title`, `label`, `text`, `value` и т.д.) можно передать строкой или картой «язык → текст»:

```json
"title": { "ru": "Тариф Pro", "en": "Pro plan", "*": "Pro" }
```

Выбор языка: точное совпадение (`pt-BR`) → основной язык (`pt`) → `*` (или `default`) → `en` → `ru` → первый доступный. Тексты показываются как простой текст: HTML и Markdown не поддерживаются, скрытые и управляющие символы вырезаются.

**Иконки.** Принимаются только имена из каталога приложения; неизвестное имя заменяется обычной иконкой ссылки:

`site`, `website`, `cabinet`, `account`, `bot`, `support`, `chat`, `faq`, `mail`, `phone`, `telegram`, `vk`, `discord`, `whatsapp`, `facebook`, `youtube`, `instagram`, `x`, `github`, `doc`, `terms`, `privacy`, `gift`, `referral`, `wallet`, `balance`, `card`, `pay`, `renew`, `devices`, `traffic`, `calendar`, `date`, `shield`, `star`, `info`, `download`, `tv`, `key`, `magic`, `whitelist`.

### 9.7 Прежние блоки (обратная совместимость)

Если `cabinet` не передан, клиент использует прежние корневые блоки. Для новых интеграций лучше `cabinet`, а явный `cabinet` всегда приоритетнее.

| Блок | Содержимое |
|---|---|
| `account` | `plan_name`, `status`, `expire_at`, `traffic { used_bytes, limit_bytes, reset_at }`, `devices { current_count, max_limit, manage_url }`, `billing { balance_formatted, auto_renew, renew_url, promo_code_available }` |
| `announcements[]` | `id`, `type` (`info`, `warning`, `critical`), `title`, `message`, `action_label`, `action_url`, `dismissible`, `expires_at` |
| `provider_custom_cards[]` | `id`, `title`, `subtitle`, `copy_value`, `action_url` (например, реферальные программы) |
| `node_badges_catalog` | Объект `id → { label, icon }` для бейджей узлов (`gaming`, `streaming`, ...) |
| `developer_meta` | Диагностика для расширенного режима: `config_generated_ms`, `backend_node`, `ab_test_group`, `recommended_ui_mode` (`simple` / `advanced` / `auto`); `diagnostic_webhook` (зарезервировано, отправка отключена) |

---

## 10. Cabinet API: управление устройствами

Необязательный API, который позволяет пользователю видеть и менять свои устройства прямо в приложении. Объявляется в `cabinet.api`. Подробное описание с примерами запросов и ответов: [docs/reference/CABINET_API.md](docs/reference/CABINET_API.md), схема OpenAPI: [docs/schemas/cabinet-api.openapi.yaml](docs/schemas/cabinet-api.openapi.yaml).

| Поле | Описание |
|---|---|
| `base_url` | Базовый адрес, например `https://example.com/cabinet/v1` (без параметров и фрагмента) |
| `capabilities` | Заявленные возможности: `devices.list`, `devices.rename`, `devices.remove`, `devices.issue` |
| `token` | Необязательный персональный токен (8–512 символов: `A–Z a–z 0–9 . _ ~ + / = -`) |

**Токен.** Если `token` не задан, берётся токен из ссылки подписки: параметр `?token=…` либо последний сегмент пути.

**Авторизация.** Заголовок `Authorization: Bearer <token>`.

### Эндпоинты

| Метод и путь | Тело запроса | Успешный ответ |
|---|---|---|
| `GET /devices` | — | `{ "devices": [...], "limit": 5 }` |
| `PATCH /devices/{id}` | `{ "name": "Мой телефон" }` | `2xx` |
| `DELETE /devices/{id}` | — | `2xx` |
| `POST /devices/issue` | `{ "name": "...", "idempotency_key": "...", "replace_device_id": "..." }` | `{ "subscription_url": "https://..." }` |

Устройство в списке: `{ "id": "d1", "name": "Pixel 8", "kind": "phone", "last_seen": "2026-12-01T10:00:00Z", "current": true }`. Значения `kind`: `phone`, `tablet`, `pc` (также `desktop`, `laptop`), `tv`, `other`. Имя не длиннее 40 символов, устройств не более 50.

`replace_device_id` передаётся, когда свободных мест нет и пользователь выбрал, какое устройство вытеснить. Ссылка `subscription_url` нового устройства должна вести на тот же сайт, что и основная подписка.

### Ошибки

| Ответ | Как понимает клиент |
|---|---|
| `401`, `403`, `409` | Действие не разрешено |
| `404` | Устройство не найдено |
| `429` | Слишком много запросов |
| тело `{ "error": "no_free_slot" }` | Нет свободного места под новое устройство |
| прочее, таймаут (10 с) | Сервис недоступен |

> [!IMPORTANT]
> Адрес API обязан находиться **на домене самой подписки**: токен пользователя никогда не отправляется на чужой сайт. Только `https`, редиректы запрещены. Размер ответа не более 256 КБ. Других операций (оплата, смена почты или пароля) в API нет и не будет.

---

## 11. Готовые панели: заголовки ответа

Панели Remnawave, Marzban, 3x-UI и другие уже отдают данные профиля в HTTP-заголовках ответа. Fetu читает их и показывает базовый профиль «из коробки» — без единой строки кода на стороне провайдера. Явный блок `cabinet` всегда приоритетнее.

| Заголовок | Что показывает приложение |
|---|---|
| `subscription-userinfo` | Расход трафика, статус (`active` / `limited` / `expired`) и срок: `upload=0; download=123; total=456; expire=1700000000` (`total=0` — безлимит, `expire=0` — бессрочно; поддерживаются секунды и миллисекунды) |
| `profile-web-page-url` | Ссылка «Сайт» (или «Бот», если адрес ведёт на `t.me/...bot` / `?start=`) |
| `support-url` | Ссылка «Поддержка» |
| `announce` | Объявление провайдера (текст, percent-encoding или `base64:<данные>`, `\n` поддерживается) |
| `announce-url` | Кнопка «Подробнее» к объявлению и ссылка на главном экране («Бот» / `Telegram` / «Сайт») |
| `profile-title` | Заголовок профиля и название подписки в списке серверов для форматов без своего `name` (текст или `base64:<данные>`); сохраняется локально между перезапусками |
| `profile-update-interval` | Интервал автообновления, в часах |

Те же директивы можно передавать строками `#key: value` в начале тела URI-подписки (в т.ч. в Base64) или Clash YAML — при наличии HTTP-заголовков они имеют приоритет.

---

## 12. Готовые панели и URI-списки

Если провайдер отдаёт подписку напрямую из панели управления (**Remnawave**, **3x-UI**, **S-UI**, **Marzban** и др.) без собственного адаптера под JSON v2, Fetu разбирает четыре распространённых формата «из коробки»:

| Формат ответа | Где встречается | Поддерживаемый ввод |
|---|---|---|
| **URI-список** | Любая панель, базовые ссылки подписки | Построчный список ссылок или его Base64-обёртка (`#key: value` в начале читаются как метаданные панели) |
| **`sing-box` JSON** | Remnawave, S-UI | Объект с `outbounds[]` и/или `endpoints[]`, в том числе в Base64 |
| **Xray / v2ray JSON** | 3x-UI, Remnawave, Marzban | Один объект или массив объектов с `outbounds[]` (`remarks`/`ps`/`name` используются как имя сервера) |
| **Clash / Mihomo YAML** | Remnawave, 3x-UI, Mihomo-шаблоны | Секция `proxies:` (блочный и однострочный `{...}` синтаксис, plain или Base64) |

Поддерживаемые URI-схемы (и аналогичные типы в JSON/YAML панелей):

| Схема | Протокол |
|---|---|
| `hysteria2://`, `hy2://` | Hysteria 2 |
| `vless://` | VLESS (включая Reality, Vision, XHTTP/SplitHTTP, WS, gRPC, HTTPUpgrade) |
| `anytls://` | AnyTLS |
| `naive://`, `naive+https://` | NaiveProxy |
| `ss://` | Shadowsocks (включая плагин `shadow-tls`) |
| `vmess://` | VMess (включая XHTTP/WS/gRPC) |
| `tuic://` | TUIC (v5, с паролем) |
| `wireguard://`, `wg://` | WireGuard |
| `awg://`, `amneziawg://` | AmneziaWG (2.0 / 3.x) |

> [!WARNING]
> Протокол **`trojan` не поддерживается** ни в URI-списках, ни в JSON/YAML панелей: такие узлы пропускаются при импорте. Если в подписке остались только `trojan`-узлы, клиент вернёт ошибку отсутствия доступных серверов.

### Как Fetu группирует серверы панелей в переключатель каналов

В готовых панелях один и тот же сервер часто отдаётся несколькими строками (отдельно `Hysteria 2`, `VLESS Reality TCP`, `VLESS XHTTP` через CDN и т.д.). Fetu автоматически объединяет каналы одного физического сервера в одну строку с выбором канала («Авто» / конкретный протокол и транспорт), причём результат **не зависит от порядка строк** в ответе панели.

Правила объединения:

1. **Один и тот же IP или домен:**
   - Склеиваются записи с общим очищенным именем (клиент сам снимает пометки вроде `Hysteria2`, `HY2`, `VLESS`, `Reality`, `XHTTP`, `SplitHTTP`, `TCP`, `WS`, `gRPC`, `AnyTLS`, `Naive`, `WireGuard`, `AWG`, `Direct`, `CDN`), совместимой страной и разными каналами (`протокол + транспорт`).
   - Если у записей на одном IP/домене совпадает базовое имя и отличается только порядковый номер в конце (`🇱🇹 Литва #1` + `🇱🇹 Литва #2`, или `№1` / `№2`), они тоже склеиваются в одну строку (`🇱🇹 Литва`).
   - Сервисы с **разными** именами на одном общем IP (например, два разных маршрута на одном Cloudflare Worker IP) **не** склеиваются случайно.
2. **Разные адреса (например, прямой IP сервера + CDN-домен для XHTTP/WS):**
   - Консервативно склеиваются в одну строку сервера при одновременном выполнении условий:
     - совпадает страна (указана флагом эмодзи или названием страны в имени, например `🇩🇪`, `Германия`, `Germany`, либо отсутствует у обеих записей при одинаковом очищенном имени с пометкой канала);
     - совпадает очищенное имя (либо совпадает базовое имя при нумерации `#1` / `#2` — например, `🇱🇹 Литва #1` для `VLESS WS` и `🇱🇹 Литва #2` для `Hysteria 2`), при условии что хотя бы у одной записи есть пометка канала или числовой суффикс;
     - во всей группе этой страны и базового имени **нет ни одного пересечения по каналу** (`протокол + транспорт`). Если у двух разных серверов совпадает хотя бы один канал (например, пул `#1..#4` с двумя `VLESS`), группа целиком остаётся раздельной.
   - При этом каждый канал сохраняет собственный адрес подключения и SNI.
3. **Записи только из тегов** (например, имя состоит лишь из `#XHTTP` или `#TCP` без названия локации) остаются отдельными строками.

### Рекомендации по настройке панелей (Remnawave, 3x-UI, S-UI, Marzban)

- **Называйте каналы одного сервера по единому шаблону с флагом страны и пометкой канала**, особенно если XHTTP/WS ходит через CDN-домен:
  - хорошо: `🇩🇪 Германия · Hysteria2`, `🇩🇪 Германия · Reality TCP`, `🇩🇪 Германия · XHTTP (CDN)` → в Fetu будет **один** сервер `🇩🇪 Германия` с выбором из трёх каналов;
  - плохо: `DE Direct` и `Frankfurt Worker Alpha` на разных доменах → Fetu оставит их разными строками.
- **Разделяйте разные физические серверы разными именами или используйте общий стандартный канал на каждом из них**: `🇳🇱 Netherlands`, `🇳🇱 Netherlands Turbo`, `🇳🇱 Netherlands Fast MSK` всегда останутся отдельными строками, а `🇩🇪 Германия #1..#4` не склеятся, если у `#1` и `#2` общий протокол.
- **Передавайте HTTP-заголовок `Profile-Title`** (в том числе `base64:...`), чтобы секция серверов получила имя вашего сервиса вместо общего заголовка «Серверы».
- **Полный контроль без эвристик — в JSON v2:** брендинг, `.srs`-пакеты, каскады, `cabinet` и явная привязка адресов на каждый канал (`protocols[].address`) доступны только в формате JSON v2.

#### Remnawave: подключение Fetu за одну команду

Для владельцев панели **Remnawave 3.x** есть готовая автоматическая настройка: правило ответа для приложения Fetu (шаблон `Sing-box` или `Xray JSON`), карточка **Fetu** на странице подписки с кнопками «Скачать Fetu» и «Открыть в Fetu» (`fetu://import?url={{SUBSCRIPTION_LINK}}`), а также умное оформление — название сервиса, сайт/бот, поддержка, объявление, интервал обновления и логотип страницы подписки (уже заданное в панели подхватывается, недостающее спрашивается или задаётся параметрами `--name`, `--site`, `--support`, `--announce`, `--interval`, `--logo`). Скрипт сам находит установку с нестандартными именами контейнеров/портов, проверяет сохранение и перезапускает только страницу подписки; откат — `--remove`. Подробная инструкция простыми словами — [PROVIDERS_REMNAWAVE.md](PROVIDERS_REMNAWAVE.md), скрипт — [`tools/remnawave/setup_fetu.sh`](tools/remnawave/setup_fetu.sh).

---

## 13. Лимиты и безопасность

### Лимиты

| Что | Значение |
|---|---|
| Узлов в подписке | до 200 |
| Протоколов на узел | до 8 |
| Дополнительных провайдеров у пользователя | до 8 |
| Размер ответа подписки | до 8 МБ |
| Инлайн-правил маршрутизации | до 500 |
| `.srs`: размер по умолчанию / потолок | 4096 КБ / 15360 КБ |
| `.srs`: зеркал на набор | до 6 |
| `.srs`: таймаут скачивания | 15 с |
| Кабинет: плиток / сообщений / ссылок / кнопок | 8 / 5 / 16 / 6 |
| Кабинет: длина подписи / значения / сообщения | 60 / 120 / 600 символов |
| Cabinet API: ответ / таймаут | 256 КБ / 10 с |

### Правила безопасности ссылок

Любая ссылка, пришедшая от провайдера (кабинет, брендинг), проверяется. Приложение:

- пропускает только `https://` и узкий набор команд `tg://` (`resolve`, `join`);
- отбрасывает `javascript:`, `intent:`, `file:`, `data:`, `http:`, адреса с `user@`, IP-адреса, `localhost` и внутренние зоны (`.local`, `.lan`, `.internal` и т.п.), а также ссылки со скрытыми и управляющими символами;
- открывает без вопросов ссылки на домен самой подписки и известные сервисы (Telegram, VK, YouTube, GitHub и др.);
- перед открытием любого другого адреса показывает пользователю его реальный домен для подтверждения;
- помечает домены с не-ASCII символами и `xn--` как возможную подмену.

### Приватность

Клиент не логирует адреса, DNS-запросы и ссылки. Идентификатор `x-hwid` — случайный, он создаётся при установке и не связан с железом или аккаунтом.

---

## 14. Что не поддерживается

- **Зашифрованные ваучеры** `vpn://subscribe` удалены по результатам аудита безопасности 2026-12-07. Используйте обычный `https://`-адрес подписки.
- **Проверка подписи** `update.signature_public_key`: поле зарезервировано, проверка пока не выполняется.
- **Сервера в самом приложении**: клиент не содержит встроенных узлов.

---

## 15. Чек-лист провайдера

- [ ] Подписка отдаётся по `https://` и укладывается в 8 МБ.
- [ ] В корне указаны `version: 2` и `name`; `nodes` не пустой.
- [ ] У каждого узла есть `id`, `name` и хотя бы один протокол.
- [ ] Для узлов заданы приоритеты протоколов (меньше — выше).
- [ ] Большие списки правил собраны в `.srs`, у сервера включён `ETag`, указаны зеркала.
- [ ] В `cabinet` переданы статус, трафик и ссылки на кабинет, поддержку и оплату.
- [ ] Если используется Cabinet API, он находится на домене подписки и отвечает по формату раздела 10.
- [ ] Для своей точки проверки связи задан `features.health_check_urls` (раздел 7.3) либо домен подписки доступен из сетей ваших пользователей; порт из адреса открыт и принимает TCP-соединения.
- [ ] Подписка проверена вручную: добавлена в приложение по ссылке и по QR-коду.
