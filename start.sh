#!/usr/bin/env bash
set -euo pipefail

APP_ROOT="/root/Lousin/DeployLousin"
: "${PORT:=1234}"

# ادخل على الإصدار الحالي (السيم-لينك)
cd "$APP_ROOT/current"

# شغّل Next من الـ node_modules تبع الإصدار
exec npx next start -p "$PORT"
