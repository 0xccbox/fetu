#!/usr/bin/env bash
# Fetu × Remnawave — автоматическая настройка панели Remnawave (3.x) под приложение Fetu.
#
# Что делает скрипт (от имени root на сервере с установленной Remnawave):
#   1. Сам находит контейнер панели и страницы подписки (стандартные имена,
#      образы, переменные окружения) и рабочий адрес API — установка может быть
#      автоматической (eGames и т.п.), ручной, с другими именами контейнеров/портов.
#   2. Добавляет правило ответа «Fetu»: приложение Fetu получает конфиг sing-box
#      (или Xray JSON, если шаблона sing-box нет). Другие клиенты не меняются.
#   3. Добавляет карточку «Fetu» на страницу подписки (Android, Android TV, Windows):
#      «Скачать Fetu» и «Открыть в Fetu» (fetu://import?url={{SUBSCRIPTION_LINK}}).
#   4. Умное оформление: подхватывает уже заданные в панели название, ссылки и
#      объявление (заголовки подписки и брендинг Subscription Page), а недостающее
#      спрашивает простыми вопросами (или берёт из параметров/переменных среды).
#      Заполняет Profile-Title, сайт/бота, поддержку, объявление, интервал обновления.
#   5. Проверяет, что панель реально сохранила изменения, перезапускает только
#      страницу подписки и печатает, что увидит пользователь + предупреждения.
#
# Запуск:   bash <(curl -fsSL https://raw.githubusercontent.com/0xccbox/fetu/main/tools/remnawave/setup_fetu.sh)
# С оформлением: bash <(curl ...) --name "Мой VPN" --site "https://t.me/my_bot" --support "https://t.me/my_support"
# Откат:    bash <(curl ...) --remove   (оформление/брендинг не сбрасывает)
# Справка:  ... --help
#
# Скрипт ничего не удаляет из ваших настроек: меняет только правило «Fetu»,
# карточку/иконку «Fetu» и те поля оформления, которые вы задали/подтвердили.
# Перед изменениями сохраняет резервную копию в /root/fetu-remnawave-backup-<дата>.json.

set -euo pipefail

MODE="apply"
DRY_RUN=0
AUTO=0
NO_BRANDING=0
OPT_NAME="${FETU_NAME:-}"
OPT_SITE="${FETU_SITE:-}"
OPT_SUPPORT="${FETU_SUPPORT:-}"
OPT_ANNOUNCE="${FETU_ANNOUNCE:-}"
OPT_ANNOUNCE_URL="${FETU_ANNOUNCE_URL:-}"
OPT_INTERVAL="${FETU_INTERVAL:-}"
OPT_LOGO="${FETU_LOGO:-}"

usage() {
  cat <<'HELP'
Fetu × Remnawave — настройка панели Remnawave под приложение Fetu.

Основное:
  (без ключей)          Настроить панель: правило ответа для Fetu, карточка Fetu
                        на странице подписки и оформление (недостающее спросит).
  --remove              Убрать правило и карточку Fetu из панели. Оформление
                        (название, ссылки, объявление) не сбрасывается.
  --dry-run             Показать, что изменится, ничего не сохраняя.
  --auto                Без вопросов: взять уже заданное в панели и параметры.
  --no-branding         Не трогать оформление (только правило и карточка).

Оформление (всё необязательно; можно задать здесь или в панели заранее):
  --name "Мой VPN"      Название сервиса в приложении (до 60 символов).
  --site "URL"          Основная кнопка: сайт или Telegram-бот (https://…).
                        Если ссылка на бота (https://t.me/…bot) — Fetu подпишет «Бот».
  --support "URL"       Кнопка «Поддержка»: чат/канал/сайт поддержки (https://…).
  --announce "ТЕКСТ"    Объявление на главном экране (до 600 символов, можно несколько
                        строк; можно ссылки и переменные панели {{USERNAME}},
                        {{SUBSCRIPTION_URL}} и др.).
  --announce-url "URL"  Кнопка «Подробнее» к объявлению (или отдельная ссылка).
  --interval 12         Интервал автообновления подписки, часы (1–168, по умолчанию 12).
  --logo "URL"          Логотип на странице подписки (https://…, только для --site и
                        страницы подписки; в самом приложении логотип не показывается).

Запускать на сервере с Remnawave от root. Скрипт сам найдёт панель и спросит только
логин/пароль администратора панели (те же, с которыми вы входите в панель).
Для автоматизации можно заранее задать переменные окружения:
  FETU_PANEL_USER, FETU_PANEL_PASSWORD, FETU_PANEL_URL (если нужен свой адрес API),
  FETU_NAME, FETU_SITE, FETU_SUPPORT, FETU_ANNOUNCE, FETU_ANNOUNCE_URL,
  FETU_INTERVAL, FETU_LOGO.
HELP
}

err() { printf 'Ошибка: %s\n' "$*" >&2; }
say() { printf '%s\n' "$*"; }

need_value() {
  if [ "$1" -lt 2 ]; then
    err "для параметра ${2} нужно значение (см. --help)."
    exit 2
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    --remove) MODE="remove" ;;
    --dry-run) DRY_RUN=1 ;;
    --auto|--yes|-y) AUTO=1 ;;
    --no-branding) NO_BRANDING=1 ;;
    --name) need_value $# "$1"; OPT_NAME="$2"; shift ;;
    --name=*) OPT_NAME="${1#*=}" ;;
    --site|--bot) need_value $# "$1"; OPT_SITE="$2"; shift ;;
    --site=*) OPT_SITE="${1#*=}" ;;
    --bot=*) OPT_SITE="${1#*=}" ;;
    --support) need_value $# "$1"; OPT_SUPPORT="$2"; shift ;;
    --support=*) OPT_SUPPORT="${1#*=}" ;;
    --announce) need_value $# "$1"; OPT_ANNOUNCE="$2"; shift ;;
    --announce=*) OPT_ANNOUNCE="${1#*=}" ;;
    --announce-url) need_value $# "$1"; OPT_ANNOUNCE_URL="$2"; shift ;;
    --announce-url=*) OPT_ANNOUNCE_URL="${1#*=}" ;;
    --interval) need_value $# "$1"; OPT_INTERVAL="$2"; shift ;;
    --interval=*) OPT_INTERVAL="${1#*=}" ;;
    --logo) need_value $# "$1"; OPT_LOGO="$2"; shift ;;
    --logo=*) OPT_LOGO="${1#*=}" ;;
    -h|--help) usage; exit 0 ;;
    *)
      err "неизвестный параметр: $1 (используйте --help)"
      exit 2
      ;;
  esac
  shift
done

if [ "$(id -u)" -ne 0 ]; then
  err "запустите скрипт от root (подключитесь к серверу по SSH как root и повторите команду)."
  exit 1
fi

command -v docker >/dev/null 2>&1 || { err "Docker не найден. Скрипт рассчитан на сервер с установленной Remnawave (Docker)."; exit 1; }
PYTHON_BIN="$(command -v python3 || command -v python || true)"
if [ -z "$PYTHON_BIN" ] || ! "$PYTHON_BIN" -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 8) else 1)' >/dev/null 2>&1; then
  err "нужен python3. Установите его командой: apt-get update && apt-get install -y python3 — и запустите скрипт снова."
  exit 1
fi

# --- Поиск контейнеров: имя → образ → переменные окружения -------------------
RUNNING_CONTAINERS="$(docker ps --format '{{.Names}} {{.Image}}' 2>/dev/null || true)"
container_env() { docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$1" 2>/dev/null || true; }

PANEL_CONTAINER=""
if printf '%s\n' "$RUNNING_CONTAINERS" | awk '{print $1}' | grep -qx 'remnawave'; then
  PANEL_CONTAINER='remnawave'
fi
if [ -z "$PANEL_CONTAINER" ]; then
  while read -r name image; do
    [ -z "${name:-}" ] && continue
    low="$(printf '%s' "$image" | tr '[:upper:]' '[:lower:]')"
    case "$low" in
      *remnawave/backend*|*remnawave-backend*) PANEL_CONTAINER="$name"; break ;;
    esac
  done <<< "$RUNNING_CONTAINERS"
