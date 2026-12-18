# Edge image: Caddy with the production Caddyfile and the static builds of the dashboard, the marketing site, the
# dentist web app and the Dental Consent web app (both Flutter web).
# Built by .github/workflows/deploy.yml per environment (the dashboard's API host is set at build time), with
# infra/prod as the context after the workflow copies the builds into portal/, site/, app/ and consent/.
FROM caddy:2.11.9-alpine
COPY Caddyfile /etc/caddy/Caddyfile
COPY portal /srv/portal
COPY site /srv/site
COPY app /srv/app
COPY consent /srv/consent
# Fail the build on a Caddyfile error (placeholder hosts; the real ones come from the environment at run time).
RUN API_HOST=api.example.test PORTAL_HOST=portal.example.test SITE_HOST=example.test DENTIST_WEB_HOST=app.example.test \
    CONSENT_WEB_HOST=consent.example.test ACME_EMAIL=ops@example.test caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
# The shared-host mode (plain HTTP behind another edge proxy) must parse too.
RUN CADDY_SITE_PREFIX=http:// EDGE_TRUSTED_PROXIES=172.31.231.0/24 API_HOST=api.example.test PORTAL_HOST=portal.example.test \
    SITE_HOST=example.test DENTIST_WEB_HOST=app.example.test CONSENT_WEB_HOST=consent.example.test ACME_EMAIL=ops@example.test \
    caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
