# Production and staging deployment (S0.3, S0.4)

The same files run staging (Hostinger KVM 4, synthetic data) and production (KVM 8). PROJECT1_PLAN.md §8.

| File | Purpose |
|---|---|
| `compose.yaml` | the stack: `caddy` (edge, TLS), `app` (Laravel on FrankenPHP), `horizon`, `scheduler`, `ai`, `docgen` (the ai image with `APP_MODE=docgen`: Dental Consent OCR and PDFs), `postgres`, `redis` |
| `Caddyfile` | the hosts: API, portal (dashboard), site, the dentist web app (`app.`) and the Dental Consent web app (`consent.`); baked into the edge image |
| `web.Dockerfile` | the edge image: Caddy + the dashboard, site and both Flutter web builds for one environment |
| `postgres-init.sh` | first start: the non-superuser `dentlegal` role, its database and the extensions |
| `deploy.sh` | runs on the server for each release: pull, migrate, start, wait for health, `security:check` |
| `env/*.example` | the three settings files on the server |

Images (GHCR, tagged with the commit SHA): `dentlegal-api`, `dentlegal-ai`, and `dentlegal-web` per environment.
`.github/workflows/images.yml` builds all three on every change to their inputs; `deploy.yml` pushes them and
deploys: staging on every merge to `main`, production on a `v*` tag after approval.

## One-time server setup

As root on a fresh Ubuntu 24.04 VPS:

1. **User and SSH:** create `deploy`, add the deploy public key (and Abdelrahman's) to
   `/home/deploy/.ssh/authorized_keys`; in `/etc/ssh/sshd_config` set `PasswordAuthentication no` and
   `PermitRootLogin no`; restart `ssh`.
2. **Firewall:** `ufw allow 22,80,443/tcp && ufw allow 443/udp && ufw enable`; the same rules in hPanel's firewall.
   `apt install fail2ban unattended-upgrades`.
3. **Docker:** install Docker Engine and the Compose plugin from Docker's apt repository; `usermod -aG docker deploy`.
4. **Ops tools** (backups, `infra/ops/README.md`): `age`, `rclone`, `postgresql-client-17` (PGDG apt repository).
5. **Folders:** `mkdir -p /srv/dentlegal/documents && chown -R deploy: /srv/dentlegal`. Documents are owned by the
   app container's user: `chown 33:33 /srv/dentlegal/documents` (`www-data`).
   Uploaded knowledge sources live in `documents/knowledge` (shared by `app` and `horizon`, and in the backup).
6. **Settings:** copy the three examples to `/srv/dentlegal/.env`, `app.env` and `ai.env`, fill them in, then
   `chmod 600` and `chown deploy:` them. Generate the secrets on the server:

   ```bash
   openssl rand -base64 36
   ```

   Use a separate value for each password and token. `APP_KEY` is `base64:` followed by `openssl rand -base64 32`.
   `DOCUMENT_MASTER_KEY` is also `openssl rand -base64 32` (no prefix). `DC_BLIND_INDEX_KEY` (in `app.env`) is
   `base64:` followed by `openssl rand -base64 32`, and must never change once patients exist. `AI_SERVICE_TOKEN` must be the same in
   `app.env` and `ai.env`. `DOCGEN_TOKEN` goes in `.env` only (32+ characters): `compose.yaml` passes it to both
   `docgen` and Laravel, and docgen refuses to start without it. Copy every value into the shared password manager, and keep `DOCUMENT_MASTER_KEY` offline
   as well: without it the stored documents can't be read.
7. **Registry access:** a GitHub token with `read:packages` only, then as `deploy`:

   ```bash
   docker login ghcr.io -u <github-user>
   ```

8. **DNS:** A (and AAAA) records for `api.`, `portal.`, `app.` (the dentist web app), `consent.` (the Dental Consent web app), the bare domain and `www.` pointing at the VPS, at the
   registrar or in Cloudflare **DNS-only** mode. Caddy gets the certificates on first start.
9. **GitHub environment** (`staging`, `production`): variables `API_HOST`, `PORTAL_HOST`, `SITE_HOST` (optional
   `DENTIST_WEB_HOST`, default `app.<SITE_HOST>`, and `CONSENT_WEB_HOST`, default `consent.<SITE_HOST>`; the deploy
   writes both into the server's `.env`) and the site
   texts (`CONTACT_EMAIL`, `WHATSAPP`, `LEGAL_APPROVED`, store URLs); secrets `DEPLOY_HOST`, `DEPLOY_USER` (`deploy`),
   `DEPLOY_SSH_KEY` (a key used only for deploys) and `DEPLOY_KNOWN_HOSTS` (from `ssh-keyscan <host>`). Give
   `production` required reviewers.
10. **First deploy:** re-run the latest `Deploy` workflow (staging) or push a tag (production). Then, on the server,
    create the roles and the first admin's invitation:

    ```bash
    cd /srv/dentlegal && docker compose exec app php artisan db:seed --class=RoleSeeder --force
    ```

    Dental Consent: after the first deploy that contains it, run the role seeder above again (it adds
    `clinic_staff`) and load the specialties, procedures and the LA and radiography modules. Both commands only add
    what is missing, so they are safe to re-run:

    ```bash
    docker compose exec app php artisan db:seed --class=ConsentLibrarySeeder --force
    ```

    ```bash
    docker compose exec app php artisan dentlegal:invite-admin admin@<domain> "اسم المدير"
    ```

    The second command prints a one-time link for a super admin (`--role=content_admin`, `support_admin`,
    `finance_admin` or `auditor` for another admin role); send it to the admin privately. Admin roles (Dec 2026):
    the release migration turns every existing `admin` into `super_admin` on deploy; re-running RoleSeeder is safe. They set a password and enrol
    two-factor, then invite the lawyers and dentists from the portal. Finally index the sources in «قاعدة المعرفة» and
    install the cron entries from `infra/ops/README.md`.

## Monitoring and alerts (المراقبة والتنبيهات)

How the alerts work and what to do for each: `docs/runbook.md` §6a. To set up (values are never committed):

| Where | Name | Value |
|---|---|---|
| server `app.env` | `ALERT_WEBHOOK_URL` | the incoming webhook of the alert channel (Slack/Mattermost as is, Discord URL + `/slack`) |
| server `app.env` | `HEALTH_TOKEN` | `openssl rand -hex 24`; turns on `GET /api/v1/health` (404 without it) |
| server `app.env` | `SECURITY_DIGEST_RECIPIENTS` | optional extra e-mails for the daily security digest (the holders of `admin.security.view`, super admins and auditors, always get it; so do `AI_HEALTH_RECIPIENTS`) |
| server `app.env` | `HEALTH_MAX_QUEUE_BACKLOG`, `HEALTH_MIN_FREE_DISK_RATIO`, `SECURITY_AI_SPIKE_CREDITS_HOUR`, `SECURITY_AI_SPIKE_CREDITS_DAY` | optional; defaults 500, 0.10, 300, 1500 |
| GitHub repo secret | `ALERT_WEBHOOK_URL` | the same webhook (for the uptime workflow) |
| GitHub repo secret | `MONITOR_HEALTH_TOKEN` | the same value as `HEALTH_TOKEN` |
| GitHub repo variable | `MONITOR_URLS` | one per line, see below |
| GitHub repo variable | `MONITOR_HEALTH_URL` | `https://api.<domain>/api/v1/health` |
| GitHub repo variable | `MONITOR_FAIL_ON_ALERT` | optional, `false` stops failing the run (and GitHub's e-mail) on a new incident |

Repository-level (Settings → Secrets and variables → Actions), not the `production` environment: the scheduled
workflow has no environment and no reviewers. Recommended `MONITOR_URLS`:

```
api=https://api.<domain>/up
portal=https://portal.<domain>/
consent=https://consent.<domain>/
app=https://app.<domain>/
site=https://<domain>/
```

After setting them: Actions → «Uptime» → «Run workflow», check the summary table, and `infra/ops/host-alert.sh --test`
on the server for the channel. The server keeps its own guards: `ufw`, fail2ban (SSH) and the host alarm in
`infra/ops`; the uptime workflow watches from outside.

## Shared host (behind another app's edge proxy)

When the server already runs another app whose edge proxy owns port 443 (for example the Trik app's `trik-edge`),
DentLegal runs without public ports and that edge forwards the DentLegal hosts to it.

1. **Edge network**, once, as root:

   ```bash
   docker network create --subnet 172.31.231.0/24 dentlegal-edge
   ```

2. **The other app's edge joins it and forwards the DentLegal hosts.** In that app's Compose file, add the external
   network `dentlegal-edge` to its edge service; in its Caddyfile, add:

   ```caddyfile
   api.dent-legal.com, portal.dent-legal.com, app.dent-legal.com, consent.dent-legal.com, dent-legal.com, www.dent-legal.com {
   	request_body {
   		max_size 60MB
   	}
   	reverse_proxy dentlegal-edge:80
   }
   ```

   It terminates TLS for these hosts (its automatic certificates work as for its own) and passes the client address
   and `https` on. Only the edge joins this network; the other app's backend networks stay separate from DentLegal.

3. **In `/srv/dentlegal/.env`:** `COMPOSE_FILE=compose.yaml:compose.shared-host.yaml`. If the other app's subnets
   overlap `172.31.230.0/24` (DentLegal's network) or `172.31.231.0/24` (the edge network), set `NETWORK_SUBNET` /
   `EDGE_SUBNET` to free ranges (`docker network inspect` lists the used ones).

What the override changes: DentLegal's Caddy publishes no ports and serves plain HTTP inside Docker, trusting the
edge network for the forwarded address; ai-svc runs **one** worker (each holds the models, ~5 GB); memory caps:
ai-svc 7 GB, Postgres 1.5 GB, app, Horizon and docgen 768 MB each, Redis 512 MB, scheduler 384 MB, Caddy 256 MB. Measured
for a 4-CPU / 16 GB server with about 11 GB free.

## What a deploy does

`deploy.sh <environment> <sha> <web-tag> [dentist-web-host] [consent-web-host]`: sets the tags (and the two web app
hosts, when given) in `.env`, pulls the images, starts Postgres and Redis,
runs `php artisan migrate --force` in a one-off container, then `docker compose up -d --wait` (it waits for the API's
and ai-svc's health checks; ai-svc loads its models for up to 3 minutes), checks `https://<api>/up` through Caddy,
and runs `php artisan security:check` (production must pass; staging only reports).

Rollback: re-run the `Deploy` workflow for the previous tag, or on the server:

```bash
bash /srv/dentlegal/deploy.sh production <previous-sha> <previous-sha>-production
```

A migration that changed data needs the snapshot taken before the release (`docs/runbook.md` §4).

## docgen (Dental Consent)

`docgen` runs the `dentlegal-ai` image with `APP_MODE=docgen` (DENTAL_CONSENT_PLAN.md §3.2, §11): it reads the
patient's name, national ID and file number from an examination-sheet photo (Tesseract) and renders consent PDFs
(WeasyPrint). It loads no models, has no database or Anthropic key, and stores nothing. It sits only on the
`docgen` network (`internal: true`, subnet `DOCGEN_SUBNET`, default `172.31.232.0/24`), shared with `app` and
`horizon`, so it has no route to the internet. Laravel calls it at `DOCGEN_URL=http://docgen:8000` with the
`X-Docgen-Token` header; its health check is `GET /health`. Memory cap 768 MB, one worker.

## Notes

- Only Caddy publishes ports to the internet. Postgres listens on the server's loopback address for the backup
  scripts; Redis and the app are reachable only inside the Compose network, docgen only from `app` and `horizon`.
- Laravel trusts `X-Forwarded-For` from the Compose network only (`TRUSTED_PROXIES`), so rate limits see the client.
- Staging uses the production images with `APP_ENV=staging`, the SMS log driver and the smoke-test accounts
  (`web/dashboard/e2e/README.md`). Never put real data on staging.
