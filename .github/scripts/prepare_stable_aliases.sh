#!/usr/bin/env bash
# Publish platform assets under stable names so README links can use
# /releases/latest/download/<name> without mentioning a version.
set -euo pipefail

assets_dir="${1:?usage: prepare_stable_aliases.sh <assets-dir> <tag>}"
tag="${2:?usage: prepare_stable_aliases.sh <assets-dir> <tag>}"

aliases=(
  "Fetu-${tag}-android-arm64.apk:Fetu-android-arm64.apk"
  "Fetu-${tag}-windows-x64-setup.exe:Fetu-windows-x64-setup.exe"
  "Fetu-${tag}-linux-x64.tar.gz:Fetu-linux-x64.tar.gz"
  "Fetu-${tag}-macos-arm64.zip:Fetu-macos-arm64.zip"
)

for mapping in "${aliases[@]}"; do
  source_name="${mapping%%:*}"
  stable_name="${mapping##*:}"

  if [[ ! -s "${assets_dir}/${source_name}" ]]; then
    echo "::error::Missing release asset for stable alias: ${source_name}" >&2
    exit 1
  fi

  cp -f -- "${assets_dir}/${source_name}" "${assets_dir}/${stable_name}"
  (
    cd "${assets_dir}"
    sha256sum -- "${stable_name}" > "${stable_name}.sha256"
  )
  echo "Prepared stable alias: ${stable_name}"
done
