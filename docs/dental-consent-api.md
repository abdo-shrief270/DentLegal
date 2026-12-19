# Dental Consent API contract: clinics, staff, patients, library

The contract the back end (`backend/`), the consent app (`consent/`) and the portal (`web/dashboard`) follow for phase 2 (plan stories C1.1–C1.4, C2.1, C3.1–C3.4). Base path `/api/v1`. It refines `DENTAL_CONSENT_PLAN.md` §5; where the two differ, this file wins for these endpoints.

## Conventions

- JSON in and out. Single resources are wrapped as `{"data": {...}}`; lists as `{"data": [...], "meta": {"next_cursor": "…" | null}}` (cursor pagination, `?cursor=`).
- Errors use the platform envelope: `{"error": {"code": "…", "message": "…", "details": {...}}}`. Validation errors are 422 `validation_failed` with `details.fields`.
- IDs are UUID strings. Timestamps are ISO 8601 UTC. Bilingual names are always the pair `name_ar` / `name_en`.
- Every `/dc` route: `auth:sanctum`, ability `dentist` or `clinic_staff`, `throttle:api`, `dc.scope`. Headers: `X-Clinic-Id` (the selected clinic) and, for employees, `X-Doctor-Id` (the doctor they act for). Clinic-management routes take the clinic from the URL instead.
- Synthetic data only in seeds, fakes and tests.

### Error codes used in this phase

| HTTP | code | When |
|---|---|---|
| 403 | `clinic_membership_required` | No active membership in that clinic (or not the right membership role) |
| 403 | `grant_required` | Employee without an unrevoked grant for that doctor and permission |
| 403 | `clinic_role_required` | Action needs `owner` or `admin` in the clinic |
| 403 | `entitlement_required` | Create routes when the doctor isn't entitled |
| 404 | `not_found` | Missing, or outside the caller's scope (never reveal existence) |
| 409 | `patient_duplicate` | Creating a patient whose national ID already exists for this doctor and clinic; `details.patient_id` |
| 409 | `patient_file_no_exists` | Creating a patient whose file number already exists for this doctor and clinic, without `confirm_file_no_duplicate=true`; `details.patient_id` |
| 409 | `last_owner` | Removing or demoting the clinic's last active owner |
| 422 | `logo_invalid` | Unsupported type, too large, or dimensions out of range; `details.reason` |
| 422 | `access_code_invalid` | Wrong, used or expired staff access code |

## 1. Clinics (C1.1)

Doctors create their own clinics (Q-C9 default). The creator becomes `owner`. A doctor's first clinic is offered pre-filled from `dentist_profiles` facility name; the app does this, the API just accepts the values.

```jsonc
// Clinic
{
  "id": "uuid",
  "name_ar": "عيادة الابتسامة", "name_en": "Smile Clinic",
  "city": "الرياض", "address": "…", "phone": "+9665…", "licence_no": null,
  "status": "active",               // active | archived
  "is_demo": false,
  "logo_max_height_mm": 18,         // 12–30
  "active_logo": null | { "id": "uuid", "url": "https://… (5-minute signed link)", "width_px": 800, "height_px": 240 },
  "my_role": "owner",               // owner | admin | doctor | staff  (the caller's membership)
  "created_at": "…"
}
```

| Method | Path | Who | Body / result |
|---|---|---|---|
| GET | `/dc/clinics` | any member | Clinics where the caller has an active membership. No pagination (small). |
| POST | `/dc/clinics` | dentist | `{name_ar, name_en?, city?, address?, phone?, licence_no?}` → 201 Clinic. Creator = owner. `dc.entitled`. |
| GET | `/dc/clinics/{clinic}` | any member | Clinic |
| PATCH | `/dc/clinics/{clinic}` | owner, admin | Same fields as POST, plus `logo_max_height_mm`, `status` → Clinic |

## 2. Members, access codes and grants (C1.2)

```jsonc
// Member
{
  "id": "uuid",                       // membership id
  "user": { "id": "uuid", "name": "…", "phone_last4": "4417", "email": "a***@example.com" },
  "role": "staff",                    // owner | admin | doctor | staff
  "status": "active",                 // active | suspended | pending (staff invited, code not used yet)
  "invited_by": "uuid", "created_at": "…"
}
```

