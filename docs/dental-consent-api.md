# Dental Consent API contract: clinics, staff, patients, library

The contract the back end (`apps/api/`), the consent app (`apps/consent/`) and the portal (`web/dashboard`) follow for phase 2 (plan stories C1.1–C1.4, C2.1, C3.1–C3.4). Base path `/api/v1`. It refines `DENTAL_CONSENT_PLAN.md` §5; where the two differ, this file wins for these endpoints.

## Conventions

- JSON in and out. Single resources are wrapped as `{"data": {...}}`; lists as `{"data": [...], "meta": {...}}` (cursor pagination, `?cursor=`). Cursor-paginated lists answer with Laravel's cursor meta, `"meta": {"path": "https://…/api/v1/dc/templates", "per_page": 50, "next_cursor": "…" | null, "prev_cursor": "…" | null}`; `GET /dc/templates` and `GET /dc/patients/search` both use it (the search also carries Laravel's `links`). Clients only need `next_cursor`; the other keys are extra.
- Errors use the platform envelope: `{"error": {"code": "…", "message": "…", "details": {...}}}`. Messages are Arabic and safe to show.
- Validation errors are 422 `validation_failed`. `details.fields` (and the top-level `errors`, kept for the DentLegal app and portal) hold the Arabic messages per field, unchanged. `details.codes` holds a stable code per failing rule of each field, so clients branch on codes, never on message text:

  ```jsonc
  { "error": { "code": "validation_failed", "message": "تحقق من البيانات المدخلة.",
               "details": { "fields": { "login": ["هذا الشخص عضو في العيادة بالفعل."] },
                            "codes":  { "login": ["already_member"] } } },
    "errors": { "login": ["هذا الشخص عضو في العيادة بالفعل."] } }
  ```

  Codes come from the rule: its Laravel name in snake_case (`required`, `string`, `min`, `max`, `between`, `uuid`, `in`, `boolean`, `confirmed`, `required_without_all`, `date_format`, …), except `regex` → `invalid_format`, `exists` → `not_found`, an enum → `in`, the password policy → `password_weak`, a custom check → `invalid`. Checks made by the server add their own codes:

  | Field | Codes |
  |---|---|
  | `login` (add a doctor) | `not_found` (no active dentist with that phone or email), `already_member`, `not_a_dentist` (the account exists but is not a dentist) |
  | `phone` (invite an employee, staff activation) | `belongs_to_other_account` (a doctor's or another kind of account), `already_member`, `invalid` (not a Saudi mobile number) |
  | `role` / `status` (update a member) | `role_change_not_allowed` (staff ↔ doctor) / `invalid` |
  | `doctor_user_id` / `staff_user_id` (grants) | `not_a_clinic_doctor` / `not_clinic_staff` |
  | `full_name` / `national_id` / `medical_file_no` (patients) | `invalid` (no letters) / `invalid_format` / `invalid_format` |
  | Admin template fields | `module_not_selectable`, `ga_kind_required`, `module_only_content`, `procedure_required`, `procedure_not_allowed`, `procedure_other_specialty`, `modules_only_specialty`; section bodies: `text_missing`, `no_arabic_letters`, `no_latin_letters`, `percentage_not_allowed`, `risk_rate_not_allowed`, `unknown_placeholder`, `unclosed_placeholder`, `unclosed_bold`, `html_not_allowed`; section condition: `condition_required` |

  New codes may be added; clients treat an unknown code like a generic error on that field.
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

## 0. Entitlement

| Method | Path | Result |
|---|---|---|
| GET | `/dc/entitlement` | `{data: {allowed: bool, entitled: bool, reason: string\|null}}`. `allowed` and `entitled` always hold the same value (`entitled` is what the app reads; builds up to 1.9.1 read only it). `reason` when refused: `account_inactive`, `subscription_expired`, … |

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
| POST | `/dc/clinics/{clinic}/members` | owner, admin | Add a doctor: `{role: "doctor"|"admin", login}` where `login` is the phone or email of an existing active dentist → 201 Member; refusals are 422 on `login` with the codes of the Conventions. Invite an employee: `{role: "staff", name, phone}` → 201 `{data: Member, access_code: "XXXX-XXXX", access_code_expires_at: "…"}` (the code is shown once, valid 72 h). |
| PATCH | `/dc/clinics/{clinic}/members/{member}` | owner, admin | `{role?, status?: "active"|"suspended"}` → Member. `last_owner` guard. |
| DELETE | `/dc/clinics/{clinic}/members/{member}` | owner, admin | 204. Revokes that member's grants. `last_owner` guard. |
| POST | `/dc/clinics/{clinic}/members/{member}/access-code` | owner, admin | Re-issue a code for a staff member → `{data: {access_code, expires_at}}`. Old code stops working. 409 `invalid_state` for a member who isn't staff. |
| GET | `/dc/clinics/{clinic}/grants` | owner, admin, doctor | `{data: [Grant]}`; a doctor sees only grants on themselves |
| PUT | `/dc/clinics/{clinic}/grants` | doctor (for themselves), owner/admin (for any doctor) | `{doctor_user_id, staff_user_id, permissions: [...]}`. Non-empty `permissions` replaces the grant, whether or not one existed → 200 `{data: Grant}`. Empty `permissions` revokes → 204 (also when there was nothing to revoke). |

```jsonc
// Grant
{ "id": "uuid", "doctor_user_id": "uuid", "staff_user_id": "uuid",
  "permissions": ["patients.manage", "consents.prepare", "consents.sign_session", "consents.view", "consents.download"],
  "granted_by": "uuid", "created_at": "…" }
```

**Employee activation** (public, throttled like `/auth/activate`): `POST /api/v1/dc/staff/activate` `{phone, access_code, password, password_confirmation, device}` → `{data: {token, needs_profile: false, user}}` (the shape of `/auth/login`; `user` is the `/me` body) with a `clinic_staff` token. The password rule is the dentist activation's (at least 10 characters, a letter and a digit); its messages are Arabic, code `password_weak` (or `confirmed` for a mismatch). Creates the `users` row with role `clinic_staff` on first use (or attaches the role if the phone already belongs to a staff user), marks the membership `active`. An employee then signs in with the normal `POST /auth/login`; the login must issue a `clinic_staff`-ability token for staff users (dentists keep their current token).

**Session routes for the consent app**: `GET /dc/me` (same body as `GET /me`; `needs_profile` is always false for staff) and `POST /dc/auth/logout` (204, revokes the current token). They accept both `dentist` and `clinic_staff` tokens, while `/me` and `/auth/logout` stay dentist-only, so the consent app uses these two for every user.

**Staff context**: `GET /dc/me/context` → `{data: {role: "dentist"|"clinic_staff", clinics: [{clinic: Clinic, doctors: [{id, name, permissions: [...]}]}]}}`. For a dentist in that clinic (`owner`, `admin` or `doctor`: an admin is always a dentist account and works as a doctor too, DC-D14), `doctors` is just themselves with all permissions. For an employee it lists the doctors whose grants they hold. This route needs no `X-Clinic-Id`/`X-Doctor-Id` (dc.scope opt-out mode).

## 3. Branding and logos (C1.3)

| Method | Path | Who | Body / result |
|---|---|---|---|
| GET | `/dc/clinics/{clinic}/branding` | any member | `{data: {logos: [Logo], active_logo_id, logo_max_height_mm}}` |
| POST | `/dc/clinics/{clinic}/branding/logo` | owner, admin | multipart `file` (PNG, JPEG, WebP, SVG; ≤ 2 MB; raster 200–4000 px on the long edge). Re-encoded to PNG, SVG rasterised (long edge 1200 px) and discarded. → 201 Logo. Optional `activate=1`. |
| PATCH | `/dc/clinics/{clinic}/branding` | owner, admin | `{active_logo_id?, logo_max_height_mm?}` → branding. An `active_logo_id` that is not one of this clinic's logos (another clinic's, or none) → 404 `not_found`, like any id outside the caller's scope. |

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
    { "type": "medical_file_no", "value": "F-20931" }   // file numbers are returned in full, as typed (trimmed); national IDs only last4
  ],                                                    // the mobile is never in this list (§9.2)
  "mobile_last4": "4417" | null,                        // §9.2; null on older demo rows
  "mobile_masked": "05• ••• 4417",                     // GET /dc/patients/{patient} only
  "mobile_owner": "patient",                            // patient | guardian
  "age": 34 | null,                                     // whole years as recorded, never computed
  "sex": "male" | "female" | null,                      // «الجنس / Sex», typed by staff (never read from the sheet)
  "consents_count": 0,
  "created_at": "…"
}
```

| Method | Path | Body / result |
|---|---|---|
| POST | `/dc/patients/match` | `{full_name?, national_id?, mobile?, mobile_owner?, age?, sex?, medical_file_no?}` (at least one of name, national ID, mobile, file number) → `{data: {national_id_match: Patient|null, file_no_match: Patient|null, name_matches: [Patient] (max 5), mobile_matches: [Patient] (max 5, newest first; a shared number is shown, never refused)}}`. Read-only, logs nothing readable. |
| POST | `/dc/patients` | `{full_name, national_id, mobile, mobile_owner?, age?, sex?, medical_file_no?, confirm_file_no_duplicate?: bool, id_document_checked?: bool}` (§9.2) → 201 Patient. `sex` is optional: `male`, `female` or null (`sex: in`). 409 `patient_duplicate` on national ID. A file-number match without `confirm_file_no_duplicate=true` → 409 `patient_file_no_exists` with `details.patient_id`. `dc.entitled`. |
| GET | `/dc/patients/search?q=&age=&per_page=&cursor=` | (CR-1: a tier 0 for the mobile and the `age` filter come first, see §9.2.) Tiers, tried in order; **the first tier with any hit answers**, and later tiers are not searched: (1) national ID, when `q` (normalised) is 10 digits starting with 1 or 2 → exact keyed-hash match; (2) file number → exact keyed-hash match on the normalised form; (3) name words (each word ≥ 3 letters matched by token/prefix hash, all words must match). A 10-digit `q` is always an identifier: if it finds no national ID or file number the answer is empty, it never falls into the name search. Newest first. → `{data: [Patient], links, meta}` |
| GET | `/dc/patients/{patient}` | Patient, with `mobile_masked` |
| GET | `/dc/patients/{patient}/exam-sheets` | §9.4 |

Rules: file numbers are stored (encrypted) and returned as typed, trimmed; only their keyed hash uses the normalised form (Arabic-Indic digits as ASCII, spaces and dashes removed, upper-cased), so `F-20931`, `F20931` and `f 20931` match each other for search and the duplicate check. A file number may hold letters, digits, `/ . _ #`, spaces and dashes, up to 40 characters. National ID is exactly 10 digits starting with 1 or 2; the checksum is **not** enforced (it only flags OCR reads later). Names are normalised for tokens (Arabic: strip tashkeel and tatweel, unify alef forms, ta marbuta → ha, alef maqsura → ya; lower-case Latin). Hashes are HMAC-SHA256 with a dedicated key (`DC_BLIND_INDEX_KEY`, falls back to a key derived from `APP_KEY` in tests). No readable name or identifier in logs, audit metadata or exceptions.

## 5. Template library (C3.1, C3.3) — app side, read-only

| Method | Path | Result |
|---|---|---|
| GET | `/dc/specialties` | `{data: [{id, code, name_ar, name_en, ordinal}]}` active only, ordered |
| GET | `/dc/procedures?specialty_id=` | `{data: [{id, specialty_id, code, name_ar, name_en, local_anaesthesia_default, radiography_default, template_id, fields: [Field]}]}`; `fields` are those of the version the procedure's template would be composed from (published, or a demo clinic's draft), `[]` without a template |
| GET | `/dc/templates?kind=&specialty_id=&q=` | `{data: [{...TemplateSummary, fields: [Field]}], meta}`: selectable, `status=active` templates with a published current version (demo clinics also see drafts, flagged); `fields` are those of the version shown, so the wizard can ask a general template's fields without another request (`[]` without any) |
| GET | `/dc/templates/{template}` | `{data: {...TemplateSummary, version: {id, version_no, status, layout, approved_on, sections: [Section], fields: [Field]}}}` |
| GET | `/dc/templates/{template}/versions` | `{data: [{id, version_no, status, published_at}]}` |

