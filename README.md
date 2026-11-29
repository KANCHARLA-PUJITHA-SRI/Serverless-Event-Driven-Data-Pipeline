# Serverless event pipeline: one-command deployment

Postman or any client → API Gateway → SQS (+ dead-letter queue) → Java Lambda → RDS MySQL, with CloudWatch monitoring and a React dashboard that updates every few seconds.

This zip builds **every step of the original guide** (RDS, queues, DLQ, Lambdas, API Gateway, networking, IAM, CloudWatch, dashboard API) in your own AWS account. You add your account details and a database password, then run one script.

```
client --POST /events--> API Gateway --> SQS main queue --> Lambda event-processor --> RDS MySQL
                                              |  (fails 3 times)
                                              +--> dead-letter queue

React dashboard --GET /metrics (every 5s)--> API Gateway --> Lambda dashboard-api --> SQS counts + MySQL
```

The browser never talks to AWS directly, so no AWS keys exist in the frontend.

## What you need on your computer

| Tool | Why |
|---|---|
| AWS account + credentials | Everything is created there. An IAM user or role with permission to create VPC, RDS, SQS, Lambda, API Gateway, IAM roles, CloudFormation and S3 resources (AdministratorAccess is simplest for a student account) |
| AWS CLI v2 | Runs the deployment |
| JDK 21 and Maven | Builds the Lambda code |
| Node.js 18+ | Runs the dashboard |
| bash and curl | Run the scripts. On Windows use Git Bash or WSL |

## Quick start

1. **Add your AWS account details.** Either run `aws configure` (recommended; it asks for your access key, secret key and region), or paste the keys into `config/config.env`.
2. **Edit `config/config.env`.** Set `AWS_REGION` and `DB_PASSWORD`. Everything else has working defaults.
3. **Deploy everything:**
   ```
   bash scripts/deploy-all.sh
   ```
   The first run takes about 10 to 15 minutes, mostly waiting for the database. It builds the code, creates the stack, creates the `events` table, and writes `frontend/.env`. It ends by printing your API URL.
4. **Send events:**
   ```
   bash scripts/test-events.sh valid
   bash scripts/test-events.sh invalid
   bash scripts/test-events.sh burst 20
   ```
5. **Start the dashboard:**
   ```
   cd frontend
   npm install
   npm run dev
   ```
   Open http://localhost:5173. A valid event shows up within about 5 seconds. The invalid event reaches the red dead-letter card after 3 failed receives plus the visibility timeout delays (a few minutes).

You can also send events from Postman: `POST <API URL>/events`, Body → raw → JSON, using the format in "Event format" below.

## Where to change things

| I want to change... | Edit | Then run |
|---|---|---|
| AWS region, account, profile | `config/config.env` (section 1) | `bash scripts/deploy-all.sh` |
| DB username / password / size / MySQL version | `config/config.env` (section 3) | `bash scripts/deploy-all.sh` |
| Prefix on resource names | `config/config.env` (`PREFIX`) | `bash scripts/deploy-all.sh` (creates a fresh set of resources) |
| Retries before the DLQ | `config/config.env` (`MAX_RECEIVE_COUNT`) | `bash scripts/deploy-all.sh` |
| Allowed dashboard addresses (CORS) | `config/config.env` (`ALLOWED_ORIGINS`) | `bash scripts/deploy-all.sh` |
| Dashboard refresh rate | `config/config.env` (`REFRESH_MS`) | `bash scripts/frontend-env.sh`, restart `npm run dev` |
| Validation rules | `backend/.../EventProcessor.java` | `bash scripts/deploy-all.sh` |
| Table columns | `DbInit.java`, `database/schema.sql`, the SQL in `EventProcessor.java` and `MetricsHandler.java` | `bash scripts/deploy-all.sh` (an existing table is not altered; alter it in MySQL or destroy and redeploy) |
| JDBC connection options | `backend/.../Db.java` | `bash scripts/deploy-all.sh` |
| Dashboard numbers and SQL | `backend/.../MetricsHandler.java` | `bash scripts/deploy-all.sh` |
| Any AWS resource (memory, timeouts, queue retention, instance class, alarms) | `infra/template.yaml` | `bash scripts/deploy-all.sh` |
| Dashboard appearance | `frontend/src/Dashboard.jsx`, `styles.css` | saves live while `npm run dev` runs |