fi
if [ -z "$PANEL_CONTAINER" ]; then
  # Установка с нестандартным именем образа: ищем по переменным окружения панели.
  while read -r name image; do
    [ -z "${name:-}" ] && continue
    env_dump="$(container_env "$name")"
    if printf '%s\n' "$env_dump" | grep -q '^APP_SECRET=' \
       && printf '%s\n' "$env_dump" | grep -q '^DATABASE_URL=' \
       && printf '%s\n' "$env_dump" | grep -q '^SUB_PUBLIC_DOMAIN='; then
      PANEL_CONTAINER="$name"
      break
    fi
  done <<< "$RUNNING_CONTAINERS"
fi

if [ -z "$PANEL_CONTAINER" ]; then
  err "не нашёл запущенный контейнер панели Remnawave. Скрипт рассчитан на установку Remnawave в Docker; если панель нестандартная — настройте её вручную по инструкции PROVIDERS_REMNAWAVE.md."
  exit 1
fi

# --- Страница подписки (может отсутствовать или называться иначе) -----------
SUBPAGE_CONTAINERS=""
add_subpage() {
  local c="$1"
  [ -z "$c" ] && return 0
  if printf '%s\n' "$SUBPAGE_CONTAINERS" | grep -qxF -- "$c"; then
    return 0
  fi
  SUBPAGE_CONTAINERS="${SUBPAGE_CONTAINERS:+$SUBPAGE_CONTAINERS
}$c"
}
if printf '%s\n' "$RUNNING_CONTAINERS" | awk '{print $1}' | grep -qx 'remnawave-subscription-page'; then
  add_subpage 'remnawave-subscription-page'
fi
while read -r name image; do
  [ -z "${name:-}" ] && continue
  low="$(printf '%s' "$image" | tr '[:upper:]' '[:lower:]')"
  case "$low" in
    *remnawave/subscription-page*|*remnawave-subscription-page*) add_subpage "$name" ;;
  esac
done <<< "$RUNNING_CONTAINERS"
while read -r name image; do
  [ -z "${name:-}" ] && continue
  env_dump="$(container_env "$name")"
  if printf '%s\n' "$env_dump" | grep -q '^REMNAWAVE_PANEL_URL=' \
     && printf '%s\n' "$env_dump" | grep -q '^REMNAWAVE_API_TOKEN='; then
    add_subpage "$name"
  fi
done <<< "$RUNNING_CONTAINERS"

# --- Переменные панели и возможные адреса API --------------------------------
PANEL_ENV="$(container_env "$PANEL_CONTAINER")"
env_val() { printf '%s\n' "$PANEL_ENV" | sed -n "s/^$1=//p" | head -n1; }
APP_PORT="$(env_val APP_PORT)"; [ -z "$APP_PORT" ] && APP_PORT="3000"
PANEL_DOMAIN="$(env_val PANEL_DOMAIN)"
FRONT_END_DOMAIN="$(env_val FRONT_END_DOMAIN)"
SUB_PUBLIC_DOMAIN="$(env_val SUB_PUBLIC_DOMAIN)"
APP_SECRET="$(env_val APP_SECRET)"

# Защита от ошибки: если подходящих переменных нет, это не панель Remnawave.
if [ -z "$APP_SECRET" ] && [ -z "$SUB_PUBLIC_DOMAIN" ] && [ -z "$PANEL_DOMAIN" ]; then
  err "контейнер ${PANEL_CONTAINER} не похож на панель Remnawave (не нашёл её настроек). Ничего не меняю."
  exit 1
fi

CANDIDATES=""
add_candidate() {
  local url="${1%/}"
  [ -z "$url" ] && return 0
  if printf '%s\n' "$CANDIDATES" | grep -qxF -- "$url"; then
    return 0
  fi
  CANDIDATES="${CANDIDATES:+$CANDIDATES
}$url"
}
[ -n "${FETU_PANEL_URL:-}" ] && add_candidate "$FETU_PANEL_URL"
while IFS= read -r mapping; do
  [ -z "$mapping" ] && continue
  port="$(printf '%s' "$mapping" | sed -E 's/.*:([0-9]+)$/\1/')"
  [ -n "$port" ] && add_candidate "http://127.0.0.1:${port}"
done <<< "$(docker port "$PANEL_CONTAINER" "${APP_PORT}/tcp" 2>/dev/null || true)"
while IFS= read -r ip; do
  [ -z "$ip" ] && continue
  add_candidate "http://${ip}:${APP_PORT}"
done <<< "$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$PANEL_CONTAINER" 2>/dev/null | tr ' ' '\n' || true)"
add_candidate "http://127.0.0.1:${APP_PORT}"
[ -n "$PANEL_DOMAIN" ] && add_candidate "https://${PANEL_DOMAIN}"
[ -n "$FRONT_END_DOMAIN" ] && [ "$FRONT_END_DOMAIN" != "$PANEL_DOMAIN" ] && add_candidate "https://${FRONT_END_DOMAIN}"

COMPOSE_FILE="$(docker inspect -f '{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$PANEL_CONTAINER" 2>/dev/null || true)"

if [ "$MODE" = "apply" ]; then
  if [ "$DRY_RUN" = "1" ]; then
    say "Пробный запуск (--dry-run): ничего не сохраняю."
  fi
  say "Нашёл панель Remnawave: контейнер ${PANEL_CONTAINER} (внутренний порт ${APP_PORT})."
  [ -n "$COMPOSE_FILE" ] && say "Установка: ${COMPOSE_FILE}"
  if [ -n "$SUBPAGE_CONTAINERS" ]; then
    say "Страница подписки: $(printf '%s' "$SUBPAGE_CONTAINERS" | tr '\n' ' ' | sed 's/ $//')"
  else
    say "Страница подписки: контейнер не найден (если она у вас есть — перезапустите её вручную после настройки)."
  fi
  if [ "$NO_BRANDING" = "1" ]; then
    say "Оформление (название, ссылки, объявление) не трогаю (--no-branding)."
  fi
else
  say "Убираю настройки Fetu из панели Remnawave (${PANEL_CONTAINER})."
fi

export FETU_MODE="$MODE"
export FETU_DRY_RUN="$DRY_RUN"
export FETU_AUTO="$AUTO"
export FETU_NO_BRANDING="$NO_BRANDING"
export FETU_PANEL_CANDIDATES="$CANDIDATES"
export FETU_SUBPAGE_CONTAINERS="$SUBPAGE_CONTAINERS"
export FETU_SUB_PUBLIC_DOMAIN="${SUB_PUBLIC_DOMAIN:-}"
export FETU_OPT_NAME="$OPT_NAME"
export FETU_OPT_SITE="$OPT_SITE"
export FETU_OPT_SUPPORT="$OPT_SUPPORT"
export FETU_OPT_ANNOUNCE="$OPT_ANNOUNCE"
export FETU_OPT_ANNOUNCE_URL="$OPT_ANNOUNCE_URL"
export FETU_OPT_INTERVAL="$OPT_INTERVAL"
export FETU_OPT_LOGO="$OPT_LOGO"

# --- Основная логика: запросы к API панели и правка JSON ---------------------
"$PYTHON_BIN" - <<'PYEOF'
import base64
import copy
import datetime
import getpass
import ipaddress
import json
import os
import re
import socket
import ssl
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

MODE = os.environ.get("FETU_MODE", "apply")
DRY_RUN = os.environ.get("FETU_DRY_RUN") == "1"
AUTO = os.environ.get("FETU_AUTO") == "1"
NO_BRANDING = os.environ.get("FETU_NO_BRANDING") == "1"
CANDIDATES = [
    line.strip().rstrip("/")
    for line in os.environ.get("FETU_PANEL_CANDIDATES", "").splitlines()
    if line.strip()
]
SUBPAGE_CONTAINERS = [
    line.strip()
    for line in os.environ.get("FETU_SUBPAGE_CONTAINERS", "").splitlines()
    if line.strip()
]
SUB_PUBLIC_DOMAIN = os.environ.get("FETU_SUB_PUBLIC_DOMAIN", "").strip()
OPT_NAME = (os.environ.get("FETU_OPT_NAME") or "").strip()
OPT_SITE = (os.environ.get("FETU_OPT_SITE") or "").strip()
OPT_SUPPORT = (os.environ.get("FETU_OPT_SUPPORT") or "").strip()
OPT_ANNOUNCE = (os.environ.get("FETU_OPT_ANNOUNCE") or "").strip()
OPT_ANNOUNCE_URL = (os.environ.get("FETU_OPT_ANNOUNCE_URL") or "").strip()
OPT_INTERVAL = (os.environ.get("FETU_OPT_INTERVAL") or "").strip()
OPT_LOGO = (os.environ.get("FETU_OPT_LOGO") or "").strip()

