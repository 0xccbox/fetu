# Спецификация API подписок Fetu (Contract v2)

Руководство для разработчиков и владельцев VPN-сервисов по интеграции с клиентом **Fetu**.

Приложение поддерживает:
1. **JSON-подписки Fetu v2** (рекомендуемый формат — полные возможности: failover, мульти-каскады, `.srs`-пакеты с зеркалами, брендинг, кабинет).
2. **Зашифрованные ваучеры `vpn://subscribe?data=...&sig=...`** (`AES-256-GCM` + `HMAC-SHA256` / `Ed25519`).
3. **Стандартные Base64 / URI-списки** (`vless://`, `hysteria2://`, `ss://`) — для мгновенной совместимости с существующими панелями.

Все расширенные блоки JSON v2 **опциональны и обратно совместимы**: провайдер включает только нужные возможности, а отсутствующие поля безопасно заполняются значениями по умолчанию на клиенте.

---

## 1. Общая структура JSON v2

```json
{
  "version": 2,
  "name": "MyVPN",
  "description": "Fast & Private VPN",
  "created_at": "2026-11-30T08:00:00Z",
  "expire_at": "2027-01-01T00:00:00Z",
  "update": {
    "url": "https://sub.example.com/u/token",
    "interval": 3600,
    "signature_public_key": "<optional-ed25519-base64>"
  },
  "nodes": [ /* список выходных узлов */ ],
  "features": {
    "split_tunnel": { /* режимы, .srs rule_sets, инлайн-правила */ },
    "cascade": { /* мульти-каскадные входные релеи */ },
    "network_hints": { /* рекомендации MTU и протоколов под разные сети */ },
    "dns": { /* первичный и резервный DNS подписки (опционально) */ },
    "health_check_urls": [ /* независимые URL проверки 204/подключения */ ]
  },
  "branding": { /* white-label логотипы, ссылки, smart_selection */ },
  "account": { /* тариф, трафик, устройства, биллинг */ },
  "announcements": [ /* баннеры уведомлений */ ],
  "provider_custom_cards": [ /* кастомные карточки кабинета */ ],
  "node_badges_catalog": { /* каталог бейджей узлов */ },
  "developer_meta": { /* тех. телеметрия для Advanced-режима */ }
}
```

### Обязательные требования парсера
- `version`: целое число `>= 2`.
- `nodes`: непустой массив (до `200` узлов на подписку, до `8` протоколов на узел).
- **Состав протоколов — на усмотрение провайдера:** узел (и каскадный релей) может содержать любой набор поддерживаемых протоколов (`hysteria2`, `amneziawg`, `vless`/`vless_reality`, `anytls`, `naive`, `mieru`, `shadowsocks`, `vmess`, `tuic`, `wireguard`, `shadowtls`) — один или несколько. Если протоколов несколько, пользователь выбирает нужный, а режим «Авто» делает failover по доступным.

---

## 2. Узлы и протоколы (`nodes[]`)

```json
{
  "id": "de-fra-1",
  "name": "Germany — Frankfurt",
  "country": "DE",
  "city": "Frankfurt",
  "badges": ["streaming", "low_ping"],
  "domains": [
    { "address": "fra1.example.com", "priority": 1, "type": "domain", "status": "active" },
    { "address": "fra1-b.example.com", "priority": 2, "type": "domain", "status": "backup" },
    { "address": "203.0.113.10", "priority": 3, "type": "ip", "status": "fallback" }
  ],
  "protocols": [
    {
      "type": "hysteria2",
      "port": 443,
      "priority": 1,
      "password": "hy2-password",
      "tls_sni": "fra1.example.com",
      "obfs": { "type": "salamander", "password": "obfs-password" }
    },
    {
      "type": "vless_reality",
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
      "type": "naive",
      "port": 8443,
      "priority": 3,
      "username": "user",
      "password": "secret",
      "tls_sni": "cdn.example.com"
    }
  ]
}
```

### Поддерживаемые протоколы (`protocols[].type`)

