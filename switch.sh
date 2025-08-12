# /root/Lousin/DeployLousin/bin/pick_release.sh
#!/usr/bin/env bash
set -euo pipefail

APP_ROOT="${APP_ROOT:-/root/Lousin/DeployLousin}"
APP_NAME="${APP_NAME:-testDeployer}"

cd "$APP_ROOT"

# جمع الإصدارات (أحدث → أقدم)
mapfile -t RELEASES < <(ls -1dt "$APP_ROOT"/releases/*/ 2>/dev/null || true)
if [ "${#RELEASES[@]}" -eq 0 ]; then
  echo "No releases found under: $APP_ROOT/releases"; exit 1
fi

# مسار الإصدار الحالي
CURRENT="$(readlink -f "$APP_ROOT/current" 2>/dev/null || true)"

echo
echo "=== Lousin Releases ==="
i=1
for r in "${RELEASES[@]}"; do
  r="${r%/}"
  name="$(basename "$r")"
  mark=""
  [ "$r" = "$CURRENT" ] && mark=" (current)"
  # جِب الـ commit القصير لو متاح
  short=""
  if [ -d "$r/.git" ]; then
    short="$(git -C "$r" rev-parse --short HEAD 2>/dev/null || true)"
    [ -n "$short" ] && short=" @${short}"
  fi
  printf "%2d) %s%s%s\n" "$i" "$name" "$short" "$mark"
  i=$((i+1))
done
echo

read -rp "Select release number (1..${#RELEASES[@]}) or 'q' to quit: " sel
[[ "$sel" == "q" || "$sel" == "Q" ]] && { echo "Aborted."; exit 0; }
if ! [[ "$sel" =~ ^[0-9]+$ ]] || [ "$sel" -lt 1 ] || [ "$sel" -gt "${#RELEASES[@]}" ]; then
  echo "Invalid selection."; exit 1
fi

TARGET="${RELEASES[$((sel-1))]%/}"
echo "→ Target: $(basename "$TARGET")"

# تأكيد بسيط
read -rp "Proceed to switch 'current' to this release? [y/N]: " ok
[[ "$ok" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 0; }

# Health check اختياري
read -rp "Run a quick health check before switching? [y/N]: " hc
if [[ "$hc" =~ ^[Yy]$ ]]; then
  read -rp "Test port (default 4001): " PORT
  PORT="${PORT:-4001}"
  echo "→ Starting temporary server on :$PORT ..."
  ( cd "$TARGET" && npx next start -p "$PORT" >/dev/null 2>&1 & echo $! > /tmp/.lousin_test.pid )
  sleep 2
  if curl -fsS "http://127.0.0.1:$PORT/" >/dev/null; then
    echo "✓ Health OK"
  else
    echo "✗ Health check failed. Keeping current release."
    kill "$(cat /tmp/.lousin_test.pid)" 2>/dev/null || true
    rm -f /tmp/.lousin_test.pid
    exit 1
  fi
  kill "$(cat /tmp/.lousin_test.pid)" 2>/dev/null || true
  rm -f /tmp/.lousin_test.pid
fi

# تأكد فيه .next
[ -d "$TARGET/.next" ] || { echo "❌ $TARGET missing .next"; exit 1; }

# سويتش ذري + ريلود PM2
ln -sfn "$TARGET" "$APP_ROOT/current"
echo "[switch] current → $TARGET"

pm2 reload "$APP_NAME"
pm2 save
echo "✅ Switched. Now current → $(readlink -f "$APP_ROOT/current")"