BASE = ""
BACKUP_DIR = "/root"
RULE_NAME = "Fetu"
APP_NAME = "Fetu"
FETU_DOWNLOAD_URL = "https://github.com/0xccbox/fetu/releases/latest"
FETU_SVG = base64.b64decode("PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxMDggMTA4IiB3aWR0aD0iMTA4IiBoZWlnaHQ9IjEwOCIgZmlsbD0ibm9uZSI+CiAgPGRlZnM+CiAgICA8bGluZWFyR3JhZGllbnQgaWQ9ImZldHUtYmciIHgxPSI0IiB5MT0iNCIgeDI9IjEwNCIgeTI9IjEwNCIgZ3JhZGllbnRVbml0cz0idXNlclNwYWNlT25Vc2UiPgogICAgICA8c3RvcCBvZmZzZXQ9IjAlIiBzdG9wLWNvbG9yPSIjMTIxOTI2IiAvPgogICAgICA8c3RvcCBvZmZzZXQ9IjEwMCUiIHN0b3AtY29sb3I9IiMwQjBFMTQiIC8+CiAgICA8L2xpbmVhckdyYWRpZW50PgogICAgPGxpbmVhckdyYWRpZW50IGlkPSJmZXR1LXJvdXRlIiB4MT0iMjUuMyIgeTE9IjQ4LjgiIHgyPSI3MiIgeTI9IjY2LjEiIGdyYWRpZW50VW5pdHM9InVzZXJTcGFjZU9uVXNlIj4KICAgICAgPHN0b3Agb2Zmc2V0PSIwJSIgc3RvcC1jb2xvcj0iIzVFRUFENCIgLz4KICAgICAgPHN0b3Agb2Zmc2V0PSIxMDAlIiBzdG9wLWNvbG9yPSIjMUZDRkEzIiAvPgogICAgPC9saW5lYXJHcmFkaWVudD4KICA8L2RlZnM+CiAgPHBhdGgKICAgIGQ9Ik0yOCw0SDgwQzkzLjI1LDQgMTA0LDE0Ljc1IDEwNCwyOFY4MEMxMDQsOTMuMjUgOTMuMjUsMTA0IDgwLDEwNEgyOEMxNC43NSwxMDQgNCw5My4yNSA0LDgwVjI4QzQsMTQuNzUgMTQuNzUsNCAyOCw0WiIKICAgIGZpbGw9InVybCgjZmV0dS1iZykiCiAgICBzdHJva2U9IiMyNDMwNDQiCiAgICBzdHJva2Utd2lkdGg9IjEuNSIKICAvPgogIDxnIHRyYW5zZm9ybT0idHJhbnNsYXRlKDU0IDU0KSBzY2FsZSgwLjk0KSB0cmFuc2xhdGUoLTU0IC01NCkiPgogICAgPHBhdGgKICAgICAgZD0iTTM0LjUsMzRDMzQuNSwyOS4wIDM4LjUsMjUgNDMuNSwyNUw4MC41LDI1TDcxLjAsMzYuNUw0Ni4wLDM2LjVMNDYuMCw0NC41TDM0LjUsNDkuNVoiCiAgICAgIGZpbGw9IiNGOEZBRkMiCiAgICAvPgogICAgPHBhdGgKICAgICAgZD0iTTM0LjUsNjguNEw0Ni4wLDYzLjRMNDYuMCw3OC41QzQ2LjAsODEuMCA0NC4wLDgzIDQxLjUsODNMMzkuMCw4M0MzNi41LDgzIDM0LjUsODEuMCAzNC41LDc4LjVaIgogICAgICBmaWxsPSIjRjhGQUZDIgogICAgLz4KICAgIDxwYXRoCiAgICAgIGQ9Ik0yNy4wLDU3LjFMNDQuNyw0OS40QzQ1LjYsNDkuMCA0Ni41LDQ4LjggNDcuNSw0OC44TDcyLjAsNDguOEw2NC4wLDU4LjhMNDYuNyw1OC44TDI5LjksNjYuMUMyNy43LDY3LjAgMjUuMyw2NS41IDI1LjMsNjMuMUwyNS4zLDYwLjBDMjUuMyw1OC43IDI2LjAsNTcuNiAyNy4wLDU3LjFaIgogICAgICBmaWxsPSJ1cmwoI2ZldHUtcm91dGUpIgogICAgLz4KICA8L2c+Cjwvc3ZnPgo=").decode("utf-8")

PAGE_TITLE_DEFAULTS = {"", "subscription", "подписка"}
PAGE_SUPPORT_DEFAULTS = {"", "https://dummy.docs.rw", "http://dummy.docs.rw"}
PAGE_LOGO_DEFAULTS = {"", "https://docs.rw/img/logo.svg"}
PAGE_META_DEFAULTS = {"", "subscription"}
TELEGRAM_HOSTS = {"t.me", "telegram.me", "telegram.dog"}


def out(msg=""):
    print(msg, flush=True)


def fail(msg, code=1):
    print("Ошибка: " + msg, file=sys.stderr, flush=True)
    sys.exit(code)


def warn(msg):
    print("⚠ " + msg, flush=True)


def has_tty():
    try:
        with open("/dev/tty", "r", encoding="utf-8"):
            return True
    except OSError:
        return False


def tty_prompt(text):
    # Пишем подсказку в терминал и читаем ответ оттуда же: скрипт может быть
    # запущен через «bash <(curl ...)», тогда stdin занят самим скриптом.
    with open("/dev/tty", "w", encoding="utf-8") as tty_out:
        tty_out.write(text)
        tty_out.flush()
    with open("/dev/tty", "r", encoding="utf-8") as tty_in:
        line = tty_in.readline()
    return line.strip()


def read_credentials():
    user = os.environ.get("FETU_PANEL_USER", "").strip()
    password = os.environ.get("FETU_PANEL_PASSWORD", "")
    if user and password:
        return user, password
    out("")
    out("Введите данные администратора панели Remnawave (те же, что для входа в панель).")
    out("Подсказка: логин и пароль показывал установщик Remnawave (обычно логин вида wNICnmAN).")
    try:
        if not user:
            user = tty_prompt("Логин: ")
        if not password:
            password = getpass.getpass("Пароль (символы не отображаются): ")
    except (EOFError, OSError):
        fail("не удалось прочитать логин/пароль: запустите скрипт из терминала (SSH-консоли).")
    return user.strip(), password


def request_json(url, method, path, body=None, token=None, timeout=25, browser=True):
    data = json.dumps(body, ensure_ascii=False).encode("utf-8") if body is not None else None
    req = urllib.request.Request(url.rstrip("/") + path, data=data, method=method)
    req.add_header("X-Forwarded-For", "127.0.0.1")
    req.add_header("X-Forwarded-Proto", "https")
    req.add_header("Accept", "application/json")
    if data is not None:
        req.add_header("Content-Type", "application/json; charset=utf-8")
    if token:
        req.add_header("Authorization", "Bearer " + token)
        if browser:
            req.add_header("x-remnawave-client-type", "browser")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            try:
                return resp.status, json.loads(raw) if raw else None
            except ValueError:
                return resp.status, raw
    except urllib.error.HTTPError as exc:
        raw = exc.read().decode("utf-8", errors="replace")
        try:
            return exc.code, json.loads(raw)
        except ValueError:
            return exc.code, raw[:500]


def looks_like_remnawave(data):
    return (
        isinstance(data, dict)
        and isinstance(data.get("response"), dict)
        and "isLoginAllowed" in data["response"]
        and "authentication" in data["response"]
    )


