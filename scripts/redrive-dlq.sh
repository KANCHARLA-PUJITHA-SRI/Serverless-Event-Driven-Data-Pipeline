#!/usr/bin/env bash
# After fixing the cause of a failure, move messages from the DLQ back to the main queue.
source "$(dirname "${BASH_SOURCE[0]}")/_load.sh"
[ -n "${OUT_DlqUrl:-}" ] || die "Run scripts/deploy-all.sh first."

DLQ_ARN="$(aws sqs get-queue-attributes --queue-url "$OUT_DlqUrl" \
  --attribute-names QueueArn --query Attributes.QueueArn --output text)"
aws sqs start-message-move-task --source-arn "$DLQ_ARN"
echo "Redrive started."
