#!/usr/bin/env bash
# Writes frontend/.env (API URL + refresh rate) from the deployed stack outputs.
source "$(dirname "${BASH_SOURCE[0]}")/_load.sh"
[ -n "${OUT_ApiUrl:-}" ] || die "Run scripts/deploy-all.sh first."

cat > "$ROOT/frontend/.env" <<ENV
VITE_API_URL=${OUT_ApiUrl%/}
VITE_REFRESH_MS=${REFRESH_MS:-5000}
ENV
echo "Wrote frontend/.env"
