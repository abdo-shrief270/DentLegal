#!/usr/bin/env bash
# Runs on the VPS as `deploy`, from the deploy workflow: pull the release images, migrate, start, check health.
#   deploy.sh <environment: staging|production> <image-tag> [web-tag] [dentist-web-host] [consent-web-host]
set -euo pipefail
cd /srv/dentlegal

ENV_NAME="${1:?environment}"
TAG="${2:?image tag}"
WEB="${3:-$TAG}"
DENTIST_WEB="${4:-}"
CONSENT_WEB="${5:-}"
set_env() { if grep -q "^$1=" .env; then sed -i "s|^$1=.*|$1=$2|" .env; else echo "$1=$2" >> .env; fi; }
set_env IMAGE_TAG "$TAG"
set_env WEB_TAG "$WEB"
# The dentist web app's host (app.<domain>) comes from the workflow, so the server's .env needs no hand edit.
[[ -n "$DENTIST_WEB" ]] && set_env DENTIST_WEB_HOST "$DENTIST_WEB"
# The same for the Dental Consent web app (consent.<domain>).
[[ -n "$CONSENT_WEB" ]] && set_env CONSENT_WEB_HOST "$CONSENT_WEB"
# COMPOSE_FILE in .env picks the files (compose.yaml, plus compose.shared-host.yaml on a shared server).
dc() { docker compose "$@"; }

dc pull --quiet
dc up -d --wait postgres redis
# The scratch database for the dashboard's load tests («اختبار الحمل»): never the live one, wiped before each run.
# Created once by the superuser (the app role cannot create databases); the extensions need the superuser too.
if ! dc exec -T postgres psql -U postgres -tAc "SELECT 1 FROM pg_database WHERE datname = 'dentlegal_loadtest'" | grep -q 1; then
  dc exec -T postgres psql -U postgres -v ON_ERROR_STOP=1 -c "CREATE DATABASE dentlegal_loadtest OWNER dentlegal"
fi
dc exec -T postgres psql -U postgres -v ON_ERROR_STOP=1 -d dentlegal_loadtest -c "CREATE EXTENSION IF NOT EXISTS vector" -c "CREATE EXTENSION IF NOT EXISTS pg_trgm" > /dev/null
dc run --rm --no-deps app php artisan migrate --force
# Recreates every container whose image changed and waits for the health checks (the API, ai-svc with its models).
dc up -d --remove-orphans --wait --wait-timeout 420

api_host="$(grep '^API_HOST=' .env | cut -d= -f2)"
curl -fsS --retry 10 --retry-delay 3 --retry-all-errors "https://$api_host/up" > /dev/null
# Production must pass every check; staging (APP_ENV=staging, test SMS) only reports them.
if [[ "$ENV_NAME" == production ]]; then dc exec -T app php artisan security:check; else dc exec -T app php artisan security:check || true; fi
docker image prune -f > /dev/null
echo "deployed $TAG (web $WEB) to $ENV_NAME"