| Method | Path | Who | Body / result |
|---|---|---|---|
| GET | `/dc/clinics/{clinic}/members` | owner, admin, doctor | `{data: [Member]}` |
| POST | `/dc/clinics/{clinic}/members` | owner, admin | Add a doctor: `{role: "doctor"|"admin", login}` where `login` is the phone or email of an existing active dentist → 201 Member. Invite an employee: `{role: "staff", name, phone}` → 201 `{data: Member, access_code: "XXXX-XXXX"}` (shown once, valid 72 h). |
| PATCH | `/dc/clinics/{clinic}/members/{member}` | owner, admin | `{role?, status?: "active"|"suspended"}` → Member. `last_owner` guard. |
| DELETE | `/dc/clinics/{clinic}/members/{member}` | owner, admin | 204. Revokes that member's grants. `last_owner` guard. |
| POST | `/dc/clinics/{clinic}/members/{member}/access-code` | owner, admin | Re-issue a code for a staff member → `{access_code, expires_at}`. Old code stops working. |
| GET | `/dc/clinics/{clinic}/grants` | owner, admin, doctor | `{data: [Grant]}`; a doctor sees only grants on themselves |
| PUT | `/dc/clinics/{clinic}/grants` | doctor (for themselves), owner/admin (for any doctor) | `{doctor_user_id, staff_user_id, permissions: [...]}`. Empty `permissions` revokes. → Grant or 204 |

```jsonc
// Grant
{ "id": "uuid", "doctor_user_id": "uuid", "staff_user_id": "uuid",
  "permissions": ["patients.manage", "consents.prepare", "consents.sign_session", "consents.view", "consents.download"],
  "granted_by": "uuid", "created_at": "…" }
```

**Employee activation** (public, throttled like `/auth/activate`): `POST /api/v1/dc/staff/activate` `{phone, access_code, password, password_confirmation, device}` → `{data: {token, user}}` with a `clinic_staff` token. Creates the `users` row with role `clinic_staff` on first use (or attaches the role if the phone already belongs to a staff user), marks the membership `active`. An employee then signs in with the normal `POST /auth/login`; the login must issue a `clinic_staff`-ability token for staff users (dentists keep their current token).

**Session routes for the consent app**: `GET /dc/me` (same body as `GET /me`; `needs_profile` is always false for staff) and `POST /dc/auth/logout` (204, revokes the current token). They accept both `dentist` and `clinic_staff` tokens, while `/me` and `/auth/logout` stay dentist-only, so the consent app uses these two for every user.

**Staff context**: `GET /dc/me/context` → `{data: {role: "dentist"|"clinic_staff", clinics: [{clinic: Clinic, doctors: [{id, name, permissions: [...]}]}]}}`. For a dentist `doctors` is just themselves with all permissions. This route needs no `X-Clinic-Id`/`X-Doctor-Id` (dc.scope opt-out mode).

## 3. Branding and logos (C1.3)

| Method | Path | Who | Body / result |
|---|---|---|---|
| GET | `/dc/clinics/{clinic}/branding` | any member | `{data: {logos: [Logo], active_logo_id, logo_max_height_mm}}` |
| POST | `/dc/clinics/{clinic}/branding/logo` | owner, admin | multipart `file` (PNG, JPEG, WebP, SVG; ≤ 2 MB; raster 200–4000 px on the long edge). Re-encoded to PNG, SVG rasterised (long edge 1200 px) and discarded. → 201 Logo. Optional `activate=1`. |
| PATCH | `/dc/clinics/{clinic}/branding` | owner, admin | `{active_logo_id?, logo_max_height_mm?}` → branding |

```jsonc
// Logo
{ "id": "uuid", "url": "https://… (5-minute signed link)", "width_px": 1200, "height_px": 360, "original_mime": "image/svg+xml", "created_at": "…" }
```

Logo files are stored through the existing document vault (encrypted at rest) as `consent_files` rows of kind `logo`, `consent_id = null`.

## 4. Patients (C2.1)

Scope = the acting doctor and `X-Clinic-Id`. Employees need `patients.manage` for create/match and `consents.view` or `patients.manage` for read/search.

```jsonc
// Patient
{
  "id": "uuid",
  "full_name": "محمد عبدالله القحطاني",
  "identifiers": [
    { "type": "national_id", "last4": "1234" },
    { "type": "medical_file_no", "value": "F-20931" }   // file numbers are returned in full; national IDs only last4
  ],
  "consents_count": 0,
  "created_at": "…"
}
```

| Method | Path | Body / result |
|---|---|---|
| POST | `/dc/patients/match` | `{full_name?, national_id?, medical_file_no?}` → `{data: {national_id_match: Patient|null, file_no_match: Patient|null, name_matches: [Patient] (max 5)}}`. Read-only, logs nothing readable. |
| POST | `/dc/patients` | `{full_name, national_id?, medical_file_no?, confirm_file_no_duplicate?: bool}` → 201 Patient. 409 `patient_duplicate` on national ID. A file-number match without `confirm_file_no_duplicate=true` → 409 `patient_file_no_exists` with `details.patient_id`. `dc.entitled`. |
| GET | `/dc/patients/search?q=` | `q` is a national ID (10 digits → exact keyed-hash match), a file number (exact), or name words (each word ≥ 3 letters matched by token/prefix hash, all words must match). → `{data: [Patient], meta}` |
| GET | `/dc/patients/{patient}` | Patient |