def discover_base():
    errors = []
    for candidate in CANDIDATES:
        try:
            st, data = request_json(candidate, "GET", "/api/auth/status", timeout=5)
        except (urllib.error.URLError, OSError, ValueError) as exc:
            errors.append("%s (%s)" % (candidate, exc))
            continue
        if st == 200 and looks_like_remnawave(data):
            return candidate
        errors.append("%s (ответ %s — не API Remnawave)" % (candidate, st))
    fail(
        "не удалось подключиться к API панели Remnawave. Проверено: %s. "
        "Если панель доступна по другому адресу, укажите его: "
        "FETU_PANEL_URL=http://127.0.0.1:3000 bash <(...)" % "; ".join(errors)
    )


def api(method, path, body=None, token=None, browser=True):
    try:
        return request_json(BASE, method, path, body=body, token=token, browser=browser)
    except (urllib.error.URLError, OSError, ValueError) as exc:
        fail("связь с панелью Remnawave потеряна (%s %s). Проверьте, что панель запущена: docker ps" % (BASE, exc))


def err_text(data):
    if isinstance(data, dict):
        return str(data.get("message") or data)[:300]
    return str(data)[:300]


def translate(en, ru, zh, fr, fa):
    return {"en": en, "ru": ru, "zh": zh, "fr": fr, "fa": fa}


def fetu_app(platform):
    if platform in ("android", "androidTV"):
        install_desc = translate(
            "Download the APK, open it and allow installation from this source.",
            "Скачайте APK, откройте файл и разрешите установку из этого источника.",
            "下载 APK，打开文件并允许从此来源安装。",
            "Téléchargez l’APK, ouvrez-le et autorisez l’installation depuis cette source.",
            "فایل APK را دانلود کنید، آن را باز کنید و نصب از این منبع را مجاز کنید.",
        )
    elif platform == "windows":
        install_desc = translate(
            "Download the installer and run it. Follow the setup wizard.",
            "Скачайте установщик и запустите его. Следуйте шагам мастера установки.",
            "下载安装程序并运行，按向导完成安装。",
            "Téléchargez le programme d’installation, lancez-le et suivez l’assistant.",
            "نصب‌کننده را دانلود و اجرا کنید و مراحل نصب را دنبال کنید.",
        )
    else:
        return None
    link_desc = translate(
        "Tap the button: Fetu opens and asks to confirm adding this subscription.",
        "Нажмите кнопку: Fetu откроется и попросит подтвердить добавление подписки.",
        "点击按钮：Fetu 将打开并请求确认添加此订阅。",
        "Appuyez sur le bouton : Fetu s’ouvre et demande de confirmer l’ajout de cet abonnement.",
        "روی دکمه بزنید: Fetu باز می‌شود و برای افزودن این اشتراک تأیید می‌خواهد.",
    )
    return {
        "name": APP_NAME,
        "blocks": [
            {
                "title": translate("Install Fetu", "Установка Fetu", "安装 Fetu", "Installer Fetu", "نصب Fetu"),
                "buttons": [
                    {
                        "link": FETU_DOWNLOAD_URL,
                        "text": translate("Download Fetu", "Скачать Fetu", "下载 Fetu", "Télécharger Fetu", "دانلود Fetu"),
                        "type": "external",
                        "svgIconKey": "ExternalLink",
                    }
                ],
                "svgIconKey": "CloudDownload",
                "description": install_desc,
                "svgIconColor": "teal",
            },
            {
                "title": translate(
                    "Add subscription",
                    "Добавление подписки",
                    "添加订阅",
                    "Ajout de l’abonnement",
                    "افزودن اشتراک",
                ),
                "buttons": [
                    {
                        "link": "fetu://import?url={{SUBSCRIPTION_LINK}}",
                        "text": translate(
                            "Open in Fetu", "Открыть в Fetu", "在 Fetu 中打开", "Ouvrir dans Fetu", "باز کردن در Fetu"
                        ),
                        "type": "subscriptionLink",
                        "svgIconKey": "Plus",
                    }
                ],
                "svgIconKey": "CloudDownload",
                "description": link_desc,
                "svgIconColor": "violet",
            },
        ],
        "featured": True,
        "svgIconKey": "Fetu",
    }


# --- 1. Находим API панели, проверяем панель и входим ------------------------
BASE = discover_base()
out("Связь с API панели: %s" % BASE)

st, status = api("GET", "/api/auth/status")
if st != 200 or not looks_like_remnawave(status):
    fail("панель Remnawave не ответила на проверку входа (%s %s)." % (st, err_text(status)))
status_resp = status.get("response") or {}
if status_resp.get("isLoginAllowed") is False:
    fail("вход в панель сейчас недоступен (панель отключила вход или найдено несколько администраторов). Загляните в панель и повторите позже.")
auth_info = status_resp.get("authentication") or {}
if (auth_info.get("password") or {}).get("enabled") is False:
    fail("в вашей панели вход по логину и паролю отключён (используется OAuth2/Passkeys). Настройте панель вручную по инструкции: https://github.com/0xccbox/fetu/blob/main/PROVIDERS_REMNAWAVE.md")

user, password = read_credentials()
out("Вхожу в панель под пользователем %s…" % user)
st, login = api("POST", "/api/auth/login", {"username": user, "password": password})
if st not in (200, 201):
    fail("не удалось войти в панель (%s %s). Проверьте логин и пароль администратора." % (st, err_text(login)))
token = ((login or {}).get("response") or {}).get("accessToken")
if not token:
    fail("панель не вернула токен входа. Обновите Remnawave и попробуйте снова.")

# --- 2. Читаем шаблоны, настройки подписки и страницы подписки ---------------
st, tpl_resp = api("GET", "/api/subscription-templates", token=token)
if st != 200:
    fail("не удалось получить список шаблонов панели (%s %s). Нужна Remnawave 3.x — для старых версий настройте вручную по PROVIDERS_REMNAWAVE.md." % (st, err_text(tpl_resp)))
templates = ((tpl_resp or {}).get("response") or {}).get("templates") or []


def pick_template(kind):
    items = [t for t in templates if t.get("templateType") == kind]
    if not items:
        return None
    for t in items:
        if (t.get("name") or "").strip().lower() == "default":
            return t.get("name")
    items.sort(key=lambda t: t.get("viewPosition") or 0)
    return items[0].get("name")


singbox_tpl = pick_template("SINGBOX")
xray_tpl = pick_template("XRAY_JSON")
if singbox_tpl:
    response_type, template_name = "SINGBOX", singbox_tpl
elif xray_tpl:
    response_type, template_name = "XRAY_JSON", xray_tpl
else:
    fail("в панели нет ни одного шаблона Sing-box или Xray JSON. Восстановите стандартные шаблоны в разделе «Подписка» и повторите.")

st, settings = api("GET", "/api/subscription-settings", token=token)
if st != 200 or not isinstance(settings, dict) or not isinstance(settings.get("response"), dict):
    fail("не удалось прочитать настройки подписки (%s %s). Нужна Remnawave 3.x." % (st, err_text(settings)))
settings_resp = settings["response"]
rules_cfg = settings_resp.get("responseRules")
if not isinstance(rules_cfg, dict) or not isinstance(rules_cfg.get("rules"), list):
    rules_cfg = {"version": "1", "rules": []}
rules = list(rules_cfg.get("rules") or [])

page_configs = []
page_api_supported = True
st, pages_resp = api("GET", "/api/subscription-page-configs", token=token)
if st == 200:
    for item in ((pages_resp or {}).get("response") or {}).get("configs") or []:
        st, full = api("GET", "/api/subscription-page-configs/" + str(item.get("uuid")), token=token)
        if st != 200:
            fail("не удалось прочитать страницу подписки «%s» (%s)." % (item.get("name"), st))
        page_configs.append(full["response"])
elif st in (403, 404):
    page_api_supported = False
    warn("эта версия/настройки панели не отдают Subscription Page API — карточка Fetu на странице подписки будет пропущена.")
else:
    fail("не удалось прочитать конфигурации страницы подписки (%s %s)." % (st, err_text(pages_resp)))


