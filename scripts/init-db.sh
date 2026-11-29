#!/usr/bin/env bash
# Creates the events table by invoking the db-init Lambda (the database is private, so this
# runs from inside the VPC). Safe to run repeatedly.
source "$(dirname "${BASH_SOURCE[0]}")/_load.sh"
need aws "Install the AWS CLI v2."
[ -n "${OUT_DbInitFunctionName:-}" ] || die "Run scripts/deploy-all.sh first."

echo ">> Creating the events table"
for attempt in 1 2 3; do
  RESULT="$(aws lambda invoke --function-name "$OUT_DbInitFunctionName" \
              --cli-binary-format raw-in-base64-out --cli-read-timeout 120 \
              --payload '{}' "$ROOT/build/db-init-response.json" --output json)"
  if echo "$RESULT" | grep -q FunctionError; then
    echo "   attempt $attempt failed:"; cat "$ROOT/build/db-init-response.json"; echo
    sleep 15
  else
    echo "   $(cat "$ROOT/build/db-init-response.json")"; exit 0
  fi
done
die "Table creation failed. See CloudWatch log group /aws/lambda/$OUT_DbInitFunctionName"
