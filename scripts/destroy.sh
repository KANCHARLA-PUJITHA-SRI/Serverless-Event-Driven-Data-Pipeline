#!/usr/bin/env bash
# Deletes EVERYTHING this project created (database included) so billing stops.
source "$(dirname "${BASH_SOURCE[0]}")/_load.sh"
need aws "Install the AWS CLI v2."

read -r -p "This deletes stack '$STACK_NAME' including the database and all stored events. Type DELETE to continue: " ANS
[ "$ANS" = "DELETE" ] || die "Cancelled."

aws cloudformation delete-stack --stack-name "$STACK_NAME"
echo ">> Waiting for deletion (several minutes)"
aws cloudformation wait stack-delete-complete --stack-name "$STACK_NAME"
rm -f "$ROOT/config/outputs.env" "$ROOT/frontend/.env"

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="$(echo "${STACK_NAME}-artifacts-${ACCOUNT_ID}-${AWS_REGION}" | tr 'A-Z_' 'a-z-')"
read -r -p "Also delete the code-upload bucket $BUCKET? (y/N) " B
if [ "$B" = "y" ] || [ "$B" = "Y" ]; then aws s3 rb "s3://$BUCKET" --force; fi
echo "Done."
