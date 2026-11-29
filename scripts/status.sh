#!/usr/bin/env bash
# Prints queue counts and the JSON the dashboard receives.
source "$(dirname "${BASH_SOURCE[0]}")/_load.sh"
[ -n "${OUT_ApiUrl:-}" ] || die "Run scripts/deploy-all.sh first."

for q in "main:$OUT_MainQueueUrl" "dlq:$OUT_DlqUrl"; do
  echo "== ${q%%:*} queue"
  aws sqs get-queue-attributes --queue-url "${q#*:}" \
    --attribute-names ApproximateNumberOfMessages ApproximateNumberOfMessagesNotVisible \
    --query Attributes --output table
done
echo "== GET /metrics"
curl -s "${OUT_ApiUrl%/}/metrics"; echo