| Тип | Транспорт | Роль в failover | Ключевые поля |
|-----|-----------|-----------------|---------------|
| `hysteria2` | UDP / QUIC | 1-й эшелон (скорость) | `port`, `password`, `tls_sni`, `up_mbps`, `down_mbps`, `obfs` |
| `amneziawg` | UDP | 1-й эшелон (CPS I1..I5) | `port`, `client_private_key`, `server_public_key`, `local_address`, `jc`, `jmin`, `jmax`, `s1`, `s2`, `h1..h4`, `i1..i5` |
| `vless` / `vless_reality` | TCP (Vision / XHTTP) | 2-й эшелон (TCP стелс) | `port`, `uuid`, `flow`, `transport`, `path`, `host`, `reality{public_key, short_id, server_name, fingerprint}` |
| `naive` | TCP (HTTP/2 + TLS) | 3-й эшелон | `port`, `username`, `password`, `tls_sni` |
| `mieru` | TCP | 4-й эшелон | `port`, `username`, `password`, `transport`, `multiplexing` |
| `shadowsocks` | TCP/UDP | Совместимость | `port`, `method`, `password`, `plugin`, `plugin_opts` |

---

## 3. Раздельное туннелирование и `.srs`-пакеты (`features.split_tunnel`)

Провайдер может управлять маршрутизацией по умолчанию и поставлять автообновляемые бинарные `.srs`-наборы (`sing-box rule-set`).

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
          "description": "Актуальный список заблокированных ресурсов",
          "url": "https://cdn.example.com/rules/unblock.srs",
          "backup_urls": [
            "https://mirror.example.net/rules/unblock.srs",
            "https://raw.githubusercontent.com/org/rules/main/unblock.srs"
          ],
          "action": "proxy",
          "region": "RU",
          "sha256": "<optional-hex-sha256>",
          "max_size_kb": 4096,
          "update_interval_sec": 86400,
          "enabled_by_default": true,
          "optional": true
        },
        {
          "id": "provider-local-direct",
          "name": "Локальные банки и сервисы",
          "url": "https://cdn.example.com/rules/local-direct.srs",
          "backup_urls": ["https://mirror.example.net/rules/local-direct.srs"],
          "action": "direct",
          "region": "RU",
          "enabled_by_default": true
        }
      ],
      "rules": [
        {
          "name": "Точечные исключения",
          "type": "domain_suffix",
          "patterns": ["example-bank.com"],
          "action": "direct"
        }
      ]
    }
  }
}
```

### Поля `features.split_tunnel`

| Поле | Тип | Описание |
|------|-----|----------|
| `enabled` | `bool` | Активирует инлайн-правила провайдера по умолчанию |
| `default_mode` | `string` | Подсказка режима: `smart` \| `global` \| `selective` |
| `default_action` | `string` | `proxy` \| `direct` |
| `region` | `string` | Подсказка региона: `RU`, `TR`, `IR`, `CN`, `KZ`, `BY`, `AE`, `GLOBAL` |
| `bypass_local_network` | `bool` | Обход приватных сетей (`ip_is_private: true → direct`) |
| `split_dns` | `bool` | Включение Split-DNS для `direct`-ресурсов |
| `rule_sets[]` | `array` | Бинарные `.srs`-пакеты (рекомендуется для списков >50 записей) |
| `rules[]` | `array` | Компактные инлайн-правила (`domain_exact`, `domain_suffix`, `domain_keyword`, `ip_cidr`, `geoip`, `process`) |

### Как клиент обрабатывает `.srs`-пакеты провайдера
1. **Перебор зеркал:** клиент пробует `url`, затем последовательно `backup_urls` (до `6` адресов; также поддерживается синоним `mirrors`).
2. **Кэш и целостность:** используется `If-None-Match` (`ETag`), контроль `sha256` (если передан) и атомарная запись на диск (`.tmp` → `rename`).
3. **Защита от OOM:** лимит `max_size_kb` по умолчанию — `4096 KB`, абсолютный потолок — `15360 KB`. Инлайн-правила ограничены `500` записями.
4. **LKG + Bootstrap-through-Tunnel:** при сбое сети или блокировке CDN используется Last-Known-Good кэш; как только VPN переходит в `connected`, неудавшиеся `.srs` автоматически докачиваются через туннель и применяются через Zero-Drop Live Reload.
5. **Приоритет пользователя:** подсказки `default_mode`/`region` применяются только до первого ручного изменения пользователем; личные исключения пользователя всегда выше пакетов провайдера.

### Сборка `.srs` на стороне провайдера

```bash
sing-box rule-set compile unblock.json -o unblock.srs
sha256sum unblock.srs
```

Рекомендуется настроить HTTP-сервер / CDN так, чтобы отдавать заголовок `ETag` — тогда клиент при отсутствии изменений получает `304 Not Modified` и скачивает 0 байт.

---

## 4. Мульти-каскады (`features.cascade`)

```json
{
  "features": {
    "cascade": {
      "enabled": true,
      "topology_mode": "auto_mesh",
      "relays": [
        {
          "id": "cascade-entry-1",
          "name": "Entry Relay 1",
          "priority": 1,
          "backup_relay_ids": ["cascade-entry-2"],
          "attached_exit_nodes": ["de-fra-1"],
          "domains": ["entry1.example.com"],
          "protocols": [ /* любой набор поддерживаемых протоколов */ ]
        }
      ]
    }
  }
}
```

Поддерживаемые `topology_mode`:
- `auto_mesh` — автоматический failover по `backup_relay_ids` и доступным релеям.
- `isolated` — строгая привязка выходных узлов к указанным релеям.
- `single` — одиночный входной релей.

---

## 5. Подсказки параметров сети (`features.network_hints`)

Блок позволяет провайдеру передавать рекомендации по оптимальному протоколу и MTU для конкретных условий подключения (например, сотовая связь или мобильный оператор).

```json
{
  "features": {
    "network_hints": {
      "enabled": true,
      "rules": [
        {
          "network_type": "cellular",
          "recommended_protocol": "vless_reality",
          "port": 443,
          "mtu": 1360
        },
        {
          "network_type": "cellular",
          "carrier": "turkcell",
          "recommended_protocol": "naive",
          "port": 8443,
          "mtu": 1380
        },
        {
          "network_type": "wifi",
          "recommended_protocol": "hysteria2",
          "port": 443,
          "mtu": 1500
        }
      ]
    }
  }
}
```

- Подсказки применяются автоматически при смене физической сети (хэндовер без разрыва соединения).
- Если у пользователя в настройках роуминга вручную закреплён протокол или задан кастомный MTU, выбор пользователя **всегда имеет наивысший приоритет**.

### 5.1 DNS-настройки подписки (`features.dns`)

Провайдер может указать предпочтительные DNS-резолверы (DoH/DoT/DoQ/IP) и резервный DNS:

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

- Если у пользователя выбран режим приоритета **«Всегда мой DNS»** (или он явно выбрал плашечку/свой адрес в приложении), настройка пользователя переопределяет DNS подписки.
- В режиме **«Из подписки (если задан)»** клиент применяет `features.dns.primary` и `features.dns.fallback` (либо автоматический резерв из каталога, если `fallback` не задан).

### 5.2 URL проверки связи (`features.health_check_urls`)

Опциональный список HTTP/HTTPS URL для проверки реального трафика (204/200) вместо единого `gstatic.com`:

```json
{
  "features": {
    "health_check_urls": [
      "https://connectivitycheck.gstatic.com/generate_204",
      "https://cp.cloudflare.com/generate_204",
      "https://detectportal.firefox.com/success.txt"
    ]
  }
}
```

Клиент объединяет эти URL со встроенным набором независимых check-endpoint и защищает список от блокировки отдельного домена цензором или выходной нодой.

---

## 6. Брендинг, кабинет и умный выбор (`branding`, `account`, `announcements`)

```json
{
  "branding": {
    "app_name": "MyVPN",
    "company_name": "MyVPN Ltd",
    "message": "Плановые работы завершены",
    "logo": {
      "light": "https://cdn.example.com/logo-light.png",
      "dark": "https://cdn.example.com/logo-dark.png"
    },
    "links": {
      "telegram": "https://t.me/myvpn_news",
      "bot": "https://t.me/myvpn_bot",
      "website": "https://example.com",
      "support": "https://t.me/myvpn_support",
      "buy": "https://example.com/billing"
    },
    "features": {
      "smart_selection": {
        "enabled": true,
        "url": "https://api.example.com/v1/best-node",
        "hide_node_ids": ["autopilot"]
      }
    }
  },
  "account": {
    "plan_name": "Pro",
    "traffic": { "used_bytes": 10737418240, "limit_bytes": 0 },
    "devices": { "current_count": 2, "max_limit": 5 },
    "billing": { "balance_formatted": "$12.00", "auto_renew": true }
  },
  "announcements": [
    {
      "id": "ann-1",
      "severity": "info",
      "title": "Новые узлы",
      "message": "Добавлен Франкфурт с поддержкой Hysteria 2 и XHTTP."
    }
  ]
}
```

### Умный выбор сервера (v2.1)

`branding.features.smart_selection` — объект (или прежний сокращённый вид
`"smart_selection": true` + `"smart_selection_url"`; при `true` без URL
работает встроенный локальный скоринг):

| Поле | Тип | Описание |
|---|---|---|
| `enabled` | bool | Показывать ли кнопку «Умный выбор» (по умолчанию `true`) |
| `url` | string | Endpoint рекомендации провайдера |
| `hide_node_ids` | string[] | Узлы, скрытые из ручного списка при включённом выборе — заглушки вроде «Автопилот», дублирующие встроенную кнопку |

Если `hide_node_ids` не указан (подписки до v2.1), приложение **само**
скрывает узел-заглушку по признакам: служебный `id` (`auto`, `autopilot`,
`smart`, `best`, `best_node`), бейдж с таким id или название, содержащее
«Автопилот / Autopilot / Умный выбор / Smart selection / Лучший сервер /
Best server». Обычные серверы («Германия», «Best Germany») не затрагиваются.
Явный `hide_node_ids` надёжнее — рекомендуем указывать его.

**Обмен с endpoint:** клиент отправляет `POST` с контекстом (при ответе 4xx
повторяет прежним `GET`-видом):

```json
{
  "candidates": [
    { "id": "de-1", "host": "de1.example.com", "country": "DE",
      "protocols": ["hysteria2", "vlessReality"], "rtt_ms": 32 }
  ],
  "network": { "kind": "cellular" },
  "app": { "version": "1.0.0-mvp" }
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

- `server_id` обязан быть одним из `candidates[].id`;
- `protocol` — **подсказка, не приказ**: клиент ставит канал первым
  кандидатом, но вправе отступить при блокировке;
- `reason_text` показывается на кнопке «Умного выбора»;
- `ttl_sec` — время кэша рекомендации (внутри TTL HTTP не выполняется);
- при недоступности endpoint клиент молча уходит в локальный скоринг
  (Real-Delay, потери, память сети).

---

## 7. Зашифрованные ваучеры (`vpn://subscribe`)

Формат ссылки для передачи подписки без открытого HTTP-endpoint:

```text
vpn://subscribe?data=<Base64Url(nonce_12B || AES_256_GCM(json_utf8))>&sig=<Base64Url(signature)>
```

- **Шифрование:** `AES-256-GCM`, 12-байтный случайный nonce в начале `data`, 32-байтный симметричный ключ (задаётся в настройках клиента и хранится в защищённом хранилище ОС).
- **Подпись (`sig`):** вычисляется поверх сырых байтов `data` (ciphertext) с помощью **Ed25519** (рекомендуется, публичный ключ 32 байта) или **HMAC-SHA256** (сравнение за константное время).