Rules: national ID is exactly 10 digits starting with 1 or 2; the checksum is **not** enforced (it only flags OCR reads later). Names are normalised for tokens (Arabic: strip tashkeel and tatweel, unify alef forms, ta marbuta → ha, alef maqsura → ya; lower-case Latin). Hashes are HMAC-SHA256 with a dedicated key (`DC_BLIND_INDEX_KEY`, falls back to a key derived from `APP_KEY` in tests). No readable name or identifier in logs, audit metadata or exceptions.

## 5. Template library (C3.1, C3.3) — app side, read-only

| Method | Path | Result |
|---|---|---|
| GET | `/dc/specialties` | `{data: [{id, code, name_ar, name_en, ordinal}]}` active only, ordered |
| GET | `/dc/procedures?specialty_id=` | `{data: [{id, specialty_id, code, name_ar, name_en, local_anaesthesia_default, radiography_default, template_id}]}` |
| GET | `/dc/templates?kind=&specialty_id=&q=` | `{data: [TemplateSummary], meta}`: selectable, `status=active` templates with a published current version (demo clinics also see drafts, flagged) |
| GET | `/dc/templates/{template}` | `{data: {...TemplateSummary, version: {id, version_no, status, layout, approved_on, sections: [Section]}}}` |
| GET | `/dc/templates/{template}/versions` | `{data: [{id, version_no, status, published_at}]}` |

```jsonc
// TemplateSummary
{ "id": "uuid", "code": "ENDO-RCT", "kind": "procedure", "specialty_id": "uuid", "procedure_id": "uuid",
  "title_ar": "…", "title_en": "…", "current_version_no": 1, "is_draft": false }
// Section
{ "id": "uuid", "ordinal": 1, "section_type": "risks", "condition": "always", "dedupe_key": null,
  "body_ar": "…", "body_en": "…", "edit_policy": "locked", "mandatory": true, "review_on_change": false }
```

## 6. Template administration (C3.1–C3.4) — portal, role `admin`

Under `/api/v1/admin/dc`, same middleware as the other admin routes.

| Method | Path | Body / result |
|---|---|---|
| GET/POST | `/specialties` | list / create `{code, name_ar, name_en, ordinal, active}` |
| PATCH | `/specialties/{id}` | partial update |
| GET/POST | `/procedures` | list (`?specialty_id=`) / create `{specialty_id, code, name_ar, name_en, local_anaesthesia_default, radiography_default, active}` |
| PATCH | `/procedures/{id}` | partial update |
| GET/POST | `/templates` | list (`?kind=&specialty_id=&status=&q=`) / create `{code, kind, specialty_id?, procedure_id?, title_ar, title_en, selectable}` (module ⇒ selectable false, enforced) → creates draft version 1 |
| GET/PATCH | `/templates/{id}` | detail with versions / update titles, selectable |
| POST | `/templates/{id}/retire` | status → retired (records untouched) |
| POST | `/templates/{id}/versions` | new draft version copied from the latest version |
| GET | `/versions/{id}` | version with sections |
| PUT | `/versions/{id}/sections` | replace the whole ordered section list of a **draft** version `{layout?, sections: [Section without id]}`; 409 `version_not_draft` otherwise |
| POST | `/versions/{id}/publish` | `{clinical_reviewer, legal_reviewer, approved_on}` → published, becomes `current_version_id`, previous published → archived. 422 if a reviewer or the date is missing. |
| POST | `/import` | multipart `file` (one template, format in `docs/dental-consent-template-format.md`) or JSON `{text}`; `?dry_run=1` validates only → `{data: {template_id, version_id, warnings: []}}` or 422 `template_import_invalid` with `details.errors: [{line, message}]` |

Library errors (in addition to the table above): 409 `version_not_draft` (changing or publishing a version that is not a draft), 409 `version_draft_exists` (a new version while a draft exists; `details.version_id`), 409 `template_retired` (new version or publish on a retired template), 422 `publish_requires_reviewers` (`details.missing`), 422 `version_empty` (publishing a version without sections), 422 `template_import_invalid`. On the app side, `GET /dc/templates/{template}` and `…/versions` answer 404 for a module, retired or unselectable template and 409 `template_not_published` for one with no published version (outside demo clinics). `PUT /versions/{id}/sections` also returns non-blocking content warnings as `meta.warnings: [{field, message}]`.

Seeders: the 14 specialties of plan Appendix B and the procedure catalogue, the general LA and radiography **modules** (kind `module`, not selectable), and a small set of clearly marked synthetic draft templates for demos and tests. Radiology holds modules only (Q-C4 default).
