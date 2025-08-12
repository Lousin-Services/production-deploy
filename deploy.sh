#!/usr/bin/env bash
set -euo pipefail
export GIT_SSH_COMMAND='ssh -i /root/.ssh/lousin_deploy -o IdentitiesOnly=yes'

# ===== Config =====
APP_ROOT="/root/Lousin/DeployLousin"
REPO_URL="git@github.com:Lousin-Services/LousinApp.exe.git"
BRANCH="main"
NODE_VERSION="20"
KEEP_RELEASES=2
# ==================

ts(){ date +"%Y-%m-%dT%H-%M-%S"; }
log(){ printf '[%s] %s\n' "$(ts)" "$*"; }

REL_DIR="$APP_ROOT/releases/$(ts)"
log "Create release dir: $REL_DIR"
mkdir -p "$REL_DIR"

log "Clone $REPO_URL@$BRANCH → $REL_DIR"
git clone --depth=1 --branch "$BRANCH" "$REPO_URL" "$REL_DIR"
cd "$REL_DIR"

# (اختياري) pin Node عبر nvm
if command -v nvm >/dev/null 2>&1; then
  . "$HOME/.nvm/nvm.sh"
  nvm install "$NODE_VERSION" >/dev/null
  nvm use "$NODE_VERSION" >/dev/null
fi

# ===== Build exactly like your manual run =====
log "Install deps (include dev): npm ci --include=dev"
npm ci --include=dev

log "Generate routes"
node app/functions/generateRoutes.js
test -f app/constants/knownRoutes.json || { log "knownRoutes.json missing"; exit 1; }

log "Build: npm run build"
npm run build

# verify
test -d ".next" || { log "❌ Build failed: .next directory not found"; exit 1; }

log "Prune dev deps for runtime: npm prune --omit=dev"
npm prune --omit=dev
# =============================================

log "Atomic switch: current → $REL_DIR"
ln -sfn "$REL_DIR" "$APP_ROOT/current"

log "PM2 reload (zero-downtime)"
pm2 startOrReload "$APP_ROOT/ecosystem.config.js" --update-env
pm2 save

log "Prune old releases (keep $KEEP_RELEASES)"
cd "$APP_ROOT/releases"
ls -1dt */ | tail -n +$((KEEP_RELEASES+1)) | xargs -r rm -rf

log "✅ Deploy finished: $(basename "$REL_DIR")"
