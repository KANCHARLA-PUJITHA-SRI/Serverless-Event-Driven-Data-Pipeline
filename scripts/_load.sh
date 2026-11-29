#!/usr/bin/env bash
# Shared helper: loads config/config.env (+ config/outputs.env after a deploy) and prepares the AWS CLI.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

die() { echo "ERROR: $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "'$1' is not installed or not on PATH. $2"; }

[ -f "$ROOT/config/config.env" ] || die "Missing config/config.env"
set -a
# shellcheck disable=SC1091
source "$ROOT/config/config.env"
[ -f "$ROOT/config/outputs.env" ] && source "$ROOT/config/outputs.env"
set +a

for v in AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN; do
  [ -n "${!v:-}" ] || unset "$v"
done
if [ -n "${AWS_PROFILE_NAME:-}" ]; then export AWS_PROFILE="$AWS_PROFILE_NAME"; fi
export AWS_DEFAULT_REGION="$AWS_REGION"
export AWS_PAGER=""
