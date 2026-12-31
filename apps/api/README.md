# DentLegal API (Laravel)

The system of record for Project 1 (PROJECT1_PLAN.md §2, §3, §4): REST API `/api/v1` for the dentist app and the web dashboard, data ownership, permissions, the case state machine, the knowledge-base lifecycle, and orchestration of the AI work done by **ai-svc** (the Python service: OCR, PII masking, embeddings, hybrid retrieval, Claude, citation verification; decision D1).

## Stack

| Concern | Choice |
|---|---|
| Runtime | PHP 8.4 in production (the lock file is resolved for 8.3+), Laravel 12 |
| Database | PostgreSQL 17 + `pgvector` + `pg_trgm`, Arabic full-text search |
| Queues, cache, sessions, rate limits | Redis, Laravel Horizon |
| Auth | Sanctum: 30-day tokens with the `dentist` ability for the app; Sanctum SPA cookie sessions + mandatory TOTP two-factor for the dashboard |
| Roles | `spatie/laravel-permission`: `dentist`, `lawyer`, `admin` |
| API docs | `dedoc/scramble` at `/docs/api` (local environment only) |
| Quality | PHPUnit 11 against real PostgreSQL, Larastan level 6, Pint |

## Structure

```
app/
  Support/              cross-cutting: API errors (one JSON envelope), Saudi phone numbers, PII pattern masker
  Http/Middleware/      X-App-Version check (426 for old app builds)
  Modules/
    Identity/           users, invitations, password sign-in and activation codes, OTP (off), profile, consents, devices
    Audit/              append-only audit log (database trigger blocks UPDATE/DELETE)
    Nda/                «اتفاقية عدم الإفصاح»: versions written by the admin, append-only acceptances, the `nda` gate (docs/nda-api.md)
    Cases/              cases, DL-YYYY-NNNN codes, state machine, policy
    Knowledge/          sources, versions, chunks (pgvector), publish/archive lifecycle, «نص المادة» endpoint
    Ai/                 typed port to ai-svc (retrieve, mask, consult, case analyze/draft, extract, ingest) with retries
    Notifications/      push port (log, FCM HTTP v1) and the «رد معتمد جاهز» push
    Feedback/           ratings, app feedback, usage stats and the nightly roll-up
    Admin/              admin API: dentist and lawyer invites, account activation
    Review/             lawyer review: queue, claim, versions with citation checks, internal notes, approval
    Consultations/      «المستشار القانوني الذكي»: threads, questions, queued answers
    Documents/          case uploads: type checked by bytes, encrypted at rest (per-file key wrapped by a master key)
    Pipeline/           queued case pipeline (extract → analyze → draft → ready), AI run records, analyses, drafts
```

Each module keeps `Models`, `Enums`, `Actions` (one class per business operation, used by controllers, jobs and tests), `Policies` and `Http` (controllers, form requests, resources). Controllers stay thin; every state change goes through an action that runs in a database transaction and writes the audit log.

## What is built (and tested)

