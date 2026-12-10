#!/usr/bin/env bash
# Собирает libshoes.so (ядро shoes, Android arm64) через cargo-ndk и кладёт
# артефакт в android/app/libs/shoes/arm64-v8a/. Запускать на Linux/WSL/macOS или
# Windows (Git Bash) с Rust (stable), cargo-ndk и Android NDK (ANDROID_NDK_HOME,
# ANDROID_HOME/ANDROID_SDK_ROOT или стандартный путь SDK в профиле).
#
#   tools/build_shoes_android.sh            # arm64 (release), проверка 16 KB
#   tools/build_shoes_android.sh --x86_64   # дополнительно x86_64 (эмулятор)
#
# Версия shoes закреплена тегом и коммитом; поверх применяются патчи Fetu из
# tools/shoes_patches (проверка конфига до перезапуска ядра). Библиотеки в .gitignore.
set -euo pipefail

SHOES_TAG="v0.3.8"
SHOES_COMMIT="7680938b96a245a21d9e481ad009205b956e4436"

fail() { echo "Ошибка: $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || fail "нужен $1"; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_ROOT/android/app/libs/shoes"
BUILD_X86_64=0
case "${1:-}" in
  "") ;;
  --x86_64) BUILD_X86_64=1 ;;
  *) fail "использование: $0 [--x86_64]" ;;
esac
[[ $# -le 1 ]] || fail "использование: $0 [--x86_64]"
# WORK_DIR задаёт родительский каталог. Удаляем только новый каталог этого запуска.
WORK_DIR="$(mktemp -d "${WORK_DIR:-${TMPDIR:-/tmp}}/fetu-shoes.XXXXXXXX")"
WORK_DIR="$(cd "$WORK_DIR" && pwd)"
trap 'rm -rf -- "$WORK_DIR"' EXIT

need cargo; need git
CARGO_NDK="$(command -v cargo-ndk || true)"
[[ -n "$CARGO_NDK" ]] || fail "нужен cargo-ndk: cargo install cargo-ndk"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-${LOCALAPPDATA:+$LOCALAPPDATA/Android/Sdk}}}"
NDK="${ANDROID_NDK_HOME:-${SDK:+$SDK/ndk/$(ls "$SDK/ndk" 2>/dev/null | sort -V | tail -1)}}"
[[ -d "$NDK" ]] || fail "NDK не найден: задайте ANDROID_NDK_HOME"
export ANDROID_NDK_HOME="$NDK"
case "$(uname -s)" in
  Darwin) HOST_PREBUILT="darwin-x86_64" ;;
  MINGW* | MSYS* | CYGWIN*) HOST_PREBUILT="windows-x86_64" ;;
  *) HOST_PREBUILT="linux-x86_64" ;;
esac
READELF="$NDK/toolchains/llvm/prebuilt/$HOST_PREBUILT/bin/llvm-readelf"
[[ -x "$READELF" ]] || READELF="$READELF.exe"
[[ -x "$READELF" ]] || fail "llvm-readelf не найден в NDK ($NDK)"

# 1. Исходники ровно pinned-коммита (полный clone: --filter=blob:none не нужен,
#    исходники shoes весят немного, а shallow-fetch тега надёжнее).
#    core.autocrlf=false: патчи Fetu в LF, перевод строк сломал бы их применение.
git clone -q -c core.autocrlf=false --branch "$SHOES_TAG" --depth 1 "https://github.com/cfal/shoes" "$WORK_DIR/shoes"
ACTUAL="$(git -C "$WORK_DIR/shoes" rev-parse HEAD)"
[[ "$ACTUAL" == "$SHOES_COMMIT" ]] || fail "commit mismatch: ожидался $SHOES_COMMIT, получен $ACTUAL"

