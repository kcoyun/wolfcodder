#!/bin/sh
# Kullanim: ./baslat.sh [proje-klasoru]
set -e
PROJE=$(cd "${1:-.}" && pwd)
cd "$(dirname "$0")"
command -v bun >/dev/null || { echo "Bun bulunamadi. Kurmak icin: npm i -g bun@1.4.4"; exit 1; }
[ -d node_modules ] || bun install --ignore-scripts
exec bun run --cwd packages/cli src/index.ts "$PROJE"
