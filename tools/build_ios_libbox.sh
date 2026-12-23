#!/usr/bin/env bash
# Собирает Libbox.xcframework для iOS из исходников Leadaxe/sing-box-lx (v1.14.10-lx.60)
# с тегом with_low_memory (жёсткий бюджет памяти 15-50 МБ для PacketTunnel).
# Запускать на macOS с установленным Xcode Command Line Tools и Go из go.version.
set -euo pipefail

SING_BOX_REPO="${SING_BOX_REPO:-https://github.com/Leadaxe/sing-box-lx.git}"
SING_BOX_REF="${SING_BOX_REF:-441a445bf73c86437e190bf23faeeafc1b4316a4}" # v1.14.10-lx.60
SING_BOX_VERSION="${SING_BOX_VERSION:-1.14.10-lx.60}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUT_DIR="$REPO_ROOT/ios/Frameworks"
WORK_DIR="${WORK_DIR:-$(mktemp -d)}"
trap 'rm -rf "$WORK_DIR"' EXIT

if [ "$(uname -s)" != "Darwin" ]; then
  echo "Ошибка: сборка Libbox.xcframework для iOS возможна только на macOS с Xcode." >&2
  exit 1
fi

git clone --no-checkout --filter=blob:none "$SING_BOX_REPO" "$WORK_DIR/sing-box"
git -C "$WORK_DIR/sing-box" fetch --depth 1 origin "$SING_BOX_REF"
git -C "$WORK_DIR/sing-box" checkout FETCH_HEAD
git -C "$WORK_DIR/sing-box" submodule update --init --recursive --depth 1

export PATH="$(go env GOPATH)/bin:$PATH"
if ! command -v gomobile >/dev/null 2>&1; then
  go install -v github.com/sagernet/gomobile/cmd/gomobile@v0.1.13
  gomobile init
fi

TAGS="with_xhttp,with_awg,with_lx_chain,with_gvisor,with_quic,with_wireguard,with_utls,with_naive_outbound,with_low_memory,http2legacy,badlinkname,tfogo_checklinkname0,grpcnotrace,ts_omit_logtail,ts_omit_ssh,ts_omit_drive,ts_omit_taildrop,ts_omit_webclient,ts_omit_doctor,ts_omit_capture,ts_omit_kube,ts_omit_aws,ts_omit_synology,ts_omit_bird"

pushd "$WORK_DIR/sing-box" >/dev/null
gomobile bind -v \
  -target ios,iossimulator \
  -libname=box \
  -iosversion=15.0 \
  -trimpath \
  -buildvcs=false \
  -ldflags "-X 'github.com/sagernet/sing-box/constant.Version=$SING_BOX_VERSION' -s -w -checklinkname=0" \
  -tags "$TAGS" \
  ./experimental/libbox
popd >/dev/null

mkdir -p "$OUT_DIR"
rm -rf "$OUT_DIR/Libbox.xcframework"
mv "$WORK_DIR/sing-box/Libbox.xcframework" "$OUT_DIR/Libbox.xcframework"
echo "Готово: $OUT_DIR/Libbox.xcframework"