# 1b. Патчи Fetu поверх pinned-коммита. Отказ применения = остановка сборки:
#     молча собрать непропатченное ядро значит потерять проверку конфига.
PATCH_DIR="$REPO_ROOT/tools/shoes_patches"
for patch in "$PATCH_DIR"/*.patch; do
  [[ -e "$patch" ]] || continue
  git -C "$WORK_DIR/shoes" apply --check "$patch" || fail "патч не применяется: $(basename "$patch")"
  git -C "$WORK_DIR/shoes" apply "$patch" || fail "патч не применён: $(basename "$patch")"
  echo "  патч: $(basename "$patch") ✓"
done

# 2. Сборка cdylib. JNI-модуль включается на Android автоматически
#    (cfg(target_os = "android") в src/ffi/mod.rs), feature `ffi` не нужна.
#    Выравнивание LOAD-сегментов — 16 KB (Google Play для arm64).
PROFILE_DIR="$WORK_DIR/shoes/.cargo"
mkdir -p "$PROFILE_DIR"
cat > "$PROFILE_DIR/config.toml" <<'EOF'
[target.aarch64-linux-android]
rustflags = ["-C", "link-arg=-Wl,-z,max-page-size=16384", "-C", "link-arg=-Wl,-z,common-page-size=16384"]
[target.x86_64-linux-android]
rustflags = ["-C", "link-arg=-Wl,-z,max-page-size=16384", "-C", "link-arg=-Wl,-z,common-page-size=16384"]
EOF

TARGET_ARGS=(-t arm64-v8a)
[[ "$BUILD_X86_64" == "1" ]] && TARGET_ARGS+=(-t x86_64)
cd "$WORK_DIR/shoes"
# rust-version = 1.99.1 → нужен свежий stable toolchain. -P 24 = minSdk (в
# cargo-ndk 4.x platform — заглавная -P; строчная -p теперь «package»).
cargo ndk "${TARGET_ARGS[@]}" -P 24 -o "$WORK_DIR/out" build --release --locked --lib

# 3. Проверка ELF и выравнивания LOAD-сегментов (Google Play: 16 KB для arm64).
check_elf() {
  local so="$1" abi="$2" machine="AArch64"
  [[ "$abi" == "x86_64" ]] && machine="Advanced Micro Devices X86-64"
  local report
  report="$("$READELF" -h -lW "$so")"
  grep -qE '^\s*Class:\s*ELF64\s*$' <<<"$report" || fail "$abi: не ELF64"
  grep -qE '^\s*Type:\s*DYN\b' <<<"$report" || fail "$abi: не shared object"
  grep -qE "^\s*Machine:\s*$machine\s*$" <<<"$report" || fail "$abi: не $machine"
  local loads
  loads="$(grep -E '^\s*LOAD\s' <<<"$report" || true)"
  [[ -n "$loads" ]] || fail "$abi: нет LOAD-сегментов"
  while read -r line; do
    [[ -z "$line" ]] && continue
    off="$(awk '{print $2}' <<<"$line")"; addr="$(awk '{print $3}' <<<"$line")"; align="$(awk '{print $NF}' <<<"$line")"
    off=$((off)); addr=$((addr)); align=$((align))
    (( align >= 16384 && (align & (align-1)) == 0 && (off & 16383) == (addr & 16383) )) \
      || fail "$abi: LOAD-сегмент не выровнен на 16 KB ($line)"
  done <<<"$loads"
  echo "  $abi: ELF64/$machine, все LOAD-сегменты выровнены на 16 KB ✓"
}

# 4. strip + publish (cargo-ndk кладёт результат в <out>/<abi>/libshoes.so).
ABIS=(arm64-v8a)
[[ "$BUILD_X86_64" == "1" ]] && ABIS+=(x86_64)
STRIP="${READELF%/*}/llvm-strip"
[[ -x "$STRIP" ]] || STRIP="$STRIP.exe"
for abi in "${ABIS[@]}"; do
  so="$WORK_DIR/out/$abi/libshoes.so"
  [[ -f "$so" ]] || fail "$abi: cargo-ndk не создал libshoes.so"
  "$STRIP" --strip-unneeded "$so"
  check_elf "$so" "$abi"
  # Без JNI-символа патча приложение молча отклоняет любую смену узла.
  syms="$("$READELF" --dyn-syms -W "$so")"
  grep -q "Java_com_shoesproxy_ShoesNative_validateConfig" <<<"$syms" \
    || fail "$abi: нет JNI validateConfig — патч не применён"
  echo "  $abi: JNI validateConfig экспортирован ✓"
done
for abi in "${ABIS[@]}"; do
  mkdir -p "$OUT_DIR/$abi"
  cp "$WORK_DIR/out/$abi/libshoes.so" "$OUT_DIR/$abi/libshoes.so"
  echo "  $abi/libshoes.so: $(du -h "$OUT_DIR/$abi/libshoes.so" | cut -f1)"
done
echo "Готово: $OUT_DIR. Библиотека сразу входит в стандартную сборку Android — флаг не нужен."
