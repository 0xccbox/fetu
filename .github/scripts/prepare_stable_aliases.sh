#!/usr/bin/env bash
# Rename platform installers to stable names before publishing.
#
# Build jobs name artifacts with the release tag (attestations and workflow
# artifacts need that). In the GitHub Release exactly one installer per
# platform stays, so README links can use /releases/latest/download/<name>
# without a version and the Assets list has no duplicate "versioned copy".
set -euo pipefail

assets_dir="${1:?usage: prepare_stable_aliases.sh <assets-dir> <tag>}"
tag="${2:?usage: prepare_stable_aliases.sh <assets-dir> <tag>}"

aliases=(
  "Fetu-${tag}-android-arm64.apk:Fetu-android-arm64.apk"
  "Fetu-${tag}-android-tv.apk:Fetu-android-tv.apk"
  "Fetu-${tag}-windows-x64-setup.exe:Fetu-windows-x64-setup.exe"
  "Fetu-${tag}-windows-x64.zip:Fetu-windows-x64.zip"
  "Fetu-${tag}-linux-x64.deb:Fetu-linux-x64.deb"
  "Fetu-${tag}-linux-x64.rpm:Fetu-linux-x64.rpm"
  "Fetu-${tag}-linux-x64.run:Fetu-linux-x64.run"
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

  mv -f -- "${assets_dir}/${source_name}" "${assets_dir}/${stable_name}"
  # The .sha256 sidecar must describe the final published file name.
  (cd "$assets_dir" && sha256sum "$stable_name" > "${stable_name}.sha256")
  rm -f -- "${assets_dir}/${source_name}.sha256"
  echo "Normalized release asset: ${stable_name}"
done
