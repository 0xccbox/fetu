#!/usr/bin/env python3
"""Проверяет ABI (ELF/выравнивание) и Java API libbox AAR.

Скрипт сверяет закреплённый `libbox.aar` со снимком публичного API классов
`io.nekohasekai.libbox.*`, которые импортирует Android-мост Fetu. Снимок
позволяет заметить ломающее изменение API/ABI при обновлении ядра
`Leadaxe/sing-box-lx` ещё до сборки APK.

Использование:
    python3 tools/check_libbox_api.py <libbox.aar> \\
        [--snapshot tools/libbox_api_snapshot.json]
    python3 tools/check_libbox_api.py <libbox.aar> --update-snapshot
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path
from typing import BinaryIO

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SNAPSHOT = REPO_ROOT / "tools" / "libbox_api_snapshot.json"
DEFAULT_SOURCES = REPO_ROOT / "android" / "app" / "src" / "main" / "kotlin"
VERSION_FILE = REPO_ROOT / "android" / "libbox.version"

IMPORT_PATTERN = re.compile(
    r"^\s*import\s+io\.nekohasekai\.libbox\.([A-Za-z0-9_.]+)",
    re.MULTILINE,
)
CLASS_HEADER_PATTERN = re.compile(r"\b(class|interface|enum|record)\s+([^\s<{]+)")

REQUIRED_ABIS: dict[str, dict[str, int]] = {
    "arm64-v8a": {"elf_class": 2, "machine": 183, "min_page_size": 16 * 1024},
    "armeabi-v7a": {"elf_class": 1, "machine": 40, "min_page_size": 4 * 1024},
    "x86_64": {"elf_class": 2, "machine": 62, "min_page_size": 16 * 1024},
    "x86": {"elf_class": 1, "machine": 3, "min_page_size": 4 * 1024},
}


class VerificationError(Exception):
    """Ошибка проверки AAR/API с понятным пользователю текстом."""


def _sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _read_elf_spec(
    stream: BinaryIO,
    size: int,
    abi: str,
    spec: dict[str, int],
) -> None:
    elf_class = spec["elf_class"]
    header_size = 64 if elf_class == 2 else 52
    phdr_size = 56 if elf_class == 2 else 32
    ident = stream.read(16)
    if len(ident) != 16 or ident[:4] != b"\x7fELF" or ident[4] != elf_class:
        raise VerificationError(
            f"Invalid libbox AAR ({abi}): expected a little-endian "
            f"ELF{64 if elf_class == 2 else 32} library"
        )
    if ident[5] != 1:
        raise VerificationError(
            f"Invalid libbox AAR ({abi}): expected little-endian ELF"
        )
    rest = stream.read(header_size - 16)
    if len(rest) != header_size - 16:
        raise VerificationError(
            f"Invalid libbox AAR ({abi}): truncated ELF header"
        )
    if elf_class == 2:
        (
            e_type,
            e_machine,
            _e_version,
            _e_entry,
            e_phoff,
            _e_shoff,
            _e_flags,
            _e_ehsize,
            e_phentsize,
            e_phnum,
            _e_shentsize,
            _e_shnum,
            _e_shstrndx,
        ) = struct.unpack("<HHIQQQIHHHHHH", rest)
    else:
        (
            e_type,
            e_machine,
            _e_version,
            _e_entry,
            e_phoff,
            _e_shoff,
            _e_flags,
            _e_ehsize,
            e_phentsize,
            e_phnum,
            _e_shentsize,
            _e_shnum,
            _e_shstrndx,
        ) = struct.unpack("<HHIIIIIHHHHHH", rest)
    if e_type != 3:
        raise VerificationError(
            f"Invalid libbox AAR ({abi}): expected an ELF shared object"
        )
    if e_machine != spec["machine"]:
        raise VerificationError(
            f"Invalid libbox AAR ({abi}): unexpected ELF architecture "
            f"{e_machine} (expected {spec['machine']})"
        )
    if (
        e_phentsize != phdr_size
        or e_phnum == 0
        or e_phnum == 0xFFFF
        or e_phoff < header_size
        or e_phoff > size
        or e_phnum > 1024
        or e_phoff + phdr_size * e_phnum > size
        or e_phoff + phdr_size * e_phnum > 4 * 1024 * 1024
    ):
        raise VerificationError(
            f"Invalid libbox AAR ({abi}): invalid ELF program header table"
        )
    stream.seek(e_phoff)
    table = stream.read(phdr_size * e_phnum)
    if len(table) != phdr_size * e_phnum:
        raise VerificationError(
            f"Invalid libbox AAR ({abi}): truncated ELF program header table"
        )
    min_page_size = spec["min_page_size"]
    has_load = False
    for index in range(e_phnum):
        chunk = table[index * phdr_size : (index + 1) * phdr_size]
        if elf_class == 2:
            p_type, _p_flags, p_offset, p_vaddr, *_ = struct.unpack(
                "<IIQQQQQQ", chunk
            )
        else:
            p_type, p_offset, p_vaddr, *_ = struct.unpack("<IIIIIIII", chunk)
        if p_type != 1:
            continue
        has_load = True
        p_align = struct.unpack_from(
            "<Q" if elf_class == 2 else "<I",
            chunk,
            48 if elf_class == 2 else 28,
        )[0]
        if (
            p_align < min_page_size
            or p_align & (p_align - 1) != 0
            or p_offset & (p_align - 1) != p_vaddr & (p_align - 1)
        ):
            raise VerificationError(
                f"Invalid libbox AAR ({abi}): an ELF LOAD segment fails "
                f"{min_page_size // 1024} KB alignment"
            )
    if not has_load:
        raise VerificationError(
            f"Invalid libbox AAR ({abi}): ELF has no LOAD segments"
        )


def verify_aar_abi(aar_path: Path, required_abis: dict[str, dict[str, int]]) -> None:
    try:
        with zipfile.ZipFile(aar_path) as archive:
            names = set(archive.namelist())
            for abi, spec in required_abis.items():
                entry = f"jni/{abi}/libbox.so"
                if entry not in names:
                    raise VerificationError(
                        f"Invalid libbox AAR ({abi}): missing {entry}"
                    )
                info = archive.getinfo(entry)
                if info.is_dir() or info.file_size <= 0:
                    raise VerificationError(
                        f"Invalid libbox AAR ({abi}): invalid {entry}"
                    )
                with archive.open(info) as stream:
                    _read_elf_spec(stream, info.file_size, abi, spec)
    except (OSError, zipfile.BadZipFile) as error:
        raise VerificationError(
            f"Не удалось прочитать libbox AAR {aar_path}: {error}"
        ) from error


def discover_imports(sources_dir: Path) -> list[str]:
    if not sources_dir.is_dir():
        raise VerificationError(f"Каталог Kotlin-исходников не найден: {sources_dir}")
    names: set[str] = set()
    for path in sorted(sources_dir.rglob("*.kt")):
        text = path.read_text(encoding="utf-8")
        for match in IMPORT_PATTERN.finditer(text):
            names.add(match.group(1))
    if not names:
        raise VerificationError(
            f"В {sources_dir} не найдено импортов io.nekohasekai.libbox.*"
        )
    return sorted(names)


def _jar_class_names(jar_bytes: bytes) -> set[str]:
    classes: set[str] = set()
    with zipfile.ZipFile(io.BytesIO(jar_bytes)) as jar:
        for name in jar.namelist():
            if not name.startswith("io/nekohasekai/libbox/") or not name.endswith(
                ".class"
            ):
                continue
            classes.add(name[: -len(".class")].replace("/", "."))
    return classes


def _resolve_imports(imports: list[str], jar_classes: set[str]) -> list[str]:
    resolved: list[str] = []
    for suffix in imports:
        direct = f"io.nekohasekai.libbox.{suffix}"
        if direct in jar_classes:
            resolved.append(direct)
            continue
        # Вложенный класс: Kotlin пишет Outer.Inner, в class-файле Outer$Inner.
        nested = direct
        while "." in nested[len("io.nekohasekai.libbox.") :]:
            head, tail = nested.rsplit(".", 1)
            nested = f"{head}${tail}"
            if nested in jar_classes:
                resolved.append(nested)
                break
        else:
            raise VerificationError(
                f"Импортированный класс отсутствует в libbox: {direct}"
            )
    return sorted(set(resolved))


def _parse_javap_output(output: str) -> dict[str, list[str]]:
    classes: dict[str, list[str]] = {}
    current: str | None = None
    pending: str | None = None

    def flush() -> None:
        nonlocal pending
        if current is not None and pending is not None:
            classes[current].append(pending)
        pending = None

    for raw_line in output.splitlines():
        line = raw_line.rstrip()
        if not line:
            continue
        if line.startswith("Compiled from "):
            flush()
            current = None
            continue
        if current is None:
            if line.endswith("{") and CLASS_HEADER_PATTERN.search(line):
                header = " ".join(line[:-1].split())
                match = CLASS_HEADER_PATTERN.search(header)
                if match is None:
                    continue
                current = match.group(2)
                classes[current] = [header]
            continue
        if line.strip() == "}":
            flush()
            current = None
            continue
        stripped = line.strip()
        if stripped.startswith("descriptor:"):
            if pending is not None:
                descriptor = stripped.split("descriptor:", 1)[1].strip()
                classes[current].append(f"{pending} | {descriptor}")
                pending = None
            continue
        if line.startswith("  ") and not line.startswith("    "):
            flush()
            pending = " ".join(stripped.split())
            continue
        flush()
    flush()
    return {name: sorted(members) for name, members in classes.items()}


def inspect_java_api(classes_jar: Path, class_names: list[str]) -> dict[str, list[str]]:
    javap = shutil.which("javap")
    if javap is None:
        raise VerificationError(
            "Не найден javap (нужен JDK). Установите JDK для проверки API libbox."
        )
    try:
        result = subprocess.run(
            [javap, "-classpath", str(classes_jar), "-public", "-s", *class_names],
            capture_output=True,
            text=True,
            check=False,
        )
    except OSError as error:
        raise VerificationError(f"Не удалось запустить javap: {error}") from error
    if result.returncode != 0:
        raise VerificationError(
            "javap завершился с ошибкой:\n" + (result.stderr or result.stdout).strip()
        )
    parsed = _parse_javap_output(result.stdout)
    missing = [name for name in class_names if name not in parsed]
    if missing:
        raise VerificationError(
            "javap не вернул классы libbox: " + ", ".join(missing)
        )
    return {name: parsed[name] for name in sorted(parsed)}


def build_snapshot(
    aar_path: Path,
    imports: list[str],
    required_abis: dict[str, dict[str, int]],
) -> dict[str, object]:
    with zipfile.ZipFile(aar_path) as archive:
        if "classes.jar" not in archive.namelist():
            raise VerificationError("В libbox AAR отсутствует classes.jar")
        jar_bytes = archive.read("classes.jar")
        jar_classes = _jar_class_names(jar_bytes)
        resolved = _resolve_imports(imports, jar_classes)
        missing = [name for name in resolved if name not in jar_classes]
        if missing:
            raise VerificationError(
                "Классы отсутствуют в classes.jar: " + ", ".join(missing)
            )
        with tempfile.TemporaryDirectory(prefix="fetu-libbox-api-") as tmp:
            classes_jar = Path(tmp) / "classes.jar"
            classes_jar.write_bytes(jar_bytes)
            classes = inspect_java_api(classes_jar, resolved)
    version = "unknown"
    if VERSION_FILE.is_file():
        version = VERSION_FILE.read_text(encoding="utf-8").strip()
        if version.startswith("v"):
            version = version[1:]
    return {
        "core_version": version,
        "aar_sha256": _sha256(aar_path),
        "required_abis": required_abis,
        "classes": classes,
    }


def verify_snapshot(
    aar_path: Path,
    snapshot: dict[str, object],
    imports: list[str],
    required_abis: dict[str, dict[str, int]],
) -> None:
    snapshot_hash = snapshot.get("aar_sha256")
    actual_hash = _sha256(aar_path)
    if isinstance(snapshot_hash, str) and snapshot_hash != actual_hash:
        raise VerificationError(
            "SHA-256 libbox AAR не совпадает со снимком API: "
            f"ожидался {snapshot_hash}, получен {actual_hash}"
        )
    if VERSION_FILE.is_file():
        expected_version = VERSION_FILE.read_text(encoding="utf-8").strip().lstrip("v")
        if snapshot.get("core_version") != expected_version:
            raise VerificationError(
                "Версия libbox в снимке API не совпадает с android/libbox.version: "
                f"{snapshot.get('core_version')} != {expected_version}"
            )
    raw_classes = snapshot.get("classes")
    if not isinstance(raw_classes, dict) or not raw_classes:
        raise VerificationError("Снимок API libbox не содержит классов")
    snapshot_classes = {str(name): value for name, value in raw_classes.items()}
    if any(not isinstance(members, list) for members in snapshot_classes.values()):
        raise VerificationError("Повреждён снимок API libbox: members не список")
    with zipfile.ZipFile(aar_path) as archive:
        if "classes.jar" not in archive.namelist():
            raise VerificationError("В libbox AAR отсутствует classes.jar")
        jar_classes = _jar_class_names(archive.read("classes.jar"))
        resolved_imports = _resolve_imports(imports, jar_classes)
    expected_classes = sorted(snapshot_classes)
    if resolved_imports != expected_classes:
        missing = sorted(set(resolved_imports) - set(expected_classes))
        stale = sorted(set(expected_classes) - set(resolved_imports))
        details = []
        if missing:
            details.append("не покрыты снимком: " + ", ".join(missing))
        if stale:
            details.append("лишние в снимке: " + ", ".join(stale))
        raise VerificationError(
            "Набор импортируемых классов libbox разошёлся со снимком API ("
            + "; ".join(details)
            + "). Запустите tools/check_libbox_api.py <libbox.aar> --update-snapshot"
        )
    with tempfile.TemporaryDirectory(prefix="fetu-libbox-api-") as tmp:
        classes_jar = Path(tmp) / "classes.jar"
        with zipfile.ZipFile(aar_path) as archive:
            if "classes.jar" not in archive.namelist():
                raise VerificationError("В libbox AAR отсутствует classes.jar")
            classes_jar.write_bytes(archive.read("classes.jar"))
        actual = inspect_java_api(classes_jar, expected_classes)
    mismatches: list[str] = []
    for name in expected_classes:
        expected_members = [str(item) for item in snapshot_classes[name]]
        actual_members = actual.get(name, [])
        if actual_members == expected_members:
            continue
        missing_members = sorted(set(expected_members) - set(actual_members))
        added_members = sorted(set(actual_members) - set(expected_members))
        details = []
        if missing_members:
            details.append("пропали:\n      " + "\n      ".join(missing_members))
        if added_members:
            details.append("добавлены:\n      " + "\n      ".join(added_members))
        if not details:
            details.append("изменился порядок/состав API")
        mismatches.append(f"  {name}:\n    " + "\n    ".join(details))
    if mismatches:
        raise VerificationError(
            "Java API libbox не совпадает со снимком:\n" + "\n".join(mismatches)
        )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("aar", type=Path, help="путь к libbox.aar")
    parser.add_argument(
        "--snapshot",
        type=Path,
        default=DEFAULT_SNAPSHOT,
        help="путь к JSON-снимку API (по умолчанию tools/libbox_api_snapshot.json)",
    )
    parser.add_argument(
        "--sources",
        type=Path,
        default=DEFAULT_SOURCES,
        help="каталог Kotlin-исходников для поиска импортов libbox",
    )
    parser.add_argument(
        "--update-snapshot",
        action="store_true",
        help="перезаписать снимок API из переданного AAR",
    )
    args = parser.parse_args()
    aar_path = args.aar.resolve()
    if not aar_path.is_file():
        print(f"libbox AAR не найден: {aar_path}", file=sys.stderr)
        return 2
    try:
        imports = discover_imports(args.sources)
        if args.update_snapshot:
            snapshot = build_snapshot(aar_path, imports, REQUIRED_ABIS)
            verify_aar_abi(aar_path, REQUIRED_ABIS)
            args.snapshot.write_text(
                json.dumps(snapshot, ensure_ascii=False, indent=2, sort_keys=True)
                + "\n",
                encoding="utf-8",
            )
            print(
                f"Снимок API libbox обновлён: {args.snapshot} "
                f"({len(snapshot['classes'])} классов)"
            )
            return 0
        if not args.snapshot.is_file():
            raise VerificationError(f"Снимок API не найден: {args.snapshot}")
        snapshot = json.loads(args.snapshot.read_text(encoding="utf-8"))
        if not isinstance(snapshot, dict):
            raise VerificationError("Снимок API libbox должен быть JSON-объектом")
        raw_abis = snapshot.get("required_abis")
        required_abis = REQUIRED_ABIS
        if isinstance(raw_abis, dict) and raw_abis:
            required_abis = {
                str(abi): {
                    "elf_class": int(spec["elf_class"]),
                    "machine": int(spec["machine"]),
                    "min_page_size": int(spec["min_page_size"]),
                }
                for abi, spec in raw_abis.items()
                if isinstance(spec, dict)
            }
        verify_aar_abi(aar_path, required_abis)
        verify_snapshot(aar_path, snapshot, imports, required_abis)
    except VerificationError as error:
        print(f"Ошибка проверки libbox: {error}", file=sys.stderr)
        return 1
    except json.JSONDecodeError as error:
        print(f"Ошибка чтения снимка API libbox: {error}", file=sys.stderr)
        return 1
    except zipfile.BadZipFile as error:
        print(f"Повреждённый libbox AAR: {error}", file=sys.stderr)
        return 2
    print(
        f"ABI libbox ({', '.join(sorted(required_abis))}) и API "
        f"{len(snapshot['classes'])} классов проверены: {aar_path.name}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
