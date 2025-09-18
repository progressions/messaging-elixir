#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

export MIX_ENV="${MIX_ENV:-dev}"
: "${PORT:=8080}"
export PORT

if [ ! -d "$ROOT/_build" ]; then
  mix deps.get
fi

mix ecto.migrate

echo "Starting Phoenix (env: ${MIX_ENV}) on port ${PORT}..."
exec mix phx.server
