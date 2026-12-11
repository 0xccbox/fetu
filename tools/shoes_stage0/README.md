# Этап 0: probe-kit для проверки shoes v0.3.8

Временный комплект. После этапа 0 удаляется вместе с `PLAN_shoes_core_android.md`.

## Что здесь

| Файл | Зачем |
|---|---|
| `run_check.sh` | Скачивает shoes v0.3.8 (с проверкой SHA256) и прогоняет `shoes check` на всех `probes/*.yaml` |
| `probes/NN_*.yaml` | Конфиги в формате shoes для нашего стека. Значения — **валидные фиктивные** (хосты `.invalid`, ключи правильного формата), чтобы `shoes check` проверял схему |
| `fill_probes.py` | Подставляет реальные значения из `nodes.json` (локальный файл, **не коммитится**) в `probes/*.yaml` → `filled/` |

## Как запускать (Linux VM)

```bash
# 1. Скопировать папку в VM (или склонировать репозиторий)
cd tools/shoes_stage0

# 2. Только синтаксис/семантика (без сети, без реальных узлов):
./run_check.sh

# 3. С реальными узлами: создать nodes.json по образцу, затем
python3 fill_probes.py            # → filled/*.yaml
./run_check.sh filled             # проверка заполненных
# живая проверка — см. «Живые пробы» в PLAN_shoes_core_android.md
```

## Что проверяет `shoes check`

- синтаксис YAML и схему (неизвестные поля → ошибка, у shoes `deny_unknown_fields`);
- ссылки на `rule_source_group`, файлы `.srs`, DNS-группы;
- **не** проверяет: достижимость сервера, корректность ключей, DPI-поведение.

## nodes.json (образец)

Адрес — всегда `host:port`. Пустое значение (например, `obfs_password`) — соответствующий блок удаляется из конфига.

```json
{
  "reality": {
    "address": "edge1.example.com:443",
    "public_key": "BASE64URL_X25519_PUBLIC_KEY",
    "short_id": "0123456789abcdef",
    "sni": "www.microsoft.com",
    "uuid": "UUID"
  },
  "hysteria2": {
    "address": "edge2.example.com:443",
    "password": "REPLACE",
    "obfs_password": "REPLACE_OR_EMPTY",
    "hopping_ports": "443,20000-30000"
  },
  "tuic": { "address": "edge3.example.com:443", "uuid": "REPLACE_UUID", "password": "REPLACE" },
  "anytls": { "address": "edge4.example.com:443", "password": "REPLACE", "sni": "edge4.example.com" },
  "xhttp": { "address": "edge5.example.com:8443", "path": "/tunnel", "uuid": "REPLACE_UUID" },
  "ss2022": { "address": "edge6.example.com:8388", "cipher": "2022-blake3-aes-128-gcm", "password": "REPLACE" },
  "srs_path": "assets/rules/geosite-ru.srs"
}
```
