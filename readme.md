# Zero-Downtime Node.js Deploy Script (with Auto-Prune & Switch)

This repository contains a production-focused Bash deployment system for Node.js applications, designed for zero-downtime deployments using [PM2](https://pm2.keymetrics.io/) and a release rotation system.

---

## ✨ Features (v2)

- **Zero Downtime Reloads** — `pm2 startOrReload` restarts workers gracefully.
- **Atomic Release Switch** — each release is built in its own timestamped directory, then activated via `current` symlink.
- **Safe Deploy Rollback** — deployment remembers previous release and auto-rolls back if reload/health check fails.
- **Pre/Post Health Checks** — validates the release before and after activation.
- **Deploy Locking** — `flock` prevents concurrent deploy/switch races.
- **Auto-Prune** — removes older releases beyond retention limit, never deleting active release.
- **Shared Environment File** — runtime config is loaded from `shared/.env.production` through PM2 `env_file`.

---

## 📂 Directory Structure

```
/app-root
├── current  ->  /app-root/releases/2025-08-12T13-15-22
├── releases/
│   ├── 2025-08-12T13-15-22/
│   ├── 2025-08-11T09-45-03/
├── shared/
│   └── .env.production
├── ecosystem.config.js
├── deploy.sh
└── switch.sh
```

---

## ⚙️ Configuration

`deploy.sh`

```bash
APP_ROOT="/root/myapp"
REPO_URL="git@github.com:user/myapp.git"
BRANCH="main"
NODE_VERSION="20"
KEEP_RELEASES=5
APP_NAME="my-app"
ENV_FILE="$APP_ROOT/shared/.env.production"
HEALTH_PORT=4101
HEALTH_PATH="/"
HEALTH_TIMEOUT_SEC=40
```

`switch.sh`

```bash
APP_ROOT="/root/myapp"
APP_NAME="my-app"
DEFAULT_HEALTH_PORT=4001
HEALTH_PATH="/"
HEALTH_TIMEOUT_SEC=40
```

`ecosystem.config.js`

```js
env_file: "/root/myapp/shared/.env.production"
```

---

## 🚀 Usage

```bash
chmod +x deploy.sh switch.sh
./deploy.sh
./switch.sh
```

Switch script flow:
1. Pick a release.
2. Optionally run a temporary-port health check.
3. Atomically switch and reload PM2.

---

## 🛡 Safety Notes

- Deploy and switch both respect an exclusive lock (`.deploy.lock`).
- Deploy auto-rolls back to previous release if PM2 reload or health checks fail.
- Keep enough release history (`KEEP_RELEASES`) for quick rollback options.

---

## 📜 License

MIT License — Free to use and modify.
