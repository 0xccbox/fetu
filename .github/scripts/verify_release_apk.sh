#!/usr/bin/env bash
# Общая точка входа проверки APK в CI.
set -euo pipefail
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec pwsh -NoProfile -File "$script_dir/verify_android_release.ps1" \
  -Artifact "${1:?usage: verify_release_apk.sh <apk> <expected-abi-list>}" \
  -ExpectedAbis "${2:?usage: verify_release_apk.sh <apk> <expected-abi-list>}"