```jsonc
// TemplateSummary
{ "id": "uuid", "code": "ENDO-RCT", "kind": "procedure", "specialty_id": "uuid", "procedure_id": "uuid",
  "title_ar": "…", "title_en": "…", "current_version_no": 1, "is_draft": false }
// Section
{ "id": "uuid", "ordinal": 1, "section_type": "risks", "condition": "always", "dedupe_key": null,
  "body_ar": "…", "body_en": "…", "edit_policy": "locked", "mandatory": true, "review_on_change": false }
// Field: a form field of a procedure template (`@field`, docs/dental-consent-template-format.md), in template order.
// type: checkboxes | choice | text; `other` adds «أخرى / Other» (free text ≤ 80); text answers ≤ 120.
{ "key": "medical_history", "type": "checkboxes", "label_ar": "التاريخ الطبي", "label_en": "Medical History",
  "required": false, "other": true,
  "options": [ { "key": "diabetes", "label_ar": "سكري", "label_en": "Diabetes" } ] }
```

## 6. Template administration (C3.1–C3.4) — portal, role `admin`

Under `/api/v1/admin/dc`, same middleware as the other admin routes.

| Method | Path | Body / result |
|---|---|---|
| GET/POST | `/specialties` | list / create `{code, name_ar, name_en, ordinal, active}` |
| PATCH | `/specialties/{id}` | partial update |
| GET/POST | `/procedures` | list (`?specialty_id=`, ordered by specialty ordinal, then Arabic name) / create `{specialty_id, code, name_ar, name_en, local_anaesthesia_default, radiography_default, active}` |
| PATCH | `/procedures/{id}` | partial update |
| GET/POST | `/templates` | list (`?kind=&specialty_id=&status=&q=`) / create `{code, kind, specialty_id?, procedure_id?, title_ar, title_en, selectable}` (module ⇒ selectable false, enforced) → creates draft version 1 |
| GET/PATCH | `/templates/{id}` | detail with versions / update titles, selectable. Detail and list rows carry `has_draft` (a draft version exists) and `draft_version_id` (the newest draft, or null); `is_draft` keeps its app meaning (the version summarised, here the current one, is unpublished). |
| POST | `/templates/{id}/retire` | status → retired (records untouched) |
| POST | `/templates/{id}/versions` | new draft version copied from the latest version |
| GET | `/versions/{id}` | version with sections and `fields: [Field]` (read-only: fields come only from the template file importer; `PUT …/sections` keeps them) |
| PUT | `/versions/{id}/sections` | replace the whole ordered section list of a **draft** version `{layout?, sections: [Section without id]}`; 409 `version_not_draft` otherwise |
| POST | `/versions/{id}/publish` | `{clinical_reviewer, legal_reviewer, approved_on}` → published, becomes `current_version_id`, previous published → archived. 422 if a reviewer or the date is missing. |
| POST | `/import` | multipart `file` (one template, format in `docs/dental-consent-template-format.md`) or JSON `{text}`; `?dry_run=1` validates only → `{data: {template_id, version_id, code, created, dry_run, warnings: [{line, message}]}}`, 201 when the import created the template (`created: true`), else 200 (`created: false`, also for a dry run), or 422 `template_import_invalid` with `details.errors: [{line, message}]` (Arabic messages) |

Library errors (in addition to the table above): 409 `version_not_draft` (changing or publishing a version that is not a draft), 409 `version_draft_exists` (a new version while a draft exists; `details.version_id`), 409 `template_retired` (new version or publish on a retired template), 422 `publish_requires_reviewers` (`details.missing`), 422 `version_empty` (publishing a version without sections), 422 `template_import_invalid`. On the app side, `GET /dc/templates/{template}` and `…/versions` answer 404 for a module, retired or unselectable template and 409 `template_not_published` for one with no published version (outside demo clinics). `PUT /versions/{id}/sections` also returns non-blocking content warnings as `meta.warnings: [{field, message}]`; its blocking content errors are 422 `validation_failed` on `sections.N.body_ar|body_en` (message ending in `(السطر N)`, the line of that body) or `sections.N.condition`, with the codes of the Conventions. All library messages, import errors and warnings included, are Arabic.

Seeders: the 14 specialties of plan Appendix B and the procedure catalogue, the general LA and radiography **modules** (kind `module`, not selectable), and a small set of clearly marked synthetic draft templates for demos and tests. Radiology holds modules only (Q-C4 default).

## 7. Examination-sheet OCR (C2.2, C2.3)

The image goes Laravel → docgen on the same host; docgen has no internet route and stores nothing. **Extracted values are never written to the database**: they live encrypted in the cache for 15 minutes and are purged on confirmation. `ocr_jobs` keeps only confidences and which fields the user corrected.

| Method | Path | Who | Body / result |
|---|---|---|---|
| POST | `/dc/ocr/jobs` | doctor, staff with `patients.manage`; `dc.scope:clinic`, `dc.entitled` | multipart `image` (JPEG, PNG or WebP, ≤ 10 MB; the app reduces the long edge to 2,400 px). Stored encrypted as a `consent_files` row of kind `exam_sheet` (`consent_id` null) and queued. → 202 `{data: OcrJob}` |
| GET | `/dc/ocr/jobs/{job}` | same as POST | `{data: OcrJob}`; the app polls every second until `completed`, `failed` or `expired` |
| POST | `/dc/ocr/jobs/{job}/confirm` | same | `{patient_id, corrected_fields: ["national_id", …]}` (any of the five names of §9.3) → 204. Saves `corrected_fields`, purges the cached values, and keeps the image with the patient (CR-1, §9.4; it is deleted now only when the retention setting is 0). A second confirm → 409 `ocr_job_confirmed`. |

```jsonc
// OcrJob
{
  "id": "uuid",
  "status": "pending",              // pending | processing | completed | failed | expired | confirmed
  "image": { "width": 2400, "height": 1800 },
  "fields": null | {                // only while completed and not expired
    "full_name":       { "value": "سلمى فهد العتيبي" | null, "confidence": 0.91, "uncertain": false, "box": { "x": 0.12, "y": 0.20, "w": 0.40, "h": 0.05 } | null },
    "national_id":     { "value": "1098765431" | null, "confidence": 0.62, "uncertain": true, "box": {…} | null },
    "mobile":          { "value": "0500000123" | null, "confidence": 0.80, "uncertain": false, "box": {…} | null },   // §9.3
    "age":             { "value": 34 | null, "confidence": 0.70, "uncertain": false, "box": null },                   // §9.3, a number
    "medical_file_no": { "value": null, "confidence": 0.0, "uncertain": true, "box": null }
  },
  "error_code": null | "unreadable_image" | "docgen_unavailable",
  "created_at": "…"
}
```

- `box` is normalised to the image (0–1, origin top-left), so the app can draw it on its own copy at any size.
- A field docgen can't read comes back with `value: null` and `uncertain: true`. Nothing is guessed. A national ID that fails the checksum is returned as read with `uncertain: true`.
- Errors: 422 `ocr_image_invalid` (`details.reason`: `unsupported_type`, `too_large`, `unreadable`), 404 `not_found` for another doctor's or clinic's job.
- Confirm: `corrected_fields` may be omitted (none corrected). `patient_id` must be a patient of the same doctor and clinic, else 404 `not_found`. A job that is `expired` can still be confirmed (the app holds what the user reviewed; confirming only records corrections and cleans up). A job that is `pending`, `processing` or `failed` → 409 `ocr_job_not_ready` (`details.status`).
- `expired` is saved on the job: the first read that finds a `completed` job's cached values gone (15 minutes) stores it, and the hourly clean-up stores it for any job nobody confirmed within 24 hours (deleting its image; a `failed` job keeps `failed` and its `error_code`, and loses its image too).
- The server re-encodes the image (EXIF and other metadata dropped, JPEG orientation applied, transparency on white) and brings the long edge down to 2,400 px itself if the app sent more; `image` is the stored size. Images over 25 megapixels → `too_large`.
- Retention: replaced by §9.4 (CR-1). `DC_EXAM_IMAGE_RETENTION_DAYS` unset (the default) keeps a confirmed sheet for good; a number deletes it that many days after confirmation (0: on confirmation). A sheet a consent links to is never deleted.
- docgen failures: unreachable, timed out, 5xx or 429 → retried twice with backoff, then `failed` / `docgen_unavailable`. A 4xx about the image (400, 413, 415, 422) → `failed` / `unreadable_image` at once. 401/403/404 (our configuration) → `docgen_unavailable` at once.

**docgen (internal only, not part of the public API).** Base URL `DOCGEN_URL` (default `http://docgen:8000`), header `X-Docgen-Token: <DOCGEN_TOKEN>`.
- `POST /ocr/fields`, multipart `image` → `{width, height, fields: {full_name, national_id, mobile, age, medical_file_no}}` (§9.3), each `{value, confidence, uncertain, box}` as above. A field an older docgen leaves out is unread.
- `POST /pdf/render`, JSON `{html, base_url: null}` → `application/pdf` bytes. HTML is self-contained (fonts and images inline); docgen never fetches anything.
- `GET /health` → `{status: "ok", mode: "docgen", tesseract: "5.x", weasyprint: "6x.x"}`.

## 8. Consent records, composer and preview (C5.1–C5.3)

Scope: the acting doctor + `X-Clinic-Id` (`dc.scope:clinic`). The doctor needs an active `owner` or `doctor` membership there. Employees need `consents.prepare` to create and preview, `consents.view` to list and read.

| Method | Path | Body / result |
|---|---|---|
| POST | `/dc/consents` | `dc.entitled`. Body below → 201 `{data: Consent}`. Creates the treatment episode, the record (status `draft`), its procedures and revision 1 of the composed content; when `ga_planned`, also the linked GA record (kind `ga`, `parent_id` = the treatment record, status `draft`). Header `Idempotency-Key` honoured as elsewhere. |
| GET | `/dc/consents?status=&patient_id=&kind=&per_page=&cursor=` | `{data: [ConsentSummary], meta: {path, per_page, next_cursor, prev_cursor}}`, newest first; `per_page` 1–50, default 20 |
| GET | `/dc/consents/{consent}` | `{data: Consent}` |
| POST | `/dc/consents/{consent}/preview` | Returns the current revision composed for display, `{data: ConsentDocument}`, and records a `preview_opened` event for that revision (plan §6.3 rule 6). Allowed while the record is `draft`. |

```jsonc
// POST /dc/consents
{
  "patient_id": "uuid",
  "kind": "treatment",                   // treatment | general
  "general_template_id": null,           // required when kind = general (a kind=general template)
  "procedures": [                        // required for treatment, 1–10, in the doctor's order
    { "procedure_id": "uuid", "placeholders": { "tooth": "36", "area": null },
      "fields": {                        // optional: answers to the template's fields (§5 Field), by key
        "medical_history": { "options": ["diabetes", "smoking"], "other": "Asthma" },  // checkboxes (or just ["diabetes"])
        "appliance": { "option": "fixed" },                                             // choice (or just "fixed"), or { "other": "…" }
        "implant_system": "4.1 x 10 mm"                                                 // text
      } }
  ],
  "local_anaesthesia": true,
  "radiography": false,
  "ga_planned": false,
  "is_minor": false,                     // drives sections with condition = minor
  "language_layout": "side_by_side",     // side_by_side | sequential
  "identity_source": "ocr",              // ocr | manual
  "ocr_job_id": "uuid" | null,           // must be a confirmed job of this patient when identity_source = ocr
  "department": "قسم التقويم" | null,    // optional «القسم / الوحدة / Dept.», any kind; trimmed, ≤ 60 (`department: string | max`)
  "fields": {                            // kind = general only, optional: answers to the general template's fields, same shapes
    "uses": { "options": ["record", "education"] }
  }
}
```

