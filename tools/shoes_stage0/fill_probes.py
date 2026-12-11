#!/usr/bin/env python3
"""Этап 0: подставить реальные значения узлов в копии проб (probes/*.yaml -> filled/*.yaml).

В пробах лежат ВАЛИДНЫЕ по формату фиктивные значения (чтобы `shoes check` проверял схему).
Этот скрипт заменяет их целиком на реальные из nodes.json — ЛОКАЛЬНОГО файла с ключами,
который не коммитится (.gitignore). Оригинальные пробы не изменяются.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
NODES = HERE / "nodes.json"
FILLED = HERE / "filled"

# Фиктивные значения из probes/*.yaml -> реальное поле nodes.json.
# Порядок не важен: все заглушки уникальны и не вложены друг в друга,
# кроме anytls.invalid (SNI) внутри anytls.invalid:443 (адрес) — обрабатывается ниже.
DUMMY = {
    "reality.invalid:443": ("reality", "address"),
    "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA": ("reality", "public_key"),
    "0123456789abcdef": ("reality", "short_id"),
    "www.example.com": ("reality", "sni"),
    "11111111-1111-4111-8111-111111111111": ("reality", "uuid"),
    "hy2.invalid:443": ("hysteria2", "address"),
    "HY2_PASSWORD": ("hysteria2", "password"),
    "HY2_OBFS_PASSWORD": ("hysteria2", "obfs_password"),
    "443,20000-30000": ("hysteria2", "hopping_ports"),
    "tuic.invalid:443": ("tuic", "address"),
    "22222222-2222-4222-8222-222222222222": ("tuic", "uuid"),
    "TUIC_PASSWORD": ("tuic", "password"),
    "anytls.invalid:443": ("anytls", "address"),
    "ANYTLS_PASSWORD": ("anytls", "password"),
    "xhttp.invalid:8443": ("xhttp", "address"),
    "33333333-3333-4333-8333-333333333333": ("xhttp", "uuid"),
    "/XHTTP_PATH": ("xhttp", "path"),
    "ss.invalid:8388": ("ss2022", "address"),
    "EREREREREREREREREREREQ==:MzMzMzMzMzMzMzMzMzMzMw==": ("ss2022", "password"),
    "../fixtures/singbox-v2.srs": (None, "srs_path"),
}
# Отдельно: SNI AnyTLS/XHTTP по умолчанию = хост из адреса.
DUMMY_SNI = {"anytls.invalid": "anytls", "xhttp.invalid": "xhttp"}


def load_nodes() -> dict:
    if not NODES.is_file():
        sys.exit(f"{NODES} не найден. Скопируйте образец из README.md и заполните.")
    # utf-8-sig: файл мог быть сохранён в Блокноте с BOM.
    return json.loads(NODES.read_text(encoding="utf-8-sig"))


def build_map(n: dict) -> dict[str, str]:
    m: dict[str, str] = {}
    for dummy, (section, field) in DUMMY.items():
        val = n.get(field, "") if section is None else n.get(section, {}).get(field, "")
        if val:
            m[dummy] = str(val)
    for dummy, section in DUMMY_SNI.items():
        cfg = n.get(section, {})
        sni = cfg.get("sni") or str(cfg.get("address", "")).rsplit(":", 1)[0]
        if sni:
            m[dummy] = sni
    return m


def _indent(s: str) -> int:
    return len(s) - len(s.lstrip(" "))


def _drop_block(lines: list[str], idx: int, indent: int) -> None:
    """Удалить строку idx и все строки вложенного блока (с отступом > indent)."""
    del lines[idx]
    while idx < len(lines):
        line = lines[idx]
        if not line.strip() or line.startswith("#"):
            del lines[idx]
            continue
        if _indent(line) > indent:
            del lines[idx]
        else:
            break


def fill(text: str, mapping: dict[str, str]) -> tuple[str, list[str]]:
    """Вернуть (текст, список незаполненных заглушек). Сначала служебные директивы, потом значения."""
    missing: set[str] = set()
    lines = text.split("\n")
    # 1. "# fetu: drop-block <DUMMY>": если DUMMY не заполнен — удалить блок на следующей строке.
    i = 0
    while i < len(lines):
        dm = re.match(r"\s*#\s*fetu:\s*drop-block\s+(\S+)\s*$", lines[i])
        if not dm:
            i += 1
            continue
        del lines[i]
        if dm.group(1) not in mapping and i < len(lines):
            _drop_block(lines, i, _indent(lines[i]))
            missing.add(dm.group(1))
    # 2. Подстановка: сначала более длинные заглушки (anytls.invalid:443 раньше anytls.invalid).
    out = "\n".join(lines)
    for key in sorted(mapping, key=len, reverse=True):
        out = out.replace(key, mapping[key])
    # 3. Что осталось незаполненным (кроме srs-фикстуры — она валидна сама по себе).
    for dummy in DUMMY:
        if dummy in out and dummy != "../fixtures/singbox-v2.srs":
            missing.add(dummy)
    return out, sorted(missing)


def main() -> int:
    mapping = build_map(load_nodes())
    FILLED.mkdir(exist_ok=True)
    rc = 0
    for src in sorted((HERE / "probes").glob("*.yaml")):
        text, missing = fill(src.read_text(encoding="utf-8"), mapping)
        dst = FILLED / src.name
        dst.write_text(text, encoding="utf-8")
        dst.chmod(dst.stat().st_mode & ~0o077)  # ключи — только владелец
        if missing:
            rc = 1
            print(f"  WARN  {src.name}: не заполнено {', '.join(missing)}")
        else:
            print(f"  OK    {src.name}")
    return rc


if __name__ == "__main__":
    raise SystemExit(main())
