# Fetu Providers API

**Контракт подписок JSON v2** · для владельцев VPN-сервисов, разработчиков панелей и ИИ-ассистентов.

Документ описывает, как отдать приложению **Fetu** серверы, правила маршрутизации, каскады, брендинг и личный кабинет. Написан так, чтобы по нему можно было сразу генерировать рабочий JSON и настраивать панель, не читая исходники.

> **Главное правило.** Контракт версии `2` только расширяется: новые поля добавляются, старые не удаляются. Всё, кроме `version`, `name` и `nodes`, необязательно. Если поле не описано как рабочее — не рассчитывайте на его эффект (в разделе 13 собраны все зарезервированные поля).
>
> **Источник истины — код.** Если документ и приложение разошлись, прав код: `lib/features/subscription/`, `lib/core/constants/subscription_constants.dart`. Справочники по деталям: [ФОРМАТ_КАБИНЕТА.md](docs/reference/ФОРМАТ_КАБИНЕТА.md) и [CABINET_API.md](docs/reference/CABINET_API.md) (публичные). Протоколы, порядок failover и каскады описаны внутри этого документа: [раздел 4](#4-узлы-и-протоколы), [раздел 5](#5-каскады-featurescascade) и [раздел 13](#13-что-не-поддерживается-и-зарезервировано); сетевые подсказки и умный выбор сервера — [раздел 7](#7-сеть-dns-и-проверки) и [раздел 8](#8-брендинг-и-умный-выбор).

---

## Содержание

1. [Быстрый старт](#1-быстрый-старт)
2. [Загрузка и автообновление подписки](#2-загрузка-и-автообновление-подписки)
3. [Структура JSON v2](#3-структура-json-v2)
4. [Узлы и протоколы](#4-узлы-и-протоколы)
5. [Каскады](#5-каскады-featurescascade)
6. [Раздельное туннелирование и .srs](#6-раздельное-туннелирование-и-srs)
7. [Сеть, DNS и проверки](#7-сеть-dns-и-проверки)
8. [Брендинг и умный выбор](#8-брендинг-и-умный-выбор)
9. [Личный кабинет](#9-личный-кабинет)
10. [Cabinet API](#10-cabinet-api)
11. [Лимиты, безопасность и приватность](#11-лимиты-безопасность-и-приватность)
12. [Готовые панели](#12-готовые-панели)
13. [Что не поддерживается и зарезервировано](#13-что-не-поддерживается-и-зарезервировано)
14. [Чек-лист и частые ошибки](#14-чек-лист-и-частые-ошибки)

---

## 1. Быстрый старт

Fetu понимает два класса подписок:

| Формат | Когда использовать | Что доступно |
|---|---|---|
| **JSON v2** (этот документ) | Свой бэкенд или адаптер к панели. Полный контроль. | Всё: каналы, per-channel адреса, `.srs`, каскады, DNS, проверки связи, брендинг, кабинет, Cabinet API |
| **Готовые форматы панелей**: `sing-box` JSON, `Xray` JSON, `Clash/Mihomo` YAML, URI-список (`vless://`, `hysteria2://`…), в том числе Base64 | Мгновенная совместимость с Remnawave, 3x-UI, S-UI, Marzban | Серверы + автоматическая склейка каналов одного сервера + профиль из HTTP-заголовков (без `.srs`, каскадов и `cabinet`) |

**Минимальная рабочая подписка JSON v2** (проверена парсером Fetu):

```json
{
  "version": 2,
  "name": "MyVPN",
  "nodes": [
    {
      "id": "nl-1",
      "name": "Нидерланды",
      "country": "NL",
      "domains": [{ "address": "nl1.example.com", "priority": 1, "status": "active" }],
      "protocols": [
        {
          "type": "hysteria2",
          "port": 443,
          "priority": 1,
          "credentials": {
            "password": "secret",
            "tls_sni": "nl1.example.com"
          }
        }
      ]
    }
  ]
}
```

Отдайте этот JSON по `https://`-адресу. Пользователь вставит ссылку (или отсканирует QR-код), и сервер появится в списке. Сайт или бот могут открыть приложение ссылкой `fetu://import?url=<URL-подписки>` (пользователь подтверждает добавление).

### 1.1. Что выбрать под задачу

| Задача | Где описано |
|---|---|
| Отдать серверы с несколькими каналами (Hysteria 2 + Reality + XHTTP) | [Раздел 4](#4-узлы-и-протоколы) |
| Сделать входной прокси-каскад с резервными входами | [Раздел 5](#5-каскады-featurescascade) |
| Отдать правила «что через VPN, что напрямую» и большие списки `.srs` | [Раздел 6](#6-раздельное-туннелирование-и-srs) |
| Подсказать протокол/MTU под сеть, свой DNS, точки проверки связи | [Раздел 7](#7-сеть-dns-и-проверки) |
| Показать название, ссылки, кнопку «Умный выбор» | [Раздел 8](#8-брендинг-и-умный-выбор) |
| Показать трафик, срок, устройства, объявления | [Раздел 9](#9-личный-кабинет) |
| Дать пользователю управлять устройствами из приложения | [Раздел 10](#10-cabinet-api) |
| Подключить Remnawave одной командой | [Раздел 12](#12-готовые-панели) |

### 1.2. Семь правил, которые чаще всего нарушают

1. **Один физический сервер — один узел.** Все его протоколы и транспорты лежат в `nodes[].protocols[]`. Не делайте отдельные узлы «Германия • Reality» и «Германия • XHTTP» — пользователь увидит дубли вместо переключателя каналов.
2. **Явно задавайте `priority` у протоколов** (меньше = раньше в failover). Без него все каналы получают `999` и сортируются по внутреннему ключу канала, а не по вашей задумке.
3. **Поля протокола кладите в `credentials`** (или все рядом с `type`/`port`). Если `credentials` задан, поля верхнего уровня не читаются. Блоки `reality` и `obfuscation` всегда отдельные.
4. **Зеркала и `update.url` — только на том же origin**, что и ссылка подписки (та же схема, хост и порт). Адреса с другим доменом молча игнорируются.
5. **`nodes[].entries[]` переключаются клиентом автоматически.** Клиент идет по дверям в порядке `active` → `backup` → `fallback`, внутри — по `priority`, и переходит на следующую дверь того же узла через `reloadConfig()`. Все двери должны работать с общими SNI и учётными данными узла; если двери требуют разный SNI, не объединяйте их в один узел. Без `entries[]` работает прежний адрес из `domains[]` / `protocols[].address`.
6. **`cabinet.api.base_url` — строго тот же origin**, что и ссылка подписки (не просто «тот же домен»). Иначе API устройств отключится.
7. **`features.smart_selection.url` и `features.health_check_urls` — только `https://`**. `http`, IP-адреса и ссылки с `user@` отбрасываются.

---

## 2. Загрузка и автообновление подписки

### 2.1. Запрос

Клиент делает `GET` на ссылку подписки и добавляет заголовки устройства (совместимо с Remnawave/Happ):

| Заголовок | Значение |
|---|---|
| `x-hwid` | Случайный идентификатор установки приложения (создаётся при установке, не привязан к железу) |
| `x-device-os` | `Android`, `Windows`, `iOS`, `macOS`, `Linux` |
| `x-ver-os` | Версия ОС (до 64 символов) |
| `x-device-model` | Всегда `Fetu` |

Панель может считать устройства по `x-hwid` и применять лимиты тарифа.

### 2.2. Правила загрузки

| Правило | Значение |
|---|---|
| Схема | Только `https://`. `http://` допускается только для основной ссылки в debug-сборках; резервные адреса и обновления — строго `https` |
| Размер ответа | Не более **8 МБ** |
| Таймауты | Подключение 10 с, приём/передача 20 с |
| Попытки | До **3** на каждый URL. Повторяются сетевые ошибки/таймауты и статусы `429`, `502`, `503`, `504`. Пауза 400 мс, затем 800 мс; при `Retry-After` клиент ждёт его (не более 5 с) |
| Редиректы | Только `301/302/303/307/308`, только на тот же origin и только `https`; не более 3 переходов |
| Резервные адреса | `update.fallback_urls` (или `mirrors`) и заголовок `fallback-url` — по умолчанию только тот же origin. Для подписки с проверенной Ed25519-подписью (`X-Fetu-Signature`) зеркала из `update.fallback_urls` могут быть на других HTTPS-доменах: так провайдер обходит SNI-блокировку основного домена. Без подписи чужой origin игнорируется |
| `401` / `403` | Явный отказ по ключу/устройству: резервные адреса не пробуются, загрузка сразу завершается ошибкой |
| Порядок зеркал | Сначала основной адрес, затем резервные; на каждом — до 3 попыток |

### 2.3. Ответ

Тело — JSON v2 (раздел 3) либо один из форматов панелей (раздел 12). Пустое тело и невалидный JSON считаются ошибкой. Клиент хранит **Last-Known-Good**: если обновление не удалось (сеть, сервер, парсинг), остаётся последняя рабочая подписка.

### 2.4. Автообновление

Источники интервала (в порядке приоритета):

1. Ручная настройка пользователя в приложении (если выбрана) — всегда главнее провайдера.
2. Явный `update.interval` в JSON (секунды). Значение `<= 0` **отключает** автообновление.
3. Если `update.interval` не задан явно — заголовок `Profile-Update-Interval` (часы, допускаются дробные; максимум 8760 ч) или `#profile-update-interval` в теле (часы).
4. Иначе — по умолчанию 3600 с.

| Параметр | Поведение |
|---|---|
| Минимум | Любой интервал меньше **300 с** поднимается до 300 с |
| После сбоя | Повтор через 2 → 5 → 15 → 30 минут (если эта пауза меньше активного интервала; иначе — обычный интервал). Подписка при этом остаётся рабочей (LKG) |
| Ручное обновление | Доступно всегда, даже если автообновление выключено |
| Без URL | Если подписка добавлена готовым JSON без ссылки, автообновления нет |
| `update.url` | Используется как адрес обновления, только если он на том же origin, что и исходная ссылка; иначе обновление идёт по исходной ссылке |
| `update.signature_public_key` | Включает проверку Ed25519-подписи обновлений (см. раздел 2.5) |

### 2.5. Подпись подписки (Ed25519)

Провайдер может криптографически подтвердить, что тело подписки не подменили по дороге.

- **Заголовок:** `X-Fetu-Signature: <base64>` — подпись Ed25519 (64 байта) над **точными UTF-8 байтами тела ответа** (тем самым телом, которое пришло по HTTPS, без перекодирования и перестановки полей).
- **Ключ:** `update.signature_public_key` в самом JSON v2 — публичный ключ Ed25519 в base64: 32 сырых байта, SPKI DER (44 байта) или PEM с `BEGIN PUBLIC KEY`.
- **Первое получение:** если в ответе есть ключ и заголовок `X-Fetu-Signature`, приложение проверяет подпись этим ключом и закрепляет ключ (TOFU). Если заголовка нет, ключ не закрепляется — такой JSON можно импортировать вручную, но защита ещё не включена.
- **Обновления:** после закрепления ключа каждый следующий ответ обязан содержать `X-Fetu-Signature`, подпись проверяется закреплённым ключом. Подпись чужим ключом, отсутствие заголовка или подмена тела отклоняют обновление с ошибкой «Подпись подписки невалидна»; остаётся Last-Known-Good подписка.
- **Ротация ключа:** новый ключ в `update.signature_public_key` принимается, только если тело ответа подписано **старым** закреплённым ключом; после успешной проверки новый ключ становится доверенным.
- **Ручной импорт:** ключ из JSON без заголовка подписи не закрепляется, поэтому импортированные вручную подписки не ломаются.

> **Зеркала.** Без подписи `update.url` и `update.fallback_urls` принимаются только на том же origin. Если подпись Ed25519 проверена, `update.fallback_urls` может указывать на другие HTTPS-хосты (основной `update.url` по-прежнему должен совпадать с origin ссылки). Все адреса `nodes[].domains[]` клиент использует как последовательный failover: active → backup → fallback, при равенстве — по `priority`.

---

## 3. Структура JSON v2

Полная карта документа:

```json
{
  "version": 2,
  "name": "MyVPN",
  "description": "Fast & Private VPN",
  "created_at": "2026-11-30T08:00:00Z",
  "expire_at": "2027-01-01T00:00:00Z",
  "update": {
    "url": "https://sub.example.com/u/token",
    "fallback_urls": ["https://sub.example.com/u/token-backup"],
    "interval": 3600
  },
  "nodes": [],
  "features": {
    "cascade": {},
    "split_tunnel": {},
    "network_hints": {},
    "dns": {},
    "health_check_urls": [],
    "heavy_check_urls": [],
    "smart_selection": {}
  },
  "branding": {},
  "cabinet": {},
  "account": {},
  "announcements": [],
  "provider_custom_cards": [],
  "node_badges_catalog": {},
  "developer_meta": {}
}
```

### 3.1. Корневые поля

| Поле | Тип | Обязательно | Что делает |
|---|---|:---:|---|
| `version` | `int` | **да** | Должно быть `>= 2`, иначе подписка отклоняется как устаревшая |
| `name` | `string` | **да** | Название подписки; пустое отклоняется |
| `nodes` | `array` | **да** | Узлы, от 1 до 200 (раздел 4) |
| `description` | `string` | нет | Описание; используется как запасной текст на главном экране, если нет сообщений/объявления |
| `created_at` | ISO 8601 | нет | Дата генерации; хранится, на логику не влияет |
| `expire_at` | ISO 8601 | нет | Срок действия. **Истёкшая подписка отклоняется** при загрузке |
| `update` | `object` | нет | Автообновление (раздел 2.4) |
| `features` | `object` | нет | Каскады, маршрутизация, сеть, DNS, проверки, умный выбор |
| `branding` | `object` | нет | Брендинг и ссылки (раздел 8) |
| `cabinet` | `object` | нет | Дашборд профиля (раздел 9) |
| `account`, `announcements`, `provider_custom_cards`, `node_badges_catalog`, `developer_meta` | `object` / `array` | нет | Прежние блоки кабинета (раздел 9.5) |

Дополнительно принимаются алиасы (на случай старых интеграций): `features.hints` = `features.network_hints`, `features.check_urls` = `features.health_check_urls`, `dns` / `health_check_urls` / `heavy_check_urls` / `check_urls` в корне. В новом коде используйте канонические пути из этого документа.

### 3.2. Когда подписка отклоняется целиком

- `version < 2`; пустой `name`; истёкший `expire_at`.
- `nodes` пуст или в нём больше 200 узлов; у узла больше 8 протоколов.
- После фильтрации не осталось ни одного узла с поддерживаемым протоколом.
- `features.cascade.enabled = true`, но `relays` пуст или релей невалиден (нет `id`, дублируется `id`, нет адресов или протоколов).

Узел с пустым `protocols[]` **молча отбрасывается**, остальные узлы остаются. Неизвестные клиенту типы протоколов внутри узла игнорируются: узел с одними такими типами остаётся в списке, но рабочих каналов у него нет. `trojan` поддерживается и создаёт рабочий канал (таблица 4.5). Канал `mieru` распознаётся парсером, но ядро его не собирает (`coreSupported: false`): он не попадает в перебор failover и отклоняется генератором конфига — узел с одним `mieru` останется без рабочих каналов.

### 3.3. Блок `update`

| Поле | Тип | Описание |
|---|---|---|
| `url` | `string` | Адрес обновления. Работает, только если тот же origin, что и ссылка подписки |
| `fallback_urls` (или `mirrors`) | `string[]` | Резервные адреса, только тот же origin |
| `interval` | `int` | Интервал в секундах; `<= 0` отключает автообновление; меньше 300 поднимается до 300 |
| `signature_public_key` | `string` | Публичный ключ Ed25519 для проверки подписи обновлений (раздел 2.5) |

---

## 4. Узлы и протоколы

### 4.1. Один сервер — один узел

**Простыми словами.** Пользователь видит в списке одну строку сервера («Германия»). Внутри строки — выпадающий список каналов: Hysteria 2, VLESS Reality, VLESS XHTTP через CDN. Канал — это пара **протокол + транспорт** (`vless` + `reality` + `tcp`, `vless` + `xhttp` и т. д.). Переключение канала происходит без разрыва сессии (Zero-Drop).

Что это значит для провайдера:

- все каналы одного физического сервера — в один объект `nodes[]`;
- имя узла описывает локацию (страна/город), а не протокол: `Германия`, а не `Германия • REALITY`;
- если у канала свой адрес входа (CDN-домен для XHTTP/WS, прямой IP для Reality/Hysteria 2) — задайте `protocols[].address` внутри этого канала;
- **JSON v2 клиент не склеивает автоматически**: группировка узлов работает только для сторонних форматов панелей (раздел 12.4). В JSON v2 один сервер должен быть одним узлом изначально.

### 4.2. Поля узла

| Поле | Тип | Обязательно | Статус и описание |
|---|---|:---:|---|
| `id` | `string` | **да** | Стабильный уникальный идентификатор. Используется в каскадах, привязках, умном выборе |
| `name` | `string` | **да** | Отображаемое имя (локация). Не должно дублировать протокол |
| `country` | `string` | нет | Код страны ISO 3166-1 alpha-2: `NL`, `DE`. Для флага и группировки |
| `city` | `string` | нет | Город |
| `domains[]` | `array` | нет | Адреса входа (раздел 4.3) |
| `entries[]` | `array` | нет | Входы узла — поддерживаются и переключаются клиентом (раздел 4.4) |
| `protocols[]` | `array` | **да** | Каналы узла, от 1 до 8 (раздел 4.5) |
| `badges` | `string[]` | нет | Идентификаторы бейджей. Участвуют в автоопределении узла-заглушки «Автопилот»; каталог `node_badges_catalog` пока не отображается |
| `load_percent` (или `load`) | `number` | нет | Загрузка сервера 0–100. Учитывается локальным скорингом умного выбора |
| `weight` | `number` | нет | Вес узла в умном выборе, больше 0 |
| `ip_type` (или `network_type`) | `string` | нет | `residential`, `isp`, `datacenter` — **зарезервировано**, не влияет на выбор |
| `domain_rotation` | `object` | нет | **Зарезервировано**, не применяется |
| `metrics` | `object` | нет | Можно передать `load_percent`/`load`, `weight`, `ip_type` вложенным объектом вместо полей узла |

### 4.3. Адреса узла (`domains[]`) и адрес канала

`domains[]` — массив **объектов** (строки игнорируются):

```json
{
  "domains": [
    { "address": "fra1.example.com", "priority": 1, "type": "domain", "status": "active" },
    { "address": "203.0.113.10",     "priority": 2, "type": "ip",     "status": "fallback" }
  ]
}
```

| Поле | Значения | По умолчанию |
|---|---|---|
| `address` | Домен или IP | — |
| `status` | `active` → `backup` → `fallback` | `active` |
| `type` | `domain`, `ip` | `domain` |
| `priority` | Число; меньше = выше внутри статуса | `999` |

**Как клиент выбирает адрес (важно):** стартовый адрес — один лучший (сначала по статусу `active` → `backup` → `fallback`, затем по `priority`). При построении списка кандидатов failover (`toProtocolCandidates`), если у узла не заданы `entries[]` и у канала не заполнен `protocols[].address`, **все непустые уникальные адреса `domains[]` входят в перебор** в том же порядке (текущий рабочий адрес ставится первым), чтобы смерть одного входа не оставляла узел без вариантов. Поле `protocols[].address` закрепляет за каналом свой адрес (например, домен CDN для XHTTP) — тогда канал ходит только на него. Разные каскадные входы с собственными портами/статусами передавайте в `entries[]` (раздел 4.4).

Если `domains[]` пуст, клиент возьмёт адрес из первого протокола, у которого задан `address`.

**SNI, пароли и ключи** общие для всех каналов узла и не дублируются в `domains[]`; SNI задаётся в `credentials` (`tls_sni`) или в `reality.server_name`.

### 4.4. Входы узла (`entries[]`)

Формат позволяет описать несколько входов («дверей») одного выходного узла: основной каскад, резервный, прямой.

```json
{
  "entries": [
    { "id": "cascade-a", "address": "entry1.example.com", "priority": 1, "status": "active",
      "ports": { "hysteria2": 8448, "anytls": 8448 } },
    { "id": "direct", "address": "exit.example.com", "priority": 3, "status": "fallback",
      "ports": { "hysteria2": 8443, "anytls": 8443 } }
  ]
}
```

| Поле | Описание |
|---|---|
| `id` | Идентификатор входа |
| `address` | Адрес входа (домен/IP); пустой адрес — запись отбрасывается |
| `priority` | Число, меньше = раньше (по умолчанию `999`) |
| `status` | `active` → `backup` → `fallback` |
| `ports` | Порты по типу протокола. Ключ — `type` протокола (`hysteria2`, `vless`, `anytls`…). Нет ключа — берётся `protocols[].port` |

> **Как это работает в клиенте:** кандидаты строятся «дверь × протокол». Подключение начинается с текущей (или лучшей по статусу) двери; при отказе протокола клиент пробует остальные протоколы этой двери, затем переходит на следующую дверь того же выходного узла. `address` и `ports` берутся из двери, SNI/пароли/ключи — из `protocols[]` и общие для всех дверей. Порты в `ports` необязательны: без ключа протокола используется `protocols[].port`.
>
> **Требование к провайдеру:** все двери одного узла должны принимать общие SNI и учётные данные узла. Если двери требуют разный SNI, это разные узлы (отдельные `nodes[]`), а не `entries[]`. Диапазон портов (`server_ports` / `mport` / `hop_interval`) в протоколе относится только к `active`-двери; для `backup`/`fallback` клиент использует одиночный порт из `entries[].ports`. Если у протокола задан `address`, это адрес конкретного канала: он важнее адреса двери, а порт по-прежнему берётся из двери; не задавайте его, если канал должен переключаться между дверями по адресу. Если вход пересылает трафик прозрачно (DNAT, мост, WireGuard-звено), не заполняйте `features.cascade.relays` (раздел 5).

### 4.5. Протоколы (`protocols[]`)

```json
{
  "type": "vless",
  "address": "nl1-cdn.example.com",
  "port": 443,
  "priority": 3,
  "credentials": {
    "uuid": "11111111-2222-3333-4444-555555555555",
    "transport": "xhttp",
    "mode": "auto",
    "path": "/xhttp",
    "host": "nl1-cdn.example.com",
    "tls_sni": "nl1-cdn.example.com"
  }
}
```

Общие поля элемента `protocols[]`:

| Поле | Тип | Описание |
|---|---|---|
| `type` | `string` | Тип протокола (таблица ниже). Псевдонимы нормализуются |
| `port` | `int` | Порт канала, `1–65535` |
| `priority` | `int` | Приоритет failover: меньше = раньше. По умолчанию `999` |
| `address` | `string` | Необязательный домен/IP только для этого канала. Если задан — используется для этого канала на всех дверях (важнее адреса двери); порт двери сохраняется. Если не задан — берётся адрес двери или лучший адрес узла (`domains[]` / `primaryAddress`) |
| `credentials` | `object` | Все параметры протокола (пароль, UUID, SNI, транспорт, TLS…). **Рекомендуемый способ** |
| `reality` | `object` | Блок Reality для VLESS (отдельный объект, не внутри `credentials`) |
| `obfuscation` | `object` | Блок обфускации (например, Salamander для Hysteria 2) |

**Правило `credentials`:** параметры можно положить рядом с `type`/`port` (плоско) **или** внутрь `credentials`. Если `credentials` присутствует, он имеет приоритет, а известные поля верхнего уровня не читаются. Не дублируйте их в двух местах. Незнакомые поля верхнего уровня отбрасываются; внутри `credentials` сохраняются все.

**Канал** определяется парой `type + transport` (для VLESS и VMess). Поэтому `vless` с Reality и `transport: "tcp"` и `vless` с `transport: "xhttp"` — два разных канала одного узла с независимыми адресами и приоритетами.

Псевдонимы `type`: `hy2` → `hysteria2`, `awg` / `amnezia-wg` → `amneziawg`, `wg` → `wireguard`, `ss` → `shadowsocks`, `naiveproxy` → `naive`, `any-tls` → `anytls`, `shadow-tls` → `shadowtls`, `tt` / `trust-tunnel` → `trusttunnel`, `olc-rtc` → `olcrtc`, `storm-dns` / `masterdns` → `stormdns`.

Псевдонимы `transport`: `raw` → `tcp`, `splithttp` / `split-http` → `xhttp`, `websocket` → `ws`, `http-upgrade` → `httpupgrade`, `h2` → `http`, `gun` → `grpc`, `mkcp` → `kcp`. Отсутствующий транспорт у VLESS/VMess = `tcp`.

### 4.6. Поддерживаемые протоколы

| `type` | Транспорт | Статус | Обязательные поля (в `credentials`, если не указано иное) | Ключевые необязательные поля |
|---|---|---|---|---|
| `hysteria2` | UDP / QUIC | Работает, 1-й эшелон | `password` | `tls_sni`, `up_mbps`, `down_mbps`, `server_ports` / `ports` / `mport` (`"20000-30000"` или `"20000:30000"`), `hop_interval`, `alpn`, `tls_insecure`, `obfuscation: {"type":"salamander","password":"…"}` |
| `amneziawg` | UDP | Работает, 1-й эшелон | `private_key` (или `client_private_key`), `peer_public_key` (или `server_public_key`) | `local_address` (по умолчанию `10.0.0.2/32`), `mtu`, `pre_shared_key`, `reserved`, `persistent_keepalive_interval`, `jc`, `jmin`, `jmax`, `s1`–`s4`, `h1`–`h4`, `i1`–`i5`, `id`, `ip`, `ib`, `header_protection_key`, `content_padding_addition`, `rekey_*`, `keepalive_timeout`, `max_handshake_attempts`, `random_trailers`, `disable_cookies` |
| `vless` | TCP / WS / gRPC / HTTP / HTTPUpgrade / XHTTP | Работает; с блоком `reality` → **VLESS Reality**, 2-й эшелон | `uuid` | `flow` (для Reality+TCP по умолчанию `xtls-rprx-vision`), `transport`, `mode` (`auto`, `packet-up`, `stream-up`, `stream-one`), `path`, `host`, `service_name`, `headers`, `x_padding_bytes`, `xmux`, `extra`, `xhttp`, `no_grpc_header`, `tls_sni`, `utls_fingerprint`, `tls_fragment`, `fragment_fallback_delay`, `tls_record_fragment`, `encryption`, `tls_insecure`, `alpn`, `multiplex` / `mux`, `ech` |
| `reality` (блок у VLESS) | — | Должен содержать `public_key` | — | `server_name` (SNI), `short_id`, `key_share` (`hybrid` / `classical`), `client_version` (`x.y.z`) |
| `anytls` | TCP | Работает, стелс | `password` (непустой) | `tls_sni`, `utls_fingerprint`, `alpn`, `idle_session_check_interval`, `idle_session_timeout`, `min_idle_session`, `ech` / `ech_config` |
| `naive` | TCP / QUIC (Cronet) | Работает, 3-й эшелон | `username` | `password`, `tls_sni`, `quic`, `quic_congestion_control` (`bbr` / `bbr2` / `cubic` / `reno`), `insecure_concurrency`, `udp_over_tcp` (`true` или `{"enabled":true,"version":1\|2}`), `extra_headers` (заголовок → строка или список строк). TLS-параметры (fingerprint, alpn, fragment) ядром для Cronet запрещены и не передаются |
| `shadowsocks` | TCP / UDP | Совместимость | `password` | `method` (по умолчанию `2022-blake3-aes-256-gcm`), `plugin`, `plugin_opts` |
| `vmess` | TCP / WS / gRPC / HTTP / HTTPUpgrade / XHTTP | Совместимость | `uuid` | `alter_id` (по умолчанию `0`), `security` (по умолчанию `auto`), `transport`, `tls_enabled` (`true` / `"tls"` / `1`), `tls_sni`, `utls_fingerprint`, `alpn`, `tls_fragment`, `tls_record_fragment`, XHTTP-поля |
| `tuic` | UDP / QUIC | Совместимость | `uuid`, `password` | `congestion_control` (по умолчанию `bbr`), `udp_relay_mode` (по умолчанию `native`), `zero_rtt_handshake`, `tls_sni`, `alpn` |
| `shadowtls` | TCP | Совместимость | `shadowtls_password`, `password` (Shadowsocks), `method` (по умолчанию `aes-128-gcm`), `shadowtls_version` (по умолчанию `3`) | `tls_sni`, `utls_fingerprint`, `alpn`, `tls_fragment`, `tls_record_fragment` |
| `wireguard` | UDP | Совместимость | `private_key`, `peer_public_key` | `pre_shared_key`, `local_address`, `mtu`, `reserved`, `persistent_keepalive_interval` (или `keepalive`), `listen_port`, `udp_timeout`, `workers` |
| `trojan` | TCP / WS / gRPC / HTTP / HTTPUpgrade / XHTTP | Совместимость | `password` | `tls_sni`, `utls_fingerprint`, `alpn`, `tls_insecure`, `tls_fragment`, `tls_record_fragment`, `transport`, `path`, `host`, `service_name`, `mode`, `multiplex` / `mux`, `ech` |
| `trusttunnel` | TCP (HTTP/2 поверх TLS) / UDP (HTTP/3 поверх QUIC) | Работает, встроенный протокол ядра; стелс под HTTPS | `username`, `password` | `tls_sni` (обязателен, если сервер задан IP), `quic`, `quic_congestion_control` (`bbr` / `cubic` / `reno`), `network` (`tcp` / `udp` или список), `health_check`, `idle_timeout`, `tls_insecure`, `tls_fragment`, `fragment_fallback_delay`, `tls_record_fragment`, `alpn`, `utls_fingerprint` (по умолчанию `chrome`; с `quic` не передаётся), `disable_sni`, `certificate` / `certificate_path`, `ech` |
| `masque` | UDP (HTTP/3 CONNECT-IP) / TCP (HTTP/2) | Работает, встроенный протокол ядра; профиль `cloudflare` = WARP, `standard` = свой CONNECT-IP сервер | `profile` (`cloudflare` / `standard`, по умолчанию `cloudflare`), `ip` или `ipv6` (хотя бы один; можно с CIDR) | `vhttp` (`auto` / `h3` / `h2`, по умолчанию `auto`), `private_key` и `public_key` (обязательны для `cloudflare`; base64 DER ECDSA P-256), `uri` (обязателен для `standard`, например `https://host/.well-known/masque/ip/*/*/`), `mtu`, `idle_timeout`, `keep_alive_period`, `network_list` (`tcp` / `udp` или список), `tls_sni`, `tls_insecure`, `disable_sni`, `tls_fragment`, `fragment_fallback_delay`, `tls_record_fragment` |
| `olcrtc` | TCP через WebRTC-транспорт (сторонний видеосервис) | Работает, внешний модуль (sidecar OlcRTC); обход белых списков | `provider` (`jitsi`, `telemost`, `wbstream`, `salutejazz`, `vkcalls`, `mtslink`, `dion`, `ktalk`, `bitrix24`, `vkteams`, `max` или `none`), `room_id`, `key` (ровно 64 hex-символа) | `transport` (`datachannel` по умолчанию, `vp8channel`, `seichannel`, `videochannel`), `channel_id`, `dns_server` / `dns_servers`, `token` (до 4096 символов; алиас `auth_token`), `engine_name`, `engine_url` (обязателен для `provider: none`, `http(s)://…`), `engine_token`, параметры полос `vp8_*`, `sei_*`, `video_*`, `direct_rules`, `liveness_*`, `max_session_duration`, `debug`; `udp: true` запрещён в этой версии |
| `stormdns` | TCP через DNS-туннель (локальный SOCKS5 StormDNS) | Работает, внешний модуль (sidecar StormDNS); медленный старт до 120 с | `domains` (1–16 валидных доменов), `key` | `encryption_method` (`2`–`5`, по умолчанию `5`; `none`/XOR запрещены), `resolvers` (IP, `IP:port` или CIDR; до 4096; CIDR не шире 16 хостовых бит), `query_type` (`TXT` по умолчанию, `NS`, `CNAME`, `SRV`, `RANDOM`, `AUTO`), `startup_mode` (`resolvers` по умолчанию или `logs`), `resolver_balancing_strategy` (`1`–`4`, по умолчанию `3`) |
| `mieru` | TCP | **Не работает в текущем ядре** | — | Распознаётся парсером, но генерация конфига отклоняется, канал пропускается при failover. Не используйте |

**ECH и multiplex (mux):**

- `multiplex` (алиас `mux`) — объект `{"enabled": true, "protocol": "smux" | "yamux" | "h2mux", "max_connections": 4, "min_streams": 2, "max_streams": 16, "padding": true}`. Поддерживается для `vless`, `vmess`, `shadowsocks`, `trojan`; `mux: false` отключает секцию.
- `ech` — объект `{"enabled": true, "config": ["<base64 ECHConfigList>"], "config_path": "/path", "query_server_name": "cloudflare-ech.com"}`; также принимаются плоские ключи `ech_config`, `ech_config_path`, `ech_query_server_name`. Клиент сам оборачивает base64 ECHConfigList в PEM-блок `ECH CONFIGS`, который требует ядро, и передаёт в `tls.ech` для TLS-протоколов (кроме `naive`). Поля сохраняются из JSON/YAML панелей и `trojan://`.

**Детали VLESS Reality:**

- Reality включается, если объект `reality` не пустой. `public_key` обязателен, иначе канал не соберётся.
- SNI берётся из `reality.server_name`, иначе из `tls_sni` / `sni` / `server_name`.
- uTLS-отпечаток берётся из `credentials.utls_fingerprint` (или `fp`); для Reality по умолчанию `chrome`.
- `fingerprint` внутри объекта `reality` **не читается** — это частая ошибка.
- `flow` для Reality + обычный TCP по умолчанию `xtls-rprx-vision`; для XHTTP/WS/gRPC flow отбрасывается (кроме случая с явным VLESS `encryption`).

**Детали AmneziaWG:**

- Обязательны `private_key` и `peer_public_key`; порт положительный.
- `jmin <= jmax`, иначе конфиг не собирается.
- `header_protection_key` — base64 ровно на 32 байта; если задан ненулевой ключ, требуется `s1–s4 >= 12`. Нулевой ключ опускается.
- Для `h1–h4`, `s1–s4`, `i1–i5` действуют проверки ядра; при некорректных значениях канал пропускается как невалидный.

**Детали TrustTunnel:**

- TLS обязателен. `username` и `password` должны быть непустыми; порт — `1–65535`.
- Если `server` — IP-адрес, `tls_sni` (или `sni` / `server_name`) обязателен: ядро не угадывает SNI для IP.
- `quic: true` включает HTTP/3 поверх QUIC; `quic_congestion_control` — только `bbr`, `cubic` или `reno`. С `quic: true` uTLS-отпечаток не передаётся (ядро его не поддерживает для QUIC).
- `network` принимает только `tcp` / `udp` (строку или список; регистр не важен). Пустое значение опускается, неизвестная сеть отклоняется.
- `certificate` — PEM-строка или список PEM-сертификатов; `certificate_path` — путь к PEM-файлу.
- Одна сессия на узел, TLS-in-TLS паддинга нет. Для обхода DPI используйте `tls_fragment` / `tls_record_fragment`.

**Детали MASQUE:**

- Профиль `cloudflare` — Cloudflare WARP: обязательны `private_key` и `public_key` (base64 DER ECDSA P-256), а также `ip` или `ipv6`. Приватный ключ не покидает устройство.
- Профиль `standard` — собственный CONNECT-IP сервер: обязателен `uri` (например, `https://host/.well-known/masque/ip/*/*/`), `vhttp: h2` не поддерживается (используйте `h3` или `auto`). В закреплённом ядре у `standard` нет полей `username` / `password` (Basic Auth) — не передавайте их.
- `vhttp: auto` для `cloudflare` может откатиться на HTTP/2, поэтому `mtu > 16000` допустим только при `h3` или `auto` у `standard` (там ядро использует только h3). `mtu: 0` допустим.
- `network_list` принимает только `tcp` / `udp` (строку или список; регистр не важен).
- В URI-подписках поддерживается `masque://<privKey>@<host>:<port>?publickey=<pubKey>&address=<v4,v6>&profile=...&vhttp=...` (формат WARP/LxBox); ключи можно передавать и в query (`privatekey` / `private_key`, `publickey` / `public_key`).

**Детали OlcRTC (внешний модуль):**

- Fetu запускает `olcrtc` отдельным sidecar-процессом, выделяет ему loopback-порт SOCKS5 и передаёт в `sing-box-lx` обычный `socks`-outbound. Ключ, комната и остальные секреты не попадают в логи и диагностику (маскируются `key`, `room_id`, `token`, `engine_token`, `engine_url`).
- Разрешён только allowlist полей выше; неизвестные поля и попытки задать собственный listen-адрес/порт отклоняются до запуска. `udp: true` в этой версии отклоняется: модуль работает TCP-only.
- `transport` по умолчанию `datachannel`; для `vp8channel` доступны `vp8_fps`, `vp8_batch_size`, для `seichannel` — `sei_fps`, `sei_batch_size`, `sei_fragment_size`, `sei_ack_timeout_ms`, для `videochannel` — `video_width`, `video_height`, `video_fps`, `video_codec` (`qrcode` / `tile`), `video_qr_size`, `video_qr_recovery` (`low`/`medium`/`high`/`highest`), `video_tile_module`, `video_tile_rs`.
- `provider: none` требует `engine_url`, начинающийся с `http`; для остальных провайдеров `engine_url` необязателен. `token` (или `auth_token`) — до 4096 символов без управляющих символов.
- OlcRTC зависит от сторонних видеосервисов и их доступности; это экспериментальный транспорт для белых списков, а не замена быстрым протоколам. Исходящий трафик модуля (DNS провайдера, домены сервиса, WebRTC) маршрутизируется мимо TUN правилами обхода.
- В URI-подписках поддерживается `olcrtc://<Provider>?<Transport>[<key=value&…>]@<RoomID>#<Key>$<Mimo>` (URI v1 Ghostlane): параметры полосы задаются в `<…>` (например, `fps`, `batch`, `frag`, `ack-ms`, `video-*`), `$<Mimo>` — отображаемое имя. В `sub.md`-подписках строки `#name: …` задают имя подписки, а `##name: …` — имя ближайшего следующего OlcRTC-узла; для подписок без `olcrtc://` эти строки не меняют поведение.
- В `sing-box`/панельных JSON/YAML outbound-ах `type: olcrtc` поддерживаются как плоские поля, так и вложенные блоки `room`, `auth`, `crypto`, `net`, `engine`, `liveness`, `lifecycle`; контейнеры `vp8`/`sei`/`video` не разворачиваются в плоские поля — параметры полос передавайте плоско.

**Детали StormDNS (внешний модуль):**

- Fetu запускает `stormdns` отдельным sidecar-процессом с локальным SOCKS5 и передаёт в `sing-box-lx` `socks`-outbound; DNS-резолверы модуля идут мимо TUN. Конфиг модуля содержит только allowlist-поля, файлы создаются с правами `0600` во временной приватной директории.
- `encryption_method` по умолчанию `5`; значения `none`/XOR (`0`/`1`) запрещены. `key` обязателен (до 512 символов, без управляющих символов).
- `resolvers` — список IP-адресов, `IP:port` или CIDR; при отсутствии используются DNS-серверы физической сети/подписки. CIDR не должен раскрывать больше 65536 адресов (максимум 16 хостовых бит); IPv6-адреса принимаются в `[addr]:port`. Домены — только валидные DNS-имена (до 16).
- StormDNS — DNS-туннель: старт может занимать десятки секунд (бюджет до 120 с), скорость и задержка заметно хуже обычных протоколов. Это осознанный резерв для сетей с белыми списками, а не основной канал.
- В URI-подписках поддерживаются `stormdns://<base64url(JSON)>` и `masterdns://…` (совместимость WhiteDNS): JSON схемы `whitedns.profile` версии `1` (`profile.name`, `profile.server.domain`, `profile.server.encryption_key`, `profile.server.encryption_method`, необязательный `profile.resolvers`) или плоский объект (`domains`/`domain`, `key`/`encryption_key`, `encryption_method`/`data_encryption_method`, `resolvers`/`dns_servers`).
- В `sing-box`/панельных JSON/YAML outbound-ах поддерживается `type: stormdns` с плоскими полями allowlist.

**Детали XHTTP (VLESS/VMess):**

- Поддерживаются режимы `auto`, `packet-up`, `stream-up`, `stream-one`; поля `path`, `host`, `headers`, `x_padding_bytes`, `xmux` (`max_concurrency`, `max_connections`, `c_max_reuse_times`, `h_max_request_times`, `h_max_reusable_secs`) и параметры Xray в camelCase (`xPaddingBytes`, `maxConcurrency`…).
- `max_concurrency` и `max_connections` взаимоисключаемы: если заданы оба, `max_connections` отбрасывается.
- Значения XHTTP можно класть в `credentials`, в `xhttp` или в `extra` (объект или JSON-строка).

**Порядок каналов и failover в ядре `Leadaxe/sing-box-lx 1.14.11-lx.62`:**

- Основной порядок каналов внутри узла задаёт провайдер полем `protocols[].priority` (меньше = раньше; при равенстве — стабильный ключ канала). Рекомендуемый состав для стойкости к блокировкам: `hysteria2` / `amneziawg` → `vless`+Reality (Vision или XHTTP, фрагментация TLS) → `anytls` → `naive`.
- Если провайдерский порядок недоступен, запасной порядок стратегии по умолчанию: `hysteria2` → `amneziawg` → `vlessReality` → `anytls` → `naive` → … → `trusttunnel` → `masque` → `olcrtc` → `stormdns`. В панельных и URI-подписках `trusttunnel` получает priority `8`, `masque` — `9`, `olcrtc` — `16`, `stormdns` — `17`; в JSON v2 задавайте `priority` явно. Протоколы с `coreSupported: false` (`mieru`) пропускаются селектором каналов и отклоняются генератором конфига (`ConfigGenerationException`). Внешние модули требуют упакованный бинарник модуля на платформе: на Android это `arm64-v8a` и `x86_64` (в 32-битных `armeabi-v7a` сборках модули недоступны).
- Все записи таблицы 4.6, кроме `mieru`, собираются генератором в рабочий outbound/endpoint ядра `sing-box-lx`; `olcrtc` и `stormdns` при этом используют локальный SOCKS5 sidecar-модуля. Большие списки маршрутизации передавайте только через `.srs` (`rule_sets`, раздел 6) — десятки тысяч inline-правил приводят к нехватке памяти. Прокси-цепочки (`features.cascade.relays`) используйте только для настоящего прокси-релея с общими учётными данными; при прозрачной пересылке (DNAT, проброс портов) используйте `entries[]` или `protocols[].address` (раздел 5).

### 4.7. Примеры узлов

**Один сервер, три канала (Hysteria 2, VLESS Reality, VLESS XHTTP через CDN):**

```json
{
  "id": "de-1",
  "name": "Германия",
  "country": "DE",
  "domains": [{ "address": "de1.example.com", "priority": 1, "status": "active" }],
  "protocols": [
    {
      "type": "hysteria2",
      "port": 443,
      "priority": 1,
      "credentials": {
        "password": "hy2-secret",
        "tls_sni": "de1.example.com",
        "up_mbps": 200,
        "down_mbps": 200
      },
      "obfuscation": { "type": "salamander", "password": "obfs-secret" }
    },
    {
      "type": "vless",
      "port": 443,
      "priority": 2,
      "credentials": {
        "uuid": "11111111-2222-3333-4444-555555555555"
      },
      "reality": {
        "server_name": "www.microsoft.com",
        "public_key": "REALITY_PUBLIC_KEY_BASE64",
        "short_id": "a1b2c3d4"
      }
    },
    {
      "type": "vless",
      "address": "de1-cdn.example.com",
      "port": 443,
      "priority": 3,
      "credentials": {
        "uuid": "11111111-2222-3333-4444-555555555555",
        "transport": "xhttp",
        "mode": "auto",
        "path": "/xhttp",
        "host": "de1-cdn.example.com",
        "tls_sni": "de1-cdn.example.com"
      }
    }
  ]
}
```

**AmneziaWG:**

```json
{
  "id": "fi-awg",
  "name": "Финляндия",
  "country": "FI",
  "domains": [{ "address": "fi1.example.com", "priority": 1, "status": "active" }],
  "protocols": [
    {
      "type": "amneziawg",
      "port": 51820,
      "priority": 1,
      "credentials": {
        "private_key": "CLIENT_PRIVATE_KEY",
        "peer_public_key": "SERVER_PUBLIC_KEY",
        "local_address": "10.66.66.2/32",
        "mtu": 1280,
        "jc": 4,
        "jmin": 40,
        "jmax": 70,
        "h1": 1000,
        "h2": 2000,
        "h3": 3000,
        "h4": 4000
      }
    }
  ]
}
```

**AnyTLS:**

```json
{
  "type": "anytls",
  "port": 8443,
  "priority": 2,
  "credentials": {
    "password": "anytls-secret",
    "tls_sni": "any.example.com"
  }
}
```

### 4.8. Порядок failover и выбор канала

- **Основной порядок задаёт провайдер через `priority`.** Клиент сортирует каналы узла по `priority` (меньше = раньше), при равенстве — по стабильному ключу канала. Рекомендуемая последовательность эшелонов: UDP (`hysteria2` / `amneziawg`) → `vless` Reality → `anytls` → `naive` → совместимость.
- **«Авто»** перебирает доступные каналы по этому порядку при сбое; на сотовой сети в стелс-режиме клиент отдаёт приоритет TCP-каналам (UDP может глушиться), а неудачный канал не выбирается повторно в рамках сессии.
- **Ручной выбор** пользователя (конкретный канал в списке) ставит его первым, остальные остаются резервом.
- Клиент универсален: узел может быть только UDP, только TCP, с одним или несколькими протоколами/транспортами. Неподдерживаемые протоколы игнорируются.
- Смена канала/протокола идёт через live-reload конфига (Zero-Drop), без разрыва пользовательской сессии.

---

## 5. Каскады (`features.cascade`)

### 5.1. Простыми словами

Каскад — это **два прокси-сервера друг за другом**: пользователь подключается к входному серверу (релею), а тот — к выходному серверу, который и выпускает трафик в интернет. Клиент строит такую цепочку сам: в конфиге ядра выходной узел подключается через `detour` на входной.

Зачем: спрятать выходной сервер от блокировок, разнести вход и выход по странам, иметь резервный вход на случай падения основного.

> **Не путайте два разных случая.**
>
> 1. **Настоящий прокси-каскад** — входной сервер сам является прокси (VLESS/AnyTLS/Hysteria 2/…), клиент подключается к нему напрямую и просит его соединиться с выходом. Для этого заполняется `features.cascade.relays`.
> 2. **Прозрачная пересылка** — вход просто пересылает пакеты на выход (DNAT, мост, WireGuard-звено на сервере, проброс портов). Здесь цепочки прокси нет: если заполнить `relays`, клиент попытается построить прокси-цепочку, которой на сервере нет, и подключение не заработает. Указывайте рабочий вход в `domains[]` узла (или в `protocols[].address`), а `features.cascade` не заполняйте.

### 5.2. Пример

```json
{
  "features": {
    "cascade": {
      "enabled": true,
      "topology_mode": "auto_mesh",
      "client_auto_failover": true,
      "relays": [
        {
          "id": "entry-se",
          "name": "Вход Швеция",
          "country": "SE",
          "priority": 1,
          "domains": ["entry1.example.com"],
          "backup_relay_ids": ["entry-nl"],
          "attached_exit_nodes": ["de-1"],
          "protocols": [
            {
              "type": "vless",
              "port": 443,
              "priority": 1,
              "credentials": {
                "uuid": "22222222-3333-4444-5555-666666666666",
                "tls_sni": "entry1.example.com"
              }
            }
          ]
        },
        {
          "id": "entry-nl",
          "name": "Вход Нидерланды",
          "country": "NL",
          "priority": 2,
          "domains": ["entry2.example.com"],
          "attached_exit_nodes": ["de-1"],
          "protocols": [
            {
              "type": "anytls",
              "port": 8443,
              "priority": 1,
              "credentials": {
                "password": "relay-anytls-secret",
                "tls_sni": "entry2.example.com"
              }
            }
          ]
        }
      ]
    }
  }
}
```

### 5.3. Поля `features.cascade`

| Поле | Тип | По умолчанию | Описание |
|---|---|---|---|
| `enabled` | `bool` | `false` | Включает клиентские каскады. При `true` обязательны корректные `relays` |
| `topology_mode` | `string` | `auto_mesh` | `auto_mesh`, `isolated`, `single` (раздел 5.5) |
| `client_auto_failover` | `bool` | `true` | Разрешает клиенту переходить на `backup_relay_ids` и на резервные релеи |
| `relays[]` | `array` | — | Входные прокси-релеи |
| `domain_rotation`, `protocol_failover`, `server_selection` | `object` | — | **Зарезервировано**: разбираются и хранятся, в работе не используются |

### 5.4. Поля `relays[]`

| Поле | Тип | Обязательно | Описание |
|---|---|:---:|---|
| `id` | `string` | **да** | Уникальный идентификатор релея. Пустой или повторяющийся отклоняет всю подписку |
| `name` | `string` | нет | Отображаемое имя; если пусто — берётся `id` |
| `country` | `string` | нет | Код страны (по умолчанию `RU`) |
| `priority` | `int` | нет | Порядок выбора, меньше = раньше (по умолчанию `999`) |
| `domains[]` | `string[]` или `object[]` | **да** | Адреса релея. Можно строками (`["entry1.example.com"]`) или объектами как у узла. Первая строка/active — основной адрес, остальные считаются резервными; клиент берёт лучший |
| `protocols[]` | `array` | **да** | Протоколы релея, формат как у `nodes[].protocols[]` (раздел 4.5) |
| `backup_relay_ids` | `string[]` | нет | Релеи, на которые переключаться при сбое текущего |
| `attached_exit_nodes` | `string[]` | нет | Идентификаторы выходных узлов (`nodes[].id`), к которым привязан релей |
| `inter_node_protection` | `object` | нет | **Зарезервировано**, не применяется |

Ограничения:

- `wireguard` и `amneziawg` не могут быть релеем цепочки `detour` — такие протоколы релея отбрасываются при выборе.
- `domains` должны содержать хотя бы один непустой адрес, `protocols` — хотя бы один поддерживаемый протокол.
- SNI/учётные данные общие для всех релеев одного `id`; протокол релея должен быть реальным рабочим outbound-прокси.

### 5.5. Режимы `topology_mode`

| Режим | Как клиент строит цепочку |
|---|---|
| `auto_mesh` | Основные релеи (привязанные к выходному узлу, а если привязок нет ни у кого — все) → их `backup_relay_ids` (в ширину, без циклов) → затем все оставшиеся релеи по `priority` |
| `isolated` | Только релеи, явно привязанные к выходному узлу, и их `backup_relay_ids`. Если ни один релей не привязан к узлу — узел подключается напрямую, без каскада |
| `single` | Только привязанные релеи и их `backup_relay_ids`; остальные релеи не добавляются |

Если хотя бы у одного релея заполнен `attached_exit_nodes`, для каждого выходного узла основными считаются только релеи, где этот узел указан. Если привязок нет ни у одного релея, основными считаются все релеи.

Если `client_auto_failover: false`, клиент не разворачивает `backup_relay_ids` и не добавляет остальные релеи — используются только основные.

### 5.6. Как работает failover каскада

- Для выбранного выходного узла клиент строит упорядоченный список релеев (алгоритм выше) и все протоколы каждого релея по `priority`.
- Входной релей добавляется в конфиг ядра как отдельный outbound, выходной узел ссылается на него через `detour`.
- При сбое текущего релея клиент переключается на следующий релей из списка через live-reload (`reloadConfig`), без разрыва сессии. Выходной узел при этом не меняется, поэтому строгая изоляция (`strictSameExitOnly`) такой переход не запрещает.
- Если все релеи недоступны и резервов нет — узел без каскада не остаётся: клиент сообщает честную ошибку исчерпания каналов (Kill Switch удерживает трафик), а не показывает зелёный статус.

---

## 6. Раздельное туннелирование и `.srs`

Блок `features.split_tunnel` позволяет провайдеру задать **маршрутизацию по умолчанию** (что пускать через VPN, что напрямую) и поставлять автономные бинарные наборы правил `.srs` (sing-box rule-set). Пользователь может изменить настройки у себя — правила провайдера не имеют силы выше личных исключений пользователя.

### 6.1. Пример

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
          "name": "Недоступные напрямую",
          "url": "https://cdn.example.com/rules/unblock.srs",
          "backup_urls": ["https://mirror.example.net/rules/unblock.srs"],
          "action": "proxy",
          "region": "RU",
          "sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
          "max_size_kb": 4096,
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

### 6.2. Поля `split_tunnel`

| Поле | Тип | По умолчанию | Описание |
|---|---|---|---|
| `enabled` | `bool` | `false` | Включает по умолчанию пакет **инлайн-правил** провайдера. На `.srs`-наборы не влияет — у каждого свой `enabled_by_default` |
| `default_mode` | `string` | подсказка | `smart`, `global`, `selective`. Применяется, только пока пользователь сам не менял маршрутизацию |
| `default_action` | `string` | `proxy` | `proxy`, `direct`, `block`. Действие пакета инлайн-правил и его категория; у каждого правила всё равно указывайте `action` явно |
| `region` | `string` | `GLOBAL` | Подсказка региона: `RU`, `TR`, `IR`, `CN`, `KZ`, `BY`, `AE`, `GLOBAL`. Неизвестный код становится `GLOBAL` |
| `bypass_local_network` | `bool` | — | Подсказка: не заворачивать локальную сеть в туннель |
| `split_dns` | `bool` | — | Подсказка: Split-DNS для ресурсов, идущих напрямую |
| `rule_sets[]` | `array` | — | Внешние `.srs`-наборы |
| `rules[]` | `array` | — | Компактные инлайн-правила |

Подсказки (`default_mode`, `region`, `bypass_local_network`, `split_dns`) применяются, только если у пользователя ещё нет своей конфигурации маршрутизации. После первой ручной настройки они не перезаписывают выбор пользователя.

### 6.3. Поля `rule_sets[]`

| Поле | Тип | Обязательно | Описание |
|---|---|:---:|---|
| `id` (или `tag`) | `string` | **да** | Идентификатор набора (тег в ядре, ключ кэша, переключатель в UI) |
| `url` | `string` | **да** | Основной адрес `.srs`, только `https://` |
| `backup_urls` (или `mirrors`) | `string[]` | нет | Зеркала. Всего адресов (основной + зеркала) не больше **6** |
| `action` (или `outbound`) | `string` | нет | `proxy`, `direct`, `block`. По умолчанию **`direct`** |
| `sha256` | `string` | нет | Ожидаемый SHA-256 файла. Если задан — проверяется, несовпадение считается ошибкой загрузки |
| `max_size_kb` | `int` | нет | Лимит размера. По умолчанию 4096 КБ (на iOS 2048 КБ), потолок 15360 КБ (на iOS 2048 КБ) |
| `name` | `string` | нет | Название набора в интерфейсе |
| `description` | `string` | нет | Описание набора |
| `region` (или `country_code`) | `string` | нет | Регион для группировки; по умолчанию `GLOBAL` |
| `enabled_by_default` | `bool` | нет | Включён ли набор по умолчанию (по умолчанию `true`) |
| `is_ip_only` | `bool` | нет | Набор только с IP/CIDR (или `type: "geoip"`). Влияет на сборку правил ядра |
| `update_interval_sec`, `optional` | — | нет | **Зарезервировано**: разбираются, но периодичность обновления и обязательность набора сейчас не используются |

### 6.4. Инлайн-правила (`rules[]`)

| Поле | Значения |
|---|---|
| `type` | `domain_exact` (или `domain`), `domain_suffix`, `domain_keyword`, `ip_cidr`, `geoip`, `process` (или `package_name`). Неизвестный тип игнорируется |
| `patterns` | Массив строк. Доменные паттерны нормализуются (`.ru` → `ru`) |
| `action` | `proxy`, `direct`, `block`. Если пропущен или неизвестен — считается `proxy` |
| `name` | Необязательная подпись (в конфиг не попадает) |

Лимит: **не более 500 активных инлайн-правил всего**, включая личные правила пользователя. Правила провайдера добавляются после пользовательских и обрезаются по остатку лимита. Для больших списков используйте `.srs`; инлайн-правила держите компактными (до нескольких десятков).

### 6.5. Как клиент работает с `.srs`

1. **Зеркала.** Пробует `url`, затем `backup_urls` по порядку; адреса только `https`, редиректы — до 3 на каждый переход и только на `https`.
2. **Кэш и целостность.** Для основного адреса отправляет `If-None-Match` (`ETag`) и обрабатывает `304`. Если задан `sha256` — сверяет; поток обрывается при превышении лимита размера; запись на диск атомарная.
3. **Защита памяти.** Лимит размера действует всегда; на iOS потолок 2048 КБ.
4. **Last-Known-Good.** При сбое сети/блокировке CDN используется последний удачный файл. Если VPN уже подключён, недокачанные наборы докачиваются через туннель и применяются без разрыва соединения.
5. **Настройки по умолчанию.** `default_mode`, `region`, `bypass_local_network`, `split_dns` действуют до первой ручной настройки; личные правила пользователя всегда выше правил провайдера.

Сборка `.srs` на стороне провайдера:

```bash
sing-box rule-set compile unblock.json -o unblock.srs
sha256sum unblock.srs
```

> **Совет.** Настройте CDN/сервер на отдачу `ETag` — тогда неизменённый набор отдаётся как `304 Not Modified` и не скачивается заново.

---

## 7. Сеть, DNS и проверки

### 7.1. Подсказки сети (`features.network_hints`)

Провайдер может рекомендовать протокол и MTU для типа сети или конкретного оператора. Клиент применяет подсказки при выборе «Авто» и при смене сети без разрыва соединения.

```json
{
  "features": {
    "network_hints": {
      "enabled": true,
      "rules": [
        { "network_type": "cellular", "recommended_protocol": "vlessReality", "mtu": 1360 },
        { "network_type": "cellular", "carrier": "turkcell", "recommended_protocol": "naive", "mtu": 1380 },
        { "network_type": "wifi", "recommended_protocol": "hysteria2", "mtu": 1500 }
      ]
    }
  }
}
```

| Поле | Значения | Описание |
|---|---|---|
| `network_type` (или `kind`) | `wifi`, `cellular`, `ethernet`, `other`, `none` (псевдонимы `mobile`/`cell`, `eth`) | Тип сети |
| `country` (или `region`) | Строка | Код страны/региона устройства (`RU`, `IR`, `CN`) или его подстрока; сравнивается с локалью ОС без учёта регистра |
| `carrier` | Строка | Подстрока названия оператора или MCC-MNC (`MTS`, `25001`, `43211`). На Android берётся из сети без запроса опасных разрешений; если ОС не отдала — отпечаток остаётся `cell:mobile` |
| `recommended_protocol` (или `protocol`) | **Точное имя** (`ProtocolType.name`, с учётом регистра): `hysteria2`, `amneziaWg`, `vlessReality`, `anytls`, `naive`, `shadowsocks`, `wireguard`, `vless`, `tuic`, `vmess`, `shadowTls`, `trojan`, `trusttunnel`, `masque`, `olcrtc`, `stormdns` (`mieru` тоже разбирается, но нерабочий в ядре) | Рекомендуемый протокол. Неизвестное имя игнорируется |
| `mtu` | `1280`–`9000` | Рекомендуемый MTU TUN-интерфейса. Вне диапазона игнорируется |
| `port` | `int` | Запасной порт подключения (1–65535): заменяет порт узла и убирает диапазоны `server_ports`/`mport` для этой сети |
| `tls_fragment` (или `fragment`) | `bool` | Включает фрагментацию TLS ClientHello для VLESS/Reality/VMess/AnyTLS/ShadowTLS |
| `record_fragment` | `bool` | Фрагментация записей TLS (вместе с `tls_fragment`) |
| `utls_fingerprint` (или `fp`) | Строка (`chrome`, `firefox`, `safari`, `ios`…) | Отпечаток uTLS; применяется к тем же TLS-протоколам, NaiveProxy игнорирует |

Подсказки применяются автоматически при смене сети и перед подключением: клиент пересобирает конфиг с новым портом/стелсом. Если блокировка TLS сохраняется, приложение само усиливает стелс (фрагментация → смена отпечатка) и только затем переходит на следующий протокол.

- Проверяются правила по порядку; побеждает первое подходящее.
- На сотовой сети в стелс-режиме UDP-подсказка игнорируется — клиент выбирает TCP-канал, даже если подсказка указывает Hysteria 2.
- Узел, у которого нет рекомендованного протокола, просто остаётся на своём лучшем канале.

### 7.2. DNS подписки (`features.dns`)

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

- Принимается объект или строка. Псевдонимы: `primary` / `doh` / `server`; `fallback` / `backup`; `label` / `name`.
- Форматы адреса: `https://`, `tls://`, `quic://`, `h3://`, `udp://`, `tcp://` с хостом или просто IP-адрес (трактуется как UDP). Некорректный адрес игнорируется.
- По умолчанию у пользователя режим «Из подписки (если задан)»: если подписка передала валидный DNS, используется он. Режим «Всегда мой DNS» в настройках полностью переопределяет DNS подписки.
- Резервный DNS всегда отличается от основного: если `fallback` не задан или совпал с `primary`, клиент подставит независимый резерв из настроек пользователя/встроенного каталога.

### 7.3. Проверка связи (`features.health_check_urls`)

```json
{
  "features": {
    "health_check_urls": [
      "https://probe.example.com/generate_204"
    ]
  }
}
```

Принимаются только `https://` без `user@`. В проверке «жив ли интернет» учитывается не больше **3** точек; в проверке трафика через туннель используются все переданные адреса. У адресов две роли.

**Роль 1. Проверка трафика через туннель.** Клиент запрашивает адреса через VPN и ждёт `200` или `204`; таймаут 3 с, запросы идут наперегонки (побеждает первый успешный). Если провайдерских адресов нет или они не ответили, используются встроенные независимые адреса как резерв.

**Роль 2. Своя точка в проверке «жив ли интернет».** Когда все каналы узла перестали отвечать, клиент должен понять: умер сервер или у пользователя пропал интернет. Проверка идёт слоями:

| Слой | Что проверяется | Кто отвечает |
|---|---|---|
| 1 | Пять независимых IP-точек: российские сайты из разных сетей (Яндекс DNS, VK, Ozon) и два зарубежных резолвера (Cloudflare, Google), TCP 443 | клиент |
| 2 | Состояние ОС Android на физической сети: подтверждён ли выход в интернет | система |
| 3 | Ваши точки: хосты из `health_check_urls`, а если их нет — домены подписки (основной и резервные из `update.fallback_urls`) | вы |

- Интернет считается живым, если ответил хотя бы один слой. Слой 1 работает по IP-адресам, чтобы не зависеть от DNS при мёртвом туннеле.
- Слой 3 открывает **TCP-соединение** к хосту и порту адреса в обход туннеля. Порт берётся из URL: `https://` → 443, `http://` → 80, явный порт — как указано. Содержимое ответа не важно — достаточно, чтобы порт принимал соединения.
- Ваша точка может только **подтвердить** интернет, но не опровергнуть: если она не ответила, клиент не считает интернет отсутствующим (домен мог быть заблокирован или панель лежит).
- Если сеть требует авторизации на портале (гостиница, аэропорт, метро), проверка сразу считает, что интернета нет, и туннель не рвётся.
- Время на одну точку — 3 с на TCP-соединение; общий предел с учётом разрешения имени — 6 с.
- Если `health_check_urls` не заданы, дополнительно ничего делать не нужно: клиент возьмёт домены подписки.

Рекомендации:

- укажите 1–2 адреса на своём домене или на домене, который не блокируется в странах ваших пользователей и отвечает быстро;
- не указывайте только зарубежные домены — слои 1–2 останутся, но ваша точка может не работать в РФ;
- адрес должен отвечать `200`/`204` за 3 секунды и быть доступен из сетей ваших пользователей.

### 7.4. Тяжёлая проверка связи (`features.heavy_check_urls`)

```json
{
  "features": {
    "heavy_check_urls": [
      "https://probe.example.com/heavy"
    ]
  }
}
```

**Статус:** тяжёлая проба реализована и включается, только если провайдер задал `heavy_check_urls`; при отсутствии адреса работает лёгкая проба.

**Зачем.** В РФ соединение может пройти рукопожатие, отдать первые 14–24 КБ и замереть без обрыва. Пустой запрос (204) через такой канал проходит, и приложение показывает «Подключено», хотя трафика нет. Тяжёлая проба скачивает объём и отличает живой канал от «замёрзшего».

**Как работает:**

- Адрес только `https://`, без `user@`, без редиректов.
- Клиент делает GET с `Range: bytes=0-65535` и `Connection: close`, таймаут **6 с**, читает поток до **32 КБ**. Успех — скачано не меньше 32 КБ (коды `200`/`206`; `204` не даст нужного объёма).
- Запускается первой проверкой после запуска монитора и затем раз в **60** лёгких проверок (примерно раз в 5 минут при интервале 5 с). Если плановая тяжёлая проба не прошла, клиент сразу делает вторую подтверждающую, чтобы не увести пользователя с живого, но медленного канала.
- Если `heavy_check_urls` не заданы, тяжёлая проба не выполняется — работает только лёгкая.

**Требования к адресу:**

- отдаёт не меньше 32 КБ тела (лучше случайные байты) при GET; желательно поддерживать `Range` и `Cache-Control: no-store` (клиент заголовок `Cache-Control` не проверяет — это защита от кэширования на промежуточных прокси);
- не использует сжатие `Content-Encoding: gzip/br` (сжатые 32 КБ на проводе могут оказаться меньше порога);
- не требует авторизации и не перенаправляет;
- находится на домене, который доступен вашим пользователям и не блокируется.

---

## 8. Брендинг и умный выбор

### 8.1. Блок `branding`

```json
{
  "branding": {
    "app_name": "MyVPN",
    "description": "Fast & Private VPN",
    "message": "Плановые работы завершены",
    "links": {
      "telegram": "https://t.me/myvpn_news",
      "bot": "https://t.me/myvpn_bot",
      "website": "https://example.com",
      "support": "https://t.me/myvpn_support",
      "buy": "https://example.com/billing",
      "custom": [
        { "icon": "discord", "label": "Discord", "url": "https://discord.gg/myvpn" }
      ]
    },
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

| Поле | Статус | Что делает |
|---|---|---|
| `app_name` | Работает | Название провайдера в экране подписки и диагностике |
| `description` | Работает | Запасной текст на главном экране (ниже по приоритету, чем `message`) |
| `message` | Работает | Короткое сообщение провайдера на главном экране |
| `links.telegram`, `bot`, `website`, `support`, `buy` | Работает | Кнопки-ссылки на главном экране и в профиле. Принимается также `support: { "telegram": ..., "url": ... }` |
| `links.custom[]` | Работает | Дополнительные ссылки: `icon`, `label`, `url` |
| `features.smart_selection` | Работает | Умный выбор сервера (раздел 8.2) |
| `logo.url`, `logo.dark_url` | Зарезервировано | Разбираются, но сейчас не отображаются |
| `colors` | Зарезервировано | Цвета не принимаются: оформление задаёт дизайн-система Fetu |
| `company_name`, `terms_url`, `privacy_url` | Зарезервировано | Разбираются, но сейчас не выводятся |

- Все ссылки проходят проверку безопасности (раздел 11.2). Нерабочие/опасные ссылки молча отбрасываются.
- Наличие хотя бы одной ссылки в `branding.links` отключает построение профиля из HTTP-заголовков панели (раздел 12.3): если вы отдаёте и ссылки, и заголовки, профиль из заголовков не появится.
- Приоритет сообщения на главном экране: `cabinet.messages` с `placement: home` → `announcements` → `branding.message` → `description` подписки.

### 8.2. Умный выбор сервера (`smart_selection`)

Умный выбор можно включить в двух местах:

- в корне: `features.smart_selection` (или `features.smart_selection_url`);
- в брендинге: `branding.features.smart_selection` (старый вид — `"smart_selection": true` + `"smart_selection_url"`).

Если настройки есть в обоих местах, корневой `features.smart_selection` имеет приоритет по `enabled` и `url`; списки `hide_node_ids` объединяются.

| Поле | Тип | По умолчанию | Описание |
|---|---|---|---|
| `enabled` | `bool` | `true` | Показывать кнопку «Умный выбор». Без узлов или при `false` кнопки нет |
| `url` | `string` | нет | Endpoint микросервиса рекомендаций. Только `https://`; иначе используется локальный скоринг |
| `hide_node_ids` | `string[]` | авто | Узлы-заглушки («Автопилот»), которые скрыть из ручного списка |
| `timeout_ms` | `int` | `4000` | Таймаут запроса, ограничивается диапазоном `1000–10000` |
| `cache_ttl_sec` | `int` | `90` | Время жизни кэша рекомендации, `0–3600`; `0` — не кэшировать |

Старый короткий вид (`"smart_selection": true` и `"smart_selection_url"`) поддерживается. Если `url` нет, работает встроенный локальный скоринг: задержка TCP-рукопожатия (если применима), `load_percent`, `weight`, история реальных подключений узлов и протоколов в текущей сети. Неизвестная загрузка нейтральна (50%), а узлы только с UDP-протоколами не отбрасываются из-за неприменимого TCP-замера — им помогает `load_percent`/`weight` или API. Без этих данных чисто-UDP узлы локально неразличимы (выбирается первый по подписке). На сотовой сети в стелс-режиме при наличии здорового TCP-кандидата чисто-UDP узел не выбирается (последний шанс — только если TCP-кандидатов нет).

**Какие узлы прячутся как заглушка.** Если `hide_node_ids` не задан, клиент сам скрывает узел, если:

- его `id` (без учёта регистра) — `auto`, `autopilot`, `smart`, `best`, `best_node`;
- у него есть бейдж с одним из этих значений;
- в названии встречается «Автопилот», «Autopilot», «Умный выбор», «Smart selection», «Лучший сервер», «Best server».

Если после скрытия не осталось ни одного узла, показываются все. Явный `hide_node_ids` надёжнее автоопределения.

### 8.3. Контракт API умного выбора

Клиент отправляет `POST` на `url` (JSON). При ответе `4xx` повторяет запрос как `GET` без тела (совместимость со старым бэкендом). Таймаут — `timeout_ms` (по умолчанию 4 с). При недоступности/ошибке молча уходит в локальный скоринг.

**Запрос:**

```json
{
  "candidates": [
    {
      "id": "de-1",
      "host": "de1.example.com",
      "country": "DE",
      "protocols": ["hysteria2", "vlessReality", "vlessReality:xhttp"],
      "rtt_ms": 32,
      "protocol_rtts_ms": { "vlessReality": 41 },
      "relay_id": "entry-se",
      "relay_rtt_ms": 18,
      "load_percent": 37.5,
      "reachable": true
    }
  ],
  "current": { "server_id": "nl-1", "protocol": "vlessReality", "relay_id": "entry-nl" },
  "network": { "kind": "cellular", "blocked_protocols": ["hysteria2"] },
  "app": { "version": "1.4.2", "platform": "android" }
}
```

- `candidates[]`: `id`, `host`, `country`, `protocols` (имена `ProtocolType`: `hysteria2`, `vlessReality`, `anytls`…), `rtt_ms`, `protocol_rtts_ms`, `relay_id`, `relay_rtt_ms`, `load_percent`, `reachable`. Необязательные поля могут отсутствовать. `reachable: true/false` — результат TCP-проверки; для узла только с UDP-каналами поле отсутствует (TCP-зонд неприменим), и трактовать его как недоступный узел нельзя.
- `current` — только если пользователь уже подключён.
- `network.kind` — `wifi`, `cellular`, `ethernet`, `other`. `blocked_protocols` — протоколы с недавними сбоями в этой сети (обезличенно).
- `app.platform` — `android`, `windows`, `ios`, `linux`, `macos`.
- IP-адрес пользователя и MCC/MNC в запрос не передаются.

**Ответ:**

```json
{
  "server_id": "de-1",
  "protocol": "vlessReality",
  "relay_id": "entry-se",
  "reason_text": "Свободнее на 40%",
  "ttl_sec": 120,
  "node_loads": { "de-1": 35.0, "nl-1": 80.0 }
}
```

| Поле | Описание |
|---|---|
| `server_id` | **Обязателен** для рекомендации; должен точно совпадать с `id` одного из `candidates[]`. Иначе рекомендация игнорируется. Свежий локальный сбой узла в текущей сети (проверка трафика не прошла менее 3 минут назад; кулдаун хранится в профиле сети) сильнее ответа API. На сотовой сети в стелс-режиме чисто-UDP узел не принимается, если есть здоровый TCP-кандидат |
| `protocol` | Подсказка канала (имя `ProtocolType`, например `vlessReality`). Не приказ: клиент ставит канал первым, только если он есть у выбранного узла, и вправе отступить при блокировке. На сотовой сети в стелс-режиме UDP-подсказка игнорируется |
| `relay_id` | Подсказка входного релея каскада (`relays[].id`). Применяется, только если релей допустим для выбранного узла |
| `reason_text` (или `reason`) | Короткая причина для подписи кнопки |
| `ttl_sec` | Время кэша ответа в секундах. `0` — не кэшировать. Если не указан — используется `cache_ttl_sec` или 90 с |
| `node_loads` | Необязательная карта `id узла → загрузка 0–100`, влияет на локальный рейтинг всех узлов, включая чисто-UDP. Если нет `server_id`, но есть `node_loads`, клиент применит загрузки и выберет лучший узел сам |

Особенности кэша: ключ — `url + network.kind`; пустой ответ (`server_id` пуст и `node_loads` пуст) кэшируется на 20 с; `ttl_sec: 0` отключает кэш. Повторный ручной тап может принудительно обойти кэш.

---

## 9. Личный кабинет

Блок `cabinet` описывает экран профиля и сообщения на главном экране. Провайдер говорит, **что** показать (статус, плитки, сообщения, ссылки, кнопки), а приложение само решает, **как** это нарисовать. Цвета, картинки и код от провайдера не принимаются. Любой элемент с ошибкой молча отбрасывается — кривой блок не ломает подписку.

> **Полная спецификация:** [docs/reference/ФОРМАТ_КАБИНЕТА.md](docs/reference/ФОРМАТ_КАБИНЕТА.md). Машинная схема: [docs/schemas/fetu-cabinet.schema.json](docs/schemas/fetu-cabinet.schema.json). Примеры: [минимальный](docs/examples/cabinet.minimal.json), [полный](docs/examples/cabinet.full.json), [заголовки панелей](docs/examples/cabinet.panel-headers.md). Ниже — рабочий минимум и правила, которых достаточно для большинства интеграций.

### 9.1. Минимальный пример

```json
{
  "cabinet": {
    "schema": 1,
    "title": "Pro Unlimited",
    "status": { "code": "active" },
    "expire_at": "2027-12-31T23:59:59Z",
    "metrics": [
      { "id": "traffic", "type": "traffic", "used_bytes": 48318382080, "limit_bytes": 0 },
      { "id": "devices", "type": "devices", "used": 2, "limit": 5 }
    ],
    "links": [
      { "id": "site", "label": "Личный кабинет", "icon": "site", "url": "https://myvpn.example/cabinet" }
    ]
  }
}
```

### 9.2. Поля `cabinet`

| Поле | Тип | Лимит | Описание |
|---|---|---|---|
| `schema` | число | `1` | Версия схемы (сейчас 1). Более новая читается «как получится» |
| `title` | текст | 60 | Заголовок плашки (название тарифа) |
| `status` | строка или объект | 64 | Статус: `code`, `label`, `tone` (раздел 9.3) |
| `expire_at` | ISO 8601 | — | Дата окончания (отображение). Если не задана, берётся корневой `expire_at` |
| `metrics[]` | массив | 8 | Плитки (трафик, устройства, дата, текст) |
| `messages[]` | массив | 5 | Сообщения на главном экране и/или в профиле |
| `links[]` | массив | 16 | Ярлыки-ссылки |
| `actions[]` | массив | 6 | Кнопки действий |
| `api` | объект | — | Cabinet API (раздел 10) |

Общие лимиты: `id` — до 64 символов (латиница, цифры, `_ - . :`, уникальный в своём массиве); подпись/заголовок — 60 символов; значение плитки и подзаголовок — 120; текст сообщения — 600 (переводы строк через `\n`); URL — 2048.

Тексты (`title`, `label`, `text`, `value`…) можно передавать строкой или объектом «язык → текст»:

```json
{ "title": { "ru": "Тариф Pro", "en": "Pro plan", "*": "Pro" } }
```

Выбор языка: точное совпадение → основной язык → `*`/`default` → `en` → `ru` → первый доступный. До 12 языков. Тексты показываются как простой текст: HTML и Markdown не поддерживаются, управляющие и скрытые символы вырезаются.

### 9.3. Статус

Можно строкой (`"status": "active"`) или объектом `{ "code": "active", "label": "...", "tone": "success" }`. Тон (`tone`): `neutral`, `info`, `success`, `warning`, `danger`. Если `tone` не указан, он выводится из кода:

| Код | Тон |
|---|---|
| `active`, `ok`, `paid` | `success` |
| `trial`, `pending` | `info` |
| `limited`, `expiring`, `grace` | `warning` |
| `expired`, `disabled`, `blocked`, `suspended`, `banned` | `danger` |
| прочие | `neutral` |

Нужен хотя бы `code` или `label`, иначе статус отбрасывается. Если срок истёк, а статус не из «плохих», клиент сам покажет `expired`/`danger`.

### 9.4. Плитки (`metrics[]`)

| `type` | Обязательные / ключевые поля | Описание |
|---|---|---|
| `traffic` | `used_bytes`, `limit_bytes` (`0` = безлимит), `reset_at` (необяз.), `node_ids` (необяз.) | Расход трафика. Отдельная плитка `traffic` со своим `label` — отдельный лимит группы серверов; `node_ids` (до 50 id) — справочная привязка, на отображение не влияет |
| `devices` | `used`, `limit` (`0` = без лимита) | Занятые устройства |
| `date` | `value` (ISO 8601) | Дата (срок, следующий платёж) |
| `text` | `value`, `copy_value` (необяз.) | Произвольный текст; по нажатию копируется `copy_value` |

Общие поля: `id`, `label`, `icon`, `tone`, `hint` (короткое пояснение под плиткой, до 120 символов). Неизвестный `type` — плитка отбрасывается.

### 9.5. Сообщения (`messages[]`)

| Поле | Описание |
|---|---|
| `id` | Идентификатор (до 64). По нему запоминается скрытие пользователем — для нового сообщения берите новый `id` |
| `title`, `text` (или `message`) | Заголовок (60) и текст (600). Нужен хотя бы один |
| `tone` | `neutral`, `info` (по умолчанию), `success`, `warning`, `danger` |
| `placement` | `home`, `profile` (строка или массив; по умолчанию оба) |
| `dismissible` | Можно ли скрыть (по умолчанию `true`) |
| `expires_at` | После этой даты сообщение не показывается |
| `action` | Кнопка-ссылка: `label` (60), `url` (безопасная ссылка) |

На главном экране показывается первое неистёкшее сообщение с `placement: home`; в профиле — все с `placement: profile`.

### 9.6. Ссылки, кнопки и иконки

**Ссылки** (`links[]`): `label` (обязательно), `url` (обязательно, безопасная ссылка), `id`, `subtitle` (120), `icon`, `group`. Группы: `cabinet`, `support`, `social`, `docs`, `other`; если `group` не указана, выводится из иконки. Ссылки с одинаковым URL объединяются.

**Кнопки** (`actions[]`): общие поля `id`, `label` (обязательно), `icon`, `style` (`primary` — акцентная).

| `type` | Обязательное поле | Действие |
|---|---|---|
| `open_url` | `url` | Открывает адрес во внешнем браузере (оплата, кабинет). Оплаты внутри приложения нет |
| `api` | `capability` | Открывает экран Cabinet API (сейчас: `devices.list` — экран устройств) |

**Иконки** (только из каталога; неизвестное имя → нейтральная/«ссылка»):
`site`, `website`, `cabinet`, `account`, `bot`, `support`, `chat`, `faq`, `mail`, `phone`, `telegram`, `vk`, `discord`, `whatsapp`, `facebook`, `youtube`, `instagram`, `x`, `github`, `doc`, `terms`, `privacy`, `gift`, `referral`, `wallet`, `balance`, `card`, `pay`, `renew`, `devices`, `traffic`, `calendar`, `date`, `shield`, `star`, `info`, `download`, `tv`, `key`, `magic`, `whitelist`.

### 9.7. Прежние блоки (обратная совместимость)

Если `cabinet` не передан (или после очистки в нём не осталось ни одного отображаемого элемента), клиент использует прежние корневые блоки. Для новых интеграций выбирайте `cabinet`.

| Блок | Что реально работает |
|---|---|
| `account` | `plan_name` → заголовок; `status`; `expire_at`; `traffic { used_bytes, limit_bytes, reset_at }` → плитка трафика; `devices { current_count, max_limit }` → плитка устройств (если заполнено); `devices.manage_url` → кнопка «Устройства»; `billing.renew_url` → кнопка «Продлить» (`primary`). **`billing.balance_formatted` не показывается** — для баланса объявите плитку `cabinet.metrics` типа `text` |
| `announcements[]` | `id`, `type` (`warning` → warning, `critical` → danger, остальное → info), `title`, `message`, `action_label`, `action_url`, `dismissible`, `expires_at` |
| `provider_custom_cards[]` | `id`, `title`, `subtitle`, `copy_value`, `action_url` — отдельные карточки на экране подписки, но показываются только карточки с `copy_value` (справочные без `copy_value` скрываются как дубли ярлыков) |
| `node_badges_catalog` | **Зарезервировано**: разбирается, но бейджи из каталога сейчас не отображаются |
| `developer_meta` | **Зарезервировано**: `config_generated_ms`, `backend_node`, `ab_test_group`, `recommended_ui_mode`, `diagnostic_webhook` разбираются, но не влияют на UI; вебхук отключён |

### 9.8. Приоритет источников

1. **Явный `cabinet`** (дашборд). Если в нём нет `links`, ярлыки берутся из `branding.links`.
2. Если дашборда `cabinet` нет — **старые блоки**: `account`, `announcements`, `branding.links`.
3. Если нет ни `cabinet`, ни `account`, ни `announcements`, ни ссылок `branding.links` — **HTTP-заголовки/директивы панели** (раздел 12.3). Если хотя бы один из этих блоков есть, заголовки игнорируются целиком.

---

## 10. Cabinet API

Необязательный API, который позволяет пользователю видеть свои устройства, переименовывать/удалять их и получать ключ нового устройства прямо в приложении. Без него кабинет работает полностью: кнопку «Устройства» можно сделать обычной ссылкой `open_url`.

Полная спецификация и OpenAPI: [CABINET_API.md](docs/reference/CABINET_API.md), [cabinet-api.openapi.yaml](docs/schemas/cabinet-api.openapi.yaml).

### 10.1. Объявление в подписке

```json
{
  "cabinet": {
    "api": {
      "base_url": "https://sub.myvpn.example/cabinet/v1",
      "capabilities": ["devices.list", "devices.rename", "devices.remove", "devices.issue"]
    },
    "actions": [
      { "id": "devices", "type": "api", "label": "Устройства", "capability": "devices.list", "icon": "devices" }
    ]
  }
}
```

| Поле | Обязательно | Описание |
|---|:---:|---|
| `base_url` | **да** | `https://`-адрес **строго того же origin** (та же схема, хост и порт), что и ссылка подписки. Без `?query` и `#fragment`. IP-адреса, не-ASCII домены и чужие хосты запрещены. Завершающий `/` отбрасывается |
| `capabilities` | **да** | Подмножество `devices.list`, `devices.rename`, `devices.remove`, `devices.issue`. Неизвестные значения игнорируются; пустой список отключает API |
| `token` | нет | Персональный токен API (8–512 символов: `A-Z a-z 0-9 . _ ~ + / = -`). Если не задан — берётся из ссылки подписки |

Если `base_url` находится на другом хосте (даже `api.myvpn.example` против `sub.myvpn.example`), блок `api` отключается и токен никуда не отправляется.

**Токен из ссылки подписки:** сначала параметр `?token=…`, иначе последний непустой сегмент пути (`https://sub.myvpn.example/sub/AbCdEf0123456789` → `AbCdEf0123456789`). Длина 8–512, допустимые символы те же. Если токена нет — API недоступен.

### 10.2. Требования к серверу

| Требование | Значение |
|---|---|
| Протокол | Только `https`, редиректы запрещены (3xx считается ошибкой — токен не уйдёт по `Location`) |
| Заголовки запроса | `Authorization: Bearer <token>`, `Accept: application/json`; `Content-Type: application/json` при теле |
| Ответ | Не более **256 КБ**; успешный — любой `2xx`; пустое тело допустимо там, где данные не нужны |
| Таймаут | 10 секунд на соединение/приём/отправку |
| Устройства | Не более 50 в ответе; `id` обязателен (строка или число → станет строкой), допустимые символы `A-Za-z0-9._:-`, до 64; имя до 40 символов (обрезается) |
| Идемпотентность | `POST /devices/issue` получает `idempotency_key`; повтор с тем же ключом не должен занимать второе место |

### 10.3. Эндпоинты

URL = `base_url` + путь. Пример при `base_url = https://sub.myvpn.example/cabinet/v1`.

| Метод и путь | Тело запроса | Успешный ответ |
|---|---|---|
| `GET /devices` | — | `{ "limit": 5, "devices": [ { "id": "d1", "name": "Pixel 8", "kind": "phone", "last_seen": "2026-12-01T10:00:00Z", "current": true } ] }` |
| `PATCH /devices/{id}` | `{ "name": "Мой телефон" }` | Любой `2xx` (тело игнорируется) |
| `DELETE /devices/{id}` | — | Любой `2xx`; после успеха приложение заново запрашивает список |
| `POST /devices/issue` | `{ "name": "Телевизор", "idempotency_key": "9f2c4b7a1e3d5c6b8a0f1e2d", "replace_device_id": "102" }` | `{ "subscription_url": "https://sub.myvpn.example/sub/NewKey9876543210" }` |

Поля устройства в списке:

| Поле | Обязательно | Описание |
|---|:---:|---|
| `id` | **да** | Без `id` устройство отбрасывается |
| `name` | нет | До 40 символов; нет → `#<id>` |
| `kind` | нет | `phone`, `tablet`, `pc` (`desktop`, `laptop`), `tv`, `other`; неизвестное → `other` (влияет только на иконку) |
| `last_seen` | нет | ISO 8601 |
| `current` | нет | Это устройство, с которого открыто приложение |

Дополнительно:

- `devices.issue`: `name` обязателен (до 40), `idempotency_key` обязателен, `replace_device_id` передаётся, когда свободных мест нет и пользователь выбрал, какое устройство вытеснить.
- `subscription_url` нового устройства должна быть `https://` **того же origin**, что и основная подписка; иначе ответ считается неверным и ключ не показывается. Приложение показывает ссылку один раз и не сохраняет её.
- Приложение показывает экран устройств только при `devices.list`; кнопки переименования/удаления/выдачи — только при соответствующих `capabilities`. Заявляйте только реализованное.

### 10.4. Ошибки

| Ответ | Как понимает клиент |
|---|---|
| `401`, `403`, `409` (кроме тела ниже) | Действие не разрешено (токен не подошёл / тариф запрещает) |
| `404` | Устройство не найдено |
| `429` | Слишком много запросов |
| `409` с телом `{ "error": "no_free_slot" }` | Нет свободного места под новое устройство |
| другие `4xx`/`5xx`, сеть, таймаут | Сервис недоступен |
| успешный статус с неверным форматом/слишком большим телом | Неверный ответ сервера |

Оплаты, платёжных токенов, изменения тарифа, смены почты/пароля и удаления аккаунта в API нет и не будет. Для оплаты используйте `actions[].type = "open_url"`.

---

## 11. Лимиты, безопасность и приватность

### 11.1. Лимиты

| Что | Значение |
|---|---|
| Узлов в подписке | до **200** |
| Протоколов (каналов) на узел | до **8** |
| Дополнительных провайдеров у пользователя | до **8** |
| Размер ответа подписки | до **8 МБ** |
| HTTP-загрузка подписки | подключение 10 с, приём/передача 20 с, до 3 попыток на URL, редиректы до 3 |
| Автообновление | минимум 300 с; `Profile-Update-Interval` до 8760 ч; паузы после сбоя 2/5/15/30 мин |
| Инлайн-правила маршрутизации | до **500** всего (включая личные правила пользователя) |
| `.srs`: размер по умолчанию / потолок | 4096 КБ / 15360 КБ (на iOS: 2048 КБ / 2048 КБ) |
| `.srs`: адресов на набор | до **6** (основной + зеркала) |
| `.srs`: таймаут скачивания | 15 с; редиректы до 3 |
| Кабинет: плиток / сообщений / ссылок / кнопок | 8 / 5 / 16 / 6 |
| Кабинет: длины подписи / значения / сообщения / URL | 60 / 120 / 600 / 2048 символов |
| Кабинет: `id`, языков в тексте, узлов в `node_ids` | 64 / 12 / 50 |
| Cabinet API: ответ / таймаут / устройств / имя устройства | 256 КБ / 10 с / 50 / 40 символов |
| Точек в проверке «жив ли интернет» от провайдера | до **3** |
| Тяжёлая проба | не меньше 32 КБ тела, таймаут 6 с, раз в 60 лёгких проверок |

### 11.2. Безопасность ссылок

Любая ссылка от провайдера (кабинет, брендинг, объявления, заголовки панели) проверяется при разборе и ещё раз перед открытием:

- пропускаются только `https://` с публичным доменом (порт допустим) и `tg://resolve?...` / `tg://join?...` с параметрами;
- отбрасываются `http:`, `javascript:`, `intent:`, `file:`, `data:` и другие схемы; ссылки с `user@host`; IP-адреса; `localhost`; домены без точки и служебные зоны (`.local`, `.lan`, `.internal`, `.home`, `.corp`, `.arpa`, `.test`, `.invalid`, `.onion`, `.localhost`); строки с пробелами, управляющими/невидимыми символами и длиннее 2048 символов;
- **без подтверждения** открываются ссылки на домен подписки (сравнивается базовый домен: `sub.myvpn.example` ≈ `myvpn.example`) и известные сервисы: Telegram, VK, OK, Max, Discord, YouTube, Instagram, Facebook, X/Twitter, WhatsApp, Viber, GitHub, TikTok, Reddit (и их поддомены); для площадок с бесплатными поддоменами (`github.io`, `workers.dev`, `pages.dev`, `vercel.app` и др.) «свой» только точный хост;
- перед открытием **любого другого домена** приложение показывает пользователю реальный домен и просит подтвердить;
- домены с не-ASCII символами и `xn--` помечаются как возможная подмена и всегда требуют подтверждения; адресом Cabinet API они быть не могут;
- ссылки открываются во внешнем браузере/приложении, а не во встроенном WebView.

### 11.3. Приватность

- Клиент не логирует адреса серверов, DNS-запросы, ссылки подписки, токены и имена устройств. В release-логе только обезличенные события.
- `x-hwid` — случайный идентификатор установки (16 случайных байт), создаётся при установке и не связан с железом или аккаунтом.
- Запрос умного выбора не содержит IP-адреса пользователя и MCC/MNC; передаются только id/хосты кандидатов, замеры, тип сети, версия приложения и платформа.
- Серверы в приложении не зашиты: узлы приходят только из вашей подписки.

---

## 12. Готовые панели

Если панель отдаёт подписку в одном из стандартных форматов, Fetu разбирает её «из коробки» — без адаптера под JSON v2. Доступны серверы, склейка каналов одного сервера и профиль из заголовков; `.srs`, каскады, `cabinet` и Cabinet API — только в JSON v2.

### 12.1. Поддерживаемые форматы ответа

| Формат ответа | Где встречается | Что поддерживается |
|---|---|---|
| **URI-список** | Любая панель, базовые ссылки подписки | Построчный список ссылок или его Base64-обёртка. `#key: value` / `//key: value` в начале читаются как метаданные панели |
| **`sing-box` JSON** | Remnawave, S-UI | Объект с `outbounds[]` и/или `endpoints[]`, в том числе Base64 |
| **Xray / v2ray JSON** | 3x-UI, Remnawave, Marzban | Один объект или массив объектов с `outbounds[]`; имя сервера из `remarks` / `ps` / `name` / `tag` |
| **Clash / Mihomo YAML** | Remnawave, 3x-UI, Mihomo-шаблоны | Секция `proxies:` (блочный и однострочный `{...}` синтаксис, plain или Base64) |

Поддерживаемые URI-схемы:

| Схема | Протокол |
|---|---|
| `hysteria2://`, `hy2://` | Hysteria 2 |
| `vless://` | VLESS (Reality, Vision, XHTTP/SplitHTTP, WS, gRPC, HTTPUpgrade) |
| `anytls://` | AnyTLS |
| `naive://`, `naive+https://`, `naive+quic://` | NaiveProxy (HTTP/2 или HTTP/3) |
| `ss://` | Shadowsocks (включая плагин `shadow-tls`) |
| `vmess://` | VMess (XHTTP/WS/gRPC) |
| `tuic://` | TUIC v5 (с паролем) |
| `wireguard://`, `wg://` | WireGuard |
| `awg://`, `amneziawg://` | AmneziaWG 2.0 / 3.x |
| `tt://?<base64url(TLV)>` | TrustTunnel (официальный deep link, v1/v2; TLV с varint-тегами) |
| `masque://<privKey>@<host>:<port>?publickey=…&address=…` | MASQUE (Cloudflare WARP или `standard` с `uri`) |
| `olcrtc://<Provider>?<Transport>@<RoomID>#<Key>$<Mimo>` | OlcRTC (URI v1 Ghostlane; параметры полосы в `<key=value&…>`) |
| `stormdns://<base64url(JSON)>`, `masterdns://<base64url(JSON)>` | StormDNS (совместимость WhiteDNS; `whitedns.profile` v1 или плоский JSON) |

> **`trojan` не поддерживается** ни в URI-списках, ни в JSON/YAML панелей: такие узлы пропускаются при импорте. Если остались только `trojan`-узлы, клиент вернёт ошибку «Нет доступных серверов».

Для NaiveProxy ссылка `naive+quic://` включает HTTP/3. Параметры `uot` / `udp_over_tcp` / `udp-over-tcp` (`1` или `true`) включают UDP-over-TCP (версию можно задать через `uot_version`), а `extra-headers` принимает de-facto формат `Имя: значение` через `%0D%0A`. В sing-box JSON используются обычные поля `udp_over_tcp` и `extra_headers`.

Ссылка TrustTunnel `tt://?<base64url(TLV)>` разбирается по официальному `DEEP_LINK.md`: `hostname`, повторяющиеся `addresses`, `custom_sni`, `username`, `password`, `skip_verification`, `certificate` (цепочка DER → PEM), `upstream_protocol` (`http2` / `http3`), `anti_dpi` (→ `tls_fragment`), `name`, `dns_upstreams`, `tls_profile`, `subscription_url`. Ссылки v2 только с `subscription_url` без статических параметров пока отклоняются: для них нужна отдельная загрузка подписки. Ссылки `masque://` разбираются в формате WARP/LxBox (`profile`, `vhttp`, `address` / `ip` / `ipv6`, `publickey`, `sni`, `disable_sni`, `mtu`, `idle_timeout`, `keep_alive`); для `standard` без `uri` подставляется `https://<host>/.well-known/masque/ip/*/*/`.

В sing-box JSON outbounds поддерживаются `type: "trusttunnel"`, `type: "masque"`, `type: "olcrtc"` и `type: "stormdns"` (поля соответствуют таблице 4.6). Для OlcRTC в `sub.md`-подписках дополнительно читаются метаданные `#name:` (имя подписки) и `##name:` (имя ближайшего следующего OlcRTC-узла).

### 12.2. Заголовки панели

Remnawave, Marzban, 3x-UI, S-UI и другие панели уже отдают профиль в HTTP-заголовках ответа. Fetu читает их и показывает базовый профиль без кода на стороне провайдера.

| Заголовок | Формат и что показывает |
|---|---|
| `Subscription-Userinfo` | `upload=0; download=123; total=456; expire=1700000000` (байты; `expire` — секунды или миллисекунды Unix; `total=0` — безлимит, `expire=0` — бессрочно). Плитка трафика, статус (`active` / `limited` при `used >= total` / `expired`), срок. Строка до 512 символов |
| `Profile-Web-Page-Url` | Ссылка «Личный кабинет» / «Сайт»; если ведёт на Telegram-бота (`t.me/..._bot` или `?start=` / `?startapp=`) — «Бот» |
| `Support-Url` | Ссылка «Поддержка» (группа «Поддержка») |
| `Announce` | Объявление: обычный текст, percent-encoding или `base64:<UTF-8>`. Литеральное `\n` становится переносом строки. До 600 символов после очистки. Встроенные `https://`/`tg://` ссылки из текста тоже становятся ярлыками |
| `Announce-Url` | Кнопка «Подробнее» у объявления и ссылка на главном экране («Бот» / «Telegram» / «Сайт») |
| `Profile-Title` | Заголовок профиля (до 60 символов) и название подписки в списке для форматов без своего `name` (текст или `base64:<UTF-8>`) |
| `Profile-Update-Interval` | Интервал автообновления в часах (число, допускаются дробные; максимум 8760). Не применяется, если в JSON явно задан `update.interval` |

Те же директивы можно передать строками `#key: value` или `//key: value` в первых 48 непустых строках тела URI-подписки или Clash YAML (включая Base64-префикс). Список ключей: `profile-title`, `subscription-userinfo`, `profile-web-page-url`, `support-url`, `announce`, `announce-url`, `profile-update-interval`. **HTTP-заголовки имеют приоритет** над директивами тела.

Заголовки и директивы используются **только если** в подписке нет дашборда `cabinet`, блока `account`, объявлений `announcements` и ссылок `branding.links` (website/bot/support/telegram/buy/custom). Иначе они игнорируются целиком.

### 12.3. Склейка серверов панелей

В готовых панелях один сервер часто отдаётся несколькими строками (`Hysteria 2`, `VLESS Reality TCP`, `VLESS XHTTP` через CDN). Fetu склеивает каналы одного физического сервера в одну строку с выбором канала («Авто» / конкретный протокол и транспорт). Порядок строк в ответе панели на результат не влияет (union-find). Для JSON v2 эта склейка **не выполняется** — там группируйте серверы сами (раздел 4.1).

Правила:

1. **Одинаковый id** — записи объединяются.
2. **Один и тот же хост (IP/домен):**
   - одинаковое очищенное имя (клиент снимает пометки вроде `Hysteria2`, `HY2`, `VLESS`, `Reality`, `XHTTP`, `SplitHTTP`, `TCP`, `WS`, `gRPC`, `AnyTLS`, `Naive`, `WireGuard`, `AWG`, `Direct`, `CDN`, `TLS`, `Vision` и т. п.), совместимая страна и непересекающиеся каналы → одна строка;
   - одинаковый корень имени с разным хвостовым номером (`🇱🇹 Литва #1` и `🇱🇹 Литва #2`, `№1`/`№2`) → одна строка `🇱🇹 Литва`;
   - разные имена на одном общем IP (два маршрута на одном Cloudflare Worker IP) **не** склеиваются.
3. **Разные хосты** (например, прямой IP для Hysteria 2 и CDN-домен для XHTTP):
   - совпадает очищенное имя целиком, страна (флаг/название или отсутствует у обеих), каналы не пересекаются и хотя бы у одной записи есть пометка канала → одна строка;
   - либо совпадает страна и корень имени (с номером/маркером канала) и во всей группе этой страны/корня **нет ни одного общего канала** → одна строка. Если у двух серверов в группе совпал хотя бы один канал (пул `Германия #1..#4` с двумя `VLESS`), группа остаётся раздельной.
4. **Имена только из тегов** (например, `#XHTTP` или `#TCP` без локации) остаются отдельными строками.

Рекомендации по настройке панелей:

- называйте каналы одного сервера по единому шаблону с флагом страны и пометкой канала:
  - хорошо: `🇩🇪 Германия · Hysteria2`, `🇩🇪 Германия · Reality TCP`, `🇩🇪 Германия · XHTTP (CDN)` → один сервер `🇩🇪 Германия` с тремя каналами;
  - плохо: `DE Direct` и `Frankfurt Worker Alpha` на разных доменах → останутся двумя строками;
- разные серверы различайте именами или общим стандартным каналом: `🇳🇱 Нидерланды`, `🇳🇱 Нидерланды Turbo`, `🇳🇱 Нидерланды Fast MSK` останутся отдельными; `🇩🇪 Германия #1..#4` не склеятся, если у `#1` и `#2` есть общий протокол;
- передавайте `Profile-Title`, чтобы секция серверов получила имя вашего сервиса;
- для полного контроля (брендинг, `.srs`, каскады, кабинет, адрес на каждый канал) используйте JSON v2.

### 12.4. Remnawave: подключение Fetu за одну команду

Для Remnawave 3.x есть готовый скрипт: добавляет правило ответа для Fetu (шаблон `Sing-box` или `Xray JSON`), карточку **Fetu** на странице подписки с кнопками «Скачать Fetu» и «Открыть в Fetu» (`fetu://import?url={{SUBSCRIPTION_LINK}}`), оформляет название, ссылки, объявление и интервал обновления; сам находит контейнеры/порты, проверяет сохранение, перезапускает только страницу подписки. Откат — `--remove`.

Инструкция простыми словами: [PROVIDERS_REMNAWAVE.md](PROVIDERS_REMNAWAVE.md). Скрипт: [`tools/remnawave/setup_fetu.sh`](tools/remnawave/setup_fetu.sh).

---

## 13. Что не поддерживается и зарезервировано

### 13.1. Не поддерживается

| Что | Поведение | Что делать |
|---|---|---|
| Протокол `mieru` | Парсер его распознаёт, но в `ProtocolType` у него `coreSupported: false`: `FailoverChannelSelector` и стратегия failover его пропускают, а генератор конфига отклоняет `ConfigGenerationException` (узел с одним `mieru` остаётся без рабочих каналов) | Не использовать |
| OlcRTC / StormDNS на Android `armeabi-v7a` (32-битные TV) | Бинарники модулей собираются для `arm64-v8a` и `x86_64`; в 32-битной сборке модули недоступны | Использовать встроенные протоколы на 32-битных устройствах |
| Автоподъём модульного туннеля после перезагрузки Android | Если сохранённый конфиг содержит loopback `socks` внешнего модуля, Android-служба не поднимает его вслепую (sidecar-процесс мог умереть): возвращается `VPN_RESTORE_MODULE_REQUIRED` | Открыть Fetu и подключиться заново — приложение запустит модуль и восстановит туннель |
| XDRIVE / S3 | Не поддерживается и не планируется в рамках одного ядра `sing-box-lx`: требует отдельного второго ядра (Xray-core) и ключа бакета на устройстве | Не использовать |
| Зашифрованные ваучеры `vpn://subscribe` | Удалены по итогам аудита безопасности | Обычная `https://`-ссылка подписки |
| Серверы в самом приложении | В сборках нет встроенных узлов и резервных шлюзов | Узлы только из подписки |
| Оплата и управление аккаунтом через Cabinet API | API умеет только устройства | Кнопки `open_url` на ваш сайт/бота |
| Междоменные зеркала подписки | `update.url`, `update.fallback_urls` и `fallback-url` принимаются только на том же origin, что и ссылка подписки (у `.srs` зеркала могут быть на других https-доменах) | Держите зеркала подписки на том же хосте; `.srs` можно разносить по CDN |

### 13.2. Зарезервировано (разбирается, но не влияет)

| Поле / механизм | Текущее состояние | Что использовать сейчас |
|---|---|---|
| Запрет перебора `domains[]` | Специального флага «только один адрес» нет: без `entries[]` все адреса `domains[]` перебираются при failover (раздел 4.3) | Оставить в `domains[]` только реально рабочие входы |
| `branding.logo`, `colors`, `company_name`, `terms_url`, `privacy_url` | Разбираются, не отображаются | Ссылки — через `branding.links` / `cabinet.links` |
| `nodes[].ip_type` | Разбирается, не применяется | `load_percent`, `weight` — работают |
| `features.cascade.inter_node_protection`, `domain_rotation`, `protocol_failover`, `server_selection` | Разбираются, не применяются | `relays`, `backup_relay_ids`, `attached_exit_nodes` |
| `nodes[].domain_rotation` | Поле разбирается, но отдельной ротации доменов нет; перебор адресов идёт через `domains[]` и `entries[]` | `domains[]` + `entries[]` |
| `features.split_tunnel.rule_sets[].update_interval_sec`, `optional` | Разбираются, периодичность/обязательность не используются | Обновление `.srs` происходит при синхронизации подписки/подключении |
| `node_badges_catalog`, `developer_meta` | Разбираются, в UI не выводятся; `diagnostic_webhook` отключён | Бейджи-заглушки «Автопилот» определяются по `id`/названию |
| `account.billing.balance_formatted` | Не показывается | Плитка `cabinet.metrics` типа `text` |
| `cabinet.schema > 1` | Читается «как получится», без гарантий | Указывать `schema: 1` |

---

## 14. Чек-лист и частые ошибки

### 14.1. Чек-лист провайдера

- [ ] Подписка отдаётся по `https://`, ответ укладывается в 8 МБ.
- [ ] В корне есть `version: 2`, непустые `name` и `nodes` (1–200 узлов).
- [ ] У каждого узла есть уникальный `id`, имя-локация и 1–8 рабочих протоколов.
- [ ] Один физический сервер = один узел; все каналы в `protocols[]`; у каждого канала задан `priority` (меньше = раньше).
- [ ] Если заполнены `entries[]`: двери идут `active` → `backup` → `fallback` по `priority`, у всех общий SNI и учётные данные узла, а `ports` заданы для нужных протоколов; диапазон `server_ports`/`mport` относится только к `active`-двери.
- [ ] У VLESS Reality заполнен `reality.public_key` (и при необходимости `server_name`, `short_id`); `fingerprint` не кладётся внутрь `reality`.
- [ ] Параметры протокола лежат в `credentials` (или все плоско), не дублируются; обязательные поля (`password`, `uuid`, ключи) заполнены.
- [ ] `update.url` и `update.fallback_urls` — на том же origin, что ссылка подписки; интервал в секундах или через `Profile-Update-Interval` в часах.
- [ ] Кабинет: выбран `cabinet` (рекомендуется) или старые блоки/заголовки; нет конфликтующих источников, из-за которых заголовки игнорируются.
- [ ] Если используется Cabinet API: `base_url` — тот же origin, `capabilities` не пуст, токен извлекается из ссылки, эндпоинты отвечают по формату раздела 10.
- [ ] Умный выбор: `url` только `https://`; `hide_node_ids` задан явно (если есть узел-заглушка).
- [ ] Проверки связи: `health_check_urls` отвечает 200/204 за 3 с и доступен из сетей пользователей; `heavy_check_urls` отдаёт ≥32 КБ без редиректов и сжатия.
- [ ] Большие списки правил — в `.srs` с `ETag` и зеркалами; инлайн-правил немного (лимит 500 общий).
- [ ] Подписка проверена вручную: добавлена по ссылке и по QR-коду, серверы видны, каналы переключаются.

### 14.2. Частые ошибки

| Симптом | Причина | Исправление |
|---|---|---|
| «Нет доступных серверов» | В подписке нет узлов с непустым `protocols` (JSON v2), либо в формате панели не осталось ни одной поддерживаемой строки (например, только `trojan`) | Добавить рабочий протокол; проверить поле `protocols` |
| Узел пропал из списка | Формат панели: у строки нет поддерживаемого протокола. JSON v2: узел с пустым `protocols[]` | Проверить `type`/`protocols`; в JSON v2 узел с одним `mieru` (или неизвестным типом) не пропадает, но остаётся без рабочих каналов; `trojan` даёт рабочий канал |
| «Устаревшая версия подписки» | Нет `version` или он меньше 2 | Указать `"version": 2` |
| «Подписка истекла» | Корневой `expire_at` в прошлом | Обновить срок или убрать поле |
| «Слишком много узлов/протоколов» | > 200 узлов или > 8 протоколов у узла | Сократить; лишние каналы объединить/вынести в отдельные серверы |
| Канал не собирается / не подключается | Нет обязательного поля (`password`, `uuid`, `private_key`, `peer_public_key`), Reality без `public_key`, порт 0, `jmin > jmax`, невалидный `header_protection_key` | Дополнить `credentials`/`reality`, проверить порт и ограничения AmneziaWG |
| Резервный домен не пробуется | Указан другой origin в `update.url` / `update.fallback_urls` / `fallback-url`; либо несколько `domains[]` | Перевести зеркала на тот же origin; один рабочий адрес в `domains[]`, остальные входы — в `entries[]` |
| Профиль из заголовков панели не появился | В подписке есть `cabinet`, `account`, `announcements` или `branding.links` — заголовки игнорируются целиком | Убрать конфликтующий блок или перенести данные в `cabinet` |
| Кнопка «Умный выбор» не появилась | `enabled: false`, нет узлов, или настройка не в `features`/`branding.features` | Включить `smart_selection`, проверить расположение |
| `server_id` из API игнорируется | `id` не совпал с кандидатом или в подписке дублируются `id` | Использовать точный уникальный `id` узла |
| Экран устройств недоступен | `base_url` не совпадает с origin подписки, пуст `capabilities`, нет валидного токена (8–512) | Выровнять origin, объявить `devices.list`, проверить токен |
| `.srs`-набор не применился | `url` не `https`, размер больше лимита (особенно на iOS), не совпал `sha256`, все зеркала недоступны и кэша нет | Проверить HTTPS, размер, хеш и зеркала; включить `ETag` |
| Правило маршрутизации не действует | Неизвестный `type` правила; превышен общий лимит 500; пакет выключен пользователем/по умолчанию | Использовать поддерживаемый тип, уменьшить число правил или перенести в `.srs` |
| Автообновление не происходит | `update.interval <= 0`; выбран ручной интервал/«выкл» у пользователя; нет URL | Задать положительный интервал; проверить настройки пользователя |
| `no_free_slot` не распознан | Сервер вернул `409` без тела `{"error":"no_free_slot"}` | Добавить JSON-тело ошибки |

### 14.3. Офлайн-линтер подписки

Держатель серверов может проверить свою подписку тем же парсером v2, что и
приложение:

```bash
dart run tools/lint_subscription.dart https://your-domain/sub
# или локальный файл:
dart run tools/lint_subscription.dart ./subscription.json
```

- URL должен быть `https://` с хостом и без логина/пароля; файл читается с
  диска (лимит 4 МБ). Ключи не печатаются, данные никуда не отправляются.
- Предупреждения: нет `version: 2` (или сторонний формат), пустые `nodes`,
  повторяющиеся `id` узлов/дверей, пустые `id` дверей, порты `entries[]`,
  не совпадающие ни с одним `type` протокола узла.
- При наличии `entries[]` линтер напоминает, что клиент использует общий SNI и
  учётные данные узла для всех дверей.
- Код возврата `0` — предупреждений нет, `1` — есть предупреждения или
  ошибка чтения/разбора.

---

## Приложение: справочники и примеры

| Документ | Что внутри |
|---|---|
| [docs/reference/ФОРМАТ_КАБИНЕТА.md](docs/reference/ФОРМАТ_КАБИНЕТА.md) | Полная таблица полей `cabinet`, лимиты, иконки, тона, безопасность ссылок, «волшебные серверы» |
| [docs/reference/CABINET_API.md](docs/reference/CABINET_API.md) | Протокол Cabinet API с примерами запросов/ответов и чек-листом бэкенда |
| [Раздел 4](#4-узлы-и-протоколы), [раздел 5](#5-каскады-featurescascade) и [раздел 13](#13-что-не-поддерживается-и-зарезервировано) этого документа | Поддерживаемые протоколы и ограничения ядра `sing-box-lx` (Reality, XHTTP, AmneziaWG, NaiveProxy, Trojan), запасной порядок failover, каскады |
| [Раздел 7](#7-сеть-dns-и-проверки) и [раздел 8](#8-брендинг-и-умный-выбор) этого документа | Сетевые подсказки (`network_hints`), `load_percent`/`weight` и локальный/внешний API умного выбора сервера |
| [docs/schemas/fetu-cabinet.schema.json](docs/schemas/fetu-cabinet.schema.json) | JSON Schema блока `cabinet` |
| [docs/schemas/cabinet-api.openapi.yaml](docs/schemas/cabinet-api.openapi.yaml) | OpenAPI Cabinet API |
| [docs/examples/cabinet.minimal.json](docs/examples/cabinet.minimal.json), [cabinet.full.json](docs/examples/cabinet.full.json), [cabinet.panel-headers.md](docs/examples/cabinet.panel-headers.md) | Готовые примеры подписки и заголовков |
| [PROVIDERS_REMNAWAVE.md](PROVIDERS_REMNAWAVE.md) | Подключение Fetu к Remnawave одной командой и вручную |
| [`tools/remnawave/setup_fetu.sh`](tools/remnawave/setup_fetu.sh) | Скрипт автоматической настройки Remnawave 3.x |

> Все JSON-блоки этого документа проверяются на валидность JSON, а полные примеры и собранная из фрагментов подписка — парсером Fetu в тесте `test/providers_api_examples_test.dart`.