```jsonc
// ConsentSummary
{ "id": "uuid", "number": "DC-2026-000123", "kind": "treatment", "status": "draft",
  "patient": { "id": "uuid", "full_name": "…" }, "procedures_count": 2, "ga_consent_id": null | "uuid",
  "parent_id": null, "created_at": "…", "updated_at": "…" }

// Consent = ConsentSummary +
{ "doctor": { "id": "uuid", "name": "…" }, "clinic": { "id": "uuid", "name_ar": "…", "name_en": "…" },
  "procedures": [ { "procedure_id": "uuid", "code": "ENDO-RCT", "name_ar": "…", "name_en": "…",
                    "template_id": "uuid", "template_version_id": "uuid", "version_no": 2, "is_draft": false,
                    "placeholders": { "tooth": "36" },
                    "fields": { "appliance": { "option": "fixed", "other": null } },   // the answers as stored
                    "template_fields": [Field] } ],                                    // that version's definitions
  "general_template": { "id": "uuid", "code": "GEN-PHOTOGRAPHY", "title_ar": "…", "title_en": "…" } | null,  // a general record's template
  "fields": { "uses": { "options": ["record"], "other": null } },   // a general record's answers as stored; {} otherwise
  "template_fields": [Field],                                         // that general version's definitions; [] otherwise
  "local_anaesthesia": true, "radiography": false, "ga_planned": false, "is_minor": false,
  "language_layout": "side_by_side", "department": "…" | null, "identity_source": "ocr", "current_revision_no": 1,
  "uses_draft_content": false, "signed_at": null }

// ConsentDocument (preview)
{
  "consent_id": "uuid", "number": "DC-2026-000123", "revision_no": 1, "layout": "side_by_side",
  "watermark": null | "draft",           // "draft" when any block comes from an unpublished version (demo clinics only)
  "header": {
    "clinic": { "name_ar": "…", "name_en": "…", "logo": { "url": "…", "height_mm": 18 } | null },
    "doctor": { "name": "…", "licence_no": "…" | null },
    "patient": { "full_name": "…", "national_id_last4": "1234" | null, "medical_file_no": "…" | null },   // §9.5 for today's keys
    "department": "…" | null,            // «القسم / الوحدة / Dept.» of the record; absent on documents made before it existed
    "date": "2026-12-20",
    "title_ar": "إقرار موافقة مستنيرة", "title_en": "Informed consent",
    "procedures": [ { "name_ar": "…", "name_en": "…", "placeholders": { "tooth": "36" },
                      "fields": [ {               // self-contained: every field and option of the version, as on the paper form
                        "key": "appliance", "type": "choice", "label_ar": "نوع التقويم", "label_en": "Appliance",
                        "options": [ { "key": "fixed", "label_ar": "ثابت", "label_en": "Fixed", "checked": true },
                                     { "key": "clear_aligners", "label_ar": "شفاف", "label_en": "Clear aligners", "checked": false } ],
                        "other": null,           // the «Other» text when given
                        "text": null } ] } ],    // the value of a text field
    "fields": [ … ],                     // a general consent's own template fields, same shape; [] on other records
                                         // (absent on documents made before they existed)
    "parent": null
  },
  "blocks": [
    { "key": "p1.s3",                    // stable within a revision: p<n> = nth procedure, m.la / m.rad = modules, g = general
      "group": "procedure",              // procedure | module | general
      "procedure_index": 1 | null,
      "section_type": "risks", "condition": "always", "dedupe_key": null,
      "edit_policy": "locked", "mandatory": true, "review_on_change": false,
      "body_ar": "…", "body_en": "…",    // placeholders already filled; an unfilled one stays as {{tooth}}
      "source": { "template_id": "uuid", "version_id": "uuid", "section_id": "uuid" } }
  ]
}
```

