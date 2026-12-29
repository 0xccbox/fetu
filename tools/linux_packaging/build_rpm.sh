#!/usr/bin/env bash
# Собирает .rpm для Fedora / RHEL / openSUSE (x64).
# Запускать там, где есть rpmbuild (например, в контейнере fedora).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
APP_DIR="" SERVICE="" CORE="" MODULES="" VERSION="" TAG="" OUT="" ICON=""
while [ $# -gt 0 ]; do
  case "$1" in
    --app) APP_DIR="$2"; shift 2 ;;
    --service) SERVICE="$2"; shift 2 ;;
    --core) CORE="$2"; shift 2 ;;
    --modules) MODULES="$2"; shift 2 ;;
    --version) VERSION="$2"; shift 2 ;;
    --tag) TAG="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --icon) ICON="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$APP_DIR" ] && [ -n "$SERVICE" ] && [ -n "$CORE" ] && [ -n "$VERSION" ] && [ -n "$TAG" ] && [ -n "$OUT" ] || {
  echo "usage: $0 --app DIR --service BIN --core BIN --version X --tag vY --out DIR [--icon PNG] [--modules DIR]" >&2
  exit 2
}
command -v rpmbuild >/dev/null 2>&1 || { echo "rpmbuild not found" >&2; exit 1; }
[ -x "$APP_DIR/fetu" ] || { echo "no executable fetu in $APP_DIR" >&2; exit 1; }
[ -x "$SERVICE" ] || { echo "no service binary: $SERVICE" >&2; exit 1; }
[ -x "$CORE" ] || { echo "no core binary: $CORE" >&2; exit 1; }
ICON="${ICON:-$REPO_ROOT/assets/brand/fetu-icon.png}"
[ -f "$ICON" ] || { echo "no icon: $ICON" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/stage"
mkdir -p "$STAGE/opt/fetu/app" "$STAGE/opt/fetu/core" \
  "$STAGE/usr/share/applications" "$STAGE/usr/share/icons/hicolor/128x128/apps"
cp -a "$APP_DIR/." "$STAGE/opt/fetu/app/"
if [ -n "$MODULES" ]; then
  [ -x "$MODULES/olcrtc" ] && [ -x "$MODULES/stormdns" ] || { echo "no modules binaries in $MODULES" >&2; exit 1; }
  install -d -m 755 "$STAGE/opt/fetu/app/modules"
  install -m 755 "$MODULES/olcrtc" "$MODULES/stormdns" "$STAGE/opt/fetu/app/modules/"
fi
install -m 644 "$REPO_ROOT/NOTICE" "$STAGE/opt/fetu/app/NOTICE"
install -d -m 755 "$STAGE/opt/fetu/app/licenses"
install -m 644 "$REPO_ROOT/assets/licenses/"*.txt "$STAGE/opt/fetu/app/licenses/"
chmod 755 "$STAGE/opt/fetu/app/fetu"
find "$STAGE/opt/fetu/app" -type d -exec chmod 755 {} +
find "$STAGE/opt/fetu/app" -type f -exec chmod go-w {} +
install -m 755 "$SERVICE" "$STAGE/opt/fetu/fetu-service"
install -m 755 "$CORE" "$STAGE/opt/fetu/core/sing-box"
install -m 755 "$REPO_ROOT/packaging/linux/common/register-user.sh" "$STAGE/opt/fetu/register-user.sh"
install -m 644 "$REPO_ROOT/packaging/linux/common/fetu.desktop" "$STAGE/usr/share/applications/fetu.desktop"
install -m 644 "$ICON" "$STAGE/usr/share/icons/hicolor/128x128/apps/fetu.png"

TOPDIR="$WORK/rpmbuild"
mkdir -p "$TOPDIR"/{BUILD,RPMS,SOURCES,SPECS,SRPMS}
SPEC="$TOPDIR/SPECS/fetu.spec"
cat > "$SPEC" <<EOF
%global debug_package %{nil}
%global __os_install_post %{nil}
Name:           fetu
Version:        ${VERSION}
Release:        1
Summary:        Fetu VPN client
License:        GPL-3.0-or-later
URL:            https://github.com/0xccbox/fetu
BuildArch:      x86_64
AutoReqProv:    yes
Requires:       nftables

%description
Free and open-source VPN client for sing-box subscriptions.
Installs the desktop app, VPN service and core together with a menu shortcut.

%prep
%build
%install
mkdir -p %{buildroot}
cp -a "${STAGE}/." %{buildroot}/

%files
/opt/fetu
/usr/share/applications/fetu.desktop
/usr/share/icons/hicolor/128x128/apps/fetu.png

%post
if [ -x /opt/fetu/register-user.sh ]; then
  /opt/fetu/register-user.sh install || :
fi
exit 0

%preun
if [ "\$1" -eq 0 ] && [ -x /opt/fetu/register-user.sh ]; then
  /opt/fetu/register-user.sh cleanup || :
fi
exit 0

%postun
if [ "\$1" -eq 0 ]; then
  rm -rf /var/lib/fetu 2>/dev/null || :
fi
exit 0
EOF

rpmbuild -bb --define "_topdir $TOPDIR" "$SPEC" >/dev/null
RPM="$(find "$TOPDIR/RPMS" -name 'fetu-*.rpm' | head -1)"
[ -n "$RPM" ] || { echo "rpmbuild produced no rpm" >&2; exit 1; }
mkdir -p "$OUT"
cp "$RPM" "$OUT/Fetu-${TAG}-linux-x64.rpm"
echo "RPM ready: $OUT/Fetu-${TAG}-linux-x64.rpm"
