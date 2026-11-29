#!/usr/bin/env bash
# Creates (or updates) the WHOLE pipeline in your AWS account:
#   VPC, RDS MySQL, SQS queue + DLQ, 3 Java Lambdas, API Gateway, IAM roles, CloudWatch.
# Then creates the events table and writes frontend/.env.
# Safe to re-run: run it again after any code or config change.
source "$(dirname "${BASH_SOURCE[0]}")/_load.sh"
need aws "Install the AWS CLI v2 and run 'aws configure'."

[ "${DB_PASSWORD:-CHANGE_ME}" != "CHANGE_ME" ] || die "Set DB_PASSWORD in config/config.env first."

echo ">> Checking AWS credentials"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)" \
  || die "AWS credentials not working. Run 'aws configure' or fill the keys in config/config.env."
echo "   Account $ACCOUNT_ID, region $AWS_REGION"

echo ">> Building Lambda code"
bash "$ROOT/scripts/build.sh"

BUCKET="$(echo "${STACK_NAME}-artifacts-${ACCOUNT_ID}-${AWS_REGION}" | tr 'A-Z_' 'a-z-')"
if ! aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  echo ">> Creating S3 bucket for code uploads: $BUCKET"
  if [ "$AWS_REGION" = "us-east-1" ]; then
    aws s3api create-bucket --bucket "$BUCKET" >/dev/null
  else
    aws s3api create-bucket --bucket "$BUCKET" \
      --create-bucket-configuration "LocationConstraint=$AWS_REGION" >/dev/null
  fi
  aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
fi

echo ">> Packaging template"
aws cloudformation package \
  --template-file "$ROOT/infra/template.yaml" \
  --s3-bucket "$BUCKET" \
  --output-template-file "$ROOT/build/packaged.yaml" >/dev/null

echo ">> Deploying stack '$STACK_NAME' (first run takes about 10-15 minutes, mostly the database)"
aws cloudformation deploy \
  --template-file "$ROOT/build/packaged.yaml" \
  --stack-name "$STACK_NAME" \
  --capabilities CAPABILITY_IAM \
  --no-fail-on-empty-changeset \
  --parameter-overrides \
    "Prefix=$PREFIX" \
    "DBUsername=$DB_USERNAME" \
    "DBPassword=$DB_PASSWORD" \
    "DBInstanceClass=$DB_INSTANCE_CLASS" \
    "DBEngineVersion=$DB_ENGINE_VERSION" \
    "AllowedOrigins=$ALLOWED_ORIGINS" \
    "MaxReceiveCount=$MAX_RECEIVE_COUNT" \
  || { echo; echo "Deploy failed. Reasons are listed below:"; \
       aws cloudformation describe-stack-events --stack-name "$STACK_NAME" \
         --query "StackEvents[?contains(ResourceStatus,'FAILED')].[LogicalResourceId,ResourceStatusReason]" \
         --output text | head -15; exit 1; }

echo ">> Saving stack outputs to config/outputs.env"
aws cloudformation describe-stacks --stack-name "$STACK_NAME" \
  --query "Stacks[0].Outputs[].[OutputKey,OutputValue]" --output text \
  | awk -F'\t' '{printf "OUT_%s='\''%s'\''\n", $1, $2}' > "$ROOT/config/outputs.env"
set -a; source "$ROOT/config/outputs.env"; set +a

bash "$ROOT/scripts/init-db.sh"
bash "$ROOT/scripts/frontend-env.sh"

cat <<DONE

==================== DEPLOYED ====================
API URL         : $OUT_ApiUrl
  send events   : POST $OUT_ApiUrl/events
  dashboard data: GET  $OUT_ApiUrl/metrics
CloudWatch      : $OUT_CloudWatchDashboardUrl

Next:
  bash scripts/test-events.sh valid
  cd frontend && npm install && npm run dev      (open http://localhost:5173)
==================================================
DONE
