# DentLegal production runbook

For whoever operates DentLegal after handover. Steps marked **(after S0.4)** use the production Compose file and
deploy workflow, which are set up together with the VPS.

## 1. Contacts and accounts

| Role | Who | Reach |
|---|---|---|
| Technical owner | Abdelrahman | _(phone / email at handover)_ |
| Client contact (decisions, user notices) | _(client)_ | _(at handover)_ |
| Reviewing lawyer | _(client)_ | _(at handover)_ |

| Account | Used for | Holder |
|---|---|---|
| Hostinger (hPanel) | VPS, snapshots, firewall | client, with Abdelrahman as a user |
| Domain / DNS | `<domain>`, `api.`, `portal.` | client |
| GitHub repository | code, CI, deploy | client (owner), Abdelrahman |
| Anthropic Console | AI keys per workspace, spend limits | client |
| Email provider (D17) | dashboard invitations | client |
| Off-site backup bucket (D29) | encrypted nightly backups | client |
| Firebase | push notifications | client |
| Error tracking and uptime (D14) | alerts | client, alerts to both |
| Apple / Google developer | app releases | client |

Secrets live in the password manager shared by the client and Abdelrahman, never in git, chat or email. The document
encryption key and the backup age key are also kept offline: **without the document key, stored documents can't be
read**.

## 2. Production layout

One Hostinger KVM 8 VPS, Ubuntu 24.04, Docker Compose under `/srv/dentlegal` (PROJECT1_PLAN.md §8.3):