# --- 3. Правило ответа «Fetu» ------------------------------------------------
new_rule = {
    "name": RULE_NAME,
    "enabled": True,
    "operator": "AND",
    "conditions": [
        {
            "value": "^Fetu",
            "operator": "REGEX",
            "headerName": "user-agent",
            "caseSensitive": False,
        }
    ],
    "description": "Fetu app: %s JSON" % ("sing-box" if response_type == "SINGBOX" else "Xray"),
    "responseType": response_type,
    "responseModifications": {"subscriptionTemplate": template_name},
}

rules_without_fetu = [r for r in rules if not (isinstance(r, dict) and r.get("name") == RULE_NAME)]
if MODE == "apply":
    new_rules = [new_rule] + rules_without_fetu
else:
    new_rules = rules_without_fetu
rules_changed = new_rules != rules
new_rules_cfg = dict(rules_cfg)
new_rules_cfg["rules"] = new_rules
if "version" not in new_rules_cfg:
    new_rules_cfg["version"] = "1"


# --- 4. Умное оформление: что уже есть в панели, что задать ------------------
def get_header(headers, name):
    if not isinstance(headers, dict):
        return None
    for key, value in headers.items():
        if isinstance(key, str) and key.lower() == name.lower():
            return value
    return None


def decode_header_value(raw):
    if raw is None:
        return None
    text = str(raw).strip()
    if text.startswith("rwEncodeBase64:"):
        return text[len("rwEncodeBase64:"):]
    if text.lower().startswith("base64:"):
        try:
            return base64.b64decode(text[7:].strip()).decode("utf-8", errors="replace")
        except Exception:
            return text
    return text


def header_is_placeholder(key, raw):
    if raw is None:
        return True
    text = (decode_header_value(raw) or "").strip()
    low = text.lower()
    if key == "profile-title":
        return low in ("", "remnawave", "remnawave proxy", "subscription")
    if key == "support-url":
        return low in PAGE_SUPPORT_DEFAULTS or "dummy.docs.rw" in low
    if key == "announce":
        return low == ""
    if key == "announce-url":
        return low in ("",) or "dummy.docs.rw" in low
    return low == ""


def collect_page_branding():
    info = {"title": None, "supportUrl": None, "logoUrl": None, "metaTitle": None}
    for page in page_configs:
        cfg = page.get("config")
        if not isinstance(cfg, dict):
            continue
        bs = cfg.get("brandingSettings")
        if isinstance(bs, dict):
            title = bs.get("title")
            if info["title"] is None and isinstance(title, str) and title.strip().lower() not in PAGE_TITLE_DEFAULTS:
                info["title"] = title.strip()
            support = bs.get("supportUrl")
            if info["supportUrl"] is None and isinstance(support, str) and support.strip().lower() not in PAGE_SUPPORT_DEFAULTS:
                info["supportUrl"] = support.strip()
            logo = bs.get("logoUrl")
            if info["logoUrl"] is None and isinstance(logo, str) and logo.strip().lower() not in PAGE_LOGO_DEFAULTS:
                info["logoUrl"] = logo.strip()
        base = cfg.get("baseSettings")
        if isinstance(base, dict):
            meta = base.get("metaTitle")
            if info["metaTitle"] is None and isinstance(meta, str) and meta.strip().lower() not in PAGE_META_DEFAULTS:
                info["metaTitle"] = meta.strip()
    return info


def clean_name(value):
    text = re.sub(r"\s+", " ", str(value).replace("\r", " ").replace("\n", " ")).strip()
    text = "".join(ch for ch in text if ord(ch) >= 32 and ord(ch) != 127)
    if not text:
        raise ValueError("пустое название")
    if len(text) > 60:
        raise ValueError("название длиннее 60 символов (Fetu показывает до 60)")
    if "{{" in text or "}}" in text:
        raise ValueError("в названии нельзя использовать {{...}}")
    return text


