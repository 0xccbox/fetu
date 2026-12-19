#!/usr/bin/env bash
# Публикует PKGBUILD/.SRCINFO/fetu-bin.install в AUR-репозиторий fetu-bin.
# Требуется SSH-ключ, привязанный в аккаунте AUR (My Account -> SSH Public Key).
set -euo pipefail

DIR="" KEY="${AUR_SSH_KEY:-$HOME/.ssh/id_ed25519}"
while [ $# -gt 0 ]; do
  case "$1" in
    --dir) DIR="$2"; shift 2 ;;
    --key) KEY="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$DIR" ] || { echo "usage: $0 --dir DIR [--key PATH]" >&2; exit 2; }
for file in PKGBUILD .SRCINFO fetu-bin.install; do
  [ -f "$DIR/$file" ] || { echo "missing $DIR/$file" >&2; exit 1; }
done
[ -f "$KEY" ] || { echo "SSH key not found: $KEY" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="ssh -i $KEY -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$TMP/known_hosts"
REMOTE="ssh://aur@aur.archlinux.org/fetu-bin.git"

if git clone "$REMOTE" "$TMP/repo" >/dev/null 2>&1; then
  :
else
  # Новый AUR-пакет: репозиторий создаётся первым push.
  rm -rf "$TMP/repo"
  mkdir -p "$TMP/repo"
  git -C "$TMP/repo" init -b master >/dev/null
  git -C "$TMP/repo" remote add origin "$REMOTE"
fi

cd "$TMP/repo"
git checkout -B master >/dev/null 2>&1 || true
cp "$DIR/PKGBUILD" "$DIR/.SRCINFO" "$DIR/fetu-bin.install" .
git config user.name "Fetu Release"
git config user.email "243755095+0xccbox@users.noreply.github.com"
git add PKGBUILD .SRCINFO fetu-bin.install
if git diff --cached --quiet; then
  echo "AUR package fetu-bin is already up to date."
  exit 0
fi
VERSION="$(awk -F= '/^pkgver=/{print $2}' PKGBUILD)"
git commit -m "Update fetu-bin to ${VERSION}"
git push origin HEAD:master
echo "AUR package fetu-bin ${VERSION} published: https://aur.archlinux.org/packages/fetu-bin"
