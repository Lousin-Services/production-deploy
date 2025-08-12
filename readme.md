# Zero-Downtime Node.js Deploy Script (with Auto-Prune & Switch)

This repository contains a **production-ready Bash deployment system** for Node.js applications, designed for **zero-downtime deployments** using [PM2](https://pm2.keymetrics.io/) and a **release rotation system**. It includes a **Switch utility** to instantly roll back or move between releases.

---

## ✨ Features

- **Zero Downtime** — `pm2 startOrReload` reloads without service interruption.
- **Atomic Deploys (Switch)** — New releases are built in separate timestamped directories; `current` symlink switches instantly after build.
- **Switch Script** — Interactive CLI to choose a past release, run optional health checks, and atomically switch without downtime.
- **Auto-Prune** — Removes oldest releases beyond the configured limit.
- **Environment Isolation** — `.env.production` loaded from `shared/`.
- **Build Once** — Installs dependencies, builds, then prunes dev dependencies.
- **Safe Rollback** — Old releases remain until pruned; rollback is instant.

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

**deploy.sh**

```bash
APP_ROOT="/root/myapp"
REPO_URL="git@github.com:user/myapp.git"
BRANCH="main"
NODE_VERSION="20"
KEEP_RELEASES=5
```

**switch.sh**

```bash
APP_ROOT="/root/myapp"
APP_NAME="myAppName"
```

---

## 🚀 Usage

### Deploy New Release

```bash
chmod +x deploy.sh
./deploy.sh
```

### Switch Between Releases

```bash
chmod +x switch.sh
./switch.sh
```

You’ll see a list of all releases, with the current one marked. The script lets you:

1. Pick a release.
2. Optionally run a health check on a temporary port.
3. Switch instantly by updating `current` symlink and reloading PM2.

---

## 🔄 Webhook Integration

Trigger deployments automatically via GitHub webhook by calling `deploy.sh` from a Node.js endpoint.

---

## 🛡 Safety Notes

- Auto-prune never deletes the active release.
- Switch script includes optional health check before switching.
- Manual rollback is possible by re-pointing `current` symlink and reloading PM2.

---

## 📜 License

MIT License — Free to use and modify.

# Made with ❤️ by [Lousin Team](https://lous.in)

