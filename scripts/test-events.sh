#!/usr/bin/env bash
# Sends test events through API Gateway (same as Postman).
#   bash scripts/test-events.sh valid      one valid event
#   bash scripts/test-events.sh invalid    one invalid event (ends up in the DLQ after retries)
#   bash scripts/test-events.sh burst 20   20 valid events
source "$(dirname "${BASH_SOURCE[0]}")/_load.sh"
[ -n "${OUT_ApiUrl:-}" ] || die "Run scripts/deploy-all.sh first."
need curl "Install curl."

URL="${OUT_ApiUrl%/}/events"
MODE="${1:-valid}"

send_valid() {
  local id="EVT$(date +%s)$RANDOM"
  curl -s -o /dev/null -w "valid   $id -> HTTP %{http_code}\n" -X POST "$URL" \
    -H "Content-Type: application/json" \
    -d "{\"eventId\":\"$id\",\"eventType\":\"order_created\",\"userId\":\"U$((RANDOM % 900 + 100))\",\"amount\":$((RANDOM % 5000 + 100)),\"timestamp\":\"$(date +%Y-%m-%dT%H:%M:%S)\"}"
}

case "$MODE" in
  valid) send_valid ;;
  invalid)
    id="BAD$(date +%s)"
    curl -s -o /dev/null -w "invalid $id -> HTTP %{http_code}\n" -X POST "$URL" \
      -H "Content-Type: application/json" \
      -d "{\"eventId\":\"$id\",\"eventType\":\"order_created\",\"userId\":\"U999\"}" ;;
  burst)
    for _ in $(seq 1 "${2:-10}"); do send_valid; sleep 0.3; done ;;
  *) die "Usage: test-events.sh valid | invalid | burst [count]" ;;
esac
