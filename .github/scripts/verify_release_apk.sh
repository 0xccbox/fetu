#!/usr/bin/env bash
# Проверка release-APK перед публикацией (аудит C-2).
#
# Падает, если артефакт:
#   * debuggable (run-as, открытый VM Service, доверие пользовательским CA);
#   * подписан публичным ключом `CN=Android Debug`;
#   * не прошёл `apksigner verify`;
#   * собран без networkSecurityConfig.
#
# Использование: verify_release_apk.sh <path-to.apk>
set -euo pipefail

APK="${1:?usage: verify_release_apk.sh <apk>}"
[ -f "$APK" ] || { echo "::error::APK not found: $APK"; exit 1; }

SDK_ROOT="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
[ -n "$SDK_ROOT" ] || { echo "::error::ANDROID_HOME is not set"; exit 1; }

BT_DIR="$(ls -d "$SDK_ROOT"/build-tools/* 2>/dev/null | sort -V | tail -n 1)"
[ -n "$BT_DIR" ] || { echo "::error::Android build-tools not found in $SDK_ROOT"; exit 1; }
AAPT="$BT_DIR/aapt"
APKSIGNER="$BT_DIR/apksigner"
echo "Using build-tools: $BT_DIR"

# 1. Подпись корректна, схема v2+ валидна.
CERTS="$("$APKSIGNER" verify --print-certs "$APK")" || {
  echo "::error::apksigner verify failed for $APK"; exit 1;
}
echo "$CERTS"

# 2. Не debug-ключ.
if echo "$CERTS" | grep -qiE 'CN=Android Debug|Android Debug'; then
  echo "::error::Release APK is signed with the public Android Debug key"
  exit 1
fi

# 3. Не debuggable.
BADGING="$("$AAPT" dump badging "$APK")"
if echo "$BADGING" | grep -q 'application-debuggable'; then
  echo "::error::Release APK is DEBUGGABLE"
  exit 1
fi
MANIFEST_TREE="$("$AAPT" dump xmltree "$APK" AndroidManifest.xml)"
if echo "$MANIFEST_TREE" | grep -E 'android:debuggable' | grep -qE '=\(type 0x12\)0xffffffff'; then
  echo "::error::Release APK manifest sets android:debuggable=true"
  exit 1
fi

# 4. Network Security Config на месте (только системные CA).
if ! echo "$MANIFEST_TREE" | grep -q 'android:networkSecurityConfig'; then
  echo "::error::Release APK has no android:networkSecurityConfig"
  exit 1
fi

echo "Release APK checks passed: not debuggable, not debug-signed, NSC present."