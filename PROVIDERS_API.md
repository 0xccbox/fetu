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
12. [Простые URI-списки](#12-простые-uri-списки)
13. [Лимиты и безопасность](#13-лимиты-и-безопасность)
14. [Что не поддерживается](#14-что-не-поддерживается)
15. [Чек-лист провайдера](#15-чек-лист-провайдера)

---

## 1. Быстрый старт

Fetu понимает два формата подписки:

| Формат | Для чего | Возможности |
|---|---|---|
| **JSON v2** (рекомендуется) | Свой бэкенд или адаптер к панели | Failover, каскады, `.srs`-пакеты, брендинг, кабинет |
| **URI-список** (`vless://`, `hysteria2://` и др., в том числе в Base64) | Мгновенная совместимость с готовыми панелями | Только список серверов |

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
> **Один физический сервер — один узел.** Все протоколы этого сервера перечисляются в
> его `protocols[]`. Не отдавайте один сервер несколькими узлами с суффиксами протоколов
> в `name` («• REALITY», «• TCP»): клиент покажет их разными серверами, и пользователь
> не сможет переключать каналы одного сервера. Название должно описывать сервер
> (страна, город), а не канал.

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
}
```

Общие поля: `type`, `port`, `priority` (меньше означает выше; порядок failover). Остальные поля (пароли, ключи, SNI и т.д.) можно класть рядом с `type` либо внутрь объекта `credentials`. Блоки `reality` и `obfuscation` задаются отдельными объектами.

| `type` | Транспорт | Роль в failover | Ключевые поля |
|---|---|---|---|
| `hysteria2` | UDP / QUIC | 1-й эшелон, скорость | `password`, `tls_sni`, `up_mbps`, `down_mbps`, `server_ports`, `hop_interval`, `alpn`, `tls_insecure`; обфускация: `"obfuscation": { "type": "salamander", "password": "…" }` |
| `amneziawg` | UDP | 1-й эшелон | `client_private_key`, `server_public_key`, `local_address`, `jc`, `jmin`, `jmax`, `s1`, `s2`, `h1`–`h4`, `i1`–`i5` |
| `vless` | TCP | 2-й эшелон, стелс | `uuid`, `flow`, `transport`, `path`, `host`, `service_name`, `tls_sni`, `utls_fingerprint`, `tls_fragment`; с блоком `reality` работает как **VLESS Reality** |
| `anytls` | TCP | Стелс | `password`, `tls_sni`, `idle_session_check_interval`, `idle_session_timeout`, `min_idle_session` |
| `naive` | TCP (HTTPS-прокси / TLS) | 3-й эшелон | `username`, `password`, `tls_sni` (в текущем `libbox` работает как `type: http` + TLS без padding-камуфляжа) |
| `mieru` | TCP | 4-й эшелон | `username`, `password`, `transport` |
| `tuic` | UDP / QUIC | Скорость | `uuid`, `password`, `congestion_control`, `udp_relay_mode`, `zero_rtt_handshake` |
| `shadowtls` | TCP | Стелс | `shadowtls_password`, `shadowtls_version`, `tls_sni` |
| `shadowsocks` | TCP / UDP | Совместимость | `method`, `password`, `plugin`, `plugin_opts` |
| `vmess` | TCP | Совместимость | `uuid`, `alter_id`, `security`, `transport`, `tls_enabled` |
| `wireguard` | UDP | Совместимость | `private_key`, `peer_public_key`, `pre_shared_key`, `local_address`, `mtu`, `reserved` |

> [!NOTE]
> Рекомендуемый порядок эшелонов: UDP (`hysteria2` / `amneziawg`) → `vless` Reality → `naive` → `mieru`. Если у узла несколько протоколов, пользователь выбирает нужный, а режим **«Авто»** делает failover по доступным. `mieru` и расширенные параметры AmneziaWG (CPS) описаны в контракте заранее: текущее ядро их безопасно пропускает.

---

## 5. Раздельное туннелирование и `.srs` (`features.split_tunnel`)

Провайдер может задать маршрутизацию по умолчанию и поставлять автообновляемые бинарные наборы правил (`sing-box rule-set`, формат `.srs`).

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
> sing-box). Если вход пересылает трафик прозрачно (DNAT, мост, WireGuard-звено на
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
      "https://connectivitycheck.gstatic.com/generate_204",
      "https://cp.cloudflare.com/generate_204"
    ]
  }
}
```

Клиент объединяет эти адреса со встроенным набором независимых точек проверки, чтобы блокировка одного домена не ломала определение связи.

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
| `subscription-userinfo` | Расход трафика и срок: `upload=0; download=123; total=456; expire=1700000000` (`total=0` — безлимит, `expire=0` — бессрочно) |
| `profile-web-page-url` | Ссылка «Личный кабинет» |
| `support-url` | Ссылка «Поддержка» |
| `announce` | Объявление провайдера (текст или `base64:<данные>`) |
| `profile-title` | Заголовок профиля (текст или `base64:<данные>`) |
| `profile-update-interval` | Интервал автообновления, в часах |

---

## 12. Простые URI-списки

Если у панели нет JSON v2, подойдёт обычный список ссылок по одной в строке (допускается Base64-обёртка; строки с `#` в начале игнорируются). Поддерживаются схемы:

| Схема | Протокол |
|---|---|
| `hysteria2://`, `hy2://` | Hysteria 2 |
| `vless://` | VLESS (в том числе Reality) |
| `anytls://` | AnyTLS |
| `naive://`, `naive+https://` | NaiveProxy |
| `ss://` | Shadowsocks |
| `vmess://` | VMess |
| `tuic://` | TUIC |
| `wireguard://`, `wg://` | WireGuard |

Такой список даёт только серверы. Брендинг, `.srs`-пакеты, каскады и кабинет доступны в формате JSON v2.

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
- [ ] Подписка проверена вручную: добавлена в приложение по ссылке и по QR-коду.
