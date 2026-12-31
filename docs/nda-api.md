# NDA API: «اتفاقية عدم الإفصاح» for dentists

The admin writes the NDA text in the portal; every dentist accepts the current version in the DentLegal app before
using its features. The client sends the final text later, so the text lives in the database, not in the code.

Code: `apps/api/app/Modules/Nda`, routes in `apps/api/routes/api.php`, tests in `apps/api/tests/Feature/Nda/NdaTest.php`.
Errors use the usual envelope `{ "error": { code, message, details } }` with an Arabic `message`.

## Model

- `nda_versions`: `version` (1, 2, …), `title`, `body_ar`, `body_en` (optional), `content_sha256`, `published_at`,
  `published_by`, `created_by`. At most one draft (`published_at` null; unique partial index). A published row can never
  be updated or deleted (database trigger). The **current** version is the published one with the highest number.
- `nda_acceptances`: `user_id`, `nda_version_id`, `version`, `content_sha256`, `signer_name` (the account name at the
  time), `accepted_at` (server time, UTC), `ip`, `user_agent`, `app_version` (`X-App-Version`), `platform`
  (`ios`/`android`/`web`, from the request or the signed-in device). One row per dentist and version. Append-only:
  a trigger refuses UPDATE and TRUNCATE, and DELETE unless the account is a purged tombstone or the user row itself is
  being deleted. `retention:purge` (PurgeAccount) removes a deleted account's acceptances after the grace period.
- `content_sha256` = SHA-256 of the UTF-8 text `v{version}\n{title}\n\n{body_ar}`, followed by `\n\n{body_en}` when
  there is an English text. Clients do not recompute it: they echo the value they were shown.
- Audit log: `nda.draft_created`, `nda.draft_updated`, `nda.draft_deleted`, `nda.published` (metadata: version, hash,
  previous version), `nda.accepted` (metadata: version, acceptance id).

## Gate

While a published version exists that the dentist has not accepted, the dentist feature routes (cases, documents,
analysis, drafts, consultations, credits, ratings, feedback, knowledge chunks) answer:

```
403 { "error": { "code": "nda_required", "message": "يلزم الموافقة على اتفاقية عدم الإفصاح للمتابعة.",
                 "details": { "version": 2, "nda_version_id": "…" } } }
```

Outside the gate: sign-in, `POST /auth/logout`, `GET /me`, `PUT /me/profile`, `POST /me/consents`,
`PUT /me/devices/current`, `DELETE /me`, `GET /nda`, `POST /nda/accept`. With no published version nothing changes.
`GET /me` also carries `needs_nda` (true while the dentist owes the current version). The Dental Consent routes
(`/dc/...`) are not gated.

The app checks `needs_nda` after sign-in and profile completion, and treats `nda_required` on any call as "go to the NDA
page" (a version published mid-session).

## Dentist (`/api/v1`, token with the `dentist` ability, `X-App-Version`)

### `GET /nda`

```json
{ "data": {
  "required": true,
  "accepted": false,
  "current": { "id": "uuid", "version": 2, "title": "…", "body_ar": "…", "body_en": null,
               "content_sha256": "64 hex", "published_at": "2026-12-26T09:00:00Z" },
  "acceptance": { "id": 7, "version": 1, "nda_version_id": "uuid", "content_sha256": "…", "accepted_at": "2026-12-20T07:15:00Z" }
} }
```

`current` is null while nothing is published; `acceptance` is the dentist's latest acceptance (possibly of an earlier
version) or null.

### `POST /nda/accept`

Body: `{ "nda_version_id": "uuid", "content_sha256": "64 hex", "platform": "ios" }` (`platform` optional).

- `201 { "data": { id, version, nda_version_id, content_sha256, accepted_at } }`: recorded now.
- `200` with the same shape: this version was already accepted (no new row).
- `409 nda_outdated` (`details.current_version`, `details.nda_version_id`): the id is not the current version, the hash
  does not match its text, or nothing is published. Reload `GET /nda` and show the current text.
- `422 validation_failed`: missing or malformed fields.

## Admin (`/api/v1/admin/nda`, dashboard session, role `admin`, two-factor)

| Route | Result |
|---|---|
| `GET /versions` | `{data: [{id, version, title, body_ar, body_en, content_sha256, published_at, status (draft/current/superseded), acceptances_count, created_by_name, published_by_name, created_at, updated_at}], meta: {dentists_count}}`, newest first; `dentists_count` = active dentists |
| `POST /versions` `{title (3–200), body_ar (20–60000), body_en?}` | `201` the new draft with the next version number; `409 nda_draft_exists` if a draft exists |
| `PATCH /versions/{id}` (same fields, each optional) | the draft; `409 invalid_state` once published |
| `DELETE /versions/{id}` | `204` (drafts only; `409 invalid_state` otherwise) |
| `POST /versions/{id}/publish` | the version, now current with its `content_sha256`; every dentist must accept it again; `409 invalid_state` if already published |
| `GET /acceptances?nda_version_id=&q=&from=&to=&format=csv` | `{data: [{id, version, nda_version_id, content_sha256, accepted_at, dentist_id, dentist_name, signer_name, ip, user_agent, app_version, platform}]}`, newest first, at most 1000; `q` matches the dentist's name; `format=csv` downloads the same rows (UTF-8 with BOM, formula-injection safe) |

Lawyers and dentists get `403`; no session gets `401`.
