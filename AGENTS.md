# JobFit

JobFit is a personal job-application tracker with an AI fit analysis: paste a job posting, and the API compares it with a resume version and saves a structured verdict. It is a portfolio project built in public. Version 1 targets 18 January 2027.

## Version 1 scope

1. **Applications:** add, edit and list (company, role, posting URL, source, status, applied date, follow-up date, resume version).
2. **Status history:** every status change is saved with its date. Only allowed moves are accepted (applied → screening → interview → offer or rejected); an illegal jump such as applied → offer is rejected.
3. **Follow-ups:** applications whose follow-up date has arrived this week.
4. **Resume versions:** the text of each resume version sent, linked to the applications that used it.
5. **AI fit analysis:** a posting and a resume version go to an LLM, which returns a structured result (verdict, required skills, matches, gaps, one-line reason) that is saved.
   - The match score is computed in C# from the two skill lists, never by the model.
   - Grounding check: any skill the model says the candidate has must appear in the resume text; anything else is flagged.
   - A repeat request with the same input reuses the saved result (`input_hash`); a daily cap limits model calls.

Not in version 1: reading Gmail, scraping job boards, cover letters, multiple users, a mobile app, charts or dashboards.

## Architecture

| Layer | Choice |
| --- | --- |
| Frontend | Next.js static export (no Node.js server) on a private S3 bucket behind CloudFront with origin access control. A CloudFront Function adds `index.html` to folder paths; detail pages read `?id=` because a static export can't pre-build pages for unknown IDs. |
| Routing | One CloudFront distribution: default → S3, `/api/*` → API Gateway HTTP API with the CachingDisabled and AllViewerExceptHostHeader policies, so the `Authorization` header reaches the API. One origin, so no CORS. |
| API | ASP.NET Core minimal API on .NET 10. One Docker image runs locally and on AWS Lambda through the AWS Lambda Web Adapter. The Lambda is not in a VPC. |
| Database | Aurora DSQL (serverless, PostgreSQL-compatible), IAM auth through the Aurora DSQL Connector for .NET (Npgsql). Local development and tests use PostgreSQL 16. |
| Auth | Cognito user pool (sign-up off) and a JWT authorizer on API Gateway. Tokens are checked before Lambda runs; the API has no login code. |
| AI | Amazon Bedrock Converse API (AWS SDK for .NET). Default model: Amazon Nova 2 Lite through `global.amazon.nova-2-lite-v1:0`; fallback: Nova Lite in-Region. JSON output validated against a C# record. |
| Infrastructure | AWS CDK in C#, Region `ap-southeast-2` (Sydney). |
| CI/CD | GitHub Actions; AWS access through an OIDC role. Deploys run only from `main`. |
| Monitoring | CloudWatch Logs (structured JSON, 14-day retention) and one alarm on API 5xx errors. |
| Evaluation | A Python script that sends 20 labelled postings through the API and reports verdict matches, skill recall, tokens and cost. |

## Repository layout

Folders marked (later) don't exist yet; create them only in their phase.

```
src/JobFit.Api/           ASP.NET Core minimal API
db/migrations/            hand-written SQL migrations (phase 1)
tests/JobFit.Api.Tests/   xUnit + Testcontainers (phase 2)
infra/                    AWS CDK app in C# (later, phase 3)
eval/                     Python evaluation script (later, phase 4)
web/                      Next.js app with its own package.json (later, phase 5)
.github/workflows/        GitHub Actions (phase 2)
docker-compose.yml        API + PostgreSQL 16 for local development
JobFit.slnx               solution file
```

## Commands

```
dotnet build                               # build the solution
dotnet run --project src/JobFit.Api        # run the API locally
dotnet test                                # run all tests (from phase 2)
docker build -t jobfit-api .               # build the API image
docker compose up                          # API + PostgreSQL 16
```

## API

| Method and path | Does |
| --- | --- |
| `GET /health` | Readiness check for the Lambda Web Adapter and the Docker healthcheck; never touches the database |
| `GET /api/applications?status=` | List, filterable by status |
| `POST /api/applications` | Create |
| `PATCH /api/applications/{id}` | Update fields or status (writes a `status_events` row) |
| `GET /api/applications/{id}` | Detail with status history and analyses |
| `GET /api/follow-ups` | Applications due for follow-up this week |
| `GET` / `POST /api/resume-versions` | List or add resume versions |
| `POST /api/applications/{id}/analyses` | Run the fit analysis, or return the saved result for the same input |

## Data model