Re-running `deploy-all.sh` is always safe. It only changes what differs.

## Other scripts

| Script | Purpose |
|---|---|
| `scripts/status.sh` | Queue counts plus the JSON the dashboard receives |
| `scripts/redrive-dlq.sh` | Move DLQ messages back to the main queue after fixing a bug |
| `scripts/init-db.sh` | Re-create the table (runs automatically during deploy) |
| `scripts/destroy.sh` | **Deletes everything** including the database, so billing stops |

## What gets created, and how it maps to the original guide

| Original step | Where it is now |
|---|---|
| Phase 1: RDS MySQL and table | `Database` in `infra/template.yaml`; table created by `DbInit.java` through `init-db.sh` |
| Phase 2: SQS main queue and DLQ | `MainQueue`, `DeadLetterQueue` (visibility timeout 180 s, six times the 30 s Lambda timeout) |
| Phase 3: Java Lambda and SQS trigger | `ProcessorFunction`, `QueueToProcessor` (batch size 1, partial batch responses on) |
| Phase 4: Lambda to MySQL | VPC, security groups, `Db.java`; the DB accepts connections only from the Lambda security group |
| Phase 5: API Gateway to SQS | `Api`, `IngestRoute` (`POST /events`), `ApiToSqsRole` |
| Phase 6: CloudWatch | Log groups (14-day retention), a CloudWatch dashboard, and an alarm when the DLQ has messages. A link is printed after deploy |
| Phase 7: React dashboard | `frontend/` plus `GET /metrics` (`DashboardFunction`, `SqsEndpoint`) |
| Phase 8: invalid message and DLQ test | `scripts/test-events.sh invalid` |

Everything runs in a new, separate VPC and uses names starting with your `PREFIX`, so it does not touch resources you created by hand earlier. If you still have those, delete them in the console to avoid paying twice.

## Event format

```json
{ "eventId": "EVT1001", "eventType": "order_created", "userId": "U101",
  "amount": 1500, "timestamp": "2026-09-20T10:00:00" }
```

`eventId` must be unique (it is the primary key). A message missing a field fails validation, is retried, and lands in the DLQ.

## Cost and cleanup

The RDS instance and the SQS VPC endpoint bill by the hour while they exist, even when idle. Run `bash scripts/destroy.sh` when you finish your demo.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| `AWS credentials not working` | Run `aws configure`, or fill the keys in `config/config.env`. For SSO, run `aws sso login` and set `AWS_PROFILE_NAME` |
| Deploy fails on the database with an engine-version error | Set `DB_ENGINE_VERSION` to a specific 8.4 release your region offers (for example `8.4.8`) |
| Deploy fails with "not authorized" | The IAM user needs permission to create the resources listed above |
| `deploy-all.sh` fails at `mvn` | JDK 21 and Maven must be installed, and `java -version` must show 21 |
| Table creation fails | Wait a minute and run `bash scripts/init-db.sh`. Logs: CloudWatch group `/aws/lambda/<PREFIX>-db-init` |
| `/metrics` returns 500 | Look for `METRICS_FAILED` in `/aws/lambda/<PREFIX>-dashboard-api` |
| Dashboard shows a CORS error | Put the exact address you opened (for example `http://localhost:5173`) in `ALLOWED_ORIGINS` and redeploy |
| Dashboard says it has no API address | `frontend/.env` is missing. Run `bash scripts/frontend-env.sh` and restart `npm run dev` |
| Counts look slightly off | SQS counts are approximate and lag a few seconds |

## Security notes

- The database is private (no public access) and reachable only from the Lambda functions.
- The DB password is stored as a Lambda environment variable, which is fine for a prototype. For production, use AWS Secrets Manager.
- `POST /events` and `GET /metrics` are public. Rate limits are set, but add an authorizer before real use.
- Never commit `config/config.env`, `config/outputs.env` or `frontend/.env` (all are in `.gitignore`).