def clean_announce(value):
    text = str(value).replace("\r\n", "\n").replace("\r", "\n")
    text = text.replace("\t", " ")
    text = "".join(ch for ch in text if ch == "\n" or (ord(ch) >= 32 and ord(ch) != 127))
    text = re.sub(r"[ \u00a0]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text).strip()
    if not text:
        raise ValueError("пустой текст объявления")
    if len(text) > 600:
        raise ValueError("объявление длиннее 600 символов — Fetu столько не покажет, сократите текст")
    return text


def describe_link(url):
    if is_bot_link(url):
        return "Бот"
    try:
        parts = urllib.parse.urlsplit(url)
    except ValueError:
        return "Сайт"
    if parts.scheme == "tg" or (parts.hostname or "").lower() in TELEGRAM_HOSTS:
        return "Telegram"
    return "Сайт"


def is_bot_link(url):
    try:
        parts = urllib.parse.urlsplit(url)
    except ValueError:
        return False
    host = (parts.hostname or "").lower().removeprefix("www.")
    if parts.scheme == "tg":
        if host != "resolve":
            return False
        qs = urllib.parse.parse_qs(parts.query)
        domain = (qs.get("domain", [""])[0] or "").lower()
        return (len(domain) > 3 and domain.endswith("bot")) or "start" in qs or "startapp" in qs
    if host in TELEGRAM_HOSTS:
        first = (parts.path.strip("/").split("/")[0] if parts.path.strip("/") else "").lower()
        if len(first) > 3 and first.endswith("bot"):
            return True
        qs = urllib.parse.parse_qs(parts.query)
        return "start" in qs or "startapp" in qs
    return False


def clean_url(value, allow_tg=True):
    url = str(value).strip()
    if not url:
        raise ValueError("пустая ссылка")
    if len(url) > 1000:
        raise ValueError("слишком длинная ссылка")
    if any(ord(ch) < 33 or ord(ch) == 127 for ch in url):
        raise ValueError("в ссылке есть пробелы или невидимые символы")
    if "{{" in url or "}}" in url:
        raise ValueError("нельзя использовать шаблоны {{...}} в ссылке")
    try:
        parts = urllib.parse.urlsplit(url)
    except ValueError:
        raise ValueError("некорректная ссылка")
    scheme = (parts.scheme or "").lower()
    if scheme == "http":
        raise ValueError("Fetu принимает только https:// (и tg://). Замените http:// на https:// или укажите ссылку на Telegram-бота")
    if scheme == "tg":
        if not allow_tg or (parts.hostname or "").lower() not in ("resolve", "join"):
            raise ValueError("из tg:// поддерживаются только tg://resolve и tg://join")
        return url
    if scheme != "https":
        raise ValueError("нужна ссылка https:// (или tg://)")
    host = (parts.hostname or "").lower()
    if not host:
        raise ValueError("в ссылке нет домена")
    if "@" in parts.netloc:
        raise ValueError("ссылка с логином@домен не поддерживается")
    try:
        ipaddress.ip_address(host.strip("[]"))
        raise ValueError("IP-адрес вместо домена не поддерживается (Fetu отклоняет такие ссылки)")
    except ValueError as exc:
        if "IP-адрес" in str(exc):
            raise
    if host == "localhost" or host.endswith((".local", ".lan", ".internal", ".localhost", ".home", ".corp")):
        raise ValueError("локальный/внутренний адрес не подойдёт — Fetu отклоняет такие ссылки")
    if any(ord(ch) > 127 for ch in host):
        raise ValueError("домен с не-ASCII символами: укажите латиницей или в punycode (xn--)")
    if host.startswith("xn--") or ".xn--" in host:
        print("⚠ Домен %s в punycode: Fetu помечает такие домены как возможную подмену." % host, flush=True)
    return url


def clean_interval(value):
    text = str(value).strip()
    if not re.fullmatch(r"\d{1,3}", text):
        raise ValueError("интервал должен быть целым числом часов")
    hours = int(text)
    if hours < 1 or hours > 168:
        raise ValueError("интервал обновления — от 1 до 168 часов (обычно 12)")
    return hours


def ask_value(prompt_text, validator):
    while True:
        try:
            raw = tty_prompt(prompt_text)
        except (EOFError, OSError):
            return None
        if not raw:
            return None
        try:
            return validator(raw)
        except ValueError as exc:
            print("  " + str(exc), file=sys.stderr, flush=True)


def validate_or_fail(value, validator):
    try:
        return validator(value)
    except ValueError as exc:
        fail(str(exc))


branding_enabled = MODE == "apply" and not NO_BRANDING
raw_headers = settings_resp.get("customResponseHeaders")
if not isinstance(raw_headers, dict):
    raw_headers = {}
new_headers = dict(raw_headers)
headers_changed = False
branding_changes = []
final_info = {"name": None, "site": None, "support": None, "announce": None, "announce_url": None, "interval": None, "logo": None}
page_brand = collect_page_branding() if branding_enabled else {}

if branding_enabled:
    raw_title = get_header(raw_headers, "profile-title")
    raw_site = get_header(raw_headers, "profile-web-page-url")
    raw_support = get_header(raw_headers, "support-url")
    raw_announce = get_header(raw_headers, "announce")
    raw_announce_url = get_header(raw_headers, "announce-url")
    raw_interval = get_header(raw_headers, "profile-update-interval")

    det_name = None if header_is_placeholder("profile-title", raw_title) else decode_header_value(raw_title)
    det_name = det_name or page_brand.get("title")
    det_site = None if header_is_placeholder("profile-web-page-url", raw_site) else decode_header_value(raw_site)
    det_support = None if header_is_placeholder("support-url", raw_support) else decode_header_value(raw_support)
    det_support = det_support or page_brand.get("supportUrl")
    det_announce = None if header_is_placeholder("announce", raw_announce) else decode_header_value(raw_announce)
    det_announce_url = None if header_is_placeholder("announce-url", raw_announce_url) else decode_header_value(raw_announce_url)
    det_interval = None
    if raw_interval is not None:
        try:
            hours = int(str(raw_interval).strip())
            if 1 <= hours <= 8760:
                det_interval = hours
        except ValueError:
            pass

    name = validate_or_fail(OPT_NAME, clean_name) if OPT_NAME else None
    if name is None and det_name:
        try:
            name = clean_name(det_name)
        except ValueError:
            name = None
    site = validate_or_fail(OPT_SITE, clean_url) if OPT_SITE else None
    if site is None and det_site:
        try:
            site = clean_url(det_site)
        except ValueError:
            site = None
    support = validate_or_fail(OPT_SUPPORT, clean_url) if OPT_SUPPORT else None
    if support is None and det_support:
        try:
            support = clean_url(det_support)
        except ValueError:
            support = None
    announce = validate_or_fail(OPT_ANNOUNCE, clean_announce) if OPT_ANNOUNCE else (det_announce if det_announce else None)
    announce_url = validate_or_fail(OPT_ANNOUNCE_URL, clean_url) if OPT_ANNOUNCE_URL else None
    if announce_url is None and det_announce_url:
        try:
            announce_url = clean_url(det_announce_url)
        except ValueError:
            announce_url = None
    interval = validate_or_fail(OPT_INTERVAL, clean_interval) if OPT_INTERVAL else None
    logo = validate_or_fail(OPT_LOGO, clean_url) if OPT_LOGO else None

    # Спрашиваем только то, чего нет в панели/параметрах (и только в терминале).
    if not AUTO and not DRY_RUN and has_tty() and any(v is None for v in (name, site, support, announce)):
        out("")
        out("Оформление для пользователей в Fetu (Enter — пропустить вопрос):")
        if name is None:
            name = ask_value("Название сервиса (например, MyVPN): ", clean_name)
        if site is None:
            site = ask_value("Ссылка на сайт или Telegram-бота (https://…): ", clean_url)
        if support is None:
            support = ask_value("Ссылка на поддержку (https://t.me/…): ", clean_url)
        if announce is None:
            announce = ask_value("Текст объявления для пользователей: ", clean_announce)

    def put_header(headers, key, value):
        for existing in [k for k in headers if isinstance(k, str) and k.lower() == key.lower()]:
            del headers[existing]
        if value:
            headers[key] = value

    if name:
        put_header(new_headers, "profile-title", "rwEncodeBase64:" + name)
    if site:
        put_header(new_headers, "profile-web-page-url", site)
    if support:
        put_header(new_headers, "support-url", support)
    if announce:
        put_header(new_headers, "announce", "rwEncodeBase64:" + announce)
    if announce_url:
        put_header(new_headers, "announce-url", announce_url)
    interval_to_set = interval if interval is not None else (det_interval if det_interval is not None else 12)
    if interval is not None or det_interval is None:
        put_header(new_headers, "profile-update-interval", str(interval_to_set))
    if logo:
        pass  # логотип живёт только на странице подписки

    headers_changed = new_headers != raw_headers

    # Список изменений для отчёта
    if name and get_header(new_headers, "profile-title") != raw_title:
        branding_changes.append("Название сервиса: «%s» → заголовок в Fetu" % name)
    if site and get_header(new_headers, "profile-web-page-url") != raw_site:
        branding_changes.append("Основная кнопка в Fetu: «%s» → %s" % (describe_link(site), site))
    if support and get_header(new_headers, "support-url") != raw_support:
        branding_changes.append("Кнопка «Поддержка» → %s" % support)
    if announce and get_header(new_headers, "announce") != raw_announce:
        branding_changes.append("Объявление для пользователей (%d симв.)" % len(announce))
    if announce_url and get_header(new_headers, "announce-url") != raw_announce_url:
        branding_changes.append("Кнопка «Подробнее» → %s" % announce_url)
    if get_header(new_headers, "profile-update-interval") != raw_interval:
        branding_changes.append("Интервал автообновления подписки: %s ч" % interval_to_set)
    final_info = {
        "name": name,
        "site": site,
        "support": support,
        "announce": announce,
        "announce_url": announce_url,
        "interval": interval_to_set,
        "logo": logo or page_brand.get("logoUrl"),
    }
else:
    final_info = {
        "name": None,
        "site": None,
        "support": None,
        "announce": None,
        "announce_url": None,
        "interval": None,
        "logo": None,
    }


# --- 5. Карточка «Fetu» и брендинг страницы подписки -------------------------
MANAGED_PLATFORMS = {"android", "androidTV", "windows"}


def page_has_fetu(cfg):
    # Проверяем только платформы, которыми управляет скрипт: карточку Fetu,
    # которую владелец сам добавил на iOS/macOS/Linux/ТВ, скрипт не трогает.
    platforms = cfg.get("platforms") if isinstance(cfg, dict) else None
    if not isinstance(platforms, dict):
        return False
    for platform, platform_cfg in platforms.items():
        if platform not in MANAGED_PLATFORMS or not isinstance(platform_cfg, dict):
            continue
        apps = platform_cfg.get("apps")
        if isinstance(apps, list) and any(isinstance(a, dict) and a.get("name") == APP_NAME for a in apps):
            return True
    return False


def uses_icon_key(node, key):
    """Есть ли в конфиге ссылка на иконку из svgLibrary (например, копия карточки Fetu)."""
    if isinstance(node, dict):
        if node.get("svgIconKey") == key:
            return True
        return any(uses_icon_key(v, key) for v in node.values())
    if isinstance(node, list):
        return any(uses_icon_key(v, key) for v in node)
    return False


page_patches = []
for page in page_configs:
    original_cfg = page.get("config")
    if not isinstance(original_cfg, dict):
        continue
    cfg = copy.deepcopy(original_cfg)
    card_changed = False
    branding_fields = []

    # 5.1 Карточка Fetu
    if not page_api_supported:
        pass
    else:
        platforms = cfg.get("platforms")
        if isinstance(platforms, dict):
            svg_lib = cfg.get("svgLibrary")
            svg_lib_existed = isinstance(svg_lib, dict)
            if not svg_lib_existed:
                svg_lib = {}
            if MODE == "apply":
                applied_somewhere = False
                for platform, platform_cfg in platforms.items():
                    if not isinstance(platform_cfg, dict):
                        continue
                    app = fetu_app(platform)
                    if app is None:
                        # Остальные платформы (iOS, macOS, Linux, ТВ) не трогаем:
                        # если владелец добавил Fetu туда сам — его правка сохраняется.
                        continue
                    apps = platform_cfg.get("apps")
                    if not isinstance(apps, list):
                        apps = []
                    apps_without_fetu = [
                        a for a in apps if not (isinstance(a, dict) and a.get("name") == APP_NAME)
                    ]
                    platform_cfg["apps"] = [app] + apps_without_fetu
                    applied_somewhere = True
                if applied_somewhere:
                    if svg_lib.get(APP_NAME) != FETU_SVG:
                        svg_lib[APP_NAME] = FETU_SVG
                    cfg["svgLibrary"] = svg_lib
            else:
                for platform, platform_cfg in platforms.items():
                    if not isinstance(platform_cfg, dict) or fetu_app(platform) is None:
                        continue
                    apps = platform_cfg.get("apps")
                    if not isinstance(apps, list):
                        continue
                    platform_cfg["apps"] = [
                        a for a in apps if not (isinstance(a, dict) and a.get("name") == APP_NAME)
                    ]
                if svg_lib_existed and APP_NAME in svg_lib and not uses_icon_key(cfg, APP_NAME):
                    # Иконку убираем, только если на неё больше нет ссылок в карточках
                    # (например, владелец скопировал карточку Fetu на другую платформу).
                    svg_lib.pop(APP_NAME, None)
            card_changed = json.dumps(cfg, ensure_ascii=False, sort_keys=True) != json.dumps(original_cfg, ensure_ascii=False, sort_keys=True)

    # 5.2 Брендинг самой страницы подписки (только если поля ещё стандартные)
    if branding_enabled and isinstance(cfg, dict):
        bs = cfg.get("brandingSettings")
        bs_touched = False
        if not isinstance(bs, dict):
            bs = {}
        if final_info["name"]:
            current = bs.get("title")
            if not isinstance(current, str) or current.strip().lower() in PAGE_TITLE_DEFAULTS:
                if current != final_info["name"]:
                    bs["title"] = final_info["name"]
                    branding_fields.append("заголовок страницы")
                    bs_touched = True
        if final_info["support"]:
            current = bs.get("supportUrl")
            if not isinstance(current, str) or current.strip().lower() in PAGE_SUPPORT_DEFAULTS:
                if current != final_info["support"]:
                    bs["supportUrl"] = final_info["support"]
                    branding_fields.append("ссылка поддержки")
                    bs_touched = True
        if final_info["logo"]:
            current = bs.get("logoUrl")
            if current != final_info["logo"]:
                bs["logoUrl"] = final_info["logo"]
                branding_fields.append("логотип")
                bs_touched = True
        if bs_touched:
            cfg["brandingSettings"] = bs
        if final_info["name"]:
            base_cfg = cfg.get("baseSettings")
            if isinstance(base_cfg, dict):
                current = base_cfg.get("metaTitle")
                if not isinstance(current, str) or current.strip().lower() in PAGE_META_DEFAULTS:
                    if current != final_info["name"]:
                        base_cfg["metaTitle"] = final_info["name"]
                        branding_fields.append("заголовок вкладки (metaTitle)")

    if json.dumps(cfg, ensure_ascii=False, sort_keys=True) != json.dumps(original_cfg, ensure_ascii=False, sort_keys=True):
        page_patches.append({
            "uuid": page.get("uuid"),
            "name": page.get("name"),
            "config": cfg,
            "card_changed": card_changed,
            "branding_fields": branding_fields,
        })


# --- 6. Резервная копия и сохранение -----------------------------------------
settings_changed = rules_changed or headers_changed
if not settings_changed and not page_patches:
    if MODE == "apply":
        out("Настройки Fetu уже на месте — менять нечего.")
        if NO_BRANDING:
            sys.exit(0)
        # Оформление не менялось — всё равно покажем памятку и проверим HTTPS.
    else:
        out("Настроек Fetu в панели не найдено — убирать нечего.")
        sys.exit(0)


def save_backup():
    stamp = time.strftime("%Y%m%d-%H%M%S")
    path = os.path.join(BACKUP_DIR, "fetu-remnawave-backup-%s.json" % stamp)
    payload = {
        "createdAt": time.strftime("%Y-%m-%dT%H:%M:%S%z"),
        "panelUrl": BASE,
        "customResponseHeaders": settings_resp.get("customResponseHeaders"),
        "responseRules": rules_cfg,
        "subscriptionPageConfigs": [
            {"uuid": p.get("uuid"), "name": p.get("name"), "config": p.get("config")} for p in page_configs
        ],
    }
    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as fh:
        json.dump(payload, fh, ensure_ascii=False, indent=1)
    return path


if DRY_RUN:
    out("")
    out("Пробный запуск (--dry-run): что скрипт сделал бы:")
    if rules_changed:
        out("  • %s правило ответа «Fetu» (%s JSON)" % ("добавил/обновил бы" if MODE == "apply" else "убрал бы", "sing-box" if response_type == "SINGBOX" else "Xray"))
    for change in branding_changes:
        out("  • " + change)
    for patch in page_patches:
        if patch["card_changed"]:
            out("  • %s карточку «Fetu» на странице подписки «%s»" % ("добавил бы" if MODE == "apply" else "убрал бы", patch["name"]))
        if patch["branding_fields"]:
            out("  • страница подписки «%s»: обновил бы %s" % (patch["name"], ", ".join(patch["branding_fields"])))
    if page_patches:
        out("  • перезапустил бы страницу подписки (если контейнер найден)")
    out("Ничего не сохранено. Уберите --dry-run, чтобы применить.")
    sys.exit(0)

backup_path = save_backup() if (MODE == "apply" and (settings_changed or page_patches)) else None
if backup_path:
    out("Резервная копия прежних настроек: %s" % backup_path)

any_saved = False
if settings_changed:
    settings_patch = {"uuid": settings_resp.get("uuid")}
    if rules_changed:
        settings_patch["responseRules"] = new_rules_cfg
    if headers_changed:
        settings_patch["customResponseHeaders"] = new_headers
    st, patched = api("PATCH", "/api/subscription-settings", settings_patch, token=token)
    if st == 400 and MODE == "apply" and rules_changed:
        # В ранних версиях Remnawave 3.x могло не быть поля subscriptionTemplate:
        # пробуем правило без него — работает общий шаблон Sing-box/Xray JSON.
        plain_rule = {k: v for k, v in new_rule.items() if k != "responseModifications"}
        retry_rules_cfg = dict(new_rules_cfg)
        retry_rules_cfg["rules"] = [plain_rule] + rules_without_fetu
        retry_patch = dict(settings_patch)
        retry_patch["responseRules"] = retry_rules_cfg
        st2, patched2 = api("PATCH", "/api/subscription-settings", retry_patch, token=token)
        if st2 == 200:
            st, patched = st2, patched2
            new_rule, new_rules_cfg, new_rules = plain_rule, retry_rules_cfg, retry_rules_cfg["rules"]
    if st != 200:
        fail("не удалось сохранить настройки подписки (%s %s)." % (st, err_text(patched)))
    any_saved = True
    if rules_changed:
        if MODE == "apply":
            out("✔ Правило ответа «Fetu» добавлено: приложение Fetu получает %s JSON." % ("sing-box" if response_type == "SINGBOX" else "Xray"))
        else:
            out("✔ Правило ответа «Fetu» убрано.")
    for change in branding_changes:
        out("✔ " + change)

for patch in page_patches:
    st, patched = api(
        "PATCH",
        "/api/subscription-page-configs",
        {"uuid": patch["uuid"], "config": patch["config"]},
        token=token,
    )
    if st != 200:
        if any_saved:
            print(
                "Внимание: часть изменений уже сохранена (резервная копия: %s). "
                "Запустите скрипт ещё раз или используйте --remove." % (backup_path or "в /root"),
                file=sys.stderr,
            )
        fail("не удалось сохранить страницу подписки «%s» (%s %s)." % (patch.get("name"), st, err_text(patched)))
    any_saved = True
    if patch["card_changed"]:
        if MODE == "apply":
            out("✔ Карточка «Fetu» добавлена на страницу подписки «%s»." % patch.get("name"))
        else:
            out("✔ Карточка «Fetu» убрана со страницы подписки «%s»." % patch.get("name"))
    if patch["branding_fields"]:
        out("✔ Страница подписки «%s»: обновлены %s." % (patch.get("name"), ", ".join(patch["branding_fields"])))

# --- 7. Проверяем, что панель действительно применила изменения ---------------
if rules_changed:
    st, check = api("GET", "/api/subscription-settings", token=token)
    names = []
    if st == 200 and isinstance(check, dict):
        rules_now = ((check.get("response") or {}).get("responseRules") or {}).get("rules") or []
        names = [r.get("name") for r in rules_now if isinstance(r, dict)]
    if MODE == "apply" and RULE_NAME not in names:
        fail("панель не сохранила правило «Fetu» (проверьте раздел «Подписка → Правила ответов»).")
    if MODE == "remove" and RULE_NAME in names:
        fail("правило «Fetu» не удалось убрать через API — уберите его в разделе «Подписка → Правила ответов».")

if headers_changed:
    st, check = api("GET", "/api/subscription-settings", token=token)
    saved_headers = ((check or {}).get("response") or {}).get("customResponseHeaders") if st == 200 and isinstance(check, dict) else None
    if not isinstance(saved_headers, dict):
        saved_headers = {}
    for key in ("profile-title", "profile-web-page-url", "support-url", "announce", "announce-url", "profile-update-interval"):
        wanted = get_header(new_headers, key)
        saved = get_header(saved_headers, key)
        if wanted is not None and decode_header_value(saved) != decode_header_value(wanted):
            fail("панель не сохранила заголовок %s (проверьте настройки подписки вручную)." % key)

for patch in page_patches:
    st, check = api("GET", "/api/subscription-page-configs/" + str(patch.get("uuid")), token=token)
    cfg_now = ((check or {}).get("response") or {}).get("config") if st == 200 and isinstance(check, dict) else None
    if not page_api_supported:
        continue
    has_now = page_has_fetu(cfg_now)
    if MODE == "apply" and patch["card_changed"] and not has_now:
        fail("панель не сохранила карточку «Fetu» в настройках страницы подписки «%s»." % patch.get("name"))
    if MODE == "remove" and has_now:
        fail("карточка «Fetu» осталась на странице подписки «%s» — уберите её вручную в разделе Subscription Page." % patch.get("name"))
    if isinstance(cfg_now, dict) and patch["branding_fields"]:
        bs_now = cfg_now.get("brandingSettings") if isinstance(cfg_now.get("brandingSettings"), dict) else {}
        base_now = cfg_now.get("baseSettings") if isinstance(cfg_now.get("baseSettings"), dict) else {}
        expected = []
        if "заголовок страницы" in patch["branding_fields"]:
            expected.append(("title", final_info["name"]))
        if "ссылка поддержки" in patch["branding_fields"]:
            expected.append(("supportUrl", final_info["support"]))
        if "логотип" in patch["branding_fields"]:
            expected.append(("logoUrl", final_info["logo"]))
        for field, value in expected:
            if bs_now.get(field) != value:
                fail("панель не сохранила оформление страницы подписки (%s)." % field)
        if "заголовок вкладки (metaTitle)" in patch["branding_fields"] and base_now.get("metaTitle") != final_info["name"]:
            fail("панель не сохранила заголовок вкладки страницы подписки (metaTitle).")

# --- 8. Перезапуск только страницы подписки (она читает конфиг при старте) ----
if page_patches:
    if SUBPAGE_CONTAINERS:
        out("Перезапускаю страницу подписки (%s)…" % ", ".join(SUBPAGE_CONTAINERS))
        restart_ts = time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(time.time() - 2))
        restarted = []
        for container in SUBPAGE_CONTAINERS:
            res = subprocess.run(["docker", "restart", container], capture_output=True, text=True)
            if res.returncode == 0:
                restarted.append(container)
            else:
                out("Не удалось перезапустить %s автоматически. Выполните вручную: docker restart %s" % (container, container))
        if restarted:
            deadline = time.time() + 45
            ready = set()
            while time.time() < deadline and len(ready) < len(restarted):
                time.sleep(1)
                for container in restarted:
                    if container in ready:
                        continue
                    insp = subprocess.run(
                        ["docker", "inspect", "-f", "{{.State.Running}}", container],
                        capture_output=True, text=True,
                    )
                    if insp.stdout.strip() != "true":
                        continue
                    logs = subprocess.run(
                        ["docker", "logs", "--since", restart_ts, "--tail", "80", container],
                        capture_output=True, text=True,
                    )
                    if "Subpage configs are loaded successfully" in (logs.stdout + logs.stderr):
                        ready.add(container)
            if len(ready) == len(restarted):
                out("✔ Страница подписки перезапущена.")
            else:
                time.sleep(2)
                out("Страница подписки перезапущена; подождите несколько секунд, пока она поднимется.")
    else:
        out("Контейнер страницы подписки не найден. Если вы её используете, перезапустите вручную (обычно: docker restart remnawave-subscription-page), чтобы изменения появились.")


