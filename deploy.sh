#!/usr/bin/env bash
set -euo pipefail
export GIT_SSH_COMMAND='ssh -i /root/.ssh/lousin_deploy -o IdentitiesOnly=yes'

# ===== Config =====
APP_ROOT="/root/Lousin/DeployLousin"
REPO_URL="git@github.com:Lousin-Services/LousinApp.exe.git"
BRANCH="main"
NODE_VERSION="20"
KEEP_RELEASES=2
APP_NAME="lousin-app"
ENV_FILE="$APP_ROOT/shared/.env.production"
HEALTH_PORT="${HEALTH_PORT:-4101}"
HEALTH_PATH="${HEALTH_PATH:-/}"
HEALTH_TIMEOUT_SEC="${HEALTH_TIMEOUT_SEC:-40}"
LOCK_FILE="$APP_ROOT/.deploy.lock"
# ==================

ts(){ date +"%Y-%m-%dT%H-%M-%S"; }
log(){ printf '[%s] %s\n' "$(ts)" "$*"; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || { log "Missing required command: $1"; exit 1; }
}

health_check_release() {
  local release_dir="$1"
  local port="$2"
  local path="$3"
  local timeout="$4"
  local pid_file
  pid_file="$(mktemp /tmp/lousin-health.XXXXXX.pid)"

  (
    cd "$release_dir"
    npx next start -p "$port" >/dev/null 2>&1 &
    echo $! > "$pid_file"
    wait
  ) &

  local started=0
  for _ in $(seq 1 "$timeout"); do
    if curl -fsS "http://127.0.0.1:${port}${path}" >/dev/null; then
      started=1
      break
    fi
    sleep 1
  done

  if [ -s "$pid_file" ]; then
    kill "$(cat "$pid_file")" 2>/dev/null || true
  fi
  rm -f "$pid_file"

  [ "$started" -eq 1 ]
}

rollback() {
  local previous="$1"
  [ -n "$previous" ] || return 0
  log "Rollback: restoring current → $previous"
  ln -sfn "$previous" "$APP_ROOT/current"
  pm2 startOrReload "$APP_ROOT/ecosystem.config.js" --update-env || true
  pm2 save || true
}

require_cmd git
require_cmd npm
require_cmd pm2
require_cmd curl
require_cmd flock

[ -f "$ENV_FILE" ] || { log "Missing env file: $ENV_FILE"; exit 1; }
mkdir -p "$APP_ROOT/releases"

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
  log "Another deploy is already running (lock: $LOCK_FILE)"
  exit 1
fi

PREV_CURRENT="$(readlink -f "$APP_ROOT/current" 2>/dev/null || true)"
REL_DIR="$APP_ROOT/releases/$(ts)"

log "Create release dir: $REL_DIR"
mkdir -p "$REL_DIR"

log "Clone $REPO_URL@$BRANCH → $REL_DIR"
git clone --depth=1 --branch "$BRANCH" "$REPO_URL" "$REL_DIR"
cd "$REL_DIR"

if [ -s "$HOME/.nvm/nvm.sh" ]; then
  # shellcheck disable=SC1090
  . "$HOME/.nvm/nvm.sh"
  nvm install "$NODE_VERSION" >/dev/null
  nvm use "$NODE_VERSION" >/dev/null
fi

log "Install deps (include dev): npm ci --include=dev"
npm ci --include=dev

log "Generate routes"
node app/functions/generateRoutes.js
test -f app/constants/knownRoutes.json || { log "knownRoutes.json missing"; exit 1; }

log "Build: npm run build"
npm run build

test -d ".next" || { log "Build failed: .next directory not found"; exit 1; }

log "Prune dev deps for runtime: npm prune --omit=dev"
npm prune --omit=dev

log "Pre-switch health check on new release"
if ! health_check_release "$REL_DIR" "$HEALTH_PORT" "$HEALTH_PATH" "$HEALTH_TIMEOUT_SEC"; then
  log "Pre-switch health check failed for $(basename "$REL_DIR")"
  exit 1
fi

log "Atomic switch: current → $REL_DIR"
ln -sfn "$REL_DIR" "$APP_ROOT/current"

log "PM2 reload (zero-downtime)"
if ! pm2 startOrReload "$APP_ROOT/ecosystem.config.js" --update-env; then
  log "PM2 reload failed, starting rollback"
  rollback "$PREV_CURRENT"
  exit 1
fi

log "Post-switch health check"
if ! health_check_release "$APP_ROOT/current" "$HEALTH_PORT" "$HEALTH_PATH" "$HEALTH_TIMEOUT_SEC"; then
  log "Post-switch health check failed, starting rollback"
  rollback "$PREV_CURRENT"
  exit 1
fi

pm2 save

log "Prune old releases (keep $KEEP_RELEASES)"
cd "$APP_ROOT/releases"
ACTIVE_RELEASE="$(readlink -f "$APP_ROOT/current")"
mapfile -t OLD_RELEASES < <(ls -1dt */ | tail -n +$((KEEP_RELEASES+1)) || true)
for dir in "${OLD_RELEASES[@]}"; do
  candidate="$APP_ROOT/releases/${dir%/}"
  [ "$candidate" = "$ACTIVE_RELEASE" ] && continue
  rm -rf "$candidate"
done

log "Deploy finished: $(basename "$REL_DIR")"