| Container | Role |
|---|---|
| `caddy` | TLS (Let's Encrypt), the only service with open ports (80/443); serves the dashboard and landing page builds |
| `app` | Laravel API |
| `horizon` | queues: `default`, `consent` (Dental Consent), `ai` (consultations, analysis, drafts), `ingest` (knowledge sources) |
| `scheduler` | `schedule:work`: stats roll-up 00:20, retention purge 01:10 (Riyadh) |
| `ai-svc` | masking, retrieval, Claude calls, OCR; models in memory (about 5 GB) |
| `postgres` | PostgreSQL 17 with pgvector |
| `redis` | queues and cache |

Documents are stored encrypted per file under `/srv/dentlegal/documents`. Host access: SSH key only, user `deploy`,
`ufw` allows 22/80/443, `fail2ban` on.

Health: `https://api.<domain>/up` (Laravel), `/health` on ai-svc inside the network; the uptime check calls the API
and the portal login page every minute.

## 3. Routine

| When | What | How |
|---|---|---|
| Every 5 min | host alarm | `infra/ops/host-alert.sh` from cron |
| Nightly 02:30 | encrypted backup off the server | `infra/ops/backup.sh` from cron; failures post to the alert channel |
| Nightly | stats roll-up, retention purge | scheduler container |
| Daily 07:40 | AI health digest email (refusals, citation validity, cost, failures; flagged days also go to the alert channel) | scheduler: `ai:health-digest` |
| Daily 07:45 | security digest email (security events of the last 24 hours) to the holders of `admin.security.view` | scheduler: `security:digest` |
| Every 5 min (GitHub may delay) | uptime: hosts, deep health check, TLS expiry | `.github/workflows/uptime.yml` (§6a) |
| Every 15 min | AI usage spikes per user | scheduler: `security:scan-ai-usage` |
| Weekly | eval run, AI cost and refusal review | `python -m app.eval run …` on staging; admin page «سجل الذكاء الاصطناعي» |
| Weekly | citation sample | the lawyer judges the sample in «عينة الاستشهادات»; accuracy shows on the admin overview |
| Monthly | restore test into staging | `infra/ops/restore.sh`, recorded in `infra/ops/README.md` |
| Monthly | dependency and security updates | CI audits; `apt upgrade` on the host with a snapshot first |
| Before each release | Hostinger snapshot | hPanel → VPS → Snapshots |

## 4. Deploy **(after S0.4)**

- **Staging:** every merge to `main` deploys automatically.
- **Production:** create a `v*` tag; the deploy job waits for approval in the GitHub `production` environment.

Before approving:

1. CI is green on the tagged commit, and the dashboard smoke test passed against staging (`apps/portal/e2e/README.md`).
2. Take a Hostinger snapshot.
3. If the release has a migration, read it. Migrations run with `php artisan migrate --force` during the deploy.

After the deploy:

```bash
curl -fsS https://api.<domain>/up
```

```bash
docker compose -f /srv/dentlegal/compose.yaml ps
```

```bash
docker compose -f /srv/dentlegal/compose.yaml exec app php artisan security:check
```

Then sign in to the portal and open the admin overview.

**Rollback:** redeploy the previous tag. If a migration changed data, restore the snapshot taken before the release
(this loses anything written since; tell the client first).

## 5. Common tasks

All commands run on the VPS as `deploy`, from `/srv/dentlegal`. `dc` stands for
`docker compose --project-directory /srv/dentlegal` (it reads `COMPOSE_FILE` from `.env`).

| Task | Command / place |
|---|---|
| See logs | `dc logs --since 1h app horizon ai-svc` (logs never contain document text or prompts) |
| Failed jobs | Horizon at `https://api.<domain>/horizon` (admins with two-factor only) |
| Retry a failed case | the dentist taps retry in the app, or `dc exec app php artisan queue:retry <id>` |
| Restart one service | `dc restart ai-svc` |
| Check configuration | `dc exec app php artisan security:check` |
| Disable a user | admin portal → «الأطباء» or «المحامون» → «إيقاف» (signs them out everywhere) |
| Invite a dentist or lawyer | admin portal → «دعوة طبيب» / «دعوة محامٍ»; the activation code or link appears once, to send by WhatsApp (no SMS or email provider) |
| New code or link for an unused invitation | the row → «رمز جديد» (dentist) or «رابط جديد» (lawyer); the old one stops working |
| Dentist forgot their password | the dentist's row → «رمز دخول جديد» (valid 3 days); the dentist uses it in «لديّ رمز تفعيل» and is signed out of other devices |
| Lawyer lost two-factor | the lawyer uses a recovery code; if none is left, an admin disables and re-invites the account |
| New regulation edition | admin portal → «قاعدة المعرفة» → «رفع إصدار جديد», check the chunks, then «نشر الإصدار» |
| Retention purge dry run | `dc exec app php artisan retention:purge --dry-run` |

## 6. Alerts and what to do

| Alert | Likely cause | Action |
|---|---|---|
| Uptime: API or portal down | container stopped, disk full, VPS down | `dc ps`; `df -h`; restart the stopped service; hPanel if the VPS is unreachable |
| Host: disk over the limit | logs, old images, documents growth | `docker system prune` (images only), check `/srv/dentlegal/documents` size, add disk in hPanel |
| Host: memory | ai-svc models plus load | `dc restart ai-svc`; if it repeats, look at traffic and OCR jobs |
| Backup failed | bucket key, network, disk | run `infra/ops/backup.sh` by hand and read the error; a missed night is acceptable once (RPO 24 h) |
| Many `ai_unavailable` runs | Anthropic outage or spend limit | Anthropic status page and Console spend limit; cases retry, consultations show a friendly error |
| Refusal rate or cost jump | knowledge source archived, prompt change, abuse | admin «سجل الذكاء الاصطناعي» with «المشكلات فقط»; check «قاعدة المعرفة» has an active version of each source |

## 6a. Uptime and security monitoring

**Alert channel.** Everything posts `{"text": "..."}` to one incoming webhook: the server's `ALERT_WEBHOOK_URL`
(`app.env`, used by the backend and `infra/ops`) and the GitHub secret of the same name (used by the uptime workflow).
Slack and Mattermost take the URL as is; for Discord append `/slack` to the webhook URL; Google Chat and Teams
incoming webhooks also accept `{"text"}`. Test it: `infra/ops/host-alert.sh --test` on the server.

**Uptime («مراقبة التوفر»).** `.github/workflows/uptime.yml` runs every 5 minutes (GitHub can start scheduled runs
late or skip some under load: expect 5-15 minutes). It checks every URL in the repository variable `MONITOR_URLS`
(3 attempts, 10 s apart), the deep health check `MONITOR_HEALTH_URL` with the `MONITOR_HEALTH_TOKEN` secret, and the
TLS certificate of every https host. It alerts only on a change: a target goes down (after all retries), comes
back (with the downtime), or a certificate has under 14 days left (once a day per host). The state between runs is
a small JSON file in the Actions cache (newest 5 copies kept). A new incident also fails that one run, so GitHub's
failure e-mail reaches the repo's watchers even without a webhook (`MONITOR_FAIL_ON_ALERT=false` turns that off).
Without `MONITOR_URLS` the run prints a notice and passes; without the webhook secret alerts are printed only.

**Deep health check.** `GET https://api.<domain>/api/v1/health` with header `X-Health-Token: <HEALTH_TOKEN>`. 200
when every component is ok, 503 otherwise; the body is only `ok`/`fail` per component: `db`, `redis`, `queue`
(Horizon running and no queue over `HEALTH_MAX_QUEUE_BACKLOG`, default 500 waiting jobs), `ai` (ai-svc `/v1/health`
with its database), `docgen` (`/health`), `disk` (free space on `DOCUMENTS_ROOT` at least
`HEALTH_MIN_FREE_DISK_RATIO`, default 10%). Without `HEALTH_TOKEN` the route answers 404. The admin page
«الأمان والمراقبة» runs the same check from the server.

**Security events.** The backend records `security_events` (append-only, like `audit_logs`; kept 2 years) and posts
high-severity ones to the alert channel at once, at most one message per event type per 15 minutes (the next message
says how many were held back). Thresholds are in `config/dentlegal.php` → `security`; windows are 10 minutes.

| Event | Raised when | Severity | What to do |
|---|---|---|---|
| `login_failures_ip` | 10 failed sign-ins (app or portal, any accounts) from one IP | high | password spraying: look at the IP in «الأمان والمراقبة»; if it continues, block it in `ufw`/hPanel; fail2ban covers SSH only |
| `account_locked` | 5 failed sign-ins (or wrong 2FA codes) for one login | medium; high from the 3rd lock in 24 h | the account is closed for 5, 10, 20… up to 60 min and reopens on its own; the user is told so in the app/portal. Repeated locks of a real account: call the user; if they did not try, have the admin issue a new access code (dentists) or reset the portal account |
| `two_factor_failures` | 5 wrong 2FA codes for one portal user (the password was right) | high | treat the password as known to someone else: disable the account in the portal, contact the person, re-invite after a password change |
| `recovery_code_used` | a 2FA recovery code was used | medium | confirm with the person; ask them to re-enrol if they lost the phone |
| `code_brute_force` | 5 wrong activation / staff / OTP / app-lock codes for one phone or account, or from one IP | high | someone is guessing codes: issue a fresh code to the real user, block the IP if it continues |
| `access_denied_burst` | 30 answers 401/403 to one user or IP | medium | a misconfigured client or someone probing other users' ids; check the user, disable the account if it is not a bug |
| `new_device` | a portal sign-in from a browser/OS never seen for that user (no geo-IP; version numbers ignored) | medium (admins), low (lawyers) | confirm with the person when unexpected |
| `password_reset` | an access code issued or a dentist password reset | low | none unless unexpected |
| `admin_role_changed` | an admin invited, joining, revoked, switched on/off, or an admin role changed | high | confirm the change with a super admin; undo it in «المشرفون والصلاحيات» if nobody made it |
| `ai_settings_changed` | AI model settings or the spend limit changed | medium | confirm with the admin |
| `content_published` | NDA, knowledge source or consent template published | low | none (already in the audit log) |
| `ai_usage_spike` | one user's AI usage over 300 credits in an hour or 1,500 in 24 h (`SECURITY_AI_SPIKE_CREDITS_*`) | medium; high at twice the threshold | look at the dentist's credit history; a stolen token: disable the account (revokes tokens) |

**Uptime alerts.**

| Alert | Action |
|---|---|
| `توقف: api` / `deep-health` | §6 «Uptime: API or portal down»; the deep check's message names the failing components (`fail: redis, queue`) |
| deep-health `queue` | `dc ps horizon`, `dc logs --tail=100 horizon`; `dc restart horizon`; a long backlog: look at «Horizon» (admin) |
| deep-health `ai` / `docgen` | `dc logs --tail=100 ai` (or `docgen`), `dc restart ai` |
| deep-health `disk` | §6 «Host: disk over the limit» |
| `شهادة TLS ... تنتهي` | Caddy renews 30 days ahead, so this means renewal failed: `dc logs caddy | grep -i acme`; check DNS still points here and ports 80/443 are open |
| `عاد للعمل` | none; note the downtime |

## 7. Security incident (PROJECT1_PLAN.md §9.9)

1. **Detect:** an alert, an error report, a user report or something odd in the audit log.
2. **Contain** (minutes, not hours):
   - disable affected accounts in the admin portal (this revokes their tokens);
   - rotate any exposed secret: the Anthropic key in the Console, `.env` values on the VPS, then `dc up -d`;
   - block an abusive IP in `ufw` and hPanel's firewall.
3. **Assess** from the audit log: who did what and when (`audit_logs` table; read-only by design), and from
   «الأمان والمراقبة» (`security_events`): failed sign-ins, locks and new devices around the time.
4. **Notify the client within 24 hours** with the facts known. The client notifies SDAIA within 72 hours where PDPL
   requires it, and the affected users without undue delay.
5. **Recover:** fix, redeploy, restore from backup if data was damaged (`infra/ops/README.md`).
6. **Post-mortem within 5 working days:** timeline, cause, fixes and who owns them.

Never send case content, documents or patient details in an incident message; refer to case codes only.

## 8. Restore after losing the server

Targets: RPO 24 h, RTO 4 h.

1. Create a new VPS of the same size (or restore the latest Hostinger backup, if the account is intact).
2. Install Docker, clone the repository, put back the `.env` files and the document key from the password manager.
3. Restore the latest off-site backup: `infra/ops/restore.sh` into the new database and `/srv/dentlegal/documents`.
4. Start the stack, run `security:check`, point DNS at the new IP, check the uptime monitor turns green.
5. Open one case document in the portal to prove the documents decrypt.

## 9. Handover checklist (S9.6)

- [ ] Production deployed from a tag; sources indexed and published; smoke test passed against production.
- [ ] Every credential in section 1 belongs to the client, with Abdelrahman added where needed.
- [ ] Rotated at handover: `APP_KEY` is **not** rotated (it would invalidate encrypted columns); rotated: Anthropic
      keys, database and Redis passwords, the ai-svc service token, deploy SSH key, bucket key.
- [ ] Backup key and document key held offline by both the client and Abdelrahman.
- [ ] A test alert received from the host alarm, the uptime check and error tracking.
- [ ] Restore test recorded.
- [ ] Arabic admin guide (`docs/admin-guide-ar.md`) handed to the client's admin.
