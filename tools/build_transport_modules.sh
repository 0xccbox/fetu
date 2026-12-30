#!/usr/bin/env bash
# Собирает внешние транспортные модули Fetu (OlcRTC и StormDNS) из
# закреплённых коммитов upstream-репозиториев.
#
# Примеры:
#   tools/build_transport_modules.sh --os linux --arch amd64 --out build/linux-modules
#   tools/build_transport_modules.sh --os windows --arch amd64 --out build/windows-modules
#   tools/build_transport_modules.sh --os darwin --arch arm64 --out build/macos-modules
#   tools/build_transport_modules.sh --os android --arch arm64 --out build/android-modules/arm64-v8a
#
# Источники можно заранее подготовить через OLCRTC_SRC / STORMDNS_SRC
# (ожидается checkout ровно на закреплённом коммите; для локальной отладки
# можно выставить FETU_MODULES_ALLOW_UNPINNED=1).
set -euo pipefail

OLCRTC_REPO="${FETU_OLCRTC_REPO:-https://github.com/ghostlane-project/olcrtc.git}"
OLCRTC_COMMIT="a2131d942ac23a0acc0a24b367473b1a626d2be2"
STORMDNS_REPO="${FETU_STORMDNS_REPO:-https://github.com/nullroute1970/StormDNS.git}"
STORMDNS_COMMIT="a9a8e92a51f08c3030d7a1656cafd3bf07c9903b"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

OS=""
ARCH=""
OUT=""
CACHE_DIR="${FETU_MODULE_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/fetu-transport-modules}"
ANDROID_NDK="${ANDROID_NDK_ROOT:-${ANDROID_NDK_HOME:-}}"

usage() {
  echo "usage: $0 --os linux|windows|darwin|android --arch amd64|arm64|arm [--out DIR] [--cache DIR] [--android-ndk DIR]" >&2
}

while [ $# -gt 0 ]; do
  case "$1" in
    --os) OS="$2"; shift 2 ;;
    --arch) ARCH="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --cache) CACHE_DIR="$2"; shift 2 ;;
    --android-ndk) ANDROID_NDK="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown arg: $1" >&2; usage; exit 2 ;;
  esac
done

case "$OS" in
  linux|windows|darwin|android) ;;
  *) echo "unsupported --os: ${OS:-<empty>}" >&2; usage; exit 2 ;;
esac
case "$ARCH" in
  amd64|arm64|arm) ;;
  *) echo "unsupported --arch: ${ARCH:-<empty>}" >&2; usage; exit 2 ;;
esac
if [ "$OS" != "android" ] && [ "$ARCH" = "arm" ]; then
  echo "--arch arm is only supported for --os android" >&2
  exit 2
fi

command -v go >/dev/null 2>&1 || { echo "go is required to build transport modules" >&2; exit 1; }
command -v git >/dev/null 2>&1 || { echo "git is required to fetch transport modules" >&2; exit 1; }

if [ -z "$OUT" ]; then
  OUT="$REPO_ROOT/build/transport-modules/$OS-$ARCH"
fi
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

prepare_source() {
  local name="$1" repo="$2" commit="$3" env_var="$4"
  local override="${!env_var:-}"
  local dir actual
  if [ -n "$override" ]; then
    dir="$override"
    if [ ! -d "$dir/.git" ]; then
      echo "$env_var does not point to a git checkout: $dir" >&2
      exit 1
    fi
    actual="$(git -C "$dir" rev-parse HEAD)"
    if [ "$actual" != "$commit" ] && [ "${FETU_MODULES_ALLOW_UNPINNED:-0}" != "1" ]; then
      echo "error: $name source is at $actual, expected pinned $commit" >&2
      echo "hint: check out $commit or set FETU_MODULES_ALLOW_UNPINNED=1 for local development" >&2
      exit 1
    fi
    printf '%s\n' "$dir"
    return
  fi

  dir="$CACHE_DIR/$name"
  mkdir -p "$CACHE_DIR"
  if [ ! -d "$dir/.git" ]; then
    rm -rf "$dir"
    git init -q "$dir"
    git -C "$dir" remote add origin "$repo"
  fi
  actual="$(git -C "$dir" rev-parse HEAD 2>/dev/null || true)"
  if [ "$actual" != "$commit" ]; then
    if ! git -C "$dir" fetch -q --depth 1 origin "$commit"; then
      git -C "$dir" fetch -q origin "$commit"
    fi
    git -C "$dir" checkout -q --detach FETCH_HEAD
  fi
  printf '%s\n' "$dir"
}

find_android_ndk() {
  if [ -n "$ANDROID_NDK" ] && [ -f "$ANDROID_NDK/source.properties" ]; then
    printf '%s\n' "$ANDROID_NDK"
    return
  fi
  local root candidate latest
  for root in \
    "${ANDROID_NDK_ROOT:-}" \
    "${ANDROID_NDK_HOME:-}" \
    "${ANDROID_HOME:+$ANDROID_HOME/ndk}" \
    "${ANDROID_SDK_ROOT:+$ANDROID_SDK_ROOT/ndk}" \
    "${ANDROID_HOME:-$HOME/Android/Sdk}/ndk" \
    "/usr/local/lib/android/sdk/ndk" \
    "/opt/android-sdk/ndk"; do
    [ -n "$root" ] && [ -d "$root" ] || continue
    if [ -f "$root/source.properties" ]; then
      printf '%s\n' "$root"
      return
    fi
    latest="$(find "$root" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort | tail -1 || true)"
    if [ -n "$latest" ] && [ -f "$latest/source.properties" ]; then
      printf '%s\n' "$latest"
      return
    fi
  done
  return 1
}