| Story | Status |
|---|---|
| S0.6 Laravel skeleton | Modules, Sanctum, Horizon, permissions, Scramble, error envelope, rate limits, strict models |
| Password sign-in (6 Dec 2026) | No SMS or email provider. `POST /auth/activate` (phone + the admin's activation code + a new password) creates the account or, for an existing dentist, sets a new password and revokes every token; `POST /auth/login` takes a phone in any format or an email + password. Codes: 8 characters without look-alikes, bound to the phone, stored as an HMAC keyed with `APP_KEY`, single-use, 30 days (3 days for «رمز دخول جديد», `POST /admin/users/{user}/access-code`). Same answer for wrong, unknown and disabled accounts; dummy bcrypt check for equal timing; 10 failures per identifier per hour. Invites return the code or link once to the admin and are sent by SMS or email only when a real provider is configured |
| S5.1 OTP auth API (off: `AUTH_OTP=false`) | Invitation-only, HMAC-hashed 6-digit codes, 5-minute expiry, 5 attempts then burnt, resend 60 s, 5/h per phone, 20/h per IP, review number with a fixed code (config-guarded), SMS port with a log driver |
| S5.2 (part) | First login accepts the invitation and creates the dentist; profile completion; versioned, append-only consents |
| S5.6 (part) | Roles seeded, ownership policy (other users' cases return 404), audit service + append-only table |
| S3.1 Case API | Create, list (cursor pagination, status filter), show; 6-state machine with 409 on invalid transitions; atomic yearly codes; typed facts pattern-masked before storage and encrypted at rest |
| S1.4 KB schema | `knowledge_*` tables, HNSW / GIN / trigram partial indexes on active chunks, generated Arabic `tsvector`, one active version per source, active chunks must be embedded |
| S1.5 (Laravel side) | Publish archives the previous version and switches chunks in one transaction |
| ai-svc client | `AiService` port + HTTP adapter: retrieve, mask, consult, analyzeCase, draftCase, extractDocument, ingestSource (service token, per-route timeouts, retries on 5xx/connection errors only) |
| S3.2 Documents | Upload (PDF, JPEG, PNG by magic bytes; ≤ 20 MB; ≤ 15 per case; only while the case is a draft) and delete. Files are encrypted with XChaCha20-Poly1305 under a per-file key wrapped by `DOCUMENT_MASTER_KEY`, with the document id bound in, so a file can't be swapped onto another row |
| S3.8 Pipeline | `POST /cases/{id}/analysis` (consent `ai_processing`, ≥ 1 document, 10/day, `Idempotency-Key`, one run per case at a time) queues a chain on the `ai` queue: extract + mask (only masked text is stored) → analysis → draft → `ai_ready`. Overload and network errors retry with backoff; refusals and invalid output fail the run and the case with a code. A retry skips documents already extracted. Every Claude call is an `ai_runs` row with its sources |
| Results | `GET …/analysis/status` (steps, progress), `GET …/analysis`, `GET …/draft` (placeholders rendered: dentist name, licence, «المريض (الرمز P-…)»), `POST …/submit-review` (consent `lawyer_access`; case → `lawyer_review`) |
| S2.6 Consult API | Suggested questions (config), threads list (cursor), thread with messages, ask (new thread or follow-up) → 202 with the pending answer, poll `GET /consultation-messages/{id}`. Questions are pattern-masked before storage, then NER-masked by ai-svc with the thread's placeholder numbering before Claude sees them; the last 3 answered turns go as history. Consent `ai_processing`, 20/hour and 100/day per dentist, one open question per thread (409 `answer_pending`), `Idempotency-Key`. Answers are `answered` / `refused` (with the reason, no Claude call when retrieval is weak) / `failed` (with a code); only verified, cited sources are returned. Answers are stored encrypted |
| S5.7 Dashboard auth | Cookie session (`GET /sanctum/csrf-cookie`, then `POST /login`), `POST /two-factor-challenge` (TOTP or a one-time recovery code; the pending login expires after 5 min), `GET /user`, `POST /logout`. Invite links: `GET /invitations/{token}`, `POST /invitations/{token}/accept` sets the password and starts enrolment (QR URI + 8 recovery codes shown once), `POST /user/confirmed-two-factor-authentication` turns it on. The `two_factor` middleware closes every lawyer and admin route until a code was checked in this session, and refuses API tokens. Throttled 5/min per email + IP and per user + IP; 2 h idle timeout (`SESSION_LIFETIME`). TOTP is RFC 6238 in `Identity/TwoFactor/Totp.php` (tested against the RFC vectors), so no Fortify: its current version pulls in passkey/WebAuthn packages we don't use |
| S4.2–S4.4 Lawyer review | `/api/v1/lawyer/reviews` (tabs `unclaimed` / `mine` / `approved`, counts), detail (case, masked documents as D refs, the AI run's sources as S refs with scores, all versions, quality checks, internal notes), atomic claim (409 `already_claimed`), save an edited version (new immutable version; each citation re-checked against its source or document page; legal claims without a valid source flagged), internal notes (never shown to the dentist), approve (locks the version, case → `approved`, `DraftApproved` event for the push notification; unverified citations need `confirm_warnings`). Only the claiming lawyer edits; the dentist keeps seeing the AI draft until approval, then the approved version |
| S7.1 Users & invites | `/api/v1/admin/dentists`, `/lawyers` (accounts plus pending invitations, masked phones, case / consultation counts, lawyers' review load and average review time), invite a dentist (returns an activation code and a ready WhatsApp message; the dentist activates in the app) or a lawyer (returns a one-time link to set a password and enrol two-factor; the licence and firm go to the lawyer profile), resend (60 s cooldown; a new link replaces the old one), activate / deactivate (revokes API tokens and sessions; disabled dashboard users are refused on the next request) |
| S1.5 Knowledge admin | Sources with versions, upload a PDF for an existing or a new source → `uploaded` → queued ingestion by ai-svc (`ingest` queue) → `review` with the ingestion report (or `failed` with the reason), chunk preview, publish (atomic switch), archive, re-index with another extraction method |
| Queues | Horizon supervisors for `default`, `consent` (Dental Consent), `ai` (Claude calls, up to 15 min) and `ingest` (up to 30 min) on a `redis-long` connection whose `retry_after` stays above the job timeouts |
| S6.1–S6.2 Ratings & feedback | `POST /ratings` (upsert: the last rating wins; only the dentist's own answers, analyses and the AI or approved draft versions), `POST /feedback` (category, screen, platform, app version). Free text is pattern-masked and stored encrypted |
| S7.3 Admin views | `/api/v1/admin/ratings` and `/feedback` with filters and `?format=csv` (UTF-8 with BOM for Excel, formula cells neutralised), `PATCH /feedback/{id}` status |
| S7.4 AI runs | `/api/v1/admin/ai-runs?run_type=&problems=1&from=&to=`: the latest 500 `ai_runs` rows (metadata only: model requested and served, fallback, tokens, cost, latency, citation validity, refusal or error, request id, case code for analysis and draft runs) and a summary of the whole filtered set (runs, cost, tokens, latency p50/p90, citation validity, fallbacks, errors). Read-only; the dashboard page is «سجل الذكاء الاصطناعي» |
| S6.3 Usage stats | `/api/v1/admin/stats/overview?range=7d\|30d`: active and invited dentists, answers and refusal rate, cases, drafts generated and approved, useful % per type, submit → draft p50/p90, citation validity, AI cost, daily series. `stats:roll-up` runs nightly at 00:20 Riyadh (`--days=N` back-fills); the schedule needs `php artisan schedule:work` (or cron) on the server |
| Original documents | `GET /documents/{id}/view-url` (dentist, own case) and `GET /api/v1/lawyer/documents/{id}/view-url` (only the lawyer who claimed the case) return a 5-minute signed link that streams the decrypted file with `no-store` and a sandboxing CSP. Issuing and opening are audited |
| S5.5 Push | `DraftApproved` → queued «رد معتمد جاهز» to each of the dentist's devices: generic text with the case code, payload `{type: draft_approved, case_id}`; dead tokens are cleared. `PUSH_DRIVER=log` until the Firebase project exists, then `fcm` with the service-account JSON at `FCM_CREDENTIALS` (FCM HTTP v1; the OAuth token comes from an RS256 JWT, cached 50 min) |
| S4.6 Citation sample | Every citation in an AI answer, analysis or AI draft is stored as a row in `citations` (claim and quote encrypted). `GET /api/v1/lawyer/citation-samples` draws a stratified random batch of 30 verified regulation citations (10 per route) when fewer than 10 sampled rows are still unjudged; `POST …/{id}/verdict` records correct / incorrect with an optional note. The lawyer-judged accuracy (pilot KPI ≥ 95%) shows as `citation_accuracy_lawyer` in the admin stats. `citations:backfill` records output stored before the table existed (safe to rerun) |
| S9.3 Security | Security headers on every response, CORS for the dashboard origin only, a throttle on every route (tested), no `/storage` route, Horizon for admins with two-factor only, `TRUSTED_PROXIES` for Caddy, `php artisan security:check` for deploys. Checklist: [`docs/security/owasp-api-top10.md`](../../docs/security/owasp-api-top10.md) |
| S9.2 Retention | `retention:purge` nightly at 01:10 Riyadh (`--dry-run` counts only): OTP codes after 24 h, tokens unused for 30 days, `ai_runs` after 12 months, audit rows after 2 years (the trigger allows exactly that and nothing newer), and accounts deleted more than `RETENTION_ACCOUNT_GRACE_DAYS` (7) ago: cases with their encrypted files, analyses, drafts, notes, consultations, ratings, feedback, consents, devices and profile are removed and the user row is emptied to a tombstone so audit references stay valid. The case-data end-of-pilot rule waits for D18 |
| AI credits (8 Dec 2026) | Every dentist has a one-time allowance (`CREDITS_DEFAULT_ALLOWANCE`, 1000 credits; 1 credit = $0.01 of Claude cost, stored as integer micro-USD) plus add-on packs the admin grants after payment outside the app; the allowance is used first. Before a request the maximum is held (consult 75, case 400 covering analysis + draft); the request is refused with 402 `credits_exhausted` when the available balance can't cover it. ai-svc receives `budget_usd` and checks the worst-case cost before every Claude call. Afterwards the exact cost is charged (never more than the hold) and the rest released; refusals and failures are recorded with their cost but waived. Ledger `credit_transactions` (allowance / addon / usage) links to its `ai_runs` rows. Dentist: `GET /me/credits`, `/me/credits/history`. Admin: `GET\|PATCH /admin/dentists/{id}`, `PUT …/credits/allowance`, `POST …/credits/addons`, `GET …/credits/history`, `/admin/addon-packs` |
| AI settings (9 Dec 2026) | `GET /admin/ai-settings`, `PUT /admin/ai-settings/{use}`: the Claude model (Opus 5.5, Fable 5.2, Sonnet 5.5, Haiku 5.5; list in `config/dentlegal.php` `ai.models`) and effort (low … max) for each use: `consult`, `case_followup`, `case_analysis`, `case_draft`, `kb_transcribe`. Stored in `ai_settings`, cached, audited; every ai-svc request carries the current choice as `llm`, so a change applies to the next request. ai-svc prices each call at its model's rates, so credits charge the real cost |

| Live answers and case questions (10 Dec 2026) | The consultant job asks ai-svc to stream; the answer text written so far is cached for 5 minutes and returned as `partial_text` on the pending answer (`GET /consultation-messages/{id}`, polled every second). `GET/POST /cases/{case}/questions`: follow-up questions on an analysed case (409 `analysis_required` before), one thread per case that continues the case's placeholder numbering, kept off the general consultant list; ai-svc gets the case facts, the analysis summary and its sources; the model and effort are the `case_followup` setting; credits as a consultation, shown as `case_ask` |
| Batch transcription (10 Dec 2026) | Knowledge-source pages that need Claude go through the Message Batches API at half price (`KB_BATCH_TRANSCRIPTION`, on by default). The ingest job keeps the batch id on the version and checks every 2 minutes until ai-svc has the transcriptions; after 25 hours the version fails with `batch_timeout`. The transcription cost is in the version's ingest report |
| AI costs, spend limit, review times (10 Dec 2026) | `GET /admin/ai-costs?range=7d|30d|90d`: spend by day (Riyadh), by use, by model and top dentists, token mix and cache hit rate. `GET/PUT /admin/ai-spend-limit`: the daily limit (default `AI_DAILY_COST_ALERT_USD`, stored in `app_settings`, audited); `ai:spend-alert` runs every 15 minutes and emails `AI_HEALTH_RECIPIENTS` (and the webhook) once at 80% and once at 100% each day. It alerts only: dentists are capped by their credits. `GET /admin/stats/review-times`: hours from submission to claim and to approval (p50/p90), the queue now and per lawyer |
| Ratings → runs → evals (10 Dec 2026) | Each rating in `GET /admin/ratings` carries its `ai_run_id`; `GET /admin/ai-runs?id=` shows that run. `GET/POST/DELETE /admin/eval-candidates`: an admin writes a synthetic version of a poorly rated question with the expected articles; `GET /admin/eval-candidates/export` downloads them as `feedback_v1.yaml` for `tests/eval/datasets` |

| Load test (10 Dec 2026) | `php artisan loadtest:consultations --workers=16 --requests=40 --credits=5000`: forked processes ask questions at once for synthetic dentists (half are double taps with the same Idempotency-Key) against the real database and Redis, with the AI step simulated. Then it checks: no credits left held, usage within the balance, the ledger matches each account, every hold closed, one question per key; exit 1 on a failure. Refuses production unless `--scratch`, which wipes and uses the separate `dentlegal_loadtest` database (`DB_LOADTEST_DATABASE`) with its own cache prefix. Admins run it that way from the dashboard at «اختبار الحمل» (`/admin/load-tests`), one run at a time, with the results kept in `load_test_runs`. First run (10 Dec, this container): 640 requests, 308 req/s, p95 173 ms, all checks OK |

176 tests: `php artisan test`.

Next: the approved draft as PDF (S4.5, Should; needs a PDF library) and the mobile app's real API layer, the knowledge-base ingestion job (S1.5), push notifications.

## Run locally

Requirements: PHP 8.3+ with `pdo_pgsql`, `redis`, `intl`, `sodium`; PostgreSQL 16/17 with pgvector; Redis.

```bash
cp .env.example .env && composer install && php artisan key:generate
```

Create the database and enable the extensions once (needs a superuser; the app role doesn't):

```bash
sudo -u postgres psql -c "CREATE ROLE dentlegal LOGIN PASSWORD 'dentlegal'" -c "CREATE DATABASE dentlegal OWNER dentlegal" -c "CREATE DATABASE dentlegal_test OWNER dentlegal"
```

```bash
for db in dentlegal dentlegal_test; do sudo -u postgres psql -d $db -c "CREATE EXTENSION IF NOT EXISTS vector; CREATE EXTENSION IF NOT EXISTS pg_trgm;"; done
```

```bash
php artisan migrate --seed && php artisan db:seed --class=DemoSeeder
```

```bash
php artisan serve
```

The demo seeder (never in production) creates the same synthetic dentist as the app's fake mode, `+966551234417`, an open invitation for `+966551111111`, and three cases. With `SMS_DRIVER=log` the OTP is written to `storage/logs/sms-*.log`.

Quick check:

```bash
curl -s -X POST localhost:8000/api/v1/auth/otp/request -H 'Content-Type: application/json' -H 'Accept: application/json' -H 'X-App-Version: 1.0.0' -d '{"phone":"0551234417"}'
```

## Quality gates (also in CI: `.github/workflows/backend.yml`)

```bash
vendor/bin/pint --test
```

```bash
vendor/bin/phpstan analyse
```

```bash
php artisan test
```

## Conventions

- **Errors:** always `{ "error": { "code", "message", "details" } }`; `message` is Arabic and safe to show. Validation errors also include Laravel's `errors` map.
- **Ids:** UUID v7 for user-facing entities, bigserial for logs and chunks.
- **Privacy:** no raw patient identifiers are stored. Typed facts are pattern-masked on write; documents are masked by ai-svc before storage; logs and audit metadata never hold case text, codes or tokens. Only synthetic data in seeds, factories and tests.
- **Time:** UTC everywhere; the clients format Hijri and Gregorian dates.