| Table | Key columns | Notes |
| --- | --- | --- |
| `resume_versions` | id, label, content, created_at | One row per resume sent out |
| `applications` | id, company, role, posting_url, source, status, applied_at, follow_up_on, resume_version_id | Index on (status, follow_up_on) |
| `status_events` | id, application_id, from_status, to_status, changed_at | Insert-only, written in the same transaction as the status update |
| `postings` | id, application_id, raw_text, created_at | The pasted job description |
| `fit_analyses` | id, posting_id, resume_version_id, verdict, result (jsonb), model_id, prompt_version, input_hash, input_tokens, output_tokens, created_at | Unique index on input_hash |

## Database rules (Aurora DSQL compatibility)

- Primary keys are UUIDs generated in C#. No `serial`, identity columns or sequences.
- Migrations are hand-written SQL in `db/migrations/`, applied by a small runner: one DDL statement per transaction, never mixed with data changes.
- Indexes are written `CREATE INDEX ASYNC`; the runner removes `ASYNC` when it targets local PostgreSQL.
- Every write transaction retries on SQLSTATE `40001` (optimistic concurrency) by rerunning the whole transaction.
- No triggers and no `TRUNCATE`. Application code writes `status_events`; test cleanup uses `DELETE`.

## Testing

- xUnit for logic; Testcontainers (PostgreSQL 16 in Docker) for repository and API tests.
- Every allowed and every rejected status move has a test.
- A fake LLM client is used in tests and CI, so automated runs never call Bedrock.

## Security and cost rules

- Never commit secrets, `.env` files, credentials, real job postings or personal data. There are no AWS access keys: GitHub uses OIDC, and DSQL and Bedrock use IAM roles.
- Every AWS component must scale to zero. Never add NAT gateways, VPC interface endpoints, public IPv4 addresses, load balancers, RDS instances or anything else that bills while idle.
- Bedrock: IAM permission for the one model only, limits on input length and output tokens, the daily analysis cap, and API Gateway throttling.
- Don't deploy, run `cdk deploy`, call Bedrock or change anything in AWS without asking first.

## Conventions

- Follow `.editorconfig`; nullable reference types on.
- Minimal API endpoints, small and readable; keep business rules (status transitions, match score, grounding check) in plain C# classes that are easy to unit test.
- Stay inside the current phase's scope. Ask before adding NuGet or npm packages.

## Roadmap

Don't start a phase until the previous one meets its "done when".

1. **Docker and local backend (19–20 Dec 2026):** minimal API with `/health` and the applications endpoints; multi-stage Dockerfile (SDK image builds, `aspnet` image runs, non-root user, `.dockerignore`); Docker Compose (API + PostgreSQL 16, named volume, healthcheck); SQL migrations and the runner. *Done when `docker compose up` starts everything and applications can be created and listed with curl.*
2. **Tests and CI (26–27 Dec):** status transition rules with xUnit tests; Testcontainers integration tests; GitHub Actions restore → build → test → `docker build` on every push and pull request; branch protection on `main`. *Done when a pull request shows green checks and a broken test blocks the merge.*
3. **AWS backend and deploys (29 Dec–3 Jan):** cost guardrails first; CDK app (ECR with a lifecycle rule, DSQL cluster, Lambda from the image, HTTP API with throttling); Cognito and the JWT authorizer; Lambda Web Adapter; DSQL connector with IAM login, a least-privilege database role and the 40001 retry; GitHub Actions deploy job (OIDC → push to ECR → migrations → `cdk deploy`, only from `main`); log retention and the 5xx alarm. *Done when a merge to `main` deploys automatically and a request with a token creates and lists applications in DSQL.*
4. **AI fit analysis and evaluation (offline parts 2–3 Jan if phase 3 is done; Bedrock and evaluation 10–11 Jan 2027):** Bedrock Converse call; prompt returning JSON that matches a C# record, saved with model, prompt version and token counts; match score in C#; grounding check; cost guards; fake LLM client; evaluation script, run with Nova 2 Lite and a Claude Haiku model. *Done when a new posting gets a sensible analysis and both models' evaluation results are in the README.*
5. **Frontend, CloudFront and README (16–17 Jan):** Next.js pages (list, detail with history, follow-ups, resume versions, analysis); static export to S3; CloudFront with origin access control and the `/api/*` behaviour; Cognito managed login (authorization code flow with PKCE); deploy step uploads and invalidates the cache; README with architecture, design decisions, evaluation results, cost and privacy notes. No custom domain in version 1. *Done when you can log in through the CloudFront URL and run an analysis end to end, and a stranger could run the backend locally from the README alone.*
