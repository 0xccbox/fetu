#!/usr/bin/env bash
# Делает переносимую сборку приложения: кладёт рядом свои GTK/GLib/libsecret,
# схемы и загрузчики картинок, чтобы универсальный установщик работал без
# ручной установки библиотек. Запускать в Ubuntu 22.04 (или новее).
set -euo pipefail

BUNDLE="" OUT="" MODULES=""
while [ $# -gt 0 ]; do
  case "$1" in
    --bundle) BUNDLE="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --modules) MODULES="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done
[ -n "$BUNDLE" ] && [ -n "$OUT" ] || { echo "usage: $0 --bundle DIR --out DIR" >&2; exit 2; }
[ -x "$BUNDLE/fetu" ] || { echo "no executable $BUNDLE/fetu" >&2; exit 1; }

APP="$OUT/app"
rm -rf "$APP"
mkdir -p "$APP"
cp -a "$BUNDLE/fetu" "$BUNDLE/lib" "$BUNDLE/data" "$APP/"
for extra in modules NOTICE licenses; do
  if [ -e "$BUNDLE/$extra" ]; then cp -a "$BUNDLE/$extra" "$APP/"; fi
done
if [ -n "$MODULES" ]; then
  [ -x "$MODULES/olcrtc" ] && [ -x "$MODULES/stormdns" ] || { echo "no modules binaries in $MODULES" >&2; exit 1; }
  install -d -m 755 "$APP/modules"
  install -m 755 "$MODULES/olcrtc" "$MODULES/stormdns" "$APP/modules/"
fi
mv "$APP/fetu" "$APP/fetu.bin"

# Собираем системные библиотеки, которые нужны приложению и плагинам.
mapfile -t BINARIES < <(printf '%s\n' "$APP/fetu.bin" "$APP"/lib/*.so*)
declare -A DONE=()
should_skip() {
  case "$1" in
    linux-vdso.so*|ld-linux*|libc.so.6|libm.so.6|libdl.so.2|libpthread.so.0|librt.so.1|libresolv.so.2|libutil.so.1|libnss_*.so*) return 0 ;;
    libGL.so*|libEGL.so*|libGLX.so*|libGLdispatch.so*|libOpenGL.so*|libglapi.so*|libdrm.so*|libgbm.so*) return 0 ;;
    libX11.so*|libxcb.so*|libXau.so*|libXdmcp.so*|libXext.so*|libXrender.so*|libXi.so*|libXfixes.so*|libXdamage.so*|libXcomposite.so*|libXrandr.so*|libXinerama.so*|libXcursor.so*|libwayland-*.so*) return 0 ;;
    *) return 1 ;;
  esac
}
copy_deps_of() {
  local binary="$1" line path base
  while IFS= read -r line; do
    path=""
    case "$line" in
      *"=>"*)
        path="$(printf '%s\n' "$line" | sed -n 's/.*=> \(\/[^ ]*\).*/\1/p')"
        ;;
      /*)
        path="$(printf '%s\n' "$line" | sed -n 's/^\(\/[^ ]*\).*/\1/p')"
        ;;
    esac
    [ -n "$path" ] && [ -f "$path" ] || continue
    base="$(basename "$path")"
    if should_skip "$base"; then continue; fi
    if [ -n "${DONE[$base]:-}" ]; then continue; fi
    if [ -e "$APP/lib/$base" ]; then DONE[$base]=1; continue; fi
    cp -L "$path" "$APP/lib/$base"
    DONE[$base]=1
  done < <(ldd "$binary" 2>/dev/null || true)
}
for bin in "${BINARIES[@]}"; do
  [ -f "$bin" ] || continue
  copy_deps_of "$bin"
done
# Второй проход: у скопированных библиотек тоже бывают зависимости.
for bin in "$APP"/lib/*.so*; do
  copy_deps_of "$bin"
done

# Схемы GTK/GSettings, чтобы настройки и диалоги выглядели одинаково.
for dir in /usr/share/glib-2.0/schemas /usr/lib/x86_64-linux-gnu/glib-2.0/schemas; do
  if [ -f "$dir/gschemas.compiled" ]; then
    mkdir -p "$APP/share/glib-2.0/schemas"
    cp "$dir/gschemas.compiled" "$APP/share/glib-2.0/schemas/gschemas.compiled"
    break
  fi
done
# Загрузчики gdk-pixbuf для иконок программ в списке приложений.
for dir in /usr/lib/x86_64-linux-gnu/gdk-pixbuf-2.0 /usr/lib/gdk-pixbuf-2.0; do
  if [ -d "$dir" ]; then
    LOADERS="$(find "$dir" -type d -name loaders | head -1 || true)"
    if [ -n "$LOADERS" ] && [ -d "$LOADERS" ]; then
      mkdir -p "$APP/lib/gdk-pixbuf-2.0/loaders"
      cp -L "$LOADERS"/*.so "$APP/lib/gdk-pixbuf-2.0/loaders/" 2>/dev/null || true
      if command -v gdk-pixbuf-query-loaders >/dev/null 2>&1; then
        if gdk-pixbuf-query-loaders "$APP"/lib/gdk-pixbuf-2.0/loaders/*.so > "$APP/lib/gdk-pixbuf-2.0/loaders.cache" 2>/dev/null; then
          # Кэш хранит абсолютные пути; при установке приложение всегда лежит в /opt/fetu/app.
          sed -i "s|$APP/lib/gdk-pixbuf-2.0/loaders|/opt/fetu/app/lib/gdk-pixbuf-2.0/loaders|g"             "$APP/lib/gdk-pixbuf-2.0/loaders.cache"
        else
          rm -f "$APP/lib/gdk-pixbuf-2.0/loaders.cache"
        fi
      fi
    fi
    break
  fi
done

cat > "$APP/fetu" <<'EOF'
#!/bin/sh
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
export LD_LIBRARY_PATH="$HERE/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
if [ -d "$HERE/share/glib-2.0/schemas" ]; then
  export GSETTINGS_SCHEMA_DIR="$HERE/share/glib-2.0/schemas"
fi
if [ -f "$HERE/lib/gdk-pixbuf-2.0/loaders.cache" ]; then
  export GDK_PIXBUF_MODULE_FILE="$HERE/lib/gdk-pixbuf-2.0/loaders.cache"
  export GDK_PIXBUF_MODULEDIR="$HERE/lib/gdk-pixbuf-2.0/loaders"
fi
exec "$HERE/fetu.bin" "$@"
EOF
chmod 755 "$APP/fetu" "$APP/fetu.bin"
echo "Portable app ready: $APP"
