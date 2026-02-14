#!/usr/bin/env bash
set -euo pipefail

APP_ROOT="${APP_ROOT:-/root/Lousin/DeployLousin}"
APP_NAME="${APP_NAME:-lousin-app}"
LOCK_FILE="$APP_ROOT/.deploy.lock"
DEFAULT_HEALTH_PORT="${DEFAULT_HEALTH_PORT:-4001}"
HEALTH_PATH="${HEALTH_PATH:-/}"
HEALTH_TIMEOUT_SEC="${HEALTH_TIMEOUT_SEC:-40}"

TEMP_PID_FILE=""

cleanup() {
  if [ -n "$TEMP_PID_FILE" ] && [ -f "$TEMP_PID_FILE" ]; then
    kill "$(cat "$TEMP_PID_FILE")" 2>/dev/null || true
    rm -f "$TEMP_PID_FILE"
  fi
}
trap cleanup EXIT

cd "$APP_ROOT"

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  echo "Another deploy/switch is already running (lock: $LOCK_FILE)"
  exit 1
fi

if ! pm2 describe "$APP_NAME" >/dev/null 2>&1; then
  echo "PM2 app '$APP_NAME' was not found. Set APP_NAME to your active process name."
  exit 1
fi

mapfile -t RELEASES < <(ls -1dt "$APP_ROOT"/releases/*/ 2>/dev/null || true)
if [ "${#RELEASES[@]}" -eq 0 ]; then
  echo "No releases found under: $APP_ROOT/releases"
  exit 1
fi

CURRENT="$(readlink -f "$APP_ROOT/current" 2>/dev/null || true)"

echo
echo "=== Lousin Releases ==="
i=1
for r in "${RELEASES[@]}"; do
  r="${r%/}"
  name="$(basename "$r")"
  mark=""
  [ "$r" = "$CURRENT" ] && mark=" (current)"

  short=""
  if [ -d "$r/.git" ]; then
    short="$(git -C "$r" rev-parse --short HEAD 2>/dev/null || true)"
    [ -n "$short" ] && short=" @${short}"
  fi
  printf "%2d) %s%s%s\n" "$i" "$name" "$short" "$mark"
  i=$((i + 1))
done

echo
read -rp "Select release number (1..${#RELEASES[@]}) or 'q' to quit: " sel
[[ "$sel" == "q" || "$sel" == "Q" ]] && { echo "Aborted."; exit 0; }
if ! [[ "$sel" =~ ^[0-9]+$ ]] || [ "$sel" -lt 1 ] || [ "$sel" -gt "${#RELEASES[@]}" ]; then
  echo "Invalid selection."
  exit 1
fi

TARGET="${RELEASES[$((sel - 1))]%/}"
echo "→ Target: $(basename "$TARGET")"

read -rp "Proceed to switch 'current' to this release? [y/N]: " ok
[[ "$ok" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 0; }

read -rp "Run a quick health check before switching? [y/N]: " hc
if [[ "$hc" =~ ^[Yy]$ ]]; then
  read -rp "Test port (default ${DEFAULT_HEALTH_PORT}): " PORT
  PORT="${PORT:-$DEFAULT_HEALTH_PORT}"

  TEMP_PID_FILE="$(mktemp /tmp/lousin-switch-health.XXXXXX.pid)"
  (
    cd "$TARGET"
    npx next start -p "$PORT" >/dev/null 2>&1 &
    echo $! > "$TEMP_PID_FILE"
    wait
  ) &

  healthy=0
  for _ in $(seq 1 "$HEALTH_TIMEOUT_SEC"); do
    if curl -fsS "http://127.0.0.1:${PORT}${HEALTH_PATH}" >/dev/null; then
      healthy=1
      break
    fi
    sleep 1
  done

  if [ "$healthy" -ne 1 ]; then
    echo "✗ Health check failed. Keeping current release."
    exit 1
  fi
  echo "✓ Health OK"
fi

[ -d "$TARGET/.next" ] || { echo "❌ $TARGET missing .next"; exit 1; }

ln -sfn "$TARGET" "$APP_ROOT/current"
echo "[switch] current → $TARGET"

pm2 reload "$APP_NAME"
pm2 save

echo "✅ Switched. Now current → $(readlink -f "$APP_ROOT/current")"
