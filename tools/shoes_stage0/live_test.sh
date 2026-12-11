#!/usr/bin/env bash
# Этап 0: живая проба одного протокола на реальном узле (без TUN, без root).
# Запускает shoes с filled/<probe>.yaml как локальный SOCKS и ходит через него.
# Usage: ./live_test.sh 01_reality_vision [URL]
set -euo pipefail

PROBE="${1:?usage: live_test.sh <probe-name-without-.yaml> [url]}"
URL="${2:-https://www.cloudflare.com/cdn-cgi/trace}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CFG="$HERE/filled/$PROBE.yaml"
[[ -f "$CFG" ]] || { echo "!! $CFG not found; run fill_probes.py first"; exit 1; }
[[ -x "$HERE/.bin/shoes" ]] || "$HERE/run_check.sh" >/dev/null

# Порт берём из первой строки `address:` конфига (127.0.0.1:PORT).
PORT="$(grep -m1 -oE '127\.0\.0\.1:[0-9]+' "$CFG" | cut -d: -f2)"
[[ -n "$PORT" ]] || { echo "!! no 127.0.0.1:PORT in $CFG"; exit 1; }

LOG="$(mktemp)"
"$HERE/.bin/shoes" "$CFG" >"$LOG" 2>&1 &
PID=$!
trap 'kill $PID 2>/dev/null || true; wait $PID 2>/dev/null || true; rm -f "$LOG"' EXIT

# Ждём, пока порт откроется (не более 10 с).
for _ in $(seq 1 50); do
  if (echo >/dev/tcp/127.0.0.1/"$PORT") 2>/dev/null; then break; fi
  sleep 0.2
done

echo ">> probe=$PROBE port=$PORT url=$URL"
START=$(date +%s%N)
if curl -fsS --max-time 20 --socks5-hostname "127.0.0.1:$PORT" "$URL" -o /tmp/fetu_live_body.txt; then
  END=$(date +%s%N)
  printf '  OK    %d ms  bytes=%s\n' $(( (END - START) / 1000000 )) "$(wc -c </tmp/fetu_live_body.txt)"
  # Показываем только обезличенные поля (ip= и loc=) — без ключей.
  grep -E '^(ip|loc|colo)=' /tmp/fetu_live_body.txt | sed 's/^/        /' || true
  exit 0
else
  echo "  FAIL  curl via socks5 failed"
  echo "  --- last shoes log lines (обезличенно) ---"
  tail -n 20 "$LOG" | sed -E 's/[0-9a-f]{8}-[0-9a-f-]{27}/<uuid>/g; s/(password|key)[^ ]*/\1=<redacted>/gi' | sed 's/^/        /'
  exit 1
fi