# --- 9. Проверка HTTPS домена подписки и итоговая памятка ---------------------
def summarize_https():
    if MODE != "apply" or not SUB_PUBLIC_DOMAIN:
        return
    domain = SUB_PUBLIC_DOMAIN.strip()
    domain = re.sub(r"^[a-zA-Z]+://", "", domain).split("/")[0].split(":")[0]
    if not domain:
        return
    try:
        ctx = ssl.create_default_context()
        with socket.create_connection((domain, 443), timeout=5) as sock:
            with ctx.wrap_socket(sock, server_hostname=domain) as tls:
                cert = tls.getpeercert()
        not_after = cert.get("notAfter", "")
        date_text = not_after
        if not_after:
            try:
                parsed = datetime.datetime.strptime(not_after, "%b %d %H:%M:%S %Y %Z")
                date_text = parsed.strftime("%d.%m.%Y")
            except ValueError:
                pass
        out("✔ HTTPS подписки (%s): сертификат действителен до %s." % (domain, date_text))
    except Exception as exc:
        warn("не удалось проверить HTTPS на %s (%s). Fetu в релизе принимает только рабочий https." % (domain, exc))


summarize_https()

if MODE == "apply":
    out("")
    if NO_BRANDING:
        out("Оформление не менялось (--no-branding).")
    else:
        out("Что увидит пользователь в Fetu:")
        if final_info["name"]:
            out("  • Название: «%s»" % final_info["name"])
        else:
            warn("Название сервиса не заполнено — в Fetu будет стандартное «Remnawave». Задайте --name \"...\" или поменяйте в панели.")
        if final_info["site"]:
            out("  • Основная кнопка: «%s» → %s" % (describe_link(final_info["site"]), final_info["site"]))
        else:
            out("  • Основная кнопка: ссылка на страницу подписки (по умолчанию). Задайте --site \"https://…\" для сайта или бота.")
        if final_info["support"]:
            out("  • Поддержка: %s" % final_info["support"])
        else:
            warn("Ссылка поддержки пока стандартная (dummy.docs.rw) — задайте --support \"https://t.me/…\".")
        if final_info["announce"]:
            out("  • Объявление: %d симв.%s" % (len(final_info["announce"]), (" + кнопка «Подробнее» → " + final_info["announce_url"]) if final_info["announce_url"] else ""))
        else:
            out("  • Объявление: нет (можно добавить --announce \"…\").")
        if final_info["interval"]:
            out("  • Автообновление подписки: каждые %s ч" % final_info["interval"])
        if final_info["logo"] and final_info["logo"].lower() not in PAGE_LOGO_DEFAULTS:
            out("  • Логотип на странице подписки: %s" % final_info["logo"])
        else:
            warn("Логотип на странице подписки пока стандартный (docs.rw) — задайте --logo \"https://…/logo.svg\" или поменяйте в конструкторе Subscription Page.")
    out("")
    out("Проверить: откройте вашу ссылку подписки в браузере — карточка Fetu должна быть первой;")
    out("в приложении Fetu подставьте ту же ссылку — серверы появятся в списке.")
    out("Откатить правило/карточку: тот же скрипт с ключом --remove (оформление не сбрасывается).")
else:
    out("")
    out("Готово: правило и карточка Fetu убраны из панели. Оформление (название, ссылки,")
    out("объявление) осталось как было — его можно поправить в настройках панели.")
    out("Приложение Fetu продолжает работать с вашей подпиской в стандартных форматах Remnawave.")
PYEOF