resolve_android_clang() {
  local triple="$1"
  local ndk prebuilt cc
  ndk="$(find_android_ndk)" || {
    echo "Android NDK is required to cross-build modules for android/$ARCH (CGO)" >&2
    echo "hint: set ANDROID_NDK_ROOT or pass --android-ndk DIR" >&2
    exit 1
  }
  for prebuilt in "$ndk"/toolchains/llvm/prebuilt/*; do
    [ -d "$prebuilt/bin" ] || continue
    cc="$prebuilt/bin/${triple}24-clang"
    if [ -x "$cc" ]; then
      printf '%s\n' "$cc"
      return
    fi
  done
  echo "Android NDK clang for $triple was not found in $ndk" >&2
  exit 1
}

OLCRTC_SRC="$(prepare_source olcrtc "$OLCRTC_REPO" "$OLCRTC_COMMIT" OLCRTC_SRC)"
STORMDNS_SRC="$(prepare_source stormdns "$STORMDNS_REPO" "$STORMDNS_COMMIT" STORMDNS_SRC)"

# Android modules ship with a small fwmarkd socket-protection patch. It is
# applied to an isolated copy of the pinned sources so the cache checkout
# stays pristine and a patch that no longer applies fails the build loudly
# instead of producing an unprotected module.
stage_android_module() {
  local name="$1" source="$2"
  local patch="$REPO_ROOT/tools/module_patches/$name/android-protect.patch"
  if [ ! -f "$patch" ]; then
    echo "Android module patch is missing: $patch" >&2
    exit 1
  fi
  local stage="$OUT/.stage/$name"
  rm -rf "$stage"
  mkdir -p "$(dirname "$stage")"
  cp -R "$source" "$stage"
  rm -rf "$stage/.git"
  git -C "$stage" init -q
  if ! git -C "$stage" apply --whitespace=nowarn "$patch"; then
    echo "Android protection patch does not apply to $name ($patch)." >&2
    echo "Refresh tools/module_patches/$name for the pinned commit." >&2
    exit 1
  fi
  if [ ! -f "$stage/internal/protect/android_fwmark.go" ]; then
    echo "Android protection patch produced no fwmarkd source for $name." >&2
    exit 1
  fi
  printf '%s\n' "$stage"
}

CGO_ENABLED_VALUE=0
CC_VALUE=""
CXX_VALUE=""
GOARM_VALUE=""
if [ "$OS" = "android" ]; then
  case "$ARCH" in
    arm64)
      CGO_ENABLED_VALUE=0
      ;;
    amd64)
      CGO_ENABLED_VALUE=1
      CC_VALUE="$(resolve_android_clang x86_64-linux-android)"
      ;;
    arm)
      CGO_ENABLED_VALUE=1
      GOARM_VALUE=7
      CC_VALUE="$(resolve_android_clang armv7a-linux-androideabi)"
      ;;
  esac
  if [ -n "$CC_VALUE" ]; then
    CXX_VALUE="${CC_VALUE%clang}clang++"
  fi
fi

if [ "$OS" = "android" ]; then
  OLCRTC_SRC="$(stage_android_module olcrtc "$OLCRTC_SRC")"
  STORMDNS_SRC="$(stage_android_module stormdns "$STORMDNS_SRC")"
  # Patched staging sources must not stay in the output directory or on failure.
  STAGE_DIR="$OUT/.stage"
  trap 'rm -rf "$STAGE_DIR"' EXIT
  OLCRTC_NAME="libolcrtc.so"
  STORMDNS_NAME="libstormdns.so"
elif [ "$OS" = "windows" ]; then
  OLCRTC_NAME="olcrtc.exe"
  STORMDNS_NAME="stormdns.exe"
else
  OLCRTC_NAME="olcrtc"
  STORMDNS_NAME="stormdns"
fi

build_module() {
  local name="$1" src="$2" pkg="$3" out_path="$4" ldflags="$5"
  echo "Building $name for $OS/$ARCH..."
  local -a env_args=(
    "CGO_ENABLED=$CGO_ENABLED_VALUE"
    "GOOS=$OS"
    "GOARCH=$ARCH"
  )
  if [ -n "$GOARM_VALUE" ]; then env_args+=("GOARM=$GOARM_VALUE"); fi
  if [ -n "$CC_VALUE" ]; then env_args+=("CC=$CC_VALUE"); fi
  if [ -n "$CXX_VALUE" ]; then env_args+=("CXX=$CXX_VALUE"); fi
  (
    cd "$src"
    env "${env_args[@]}" go build -trimpath -ldflags "$ldflags" -o "$out_path" "$pkg"
  )
}

OLCRTC_LDFLAGS="-s -w"
if [ "$OS" = "android" ]; then
  OLCRTC_LDFLAGS="$OLCRTC_LDFLAGS -checklinkname=0"
fi

build_module "OlcRTC" "$OLCRTC_SRC" "./cmd/olcrtc" "$OUT/$OLCRTC_NAME" "$OLCRTC_LDFLAGS"
build_module "StormDNS" "$STORMDNS_SRC" "./cmd/client" "$OUT/$STORMDNS_NAME" "-s -w"

chmod 755 "$OUT/$OLCRTC_NAME" "$OUT/$STORMDNS_NAME" 2>/dev/null || true
echo "Transport modules ready in $OUT:"
ls -lh "$OUT/$OLCRTC_NAME" "$OUT/$STORMDNS_NAME"