**Composer rules** (plan §6.3), enforced and tested on the server:
1. For each procedure in order, its template's current published version (demo clinics: latest draft if none is published, which sets `watermark: draft`). No published version → 422 `template_not_published` with `details.procedure_id`. Procedure sections are added whole and never merged across procedures.
2. Sections with `condition = local_anaesthesia` / `radiography` / `minor` are kept only when that answer is true.
3. The general LA module (`MOD-LA-GENERAL`) once if `local_anaesthesia`; the general radiography module (`MOD-RAD-GENERAL`) once if `radiography`. Their current published (or demo draft) version.
4. General statements: two sections are the same statement only when they carry the same `dedupe_key`; the first occurrence wins, in procedure order. Text similarity is never used.
5. Order: procedure blocks, then LA module, then radiography module, then general blocks (`dedupe_key` set or `section_type = general`), then `patient_questions`, `patient_ack`, `doctor_ack`, `guardian` (guardian only when `is_minor`).
6. The GA record is composed from the `ga` template (`DEMO-GA` in demos; the published `kind = ga` template for the procedure's specialty, else the single general `ga` template). It never contains treatment sections, and the treatment record never contains GA sections.
7. The composed content (blocks without `header`) is stored as revision 1 in `consent_customizations` with `is_current = true`. Later customisation (phase 4) adds revisions; the template versions are never written to.

**Numbering:** `DC-<year>-<6-digit sequence>`, one sequence per year across the platform, allocated in the create transaction. The GA record uses the treatment number plus `-GA`.

**Errors:** 422 `validation_failed`, 422 `template_not_published`, 409 `consent_not_draft` (preview of a record that is no longer a draft), 404 `not_found`, 403 `grant_required` / `entitlement_required`, 422 `ocr_job_invalid` (the job is not confirmed, or belongs to another patient).

**Events** (`consent_events`, insert-only, hash-chained, metadata only, no content): `created` and `preview_opened` (with `revision_no`). Discarding a draft is not in this phase; abandoned drafts simply stay in `draft`.

**Details settled while building (C5.1–C5.3):**
- *Body:* `ga_planned` is accepted only with `kind = treatment` (a GA record hangs off a treatment record); `procedures` only with `treatment`, `general_template_id` only with `general`, `ocr_job_id` only with `identity_source = ocr`. The same `procedure_id` may appear twice (two teeth). `placeholders` takes only `tooth` (≤ 220 characters: the FDI numbers marked on the chart, `36, 37`) and `area` (≤ 40).
- *Template fields:* `procedures.<i>.fields` is checked against the fields of the version procedure i resolved to, and stored normalised (`consent_procedures.fields`: checkboxes `{options, other}` with the options in template order, choice `{option, other}`, text trimmed; unanswered fields left out). Field codes on `procedures.<i>.fields.<key>`: `unknown_field`, `answer_invalid` (wrong shape), `unknown_option` (on `….option` or `….options.<n>`), `other_not_allowed` / `other_too_long` (on `….other`), `one_choice_only` (an option and an Other text on a choice), `answer_too_long` (text > 120), `field_required`; `fields_invalid` on `procedures.<i>.fields` when it is not an object. A general consent's template may have fields too: top-level `fields` (only with `kind = general`, else `fields: prohibited_unless`) is checked against the fields of the general template version the record resolved to, with the same codes on `fields.<key>` (`fields_invalid` on `fields`), and stored normalised on `consent_records.fields` (`{}` on every other record) with the version in `consent_records.general_template_version_id`. A corrected consent (§12.3) sends its own answers like a new one.
- *Field codes* (`error.details.codes`): `patient_id: not_found` (missing or another doctor's/clinic's patient); `procedures.<i>.procedure_id: procedure_not_selectable` (inactive procedure or specialty, or no active selectable template — a retired one counts as none); `general_template_id: template_not_selectable` (not an active, selectable `kind = general` template).
- *`template_not_published` details:* `procedure_id` for a procedure template, `template_id` for the general template, `template_code` (`MOD-LA-GENERAL` / `MOD-RAD-GENERAL`) for a module, `template_kind: "ga"` when no GA template can be used.
- *Identity:* `identity_confirmed_by` / `identity_confirmed_at` are the caller and the time of creation. With `ocr`, the job must be this doctor's, in this clinic, `status = confirmed` and confirmed for this `patient_id`: the OCR confirmation (§7) now stores `ocr_jobs.patient_id`.
- *Block keys:* `p<n>.s<ordinal>` for anything from procedure n (its general and closing sections keep that key with `group: general`), `m.la.s<ordinal>` / `m.rad.s<ordinal>` for the modules, `g.s<ordinal>` for the record's own general or GA template. Blocks from a module or from the record's own template take the placeholders of the procedure when there is exactly one; otherwise theirs stay `{{name}}`. Guardian sections need `is_minor` whatever their condition. A general record may also carry the LA and radiography modules when those answers are true; it is ordered body, modules, general, closing.
- *GA record:* `local_anaesthesia` and `radiography` are false on it (it never carries the modules), it has no procedures of its own (`procedures: []`), and its preview header lists the treatment record's procedures. `ga_consent_id` on the treatment record points at it.
- *Rule 6 choice:* for each procedure specialty in order, an active selectable `kind = ga` template of that specialty (published; in a demo clinic, else its draft); then the general GA templates (no specialty) the same way, first by code.
- *Preview:* `header.date` is the record's creation date; `header.title_*` is the generic title for a treatment record and the template's title for a general or GA record; the logo `url` is the 5-minute signed link of §3 and `height_mm` the clinic's `logo_max_height_mm`; `doctor.licence_no` is the SCFHS licence number from the doctor's profile; `medical_file_no` is the most recent file number as staff typed it.
- *Idempotency:* the key is unique per doctor and clinic; a repeat returns 201 with the record the first request created (the body is not compared).
- *Event chain:* per consent. `hash = sha256(prev_hash ‖ canonical JSON {consent_id, occurred_at (UTC, whole seconds), actor_id, actor_role, event, metadata with sorted keys})`, `prev_hash` = the previous event of the same consent, null for its first, which is always `created`. Metadata values are ids, integers, booleans and short Latin codes only.
- *Statuses:* changes follow plan §6.5; besides the drawn arrows, `awaiting_fingerprint → awaiting_doctor_finalization` is allowed (signature drawn first). Any other change is 409 `invalid_transition` with `details.from` / `details.to` (used from phase 4).

## 9. Revised brief, 19 Dec 2026 (CR-1)

The client revised the brief. These rules **replace** anything older in this file or in the plan that conflicts with them. The owner accepted them within the current scope.

### 9.1 No fingerprint, anywhere

- Nothing about a fingerprint is captured, drawn, stored or shown: no widget, no status, no file kind, no column, no event, no API, and nothing in the PDF. No device biometrics (Touch ID, Face ID, Android biometrics) take part in the patient's consent. The app lock for staff is unchanged, because it protects the device and is not part of the consent.
- Migration: drop `awaiting_fingerprint` from the status check, `fingerprint` from the `consent_files` kind check, `consent_signatories.fingerprint_file_id` (and its FK), and `fingerprint_completed` from the event types. No production data exists, so nothing is migrated.
- Statuses are now: `draft`, `awaiting_patient_review`, `awaiting_signature`, `awaiting_doctor_finalization`, `signed`, `declined`, `withdrawn`, `superseded`.
- Transitions: `draft → awaiting_patient_review` (presented), `awaiting_patient_review → awaiting_signature` (the patient finished reading), `awaiting_signature → awaiting_doctor_finalization` (signed and explicitly confirmed), `awaiting_patient_review | awaiting_signature → declined`, `awaiting_doctor_finalization → draft` (doctor sends back; the signature is discarded), `awaiting_doctor_finalization → signed` (phase 5), `signed → withdrawn | superseded` (phase 5). The extra edge added in phase 3 goes away. Anything else is 409 `invalid_transition`.

### 9.2 Patient fields

| Field | Rule |
|---|---|
| `full_name` | Required. |
| `national_id` | **Required.** 10 digits starting with 1 or 2, as before. |
| `mobile` | **Required.** Saudi mobile, stored normalised as `+9665XXXXXXXX`; accepts `05XXXXXXXX`, `5XXXXXXXX`, `9665…`, `+9665…` and Arabic-Indic digits. For a minor or a patient without a phone, the guardian's number is entered and `mobile_owner = "guardian"` (default `"patient"`). |
| `age` | Optional. Whole years 0–120, only when written on the sheet or typed. **Never computed** from a birth date or anything else. |
| `medical_file_no` | Optional, as before. |

- `mobile` is an identifier of type `mobile` in `patient_identifiers` (encrypted value, keyed hash of the normalised form, `last4`). It is not unique: family members may share a number. `age` is an encrypted column on `patients` (null when unknown), with `age_recorded_at`.
- Patient JSON adds `mobile_last4`, `mobile_owner`, `age` (number or null). The full mobile is never returned in lists; `GET /dc/patients/{patient}` returns it masked (`05• ••• 4417`). The patient-facing screen and the PDF show the masked form.
- `POST /dc/patients` and `/match` accept `mobile`, `mobile_owner`, `age`. New field codes: `mobile: required | invalid_format`, `national_id: required`, `age: integer | between`.
- Search: a query that normalises to a Saudi mobile number (`05…`/`+9665…`/`9665…`) searches the `mobile` hash. It is a new tier before national ID: (0) mobile, (1) national ID, (2) file number, (3) name. The search also takes `?age=` as an exact filter on top of any tier.
- Existing rows (demo data only) without a national ID or mobile stay readable; the new rules apply on create. Seeds and fakes get synthetic numbers (`0500000xxx`).
- Staff identity check: `POST /dc/patients` and the consent create accept `id_document_checked: bool`. When true, the server records who and when (event `identity_document_checked` on the consent; `identity_document_checked_by/at` on the record). It is never described as a government identity check.

### 9.3 OCR: five fields

- docgen returns `full_name`, `national_id`, `mobile`, `age`, `medical_file_no`, each `{value, confidence, uncertain, box}`. `age` is returned only when an explicit age is written next to an age label («العمر», «السن», "Age"), as an integer; a birth date is never read or used. The doctor's name, birth dates and addresses are never read.
- `mobile` is returned normalised to `05XXXXXXXX` when it reads as a valid Saudi mobile number, else as read with `uncertain: true`.
- `corrected_fields` accepts the five names. The app requires `full_name`, `national_id` and `mobile` before it continues (typed if not read); `age` and `medical_file_no` may stay empty.

### 9.4 Examination sheet is kept

- The sheet image is **kept indefinitely** with the patient and the consent (owner decision, Q-C6). `DC_EXAM_IMAGE_RETENTION_DAYS` defaults to **null = forever**; a number still means "delete that many days after confirmation". The hourly clean-up still deletes images of jobs that were **never confirmed** within 24 hours.
- On confirm, the image file gets `patient_id`, and on consent create (`identity_source = ocr`) the consent links to it (`consent_records.exam_sheet_file_id`). Event `exam_sheet_linked`.
- `GET /dc/patients/{patient}/exam-sheets` → `{data: [{id, created_at, url (5-minute signed link)}]}` (doctor, or staff with `patients.manage` or `consents.view`), audited on each link issued.

### 9.5 Template placeholders

- New placeholders filled from the patient: `{{patient_name}}`, `{{patient_national_id}}` (in full, as in the document header), `{{patient_mobile}}` (always masked, `05• ••• 4417`), `{{patient_age}}`, `{{medical_record_number}}`.
- One rule for the document (preview, patient screen, PDF): the national ID is shown **in full**, the mobile **masked**. `header.patient` therefore carries `national_id` (full) instead of `national_id_last4`, plus `mobile_masked`, `mobile_owner`, `age` and `sex` (`male` | `female` | null; absent on documents made before it existed). When `mobile_owner = guardian` the label is «جوال ولي الأمر / Guardian's mobile», else «الجوال / Mobile». Lists and search results keep `last4` only.
- An optional value that is missing (age, file number) removes **the whole line** that holds the placeholder, cleanly: never `null`, an empty value or a leftover `{{…}}`. A required one that is missing is a 422 `placeholder_missing` at create time (`details.placeholder`).
- The admin can add or remove these placeholders in any template's draft version through the normal editor or import; `unknown_placeholder` accepts them. Published versions are never changed.

### 9.6 Timestamps

All event times come from the server clock (UTC) and are shown in the clinic's time zone (default `Asia/Riyadh`, new `clinics.timezone`). Events recorded with no readable values: `exam_sheet_captured`, `patient_data_confirmed` (with `corrected_fields`), `identity_document_checked`, `created`, `preview_opened`, `presented`, `review_completed`, `signature_captured`, `consent_confirmed`, `declined`, `sent_back`, and from phase 5 `finalised`, `pdf_generated`, `pdf_downloaded`, `document_retrieved`.

**Details settled while building (CR-1, §9.2–§9.6):**
- *Patient JSON:* `mobile_last4`, `mobile_owner`, `age` everywhere; `mobile_masked` only on `GET /dc/patients/{patient}`. The mobile is not listed in `identifiers` (so clients that read `identifiers` see no new type). The mask is the fixed `05• ••• ` followed by the last four digits.
- *Input:* `mobile` is normalised before validation (spaces, dashes, Arabic-Indic digits; `05…`, `5…`, `9665…`, `+9665…`, `009665…`); anything else is `mobile: invalid_format`. `mobile_owner: in`. `age` takes a number or digits (Arabic-Indic too): `age: integer | between`. `id_document_checked: boolean`. On the match route every field is optional (`full_name: required_without_all` when none of name, national ID, mobile, file number is sent).
- *Search:* tier 0 takes a mobile written with its prefix (`05…`, `9665…`, `+9665…`); a bare `5XXXXXXXX` is not a mobile in a search (it could be a file number). A mobile-shaped `q` that finds nobody tries file numbers and then answers empty, never a name search. `?age=` (0–120) is applied inside every tier, so a tier answers only if it has someone of that age. The age is stored encrypted with a keyed hash (`patients.age_hash`) for this filter.
- *Sex and department (the paper form's «الجنس / Sex» and «القسم / الوحدة / Dept.»):* both optional and never blocking. `patients.sex` is `male` or `female`, encrypted like the age, typed by staff only (the sheet reading never fills it); the `dc.patient.created` audit row says only `sex_recorded: true|false`. `consent_records.department` is free text (≤ 60, trimmed, blank = null) given on `POST /dc/consents` or a correction, for treatment and general records alike; the GA record of the episode and a withdrawal or addendum take their parent's. Both are frozen into `header` (`header.patient.sex`, `header.department`), so the signed document keeps them. The PDF's patient table shows «الجنس / Sex» with both options and the chosen one ticked, and «القسم / الوحدة / Dept.» as a fact; neither row appears when not set.
- *Document check on a patient:* `POST /dc/patients` with `id_document_checked` records it in the `dc.patient.created` audit row (`id_document_checked: true`; who and when are the row's actor and time). On a consent it sets `identity_document_checked_by/at` on the record (and on its GA record) and adds the event to both chains.
- *Consent events at create* (after `created`, in this order, ids/times/field names only): `identity_document_checked` (when sent), then for `identity_source = ocr`: `exam_sheet_captured` `{ocr_job_id, file_id, captured_at}`, `patient_data_confirmed` `{ocr_job_id, corrected_fields, confirmed_at}`, and `exam_sheet_linked` `{file_id, ocr_job_id}` when the sheet is still stored. The GA record gets `identity_document_checked` and `exam_sheet_linked` only. Before a consent exists, the capture and confirmation are the audit rows `dc.ocr.started` and `dc.ocr.confirmed` (`image_linked`, `file_id`, no values).
- *Kept sheet:* on confirm, `consent_files.patient_id` is set (the only update the database allows on `consent_files`: once, on an `exam_sheet` row, nothing else changed). Consent create links `consent_records.exam_sheet_file_id` only to a sheet confirmed for that patient. A linked sheet is never deleted, even with a retention number. `GET /dc/patients/{patient}/exam-sheets` lists only sheets confirmed for the patient in the selected clinic, newest first; each listed link writes a `dc.exam_sheet.link_issued` audit row (ids only). The link serves `image/jpeg` at `/api/v1/dc/exam-sheets/{file}/file` (signed, 5 minutes).
- *Placeholders:* the stored revisions keep `{{patient_…}}` as written; they are filled when the document is built (preview today), so no patient value is copied into `consent_customizations`. Required: `patient_name`, `patient_national_id`, `patient_mobile`; the check at create covers the record and its GA record, and `details.placeholder` names the first one missing. A removed line leaves no blank gap (blank runs collapse to one paragraph break). `{{tooth}}`/`{{area}}` keep the §8 rule (left as `{{name}}` when empty).
- *Time zone:* `clinics.timezone` (default `Asia/Riyadh`) is in the Clinic JSON (`timezone`) and editable by `PATCH /dc/clinics/{clinic}`; any IANA name PHP knows (`timezone:all`), else `timezone: timezone`. Times in the API stay UTC; the clients convert.

## 10. Customisation (C6, phase 4)

Scope as §8; employees need `consents.prepare`. Only a record in `draft` can be customised (else 409 `consent_not_draft`). Revisions are rows of `consent_customizations`; exactly one is current.

| Method | Path | Body / result |
|---|---|---|
| GET | `/dc/consents/{consent}/customizations` | `{data: [{revision_no, mode, author: {id, name}, created_at, is_current, changes_count}]}` |
| POST | `/dc/consents/{consent}/customizations` | `{base_revision_no, mode: "additional_text"|"advanced"|"saved_version", changes: [Change]}` → 201 `{data: {revision_no, document: ConsentDocument, warnings: [...]}}`. Applies the changes to `base_revision_no`, which must be the current one (else 409 `revision_conflict`, `details.current_revision_no`). |
| GET | `/dc/consents/{consent}/customizations/diff?from=&to=` | Word-level diff per block and language, default `from` = revision 1 (the template text), `to` = current. `{data: {blocks: [{key, lang, ops: [{op: "equal"|"insert"|"delete", text}]}], changes: [ChangeRow]}}` |
| POST | `/dc/consents/{consent}/customizations/reset` | New revision equal to revision 1 → 201 as POST |
| POST | `/dc/consents/{consent}/customizations/submit-for-review` | `{block_keys: [...], note}` → 201 `{data: {proposal_id}}`, a `template_change_proposals` row for the admin queue |

```jsonc
// Change
{ "op": "add_block",    "after_key": "p1.s4", "body_ar": "…", "body_en": "…", "reason": null }   // mode A: new additions block (key "x<n>")
{ "op": "append",       "key": "p1.s5", "lang": "ar", "text": "…", "reason": null }               // addition_only or editable
{ "op": "replace",      "key": "p1.s5", "lang": "en", "text": "…", "reason": "…" }                // editable only
{ "op": "remove_block", "key": "x2", "reason": "…" }                                            // not mandatory; deletion_restricted needs reason
```

- The server enforces the edit policy of each block: `locked` → 422 `block_locked`; removing a `mandatory` block → 422 `block_mandatory`; `addition_only` accepts `append` only → 422 `addition_only`; `deletion_restricted` without a reason → 422 `reason_required`. Errors are per change: `details.changes: [{index, code}]`.
- Every applied change writes a `consent_content_changes` row (type, both texts, reason, author via the revision, time). `review_on_change` blocks set `review_flag` and are listed in `warnings`; they **do not block signing** (Q-C8 default) but appear in the admin queue.
- Text accepts the template subset (paragraphs, bullets, bold, no HTML), up to 4,000 characters per block and language. No percentages check applies to the doctor's own text.
- A new revision makes earlier previews stale: the next present needs a preview of the current revision (rule 6).
- Portal: `GET /api/v1/admin/dc/proposals?status=` and `POST /api/v1/admin/dc/proposals/{id}/accept|reject` `{note}`. Accept creates a new **draft** version of the template with the proposed text (409 `version_draft_exists` if one exists); nothing is published.
- Events: `customised` (`revision_no`, `changes_count`), `customization_reset`, `proposal_submitted`.

**Details settled while building (§10):**
- *Permissions and middleware:* every customisation route needs `consents.prepare` for an employee (the doctor always can). `POST …/customizations` and `…/reset` also take `dc.entitled`; the list, the diff and submit-for-review do not. A record of another doctor or clinic is 404 on every route.
- *Status:* `POST …/customizations` and `…/reset` need `draft` (409 `consent_not_draft`, `details.status`). The list, the diff and submit-for-review work in any status (they change nothing in the record).
- *Concurrency:* a write locks the consent row (the lock the event chain takes), then the current revision, then compares `base_revision_no`; a second writer from the same base waits and gets 409 `revision_conflict`. Reset takes an optional `base_revision_no` with the same check. The partial unique index keeps one current revision in the database whatever happens.
- *Per-change errors:* 422 with `error.code` = the code of the first failing change and `details.changes: [{index, code, message}]` for every failing change; nothing is applied if any fails. Codes: `block_not_found`, `block_locked`, `advanced_mode_required`, `addition_only`, `block_mandatory`, `reason_required`, `text_too_long` (a block's text over 4,000 characters after the change), `no_change` (a replace with the same text). They are checked in that order, so a locked block says `block_locked` in any mode.
- *Policy table:* `append` works on `editable`, `addition_only` and `deletion_restricted`. `replace` works on `editable`, and on `deletion_restricted` with a reason. `remove_block` needs a block that is not `mandatory` and not `addition_only`, and a reason on `deletion_restricted`. `add_block` inserts after any block, locked ones included, because it changes no template text. `mandatory` only forbids removal; a mandatory `editable` block can be rewritten.
- *Modes:* `additional_text` (mode A) allows `add_block` and `append` on template blocks. `replace` and `remove_block` on a template block need `advanced` or `saved_version`, else `advanced_mode_required`. The doctor's own `x<n>` blocks are editable and removable in every mode. Reset stores its revision with mode `saved_version`.
- *Changes apply in order* to a working copy, so one request can add `x1` and then append to it. `append` adds the text as a new line (`old + "\n" + text`). Texts are trimmed and line endings unified, as template bodies are.
- *Added blocks:* key `x<n>`, numbered from 1 per consent and never reused (a reset does not free a number). Shape: `group: "additions"`, `section_type: "additions"`, `condition: "always"`, `edit_policy: "editable"`, `mandatory: false`, `review_on_change: false`, `source` all null. `body_ar` or `body_en` may be empty, but not both.
- *Text checks:* validation errors (422 `validation_failed`) on `changes.N.text` / `body_ar` / `body_en` with the codes `html_not_allowed`, `unclosed_bold`, `placeholder_not_allowed` (no `{{…}}` in the doctor's text: nothing would fill it), `required` and `max` (4,000). There is no percentage or risk-rate check. A request takes 1–50 changes, and a reason is at most 500 characters.
- *Change rows:* `append` gives `added` (original = text before, new = text after); `replace` gives `modified`; `add_block` gives one `added` row per non-empty language (original null); `remove_block` gives one `removed` row per non-empty language (new null). `changes_count` (in the list and in the `customised` event) counts these rows. The `customised` metadata is `{revision_no, base_revision_no, mode, changes_count, review_flagged}`. The `customization_reset` metadata is `{revision_no, base_revision_no}`.
- *Warnings:* `[{key, code: "review_on_change", message}]`, once per flagged block touched (append, replace or remove).
- *Document in the response:* the new revision as a ConsentDocument. It is **not** a preview: no `preview_opened` is recorded, so a present after a customisation needs `POST …/preview` again. The preview event carries the revision it showed.
- *Diff:* `from` and `to` are revision numbers (default 1 and current). A number the consent doesn't have is 422 on that field, code `not_found`. Either order works. `blocks` lists only the block/language pairs that differ, each with `status: "added"|"removed"|"modified"`, in the `to` order, with removed blocks placed right after the block they followed. The ops concatenate back to both texts: `equal` + `delete` give the old text, `equal` + `insert` the new one. Tokens are runs of whitespace or of anything else, so a word keeps its punctuation and diacritics in either script. The LCS counts words only (a shared space weighs nothing). Spaces that both sides of a change share are moved out of the change, and a lone space between two changes is folded into them. `changes` are the ChangeRows of the revisions after the lower number up to the higher: `{revision_no, key, lang, type, original_text, new_text, reason, review_flag, author: {id, name}, created_at}`.
- *Proposals:* `block_keys` 1–30 distinct keys and an optional `note` (≤ 500). Each key must be a block of the current revision (`not_found`) that comes from a template section (`not_proposable` for `x<n>` blocks) and differs from revision 1 in a language (`unchanged`). All keys must come from one template (`block_keys: mixed_templates`), so a consent with two procedure templates sends one proposal per template. The table changed to one row per submission (template, source version, note, decision, `result_version_id`) with `template_change_proposal_items` (block key, section id, ordinal and type, language, original and proposed text).
- *Proposed text is template text:* when the doctor only appended, it is the section's own template text (placeholders intact) plus the appended part. Otherwise it is the doctor's text. In both cases, the values the composer filled into that section (read back by matching the template text against revision 1) are turned back into `{{name}}`. Event `proposal_submitted`: `{proposal_id, template_id, items_count}`.
- *Admin API:* `GET /admin/dc/proposals?status=&per_page=&cursor=`, newest first, `{data: [ProposalSummary], meta: {next_cursor}}`. ProposalSummary is `{id, status, template: {id, code, title_ar, title_en}, version: {id, version_no}, items_count, note, proposed_by: {id, name}, created_at, decided_by, decided_at, decision_note, result_version_id}`. `GET /admin/dc/proposals/{id}` adds `items: [{block_key, section_id, section_ordinal, section_type, lang, original_text, proposed_text, diff}]`. The consent id is not shown to the admin. Accept and reject take `{note?}` and answer with the detail. A decided proposal is 409 `proposal_not_pending` (`details.status`).
- *Accept:* in one transaction, a new draft version is copied from the template's latest version (as `POST /templates/{id}/versions`; 409 `version_draft_exists` or `template_retired` from there). Each item's text goes into the draft section with the same ordinal and type, else 409 `proposal_outdated` (`details.block_key`) and no draft is left. `meta.content_problems` lists the library content errors (`ContentRules`) the draft now has, for the editor to fix before publishing. Publishing stays the two-reviewer step of §6. Accept and reject are audited (`dc.proposal_accepted`, `dc.proposal_rejected`).

## 11. Patient signing session (C7.1–C7.4, phase 4; finalisation is phase 5)

Scope as §8. Starting a session needs `consents.sign_session` for an employee; the doctor always can. The session runs on the same device in **patient mode**.

| Method | Path | Body / result |
|---|---|---|
| POST | `/dc/consents/{consent}/present` | From `draft`, needs a `preview_opened` event for the current revision (else 409 `preview_required`). Body `{signatory: {role: "patient"|"guardian"|"representative", full_name?, relation?, id_number?}}` (guardian/representative details required for those roles; a minor's record is signed by the guardian only). → `{data: {session: SigningSession, document: ConsentDocument}}`, status `awaiting_patient_review`. |
| POST | `/dc/consents/{consent}/review-complete` | `{revision_no, document_sha256}` once the text was scrolled to the end → status `awaiting_signature`. |
| POST | `/dc/consents/{consent}/signature` | multipart `image` (PNG, white background, 1,600–4,000 px wide, ≤ 2 MB), `revision_no`. Checks minimum content (enough dark pixels in enough of the box). Stores it encrypted as a **temporary** `consent_files` row of kind `signature` (replacing an earlier one of this session). → `{data: SigningSession}`. 422 `signature_invalid` (`details.reason`: `blank`, `too_small`, `bad_image`). |
| POST | `/dc/consents/{consent}/confirm` | `{revision_no, document_sha256, agreed: true}`. Needs the signature, `agreed === true` (an unticked box can't be sent) and the revision still current (409 `revision_conflict`). Records the exact revision and the SHA-256 of the canonical document the patient saw → status `awaiting_doctor_finalization`. |
| POST | `/dc/consents/{consent}/decline` | `{reason_code?: "not_ready"|"wants_time"|"other"}` from `awaiting_patient_review` or `awaiting_signature` → `declined`. Deletes the temporary signature. |
| POST | `/dc/consents/{consent}/send-back` | Doctor only, from `awaiting_doctor_finalization` → `draft`. Deletes the temporary signature. |
| GET | `/dc/consents/{consent}/signing-evidence` | Doctor/`consents.view`: `{data: {signatory, signature_url (5-minute link, until finalisation), review_completed_at, signature_captured_at, confirmed_at, revision_no, document_sha256}}` |

```jsonc
// SigningSession
{ "consent_id": "uuid", "status": "awaiting_signature", "revision_no": 2,
  "signatory": { "role": "patient", "full_name": "…", "relation": null, "id_last4": null },
  "review_completed_at": "…" | null, "signature_captured_at": "…" | null, "confirmed_at": null }
```

- `document_sha256` is the SHA-256 of the canonical JSON of the ConsentDocument (blocks in order, keys sorted, header without the logo URL). The server recomputes it and refuses a mismatch with 409 `document_changed`.
- **Patient mode reads Arabic only.** The app shows the signatory the Arabic side of the document (`body_ar`, `title_ar`, `name_ar`, `label_ar`) and Arabic labels, whatever the app's language; this is presentation only. `present` still returns the whole bilingual document, `document_sha256` is still the hash of that whole document, and the final PDF stays bilingual (§15). No request carries a reading language.
- The signature is a fresh drawing every time: there is no route that copies or reuses one, and an image whose SHA-256 equals any earlier signature in the platform is refused (`signature_invalid`, `reused`).
- **Temporary signature:** after the final PDF is stored and verified (phase 5) the separate signature file is deleted; only the PDF keeps it. Until then it is encrypted in the vault. No reusable signature store exists.
- No OTP, no patient account, no email, at any step. Nothing in the API or UI calls the signature identity verification.
- Events: `presented`, `review_completed`, `signature_captured`, `consent_confirmed`, `declined`, `sent_back`, each with `revision_no`.

**Canonical document (`document_sha256`).** Computed by `Records/DocumentHash` on the server and the same way in the app:
1. Start from the ConsentDocument JSON exactly as the API returned it (`document` of `present`, identical to the preview of that revision) and remove `header.clinic.logo.url` (a signed link that changes with every request). `logo` stays: `null`, or the object with its remaining keys (`{"height_mm":18}`).
2. Objects: keys sorted by their UTF-8 bytes, at every depth. Arrays keep their order (blocks in document order). An empty object stays `{}`, an empty array `[]`.
3. Serialise with no whitespace. Strings are UTF-8; only `"`, `\` and U+0000–U+001F are escaped (`\b \f \n \r \t`, else `\u00xx` in lower case); `/`, Arabic letters, U+2028/U+2029 and every other character are written as they are. Numbers are integers in decimal; `true`, `false`, `null` as literals.
4. `document_sha256` is the lower-case hex SHA-256 of those bytes (the server also accepts upper case).

Example: `{"c":[],"b":{},"a":"x/y\n"}` → `{"a":"x/y\n","b":{},"c":[]}`.

**Details settled while building (§11):**
- *Storage:* the signing party is the record's single non-doctor row of `consent_signatories` (a partial unique index allows one patient, guardian or representative per record). New columns: `review_completed_at`, `signature_sha256`, `signature_captured_at`, `confirmed_at`, `confirmed_revision_no`, `document_sha256`, `decline_reason`. Name and ID number are encrypted by the application; `relation` is plain text (≤ 80). A confirmation is all or nothing (check constraint). Confirm also sets `consent_records.patient_ack_at`; decline sets `declined_at`; send-back clears `patient_ack_at`.
- *Signatory body:* `role` is `patient`, `guardian` or `representative` (`in` otherwise). For `patient`, the name comes from the patient record and `full_name`, `relation`, `id_number` must be absent (`prohibited`). For the other two all three are required (`required`); `full_name` ≤ 160 with letters (`invalid`), `relation` ≤ 80, `id_number` normalised like a national ID (Arabic-Indic digits, spaces, dashes) and 10 digits starting with 1 or 2 (`invalid_format`). A minor's record (`is_minor`) refuses `patient` and `representative` with `signatory.role: guardian_required`: only a guardian signs it (DC-D14). A representative may sign for an adult. `id_last4` is the last 4 of the signatory's ID number (null for the patient).
- *Present:* needs a `preview_opened` event whose `revision_no` is the current revision (409 `preview_required`, `details.revision_no`); a preview from before a send-back still counts when the revision didn't change. Presenting again after a send-back deletes the earlier signing party. Response 200 `{data: {session, document}}`.
- *Revision and hash:* `review-complete`, `signature` and `confirm` refuse a `revision_no` other than the current one with 409 `revision_conflict` (`details.current_revision_no`), checked after the status. `review-complete` and `confirm` then recompute the document and refuse a different hash with 409 `document_changed` (`details.revision_no`), e.g. when the patient's name was corrected in between. `document_sha256` must be 64 hex characters (`invalid_format`).
- *Statuses:* each step checks its transition with `ConsentStatus::assertCanBecome` under a `FOR UPDATE` lock of the record, so of two simultaneous confirms exactly one succeeds and the other gets 409 `invalid_transition`. `signature` changes no status and is refused outside `awaiting_signature` with 409 `invalid_state` (`details.status`). `confirm` without a stored signature is 409 `signature_required`.
- *Signature image:* multipart `image` (missing → 422 `validation_failed`, `image: required`) and `revision_no`. Everything else about the image is 422 `signature_invalid`: `bad_image` (not a PNG by its signature bytes, unreadable, > 2 MB, width outside 1,600–4,000 px, height outside 300–2,000 px, or more than half the pixels dark, i.e. not on white); `blank` (under 0.05 % ink); `too_small` (under 0.3 % ink, or ink spanning < 20 % of the width or < 10 % of the height, or in fewer than 3 cells of an 8 × 4 grid); `reused`. The check runs with GD on a copy shrunk to 400 px wide by area averaging and flattened on white (transparent = white); ink is luminance < 200.
- *Reuse:* the SHA-256 of every accepted signature goes into `consent_signature_hashes` (insert-only, linked to nothing), so an image equal to any earlier signature in the platform is refused even after its file was deleted. The same bytes sent again for the signature this session already holds (a retry after a lost answer) return 200 and change nothing.
- *Temporary file:* `consent_files` kind `signature`, encrypted in the vault, linked through `signature_file_id`. A new drawing replaces it (the old row and blob are deleted). Decline and send-back delete the row in the transaction and the blob after commit. The insert-only trigger now lets kind `signature` be deleted (a signatory pointing at it still keeps it through the foreign key), and after signing a signatory accepts exactly one change, dropping `signature_file_id`, for phase 5.
- *Database rule:* a record becomes `signed` only with a confirmed patient, guardian or representative signatory (deferred constraint trigger), replacing the old two-drawing rule.
- *Send-back:* the doctor only; an employee gets 403 `doctor_required` whatever the grant. It deletes the signing party with its signature and confirmation. The answer is a SigningSession with `signatory: null`.
- *Decline:* `reason_code` optional (`in` for anything else), stored on the signatory and in the event. The session then shows `signature_captured_at: null` (no signature exists any more); the evidence keeps the capture time.
- *Evidence:* the signing party (or `null`), and `signature_url` while a signature file exists and the record was never signed: a 5-minute signed link `GET /api/v1/dc/signatures/{file}/file?u=<viewer>` (no token; the signature is the check). Issuing (`dc.signature.url_issued`) and opening (`dc.signature.viewed`) are both audited. `revision_no` and `document_sha256` are the confirmed ones (null before confirm).
- *Events:* metadata is `revision_no` plus `signatory_role` (presented), `file_id` and `replaced` (signature_captured), `reason_code` (declined); never a name, an ID number or a hash. Event types `acknowledged` and `signature_completed` were renamed to `review_completed` and `signature_captured`; `consent_confirmed` and `sent_back` were added.
- *Throttling:* `signature` is also under `throttle:uploads`. No `dc.entitled` on these routes.
- *Fingerprint removal (§9.1):* done by a new migration; the earlier migrations that created and constrained the fingerprint column, kind and status are left unchanged, as migrations already run elsewhere.

### 11.1 Optional witnesses

Like the «الشهود / Witnesses» table of the clinic's paper forms: up to **two** witnesses, never required. They are added after the signing party confirmed (`awaiting_doctor_finalization`) and before the doctor finalises, on the clinic's device (the staff side, out of patient mode): from the doctor's review, staff (or the doctor) tap «إضافة شاهد», type the witness's full name (or let the witness type it), and hand the device to the witness, who signs on the same signature pad. Same roles as the session: the doctor, or an employee with `consents.sign_session`.

| Method | Path | Body / result |
|---|---|---|
| POST | `/dc/consents/{consent}/witnesses` | multipart `full_name` (≤ 160, with letters; spaces collapsed like the signatory's), `image` (the same PNG rules as the signature). → 201 `{data: Witness}`. The same image sent again for a witness this record holds (a retry after a lost answer) → 200 with that witness, nothing new. |
| DELETE | `/dc/consents/{consent}/witnesses/{witness}` | → 204. The witness and its drawing are deleted (the drawing's hash stays in `consent_signature_hashes`). |

```jsonc
// Witness
{ "id": "uuid", "full_name": "…", "signed_at": "…" }
```

- *Status:* only in `awaiting_doctor_finalization`; anything else (before the confirmation, or once signed) is 409 `invalid_state` (`details.status`). A third witness is 409 `witness_limit` (`details.max: 2`); remove one to add another. An unknown witness id is 404.
- *Drawing:* checked exactly like the signatory's (`signature_invalid` with `blank`, `too_small`, `bad_image`, `reused`), stored the same way as a temporary encrypted `consent_files` row of kind `signature`, its SHA-256 recorded in `consent_signature_hashes`, so neither the signatory's drawing nor any earlier one can be a witness's. Validation: `full_name` `required` / `max` / `invalid`; `image` `required`.
- *Document hash:* witnesses are outside the document, like the signatory: adding or removing one never changes `document_sha256`, and finalisation still takes the confirmed hash.
- *Storage:* `consent_witnesses` (`full_name` encrypted by the application, `signature_file_id`, `signature_sha256`, `signed_at`, `created_by`), in the order they were added. A database guard allows at most two per record, a drawing column only with a `signature` file of the same hash, and, once the record is signed, nothing but dropping `signature_file_id`.
- *Leaving the session:* send-back, cancel-session and a new `present` delete the witnesses with their drawings.
- *Evidence:* `signing-evidence` adds `witnesses: [{id, full_name, signed_at, signature_url}]` (each link 5 minutes, until finalisation, audited `dc.signature.url_issued` like the signatory's). The Consent resource adds `witnesses: [Witness]` (no drawing), before and after signing.
- *Events:* `witness_added` `{revision_no, witness_id, file_id, witnesses}` (the count after adding), `witness_removed` `{revision_no, witness_id, file_id}`. Never a name.

## 12. Finalisation, PDF, evidence, lifecycle and search (C7.5, C7.6, C8, C9, C10.1; phase 5)

Scope as §8 (`dc.scope:clinic`) unless marked. "Doctor" means the acting doctor themselves (any dentist membership:
owner, admin or doctor, DC-D14); employees never finalise. Plan §6.5, §8.3–§8.6.

### 12.1 Finalisation

| Method | Path | Body / result |
|---|---|---|
| POST | `/dc/consents/{consent}/finalize` | Doctor only (403 `doctor_required`), `dc.entitled`. Body `{revision_no, document_sha256}` (must equal the confirmed ones, else 409 `revision_conflict` / `document_changed`). Header `Idempotency-Key` honoured. → 200 `{data: Consent}` with `status: signed`. |
| GET | `/dc/consents/{consent}/document` | Doctor or `consents.view`. The document of any status: before signing, the current revision composed as in preview (no `preview_opened` event); once signed, the snapshot's document (never recomposed). `{data: ConsentDocument}`; adds `"signed": {signed_at, verification_code, pdf_sha256} | null`. Event `document_retrieved` only when signed. |
| GET | `/dc/consents/{consent}/files` | Doctor or `consents.download`: `{data: [{id, kind: "final_pdf"|"json_export"|"exam_sheet", size, sha256, created_at, url}]}`, each `url` a 5-minute signed link bound to the caller (§3 rules). One `pdf_downloaded` / `document_retrieved` event per link issued. Before signing: only `exam_sheet`. |
| GET | `/dc/consents/{consent}/verification` | Doctor or `consents.view`: re-reads and re-hashes the stored PDF. `{data: {number, signed_at, verification_code, stored_sha256, computed_sha256, matches: bool, chain_ok: bool}}`. 409 `consent_not_signed` before signing. |
| POST | `/dc/consents/{consent}/cancel-session` | Doctor or `consents.sign_session`. From `awaiting_patient_review` or `awaiting_signature` back to `draft` (staff left patient mode before the patient confirmed). Deletes any temporary signature and the signing party, like send-back. Event `session_cancelled`. Other statuses: 409 `invalid_transition`. |
| POST | `/dc/me/verify-password` | Any signed-in user (`dc.scope:none`). `{password}` → 204, or 422 `password_incorrect` (rate-limited like login: 5/min). Issues no token. Used by the staff app lock when biometrics are unavailable. |

**Finalise preconditions** (Transaction 1, row locked): status `awaiting_doctor_finalization`; a confirmed signatory for the current revision with a stored signature file; that revision previewed; `document_sha256` matches; a treatment record whose `ga_planned` is true needs its GA record **signed** first (409 `ga_not_signed`); entitlement. Failure → the matching 409/403/422, status unchanged.

**Pipeline** (outside the transaction): build the snapshot (content = the confirmed revision's document; doctor = name, licence, ids; clinic = names, timezone; template_versions; logo copied into the vault as `logo_snapshot`), render the HTML (§12.2) through docgen `POST /pdf/render` (PDF/A-3b if the docgen supports it, else plain PDF), store `final_pdf` and `json_export` in the vault, read the PDF back and compare SHA-256. Transaction 2: insert `consent_snapshots`, set `pdf_file_id`, `pdf_sha256`, `verification_code` (`DCV-` + 10 Crockford base32 chars, unique), `signed_at` (server now), `finalized_by`, `status = signed`; events `finalized`, `pdf_generated` (with `sha256`); then, after commit, delete the temporary signature file (event `signature_image_deleted`). Any failure before Transaction 2 commits: 502 `pdf_failed` (docgen down / render error) or 500 `finalize_failed`, status stays `awaiting_doctor_finalization`, signature kept, stored partial files are orphans removed by a cleanup command (`dc:files:prune-orphans`, daily). Finalising a **withdrawal** record also sets its parent `withdrawn` (+ `withdrawn_at`, parent event `withdrawn`) in Transaction 2; finalising a record with `supersedes_id` sets that record `superseded` (+ `superseded_at`, event `superseded`). An addendum changes nothing on its parent.

**Consent resource additions:** `signed_at`, `verification_code`, `pdf_sha256`, `finalized_by: {id, name} | null`, `withdrawn_at`, `superseded_at`, `supersedes_id` (a correction: the record it replaces), `superseded_by_id`, `children: [{id, number, kind, status}]` (GA, withdrawal, addendum records hanging off it), `clinic.timezone` (IANA, default `Asia/Riyadh`). ConsentSummary adds `signed_at`.

### 12.2 PDF layout (plan §8.4)

Rendered once from the snapshot by Blade view `consent::pdf` in the backend, fonts embedded by docgen (Tajawal for Arabic, a Latin face for English). A4, 15 mm margins. Page 1: logo centred (height ≤ clinic `logo_max_height_mm`, proportions kept) or the clinic name as text; clinic names; bilingual title; patient block per §9.5 (national ID in full, mobile masked with the guardian label when it is the guardian's, age and file number only when present, no empty lines); doctor (name, licence); date; procedures. Body: blocks in order, `side_by_side` = Arabic right column / English left column per block, `sequential` = all Arabic then all English. Markup: `**bold**` and `- ` bullets only, HTML-escaped first. Signature block: signatory role, full name (guardian/representative with relation and ID last 4), **the signature image directly beneath the name**, «تم التأكيد في / Confirmed at» with the confirmation time in the clinic's time zone, revision no; then the doctor's acknowledgement with name and finalisation time. When the consent has witnesses (§11.1), the light section bar reads «Signatures, Confirmation & Witnesses | التواقيع والاعتماد والشهود» and a bordered witnesses table follows the signatures (`table#witnesses`, `dir="ltr"`, tinted header row: `#` · Witness Name / الاسم · Signature / التوقيع · Date/Time / التاريخ والوقت; one row per witness in the order added, the drawing as a `data:` URI, the time in the clinic's zone); without witnesses the page is unchanged. Footer every page: number, template versions (`CODE vN`), «صفحة x من y / Page x of y», verification code. No fingerprint, no "digital signature" wording (§8.7).

**Details settled while building (§12.1, §12.2):**
- *Precondition order and codes* (Transaction 1, record locked; any failure leaves everything as it was and docgen is not called): employee → 403 `doctor_required` (before the lookup); status not `awaiting_doctor_finalization` → 409 `invalid_transition` (`from`, `to: signed`); no confirmed signing party → 409 `confirmation_required`; no stored signature → 409 `signature_required`; body `revision_no` ≠ current, or the confirmed revision ≠ current → 409 `revision_conflict` (`current_revision_no`); no `preview_opened` for that revision → 409 `preview_required`; body hash ≠ the confirmed hash, **or** the document recomposed now no longer hashes to it (e.g. the patient's name was corrected after the confirmation) → 409 `document_changed` (the doctor sends it back and the session is redone); treatment with `ga_planned` and its GA record not `signed` → 409 `ga_not_signed` (`details.ga_consent_id`). `document_sha256` must be 64 hex (`invalid_format`). Entitlement is the `dc.entitled` middleware (403 `entitlement_required`).
- *Idempotency:* the SHA-256 of the `Idempotency-Key` is stored in the `finalised` event (`idempotency_key_sha256`). A repeat with the same key on the signed record returns 200 with the record and nothing new; with another key or none, a signed record is 409 `invalid_transition`. Two simultaneous finalisations both pass Transaction 1; Transaction 2 re-checks everything under the lock, so exactly one signs and the other's files become orphans.
- *Times and code:* `signed_at` is the server time taken when the pipeline starts (whole seconds), because the PDF prints it; the verification code is drawn then too (`DCV-` + 10 of `0-9A-HJKMNP-TV-Z`, unique index; a clash fails the request, which can be retried).
- *Snapshot (`consent_snapshots`):* `content` = `{document_encrypted, document_sha256, revision_no, layout, watermark, blocks: [{key, group, section_type, source}], signatory: {role, relation, id_last4, review_completed_at, signature_captured_at, confirmed_at, revision_no, signature_sha256, full_name_encrypted}, witnesses: [{signature_sha256, signed_at, full_name_encrypted}] (§11.1, in the order added; `[]` without witnesses), identity: {source, confirmed_by, confirmed_at, document_checked_by, document_checked_at}, verification_code, finalized_at}`. The document (it holds the patient's name, national ID and masked mobile) and the signatory's name are encrypted with the application key like every patient value; structure and sources stay readable. `doctor` = `{id, name, licence_no}`, `clinic` = `{id, name_ar, name_en, timezone, logo_max_height_mm, logo_id}`, `template_versions` = `[{template_id, code, version_id, version_no, status}]` in document order. New column `json_file_id` (FK to the export).
- *Files:* in the pipeline, each stored in its own statement: `logo_snapshot` (a copy of the clinic's active logo, `consent_id` set; none without a logo), `final_pdf` (read back from the vault and re-hashed before Transaction 2), `json_export` (`format: dentlegal.consent.export`, v1: the consent ids, the document, the signatory, doctor, clinic, identity, template versions, the PDF's id/hash/size and the event chain up to finalisation). The PDF is requested as `pdf/a-3b` (`DOCGEN_PDF_VARIANT`, empty for a plain PDF); docgen already supported it, so docgen is unchanged.
- *Failures:* docgen 5xx, unreachable, timed out or answering something that is not a PDF → 502 `pdf_failed`; anything else in the pipeline (vault, read-back mismatch, a stored signature whose bytes don't match its hash) → 500 `finalize_failed`; an error in Transaction 2 (e.g. the parent of a withdrawal is no longer `signed`) → that error (409 `invalid_transition`) and everything rolls back.
- *Events:* `finalised` `{revision_no, verification_code, idempotency_key_sha256?}`, `pdf_generated` `{file_id, sha256, size_bytes, json_file_id, logo_file_id}`, then after commit `signature_image_deleted` `{file_id}`; on the parent `withdrawn` / `superseded` `{by_consent_id, by_number}`. `document_retrieved` `{source: "snapshot"}` for `GET …/document` and `{file_id, kind}` per link from `…/files`; `pdf_downloaded` `{file_id, kind}`. `session_cancelled` `{revision_no, from_status, signature_deleted}`. Events written by the prune command have `actor_role: system`.
- *Orphans:* the insert-only rule now also lets a `final_pdf`, `json_export` or `logo_snapshot` row be deleted when no record (`pdf_file_id`) or snapshot (`logo_file_id`, `json_file_id`) references it; both earlier exceptions stay. `dc:files:prune-orphans` (daily 02:40 Riyadh) deletes such rows older than 60 minutes (`--older-than`) with their blobs, and deletes the temporary signature of any record that is signed anyway (if the after-commit deletion failed).
- *Consent resource:* `superseded_by_id` = the **signed** record whose `supersedes_id` is this one (null while a correction is open); `children` = every record with `parent_id` = this one, oldest first; `signed_at` moved into ConsentSummary (so it now comes right after `updated_at`).
- *Document:* `GET …/document` on a signed (or withdrawn/superseded) record returns the stored document, its canonical hash equal to the confirmed `document_sha256` once `signed` is removed; `header.clinic.logo.url` is then a 5-minute link to the logo snapshot. Before signing it is the preview document with `signed: null` and records nothing.
- *Files and links:* `…/files` lists, in order, `final_pdf`, `json_export`, `exam_sheet` (the sheet only when `exam_sheet_file_id` is set and the file still exists). Every `url` is `GET /api/v1/dc/consent-files/{file}/file?u=<viewer>` (signed, 5 minutes; PDF and JSON as attachments). Issuing writes the event and an audit row `dc.consent_file.link_issued`; opening writes `dc.consent_file.viewed`.
- *Verification:* `computed_sha256` is null when the stored blob can't be read or decrypted (the vault's authenticated encryption refuses an altered file); `matches` is then false. Each call writes an audit row `dc.consent.verified`.
- *Cancel-session:* `ConsentStatus` now allows `awaiting_patient_review | awaiting_signature → draft`; send-back keeps requiring `awaiting_doctor_finalization` (409 `invalid_transition` otherwise). The answer is a SigningSession with `signatory: null`.
- *Verify-password:* five wrong passwords per user per minute, then 429 `rate_limited` (`retry_after_s`) until the minute passes; a correct password clears the count. Each wrong one writes `dc.app_lock.password_failed`.
- *Witnesses (§11.1):* Transaction 1 freezes `witnesses: [{full_name, signature_file_id, signature_sha256, signed_at}]` (order kept) into the snapshot; the pipeline reads each drawing from the vault, checks its hash (else 500 `finalize_failed`) and embeds it in the PDF; Transaction 2 refuses with 409 `witnesses_changed` when a witness was added or removed meanwhile. After commit each witness drawing is deleted like the signatory's (one `signature_image_deleted` each); the JSON export lists `witnesses: [{full_name, signature_sha256, signed_at}]`.
- *PDF layout:* A4, 15 mm margins, Tajawal (its Latin glyphs serve English). Footer: left `number · CODE vN, …`, centre «Page x of y · صفحة x من y», right the verification code. Below the patient block, the identity record of plan §8.2 as rows: source (examination sheet / typed in), reviewed and confirmed by + time, and, when recorded, who checked the ID document + time. A block (one row: English left, Arabic right) is kept on one page when it fits. A withdrawal or addendum prints `header.parent` (number, signing time) when the document carries it. Under each procedure of the «1-» row, its `header.procedures[i].fields` as on the paper form: the label in bold, then every option with an empty or filled box, the Other text in parentheses, and a text field as «label: value» (a dotted blank when empty); Arabic in the Arabic cell, English in the English cell. Documents signed before fields existed have none. A general consent's `header.fields` print the same way in its declaration area, as a row of their own after «I, The Undersigned» (`tr.gf` of `table#undersigned`); no row without fields. Times are `YYYY-MM-DD HH:MM (Zone)` in the clinic's zone.

### 12.3 Withdrawal, addendum, corrected consent (C7.6)

| Method | Path | Body / result |
|---|---|---|
| POST | `/dc/consents/{consent}/withdrawal` | Doctor or `consents.prepare`; parent must be `signed` and of kind treatment/general/ga (409 `consent_not_signed`); one open withdrawal at a time (409 `withdrawal_exists` with `details.consent_id`). Body `{reason?: ≤ 500}`. → 201 `{data: Consent}`: kind `withdrawal`, `parent_id` = the consent, same patient/episode, status `draft`, revision 1 composed from the `kind = withdrawal` general template (`DEMO-WITHDRAWAL` in demos; none published → 422 `template_not_published` with `template_kind: withdrawal`). The reason, when given, is appended as an additions block `x1` with policy `addition_only`. |
| POST | `/dc/consents/{consent}/addendum` | Same rules; parent `signed`; body `{text_ar, text_en?, reason}` (each ≤ 2000, `reason` ≤ 500 required). → 201 kind `addendum`, revision 1 = the `kind = addendum` template (`DEMO-ADDENDUM`) plus the given text as block `x1`. Several addenda allowed. |
| POST | `/dc/consents/{consent}/correction` | Doctor only; parent `signed`, kind treatment/general. Body as `POST /dc/consents` minus `patient_id` (same patient). → 201 a new record with `supersedes_id` = the consent, a new number, its own episode (GA rules as at creation). One open correction at a time (409 `correction_exists`). |

These records then go through preview → present → sign → finalise like any other. Withdrawal and addendum documents show the parent's number and signing date in the header (`header.parent: {number, signed_at}`). Seeds: synthetic `DEMO-WITHDRAWAL` and `DEMO-ADDENDUM` general templates (kind `withdrawal` / `addendum`), demo clinics only, Arabic + English, clearly marked synthetic.

**Details settled while building (§12.3):**
- *Middleware and access:* all three routes take `dc.entitled` (they create a record). Withdrawal and addendum: the doctor, or an employee with `consents.prepare` (403 `grant_required` otherwise). Correction: the doctor only; an employee gets 403 `doctor_required` whatever the grant, checked before the body is validated. A parent of another doctor or clinic is 404 on every route.
- *Order of checks:* body validation (422), then, under a `FOR UPDATE` lock of the parent: 404, kind, status, the open-child check, then the template (422 `template_not_published`). A parent of the wrong kind is 409 **`parent_kind_not_allowed`** (`details.kind`), kept apart from 409 `consent_not_signed` (`details.status`): withdrawal and addendum follow `treatment`, `general` or `ga`; a correction replaces `treatment` or `general` only (a GA record is corrected through its treatment record). `withdrawn` and `superseded` parents are not signed any more.
- *Open:* a withdrawal or correction counts as open in any status except `declined` (a signed one has moved its parent on). `details.consent_id` is the open record. Two partial unique indexes back this in the database (`consent_records_one_open_withdrawal`, `consent_records_one_open_correction`), and a trigger refuses a withdrawal/addendum without a treatment/general/GA parent of the same episode and a correction of another patient, doctor or clinic.
- *Withdrawal and addendum records:* a new number from the yearly sequence (no suffix), the parent's episode, patient, specialty, `is_minor` and `language_layout`; no procedures, `local_anaesthesia` / `radiography` false, `identity_source` null, `ga_consent_id` null. Template choice: an `active` template of that kind (never `selectable`), published first, then by code; a demo clinic falls back to a draft (watermark `draft`). Its sections are the body (`g.s<n>`) and follow the usual conditions (guardian only when `is_minor`).
- *Block `x1`:* the §10 additions shape with `edit_policy: "addition_only"` and `mandatory: true`, placed before the first closing or shared statement (`patient_questions`, `patient_ack`, `doctor_ack`, `guardian`, `general`, or any block with a `dedupe_key`), else last. Withdrawal: the reason goes into `body_ar` (`body_en` empty); no reason (or only spaces) → no `x1`. Addendum: `text_ar` → `body_ar`, `text_en` → `body_en`. It is part of revision 1 and also written as `added` rows of `consent_content_changes` on revision 1 (the addendum's `reason` on each row, null for a withdrawal). Later customisation may append to `x1` but not replace or remove it; the next added block is `x2`.
- *Text checks:* texts are trimmed with line endings unified (as in §10) and use the template subset: codes `required` (blank once trimmed), `max`, `string`, `html_not_allowed`, `unclosed_bold`, `placeholder_not_allowed`. Field names `reason`, `text_ar`, `text_en`.
- *Correction body:* `POST /dc/consents` rules; `patient_id` is refused (`patient_id: prohibited`). The kind may differ from the parent's (a treatment can be corrected by a general record). `supersedes_id` is set on the correction only, never on its GA record. `Idempotency-Key` is not used on these three routes: a repeated withdrawal or correction answers 409 `*_exists` with the record's id; a repeated addendum creates a second one.
- *Events:* the child's chain starts with `created` (`{kind, revision_no, parent_id, uses_draft_content, has_addition}` for withdrawal/addendum; the §8 metadata plus `supersedes_id` for a correction). The parent gets `withdrawal_created`, `addendum_created` or `correction_created` with `{child_id}`.
- *`header.parent`:* present on **every** ConsentDocument (preview, customisation answers, the signing session): `{number, signed_at}` (the parent's signing time, ISO 8601 UTC) for a withdrawal or addendum, `null` otherwise. It is part of the canonical document (`document_sha256`). A withdrawal's or addendum's `header.title_*` is its template's title (the first block that comes from a template), and `header.procedures` is empty.
- *Template kinds:* `consent_templates.kind` now allows `withdrawal` and `addendum`; like modules they are never selectable (database check; the admin API answers `selectable: kind_not_selectable`; the importer and `POST /admin/dc/templates` default them to not selectable). They are not listed in the app library (`GET /dc/templates`).
- *Seeds:* `database/seeders/consent-templates/demo-withdrawal.txt` and `demo-addendum.txt`, loaded by `ConsentDemoTemplateSeeder` (never in production) as unpublished drafts, so only demo clinics use them.

### 12.4 Search (C9.1)

`GET /dc/consents` gains filters (all optional, AND-ed, within the caller's scope only): `q` (consent number exact or prefix `DC-2026-0001`; or patient: national ID exact, mobile exact, file number exact, name tokens via the existing blind-index name tokens — the same matching as patient search §4), `status` (comma list), `kind` (comma list), `procedure_id`, `specialty_id`, `from`, `to` (created date, clinic time zone, inclusive), `signed_from`, `signed_to`, `has_ga` (bool), `age_min`, `age_max` (patients with a recorded age only), `sort` (`created_at` default | `signed_at`), cursor pagination unchanged. Unknown filter values → 422 field codes. Target: < 1 s at p95 for 50,000 synthetic records per doctor (a perf test seeds them in a separate, opt-in suite `--group=perf`).

`GET /dc/patients/{patient}/consents` → `{data: [ConsentSummary]}` (all of that patient's records, newest first). `GET /dc/patients?age=` already exists (§9.2).

**Details settled while building (§12.4):**
- *Permissions:* both routes need `consents.view` for an employee (`patients.manage` alone is not enough: they list consents). `GET /dc/patients/{patient}/consents` is 404 for a patient of another doctor or clinic; it is not paginated (no `meta`) and lists every kind, GA, withdrawal and addendum records included.
- *`q`:* trimmed; Arabic-Indic digits and spaces are normalised and the text upper-cased first. A `q` shaped like a number with at least its year (`DC-2026`, `DC-2026-0001`, `DC-2026-000123`, `DC-2026-000123-GA`, lower case too) matches numbers by prefix only, so a full number also finds its `-GA` record. Anything else is a patient search with the exact tiers of `GET /dc/patients/search` (mobile, national ID, file number, name words; the first tier with a hit answers), applied to the caller's patients only. `q` ≤ 100 characters.
- *Lists:* `status` and `kind` are comma lists (`signed,withdrawn`; spaces and repeats ignored); any unknown value is 422 `in` on that field (so `awaiting_fingerprint` is refused).
- *`procedure_id`:* records with that procedure among their own procedures (a GA, withdrawal or addendum record has none). *`specialty_id`:* the record's specialty (a treatment's first procedure, a general record's template, a GA record's treatment) **or** any of its procedures' specialties.
- *Dates:* `from`/`to` on `created_at`, `signed_from`/`signed_to` on `signed_at`, `YYYY-MM-DD` (`date_format`), whole days in the clinic's `timezone`, both ends included; `to` before `from` is `to: after_or_equal` (likewise `signed_to`).
- *`has_ga`:* `true`/`false`/`1`/`0`; true = the record has a GA record under it. Anything else is `boolean`.
- *Ages:* `age_min`/`age_max` integers 0–120 (`integer`, `between`); `age_max < age_min` is `age_max: gte`. The age is encrypted, so the range becomes the keyed age hashes of each year in it; patients without a recorded age never match.
- *`sort=signed_at`:* only records with a signing time (signed, withdrawn, superseded), newest signing first; cursor pagination works the same. `sort` other than `created_at`/`signed_at` is `in`. `per_page` 1–50 (`between`), default 20.
- *Indexes added:* `(doctor_id, clinic_id, created_at DESC, id DESC)`, partial `(doctor_id, clinic_id, signed_at DESC, id DESC) WHERE signed_at IS NOT NULL`, `(parent_id)`, `number varchar_pattern_ops` for the prefix, `consent_procedures (procedure_id, consent_id)`.
- *Performance:* `tests/Feature/Consent/ConsentSearchPerformanceTest.php`, group `perf`, excluded from the default run in `phpunit.xml`; run it with `php artisan test --group=perf`. It seeds 5,000 synthetic patients and 50,000 records for one doctor (30 % signed, every tenth treatment with a GA record) and asserts p95 < 1 s over 20 runs for each of 19 representative queries.

### 12.5 Portal oversight (C10.1, role `admin`, `/admin/dc/*`)

| Method | Path | Result |
|---|---|---|
| GET | `/admin/dc/overview` | `{data: {clinics, doctors, staff, consents_by_status: {draft: n, …}, signed_last_30_days, pending_proposals, storage: {files, bytes, by_kind: {final_pdf: {files, bytes}, …}}}}` — counts only, no patient data. |
| GET | `/admin/dc/clinics?q=&cursor=` | `{data: [{id, name_ar, name_en, city, status, is_demo, members_count, doctors_count, consents_count, storage_bytes, created_at}]}` |
| PATCH | `/admin/dc/clinics/{id}` `{is_demo}` | `{data: {id, is_demo}}`. A demo clinic may use draft template versions and its new documents carry the demo watermark (§6.6); for store-review and acceptance accounts with synthetic patients only. Audited as `dc.admin.clinic_demo_changed` when the value changes; 422 without a boolean, 404 for an unknown clinic |
| GET | `/admin/dc/audit?consent_number=&event=&from=&to=&cursor=` | Consent events across clinics: `{data: [{consent_number, clinic_name, event, actor: {id, name, role}, occurred_at, metadata}]}`; plus `GET /admin/dc/audit/chain/{number}` → `{data: {ok, events, first_break_id}}`. |
| GET | `/admin/dc/settings` | `{data: {digital_signature_provider: {id: "none", configured: false}, docgen: {reachable, version}, retention: {exam_sheet: "indefinite"}}}` |

Every portal read is recorded in `audit_logs` (`dc.admin.viewed` with the path's resource ids only).

**Details settled while building (§12.5):**
- *Protection:* the routes sit in their own block next to the other `/admin/dc` routes, with the same middleware (`auth:sanctum`, `two_factor`, `role:admin`, `throttle:dashboard`). An app token or an admin without the two-factor step is refused (401/403) and nothing is logged.
- *Audit:* each successful read writes one `audit_logs` row, action `dc.admin.viewed`, metadata `{view: "overview"|"clinics"|"audit"|"audit_chain"|"settings"}`. The chain check also sets the subject to the consent (`ConsentRecord`, its id). Filter values (search text, consent numbers, dates) are not copied into the log.
- *Overview:* `clinics` counts every clinic (demo ones included). `doctors` and `staff` count distinct users with an **active** membership: doctors are the roles that act as doctors (owner, admin, doctor), staff the `staff` role. `consents_by_status` and `storage.by_kind` list every status and file kind the server knows, zeros included, in enum order. `signed_last_30_days` counts `signed_at` within the last 30 × 24 hours (so later withdrawals and supersessions still count). Storage is `consent_files.size_bytes`, every kind (temporary signatures and logos included).
- *Clinics:* newest first (`created_at`, then id), cursor-paginated, `per_page` 1–100 (default 50). `q` (≤ 100) matches either name, case-insensitive substring; `%` and `_` are literal. `members_count` = active memberships of any role, `doctors_count` = active owner/admin/doctor memberships, `consents_count` = every record of the clinic, `storage_bytes` = the clinic's `consent_files`. Rows add `city`, `status` and `is_demo`. Meta is the cursor meta of the Conventions.
- *Audit list:* newest first by event id, cursor-paginated, `per_page` 1–100 (default 50). `consent_number` (≤ 40, letters, digits, `-`) matches as a prefix, upper-cased, so a full number is exact. `event` is a comma list; each name is checked for shape only (`^[a-z][a-z0-9_]{0,39}$`, else 422 `event: invalid_format`) and an unknown name matches nothing, so events renamed or added later never break a saved filter. `from`/`to` are `Y-m-d` days in Asia/Riyadh, inclusive (`to` before `from` → 422 `to: after_or_equal`). Rows add the event `id`, `consent_id` and `clinic_name_en`; `clinic_name` is the Arabic name; `actor` is null only for an event with neither actor id nor role. `metadata` is the stored metadata minus any key containing `patient` (metadata is already ids, codes and counts per §8.6). The portal asks for both `finalized` and `finalised` when filtering by finalisation, since the first back end wrote the British spelling.
- *Chain check:* `{number}` is matched upper-cased and exactly; unknown → 404 `not_found`. `events` = rows stored for the consent, `checked` = rows verified before the first break (all when ok), `first_break_id` = the event id where `ConsentEvents::verify` stopped, plus `reason` (`first_event_not_created`, `prev_hash_mismatch`, `hash_mismatch`, or `no_events` for a consent with no events, which counts as broken) and `consent_id`, `consent_number`, `clinic_name`.
- *Settings:* docgen is asked `GET /health` with a 2-second timeout (connect timeout capped to the same); any failure is `reachable: false`. docgen's health has no `version` today, so `version` is null unless it adds one; the answer also carries `status` (`ok`/`degraded`) and `components: {tesseract, weasyprint}`. The provider stays `{id: "none", configured: false}`: signing is a drawn signature plus an explicit confirmation, not a certified digital signature (§8.7).
- *Portal:* pages `/admin/dc/overview`, `/admin/dc/clinics`, `/admin/dc/audit` (chain check on top, «عرض المزيد» for the next cursor page), `/admin/dc/settings` (read-only), in the الإقرارات navigation group. Sizes are shown base 1024 with Arabic units (ك.بايت، م.بايت، ج.بايت).

### 12.6 Events added in this phase

`finalised`, `pdf_generated`, `signature_image_deleted`, `pdf_downloaded`, `document_retrieved`, `session_cancelled`, `withdrawal_created`, `addendum_created`, `correction_created` (on the parent, with the child id), `withdrawn`, `superseded`. Metadata: ids, codes, integers and hashes only.
