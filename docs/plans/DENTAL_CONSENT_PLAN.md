# Dental Consent — implementation plan (consent app on the DentLegal platform)

| | |
|---|---|
| **Status** | **Draft v0.2 · 19 Dec 2026.** Updated to the client's revised brief (CR-1, §1.2a). v0.1 of 18 Dec 2026 was the plan the offer was first made on. |
| **What this is** | The technical plan for *Dental Consent*: a second app for dental clinics that creates, signs and stores informed-consent documents. It uses the DentLegal back end, database, users and admin portal. It is also the "Milestone 1" deliverable the client's brief asks for first: the repository inspection report, the integration points, the missing dependencies and the implementation plan (§2). |
| **Contract** | A separate offer to the same client. Commercial terms (price and payment amounts) are in the offer document, which is kept **outside this public repository**. Duration: **2 weeks** from signing and the first payment. Two payments: before work starts, and when the client accepts the full demo (§17.1). |
| **Sources of truth** | The client's **revised** brief (Arabic "Dental Consent master prompt", 30 sections, 19 Dec 2026), which replaces the English brief of 18 Dec 2026; then the decisions of 18 and 19 Dec 2026 (§1.2, §1.2a); then this repository as inspected at commit `583797d`. The API rules of the revision are in `docs/dental-consent-api.md` §9. Where this plan differs from the brief, §1.3 says so and why. |
| **Relation to PROJECT1_PLAN.md** | Same platform, conventions and hosting. This plan only describes what Dental Consent adds. Section references like "P1 §9.3" point to `PROJECT1_PLAN.md`. |

---

## 0. Summary

- **What ships:** a Flutter app (iPad, iPhone, Android phones and tablets, and a web build for desktop browsers) in Arabic and English. A doctor or an authorised clinic employee photographs the patient's examination sheet, confirms the five patient fields read from it (full name, national ID and mobile required; age and medical file number optional), picks the procedures, adjusts the text where allowed, and hands the device to the patient. The patient reads the consent, draws a fresh handwritten signature, ticks an unticked confirmation box and presses «تأكيد الموافقة / Confirm Consent». The doctor finalises, and the server produces a fixed bilingual A4 PDF with the signature embedded and a SHA-256 hash, stored in an encrypted evidence repository with a full audit trail. There is no fingerprint step of any kind.
- **Where it lives:** new modules in the existing Laravel back end, new tables in the same PostgreSQL database, a new app in this repository, and a new «الإقرارات» section in the existing admin portal. Doctors sign in with their DentLegal account. There is no second account and no second subscription.
- **Template library:** about 110 bilingual templates drafted in this project (12 general forms, about 90 procedures across 14 specialties, and shared modules). Local anaesthesia and radiography are modules inside treatment consents, never standalone. General anaesthesia stays a separate, linked consent. The client's dentist and lawyer must approve every template before it is used with real patients; the system enforces this (§6.6).
- **No AI provider sees patient data.** OCR runs on our server with Tesseract. Nothing in the consent flow calls Anthropic or any external OCR service.
- **Three findings that shape the work** (details in §2):
  1. **DentLegal has no subscription system, no clinics and no clinic staff.** Entitlement is an adapter that today allows every active doctor (decided 18 Dec 2026). Clinics, memberships and staff accounts are new.
  2. **Patient identity is new to this platform.** DentLegal stores no raw patient identifiers anywhere; Dental Consent must store real names, national IDs, mobile numbers, ages, file numbers, examination-sheet images (kept indefinitely, K14) and the final PDFs that carry the patient's signature. The server is a shared Hostinger VPS outside Saudi Arabia. This stays as is by decision, and needs the client's written acceptance after their lawyer reviews the PDPL position (§12.2).
  3. **Two existing behaviours conflict with consent retention:** account deletion purges everything a dentist owns, and the names `consents` and `documents` are already taken by other features (§2.3).
- **Revised brief (CR-1, 19 Dec 2026):** the fingerprint is gone, the signing step ends with an explicit confirmation, the patient record gains the mobile and age, OCR reads five fields, the examination sheet is kept, and templates gain patient placeholders (§1.2a). The owner kept the commercial terms, the rest of the scope and the 2 weeks unchanged. Net effect on the estimate: +17 hours.
- **Effort and schedule:** the stories in §14 add up to **641 conventional developer hours**. The duration was set at **2 weeks** by Abdelrahman on 18 Dec 2026. For calibration, Project 1 was planned at 347 hours and was built in about 3 calendar weeks with AI-assisted development. The 2-week schedule assumes a faster pace again and has no buffer (§13, R1).

### Questions that block starting

| # | Question | For | Why it blocks |
|---|---|---|---|
| B1 | Written acceptance that patient-identifying consent data is stored on the current shared server outside Saudi Arabia, after the client's lawyer reviews the PDPL position. | Client | Decided direction, but the acceptance must exist before real patient data is entered. The build and the demo use synthetic data and are not blocked. |
| B2 | Who are the reviewing dentist and lawyer for the templates, and when can they review about 110 drafts? | Client | No template may be published for real use without their approval (§6.6). Their review time is outside the 2 weeks. |
| B3 | The procedure catalogue in Appendix B: confirm, add or remove. | Client's dentist | It fixes what "all templates" means. Needed by day 2. |
| B4 | Three to five **blank** examination sheets from the clinics that will use the app (no patient data). | Client | Detection of the five fields is tuned on the real layout, including where the mobile and age are written (§7). Needed by day 2. |
| B5 | An iPad with an Apple Pencil for testing, or the client tests on theirs during the build. | Abdelrahman + client | Pencil behaviour can't be verified on a simulator (§15, R10). |

---

## 1. Scope, decisions and assumptions

### 1.1 Confirmed scope (in)

| # | Brief section | Deliverable |
|---|---|---|
| 1 | §3 Account integration | Sign-in with the existing DentLegal account. Doctor profile read from DentLegal. Server-side entitlement check on create and finalise. History stays readable regardless of entitlement. Several clinics per doctor; the clinic is chosen before each consent. |
| 2 | §4–5 Patients and OCR | Photograph or upload the examination sheet; crop, rotate and enhance; OCR in Arabic and English; exactly five fields extracted: full name, national ID and mobile (required, typed when not read), age (only when written explicitly, never computed) and medical file number (optional); uncertain values highlighted; manual correction; confirmation before a patient is created or linked; the guardian's mobile for a minor or a patient without a phone (K13); the sheet image kept with the patient and the consent (K14); a staff "ID document checked" record; controlled duplicate matching; patient records and search. |
| 3 | §6 Template library | 14 specialties, procedures, 12 general forms. Bilingual sections. Local-anaesthesia and radiography modules; standalone GA consent. Versioning, publishing, retiring. Patient placeholders (name, national ID, mobile, age, file number); a missing optional value removes its line (K15). |
| 4 | §7 Comprehensive consent | Several procedures combined into one document; procedure-specific content preserved; only keyed general statements deduplicated; a linked GA consent when GA is planned; full preview before finalising; final-text snapshot. |
| 5 | §8 Customisation | Three editing modes; section rules (locked, mandatory, editable, addition-only, deletion-restricted, needs review); revisions; recorded changes with reasons; compare with original; reset; proposals to the administrator. |
| 6 | §9 Branding | Clinic logos (PNG, JPG, WebP; SVG converted to a raster image), active logo per clinic, safe display size, snapshot at finalisation. |
| 7 | §10–12 Signing | One handwritten signature component (finger, Apple Pencil, stylus, mouse), the only thing the patient draws, new for every consent. A patient signing screen that ends with an unticked confirmation box and a «تأكيد الموافقة / Confirm Consent» button; the exact revision agreed to is recorded. No fingerprint, no device biometrics, no OTP, no patient account. Doctor review and finalisation. |
| 8 | §13–16, 15A Evidence, PDF, integrity | Fixed A4 bilingual PDF with embedded Arabic fonts and the signature embedded under the patient's name; SHA-256; encrypted evidence repository (PDF, JSON, snapshots, examination sheet); the separate temporary signature image deleted once the PDF is stored and verified, with no signature store; short-lived signed links; immutable signed records; withdrawal, addendum and supersede flows; audit events with server timestamps shown in the clinic's time zone. |
| 9 | §17 Digital signature | A `DigitalSignatureProvider` interface with a "none" implementation and its records table. No provider is integrated. |
| 10 | §24 Administration | Inside the existing portal: specialties, procedures, templates and versions, section rules, review of doctor proposals, clinics and staff overview, audit log, storage usage, retention, OCR and signature-provider settings. |
| 11 | §25 Search | By patient name, national ID, mobile, age, file number, doctor, clinic, specialty, procedure, date, consent number and status, always within the caller's permissions. |
| 12 | §28 Delivery | OpenAPI documentation, automated tests, deployment notes, an admin guide and a doctor/employee guide (Arabic), and a final implementation report in the four categories the brief asks for. |

### 1.2 Decisions taken on 18 Dec 2026 (Abdelrahman)

| # | Decision | Effect on the plan |
|---|---|---|
| K1 | **Templates:** draft everything (all 14 specialties and the general forms). | E4 (84 h). Content is drafted here and approved by the client's professionals (§6.6). |
| K2 | **Subscription:** every active DentLegal doctor may use Dental Consent; no expiry check for now. | Entitlement adapter with one implementation (§3.4). |
| K3 | **Structure:** one project covering the full brief. | No phases; one demo acceptance (§17.1). |
| K4 | **Hosting:** the same server; the client accepts in writing after their lawyer reviews PDPL. | §11, §12.2, blocker B1. |
| K5 | **Duration:** 2 weeks. | §13. |
| K6 | **Second payment** is due when the client accepts the full demo. Publishing follows acceptance. | §17. |
| K7 | **Support:** Dental Consent joins the 12 months of free support and development that start after DentLegal Project 2. | Offer document. |
| K8 | **App language:** Arabic and English, switchable. | C0.4. |
| K9 | **Documents:** this plan lives in the repository without prices; the offer stays outside it. | — |

### 1.2a Revised brief, 19 Dec 2026 (CR-1)

The client revised the brief; the Arabic version is now authoritative. The owner accepted the changes within the current commercial terms, the rest of the scope and the 2-week duration. The API rules are in `docs/dental-consent-api.md` §9.

| # | Change | Effect on the plan |
|---|---|---|
| K10 | **The fingerprint is abolished.** Nothing is drawn, captured, stored or shown; no widget, status, file kind, column, event, API or PDF element. No device biometrics take part in the patient's consent. | §6.5, §8.1, §8.5, §8.6, §17.1 #10. Story C7.2 removed (−6 h), C7.4 reduced (−2 h). The staff app lock stays: it protects the device and is not part of the consent. |
| K11 | **Signing:** the only drawing is a fresh handwritten signature; then an unticked box and a «تأكيد الموافقة / Confirm Consent» button. The exact revision and the hash of the text shown are recorded. The signature is embedded in the PDF; the separate temporary image is deleted once the PDF is stored and verified; no signature store. | §8.1–8.3, §8.5 |
| K12 | **Patient data: five fields** read by OCR from the examination sheet. Full name, national ID and mobile are required (typed if not read); age (only when written explicitly, never computed) and medical file number are optional. The mobile is masked on the patient's screen and in the PDF. No OTP, and the mobile is never "verified". | §4.2, §7, §8.2, §8.4; C2.1, C2.2, C2.4, C2.5 (+16 h) |
| K13 | **Owner decision:** for a minor or a patient without a phone, the guardian's mobile is entered and marked as the guardian's. | §4.2, §7, Q-C3, DC-D13 |
| K14 | **Owner decision:** the examination-sheet image is **kept indefinitely** with the patient and the consent. | §3.5, §7, §12; C2.3 (+4 h); resolves Q-C6 for the sheet; DC-D10, DC-D13 |
| K15 | **Template placeholders** for the patient's name, national ID (masked), mobile (masked), age and file number. A missing optional value removes its whole line; a missing required one blocks creation. | §6.1; new story C3.5 (+5 h) |
| K16 | **Timestamps** from the server clock (UTC) for every step, shown in the clinic's time zone (default Asia/Riyadh), and a staff "ID document checked" record with who and when. Never described as a government identity check. | §4.2, §8.6, C11.3 |

### 1.3 Where this plan deliberately differs from the brief

| # | Brief | This plan | Why |
|---|---|---|---|
| V1 | Verify the doctor's subscription; an expired subscription blocks new consents (§3, §26.A). | An entitlement adapter that allows every active doctor (K2). The gate itself is built and tested with a test double that denies. | DentLegal has no subscriptions (§2.2). The brief itself says to build an adapter where the platform lacks a capability. |
| V2 | Choose hosting after verifying data-centre location and Saudi requirements (§22–23). | Verified: the current server is **outside** Saudi Arabia. It stays there by decision (K4). | Client's choice, recorded in writing. Storage is behind Laravel's filesystem abstraction, so a move is a configuration change plus a copy. |
| V3 | "Dental Radiology" is a required specialty (§6), and no standalone X-ray consent may exist (§6.2). | The Radiology specialty holds **modules only**: text blocks that appear inside treatment consents. None can be selected alone. | The only way to satisfy both rules. To confirm with the client (Q-C4). |
| V4 | Tables named `documents` and API paths like `/consents`. | Tables `consent_files` and `consent_records`; API under `/api/v1/dc/…`. | `documents` (case files) and `consents` (acceptance of terms and privacy) already exist with other meanings (§2.3). |
| V5 | A configurable OCR provider (§24). | One provider: Tesseract on our server, behind an interface. The setting exists and shows a single option. | The brief forbids external OCR without an assessment (§22). |
| V6 | 14 milestones, each with a report (§27). | The same order of work compressed into 10 working days (§13), with one progress note per working day instead of 14 reports. | K5. |
| V7 | Row-level isolation "at the database and storage layers" (§14). | Composite foreign keys that make cross-doctor links impossible, scoped queries, policies and per-object encryption bound to the record. PostgreSQL row-level security is a decision (DC-D5). | RLS needs a per-request database session variable on every connection; it is worth doing but carries regression risk for the existing app in a 2-week build. |

### 1.4 Out of scope

| Item | Treatment |
|---|---|
| Online payments, plans, invoices, subscription expiry | Not built. The entitlement adapter is the hook (§3.4). |
| A certified digital signature, trusted timestamps, any provider integration | Interface and records table only (§8.7). |
| Nafath, government identity verification, any fingerprint or biometric step in the patient's consent (including Touch ID, Face ID and Android biometrics) | Never part of this app (K10). |
| Patient accounts, patient OTP, patient email, checking that a mobile number belongs to the patient | Excluded by the brief. The mobile is recorded as given or read, never verified (K12). |
| Moving to hosting inside Saudi Arabia | A separate change request if the client later decides so. |
| Medical or legal approval of the template text | The client's dentist and lawyer (§6.6). |
| Translating existing DentLegal app screens into English | Only the new app is bilingual. |
| Appointment, billing or clinical-record features | Not in the brief. |

Any new request during the build is logged, then quoted separately with the client's approval.

### 1.5 Assumptions (non-blocking)

1. **Second app:** Dental Consent is its own app with its own store listings (proposed bundle ID `sa.dentlegal.consent`), not a section inside the DentLegal app.
2. **Data:** development, tests and the demo use synthetic patients and synthetic examination sheets only. Real patient data appears only in production after B1 and after template approval.
3. **Examination sheets:** the five fields are printed or typed on most sheets; the age is read only where an age label carries an explicit number. Handwritten values are read on a best-effort basis and are always editable; manual entry is always possible.
4. **Who finalises:** only the doctor. Employees prepare consents and run the patient signing step.
5. **Platform admin privacy:** DentLegal's admins manage templates and see counts and audit entries. They can't open patient names, IDs, mobile numbers, examination sheets, signatures or PDFs.
6. **Connectivity:** the app needs a connection. The signature is held in memory until uploaded and is never written to the device.
7. **Developer accounts:** the client's existing Apple and Google accounts publish the new app. Because the Google account is personal, Google may again require a closed test with 12 testers for 14 days before production (§15, R5).
8. **Running costs:** paid by the client from the client's accounts, as in Project 1. No new paid service is required (§16).
9. **Code ownership:** as in the offer.

### 1.6 Open questions

**For the client:**

| # | Question | Needed by |
|---|---|---|
| Q-C1 | Blockers B1–B4 | B1 before real data; B2–B4 by day 2 |
| Q-C2 | App name in Arabic and English, icon, and store description | Day 6 |
| Q-C3 | Minors and patients who can't sign: the guardian or representative signs and confirms, with their name, relationship and ID number recorded (default). The guardian's mobile is decided (K13). | Day 5 |
| Q-C4 | Confirm V3: the Radiology specialty holds modules only. | Day 2 |
| Q-C5 | Doctor's signature on the PDF: drawn at every finalisation, or the authenticated finalisation record with the doctor's name and licence number (DC-D7)? | Day 6 |
| Q-C6 | Retention period for signed consents (DC-D9), per the client's lawyer. **Resolved for the examination-sheet image:** kept indefinitely (K14, DC-D13); the lawyer still reviews the privacy-notice wording for it. | Before real data |
| Q-C7 | When a doctor deletes their DentLegal account, signed consents must be kept (§2.3). The client's lawyer approves the wording added to the privacy policy. | Before real data |
| Q-C8 | A change to a "needs review" section: recorded and sent to the admin queue (default), or must it block signing until approved (DC-D6)? | Day 5 |
| Q-C9 | Who may create clinics: doctors themselves (default) or only the platform admin? | Day 2 |

**For Abdelrahman:**

| # | Question |
|---|---|
| Q-A1 | Agree with the PDF renderer choice (DC-D2), the shared Flutter package (DC-D1) and blind-index search (DC-D4)? |
| Q-A2 | The order in §13.3 for raising items with the client if the 2 weeks run short. |
| Q-A3 | The existing DentLegal app keeps shipping from the same repository. Is a code freeze on `apps/mobile/` acceptable during the shared-package extraction (day 1)? |

---

## 2. Repository inspection report

Inspected at commit `583797d` (18 Dec 2026). Everything below was read in the code, not assumed.

### 2.1 What exists and is reused

| Area | What exists | Where | Use in Dental Consent |
|---|---|---|---|
| Users and roles | `users` (UUID, `name`, `phone_e164`, `email`, `password`, `status` invited/active/disabled/deleted). Roles `dentist`, `lawyer`, `admin` through spatie/laravel-permission. | `apps/api/app/Modules/Identity` | Same users. One new role, `clinic_staff`. |
| Doctor profile | `dentist_profiles`: `specialty`, `city`, `facility_name`, `scfhs_license_no` (nullable). Returned by `GET /api/v1/me`. | `MeResource.php` | Name, specialty and licence number are read from here and snapshotted on every consent. |
| Sign-in | `POST /api/v1/auth/login` (phone or email + password), `POST /auth/activate` (one-time activation code issued by an admin), `POST /auth/logout`. Sanctum tokens with the `dentist` ability. | `routes/api.php` | The new app uses the same endpoints. Staff get the same flow with a `clinic_staff` ability. |
| Portal sign-in | Cookie session + two-factor for `admin` and `lawyer`. | `web/dashboard` | The new admin pages sit behind it unchanged. |
| Encrypted file storage | `DocumentVault`: one random key per file (XChaCha20-Poly1305), wrapped by a master key separate from `APP_KEY`, with the record id bound as associated data. Local disk `documents`; an S3 disk is defined in the config and unused. | `Modules/Documents/DocumentVault.php`, `config/filesystems.php` | Reused as is for PDFs, signatures, sheet images, logos and JSON, on a separate `consent` disk root. |
| Short-lived links | Temporary signed route for files, 5 minutes, bound to the viewer. | `DocumentViewController.php` | Same pattern for consent files. |
| Audit log | `audit_logs`, append-only: triggers reject UPDATE, DELETE and TRUNCATE. `AuditLogger` records actor, role, action, subject, IP and metadata without content. | `Modules/Audit` | Reused for security events. A per-consent event chain is added (§8.6). |
| OCR | Tesseract with Arabic and English data in the `ai` image; word-level confidence already returned. Text normalisation for Arabic. | `apps/ai/app/extract/ocr.py`, `apps/ai/app/text` | Reused by a new field-extraction route in a container without internet access (§7). |
| App shell | Flutter 3 with Riverpod 3, go_router, dio. API client, token store, theme, biometric lock, idle sign-out, screenshot guard, Hijri/Gregorian dates, `image_picker`, `file_picker`, `pdfrx`, `printing`. Android, iOS and a web build served at `app.dent-legal.com`. | `apps/mobile/lib/core`, `apps/mobile/pubspec.yaml` | The shared parts move into a package used by both apps (DC-D1). |
| Admin portal | Nuxt 4 + PrimeVue, admin and lawyer areas, typed HTTP service, mocks, Vitest and Playwright smoke tests. | `web/dashboard` | New «الإقرارات» navigation group. |
| Delivery | CI for backend, AI, web and mobile; image builds; tag-driven production deploy; Android and iOS release workflows that upload to the stores. | `.github/workflows` | Copied and adjusted for the second app. |
| Production | Docker Compose on a shared Hostinger KVM 4 with memory limits per container; Caddy serves the API, portal, site and the web app. | `infra/prod` | One more static site (`consent.dent-legal.com`) and one small container (§11). |

### 2.2 What doesn't exist (missing dependencies)

| Brief expects | Found | Plan |
|---|---|---|
| A subscription and its status | Nothing. `credit_accounts` hold AI usage allowances only. The licensing change request (CR-01) was proposed and never built. | `ConsentEntitlement` adapter (§3.4). |
| Clinics, several clinics per doctor | `dentist_profiles.facility_name`, one free-text value. | New `clinics` and `clinic_memberships`. The facility name seeds a first clinic the doctor can edit. |
| Clinic employees and a clinic administrator | No such user type. | New role `clinic_staff`, memberships with per-clinic roles, and explicit grants from a doctor to an employee. |
| Patients | None. DentLegal stores a patient code and masked text only. | New `patients` and `patient_identifiers` with encryption and blind indexes (§4.2). |
| Server-side PDF | None. The only PDF is built on the phone for the approved legal response (`approved_pdf.dart`), with a known shaping workaround for Arabic. | A server renderer (§8.4). A PDF that is legal evidence can't be produced on the device. |
| Signature capture | None. | Custom drawing engine in Flutter (§8.1). |
| English user interface | The DentLegal app is Arabic only. | Localisation from day 1 in the new app only. |
| A staging environment | None since CR-02. | The demo runs on the production host with synthetic data and demo clinics (§17.1). |

### 2.3 Conflicts with existing behaviour

| # | Conflict | Resolution |
|---|---|---|
| X1 | `PurgeAccount` deletes everything a dentist owns when they delete their account (a store-policy requirement). Signed consents are medical records the clinic must keep. | Purging skips consent records. The login identity is emptied as today; signed consents stay under the clinic's retention policy, readable by the clinic owner. The privacy policy says so (Q-C7). A test proves a purge leaves signed consents intact. |
| X2 | The table `consents` and the route `POST /me/consents` mean "the user accepted the terms and privacy policy". | New tables are named `consent_records`, `consent_*`; routes live under `/api/v1/dc/`. Nothing existing is renamed. |
| X3 | The table `documents` belongs to legal cases (`case_id` is required). | New table `consent_files`. The vault class is shared, the table isn't. |
| X4 | Dentist routes require the `dentist` role and ability. An employee must never reach consultations, cases or credits. | Staff tokens carry only the `clinic_staff` ability, so every existing dentist route already refuses them. A test asserts it for each route group. |
| X5 | Project 1's rule "no raw patient identifiers are stored" (P1 §3). | It stays true for the legal modules. Patient identity exists only in the consent tables, encrypted, and never flows to the AI pipeline. |
| X6 | The production server is shared and already runs a 7 GB AI container. | The new container is capped at 768 MB and loads no models (§11). |

### 2.4 The brief's suggested endpoints against what exists

| Brief (§19) | Reality |
|---|---|
| `GET /auth/session`, `GET /doctor/profile` | Exists as `GET /api/v1/me` (session, role, profile). Reused. |
| `GET /account/subscription` | Doesn't exist. New `GET /api/v1/dc/entitlement`, answered by the adapter. |
| `/clinics…`, `/patients…`, `/ocr/jobs…`, `/specialties`, `/procedures`, `/templates…`, `/consents…`, customisation, signing evidence, `/audit/{id}`, `/export/{id}` | None exist. All new, under `/api/v1/dc/` (§5). |

---

## 3. Architecture

### 3.1 Diagram

```mermaid
flowchart LR
  subgraph Users
    CA["Dental Consent app<br/>Flutter: iPad, iPhone, Android, web"]
    DA["DentLegal app<br/>(unchanged)"]
    PO["Admin portal<br/>Nuxt, new «الإقرارات» section"]
  end
  subgraph HOST["Shared Hostinger VPS (outside KSA), Docker Compose"]
    CD["Caddy<br/>+ consent.dent-legal.com"]
    LA["Laravel API<br/>existing modules + Consent modules"]
    DG["docgen (new, no internet)<br/>OCR fields + PDF rendering"]
    AI["ai-svc (unchanged)<br/>legal AI only"]
    PG[("PostgreSQL 17<br/>existing + consent tables")]
    VA[("Consent vault<br/>one key per file")]
  end
  BK[("Off-site encrypted backups")]
  CA -- HTTPS, Sanctum token --> CD
  DA -- HTTPS --> CD
  PO -- HTTPS, cookie + 2FA --> CD
  CD --> LA
  LA <--> PG
  LA <--> VA
  LA -- "internal HTTP + service token" --> DG
  LA -- "legal modules only" --> AI
  PG -. nightly .-> BK
  VA -. nightly .-> BK
```

### 3.2 Components

| Component | Responsibility | Owns |
|---|---|---|
| **Dental Consent app** | All clinic-side screens (§9). No business rules beyond validation and display. The signature exists in memory until uploaded. | The auth token in Keychain/Keystore, the language choice |
| **Laravel Consent modules** | The system of record: clinics, memberships, patients, templates, the composer, customisation rules, the status machine, finalisation, evidence, search, audit. Every permission check is server-side. | All consent tables and files |
| **docgen (new container)** | Stateless compute from the same Python image as ai-svc, started in a mode that loads no models and holds no Anthropic key. Two routes: read five fields from an image, and render HTML to PDF. Attached only to an internal Docker network, so it can't reach the internet. Persists nothing. | Nothing |
| **ai-svc** | Unchanged. Never receives consent or patient data. | — |
| **Admin portal** | Template library administration and oversight (§10). | Nothing persistent |
| **PostgreSQL, vault, backups** | As today, plus the consent tables and a `consent` disk root. | — |

### 3.3 Tenancy and roles

A consent belongs to exactly one **doctor**, one **clinic** and one **patient**. A patient record belongs to one doctor in one clinic.

| Who | How they exist | Can do |
|---|---|---|
| **Doctor** | DentLegal user with role `dentist`; member of one or more clinics | Everything on their own patients and consents; **finalise**; grant employees access to their work |
| **Clinic owner / clinic admin** | A membership role on a clinic (`owner`, `admin`) | Clinic details, logo, employees. Sees consent counts. Opens consent content only where a doctor granted it. |
| **Clinic employee** | User with role `clinic_staff` and a membership | For the doctors who granted it: add patients, run OCR, prepare a consent, run the patient signing step, view and download. Never finalises. |
| **Platform admin** | Existing role `admin` in the portal | Templates, proposals, clinic and staff overview, audit entries, settings. No patient content. |

Rules:
- A doctor never sees another doctor's patients or consents, even in the same clinic, unless that doctor granted it explicitly (`staff_grants` covers employees; doctor-to-doctor sharing isn't built).
- Every consent query starts from the acting doctor id and clinic id resolved by middleware from the token and the `X-Clinic-Id` header. Controllers can't run an unscoped query: the repositories take the scope as a required argument.
- Policies cover every route. §14 story C11.1 is a test matrix: other doctor, other clinic, employee without a grant, disabled user, platform admin.

### 3.4 Entitlement adapter

```php
interface ConsentEntitlement
{
    /** May this doctor create and finalise new consents right now? */
    public function allows(User $doctor): EntitlementResult; // allowed, reason
}
```

- Bound today to `ActiveDoctorEntitlement`: allowed when the user has the `dentist` role and `status = active` (K2).
- Enforced by a middleware on create, customise, sign and finalise routes. **Never** applied to read, search, download or verification routes, so history stays available whatever the entitlement says.
- When DentLegal gains subscriptions, a second implementation replaces the binding; no consent code changes.
- Tests bind a denying double: creation is refused with `entitlement_required`, existing consents still open, nothing is deleted.

### 3.5 Data flows and residency

| Data | Goes to | Location | Notes |
|---|---|---|---|
| Patient name, national ID, mobile, age, file number | PostgreSQL | Shared Hostinger VPS, outside KSA | Encrypted columns + keyed hashes for search (§4.2) |
| Examination-sheet image | Consent vault; Laravel → docgen (in the request) | Same host | **Kept indefinitely** with the patient and the consent (K14, DC-D13). Images of OCR jobs never confirmed are deleted after 24 hours |
| PDFs (with the embedded signature), the temporary signature image until the PDF is verified, JSON, logo snapshots | Consent vault | Same host | One key per file, bound to its record |
| Backups | Off-site bucket | As Project 1 (D29) | Encrypted before upload |
| Error telemetry | As Project 1 | — | Consent routes send no request bodies and no patient fields |
| Anything to Anthropic or another AI or OCR provider | **Nothing** | — | The docgen container has no internet route |

---

## 4. Data model

Conventions follow P1 §3: UUID v7 keys, timestamps everywhere, enums as checked strings, encrypted casts for sensitive text. Additions here: **keyed hashes** (HMAC-SHA-256 with a server-side pepper, separate from `APP_KEY`) for exact search on encrypted values, and **insert-only tables** using the same trigger pattern as `audit_logs`.

### 4.1 Relations

```mermaid
erDiagram
  USERS ||--o{ CLINIC_MEMBERSHIPS : joins
  CLINICS ||--o{ CLINIC_MEMBERSHIPS : has
  CLINICS ||--o{ CLINIC_LOGOS : has
  USERS ||--o{ STAFF_GRANTS : grants
  CLINICS ||--o{ PATIENTS : registers
  PATIENTS ||--o{ PATIENT_IDENTIFIERS : has
  DENTAL_SPECIALTIES ||--o{ PROCEDURES : groups
  CONSENT_TEMPLATES ||--o{ TEMPLATE_VERSIONS : versions
  TEMPLATE_VERSIONS ||--o{ TEMPLATE_SECTIONS : contains
  TREATMENT_EPISODES ||--o{ CONSENT_RECORDS : links
  PATIENTS ||--o{ CONSENT_RECORDS : signs
  CONSENT_RECORDS ||--o{ CONSENT_PROCEDURES : covers
  CONSENT_RECORDS ||--o{ CONSENT_CUSTOMIZATIONS : revised
  CONSENT_CUSTOMIZATIONS ||--o{ CONSENT_CONTENT_CHANGES : records
  CONSENT_RECORDS ||--o{ CONSENT_SIGNATORIES : signed_by
  CONSENT_RECORDS ||--o{ CONSENT_FILES : stores
  CONSENT_RECORDS ||--o| CONSENT_SNAPSHOTS : freezes
  CONSENT_RECORDS ||--o{ CONSENT_EVENTS : logs
  CONSENT_RECORDS ||--o{ TEMPLATE_CHANGE_PROPOSALS : suggests
```

### 4.2 Tables

**Clinics and people**

| Table | Key columns | Notes |
|---|---|---|
| `clinics` | id, name_ar, name_en, city, address, phone, licence_no (null), active_logo_id (null), logo_max_height_mm (12–30), timezone (default `Asia/Riyadh`), is_demo, created_by, status | `is_demo` clinics may use unapproved template versions, always watermarked (§6.6) |
| `clinic_memberships` | id, clinic_id, user_id, role `owner/admin/doctor/staff`, status `active/suspended`, invited_by | Unique (clinic_id, user_id). A doctor needs an active `owner` or `doctor` membership to create consents there. |
| `staff_grants` | id, clinic_id, staff_user_id, doctor_user_id, permissions (text[]: `patients.manage`, `consents.prepare`, `consents.sign_session`, `consents.view`, `consents.download`), granted_by, revoked_at | The "explicitly authorised access" of brief §5. Unique (clinic_id, staff_user_id, doctor_user_id) while not revoked. |
| `clinic_logos` | id, clinic_id, file_id → consent_files, width_px, height_px, original_mime, uploaded_by, created_at | Files are re-encoded to PNG on upload; SVG is rasterised and the SVG is discarded |

**Patients**

| Table | Key columns | Notes |
|---|---|---|
| `patients` | id, doctor_id, clinic_id, full_name (encrypted), age (encrypted, null), age_recorded_at (null), mobile_owner `patient/guardian`, created_by, created_at, deleted_at | Unique (id, doctor_id, clinic_id) so child rows can carry a composite foreign key. `age` is stored only when written on the sheet or typed, never computed (K12). |
| `patient_identifiers` | id, patient_id, doctor_id, clinic_id, type `national_id/mobile/medical_file_no`, value (encrypted), value_hash, last4 | Unique (doctor_id, clinic_id, type, value_hash) for `national_id` and `medical_file_no`: the same national ID can't be registered twice for one doctor in one clinic. `mobile` (normalised `+9665XXXXXXXX`) is **not** unique, because family members share a number. |
| `patient_name_tokens` | patient_id, token_hash | One row per normalised word of the name and per word prefix of 3 or more letters. Lets name search work without storing readable names (DC-D4). |
| `ocr_jobs` | id, clinic_id, doctor_id, created_by, status, field_confidences (jsonb: five numbers), corrected_fields (text[]), image_file_id (null), completed_at | **No extracted values are stored here**; the values live only in the patient record after confirmation. On confirmation the image file gets the `patient_id` and is kept (K14). |

**Template library**

| Table | Key columns | Notes |
|---|---|---|
| `dental_specialties` | id, code, name_ar, name_en, ordinal, active | 14 rows |
| `procedures` | id, specialty_id, code, name_ar, name_en, local_anaesthesia_default, radiography_default, active | The defaults pre-tick the two questions in the wizard; the doctor decides |
| `consent_templates` | id, code (unique), kind `procedure/general/ga/module`, specialty_id (null), procedure_id (null), title_ar, title_en, selectable, status `active/retired`, current_version_id | **Check:** `kind = 'module'` implies `selectable = false`. Local anaesthesia and radiography exist only as modules, so the database itself refuses a standalone one. |
| `template_versions` | id, template_id, version_no, status `draft/published/archived`, layout `side_by_side/sequential`, clinical_reviewer, legal_reviewer, approved_on, published_by, published_at, content_hash | Immutable once published. Publishing requires both reviewer names and the approval date. |
| `template_sections` | id, version_id, ordinal, section_type, dedupe_key (null), condition `always/local_anaesthesia/radiography/minor`, body_ar, body_en, edit_policy `locked/editable/addition_only/deletion_restricted`, mandatory, review_on_change | `section_type`: description, objectives, benefits, risks, alternatives, refusal_consequences, post_care, local_anaesthesia, radiography, patient_questions, patient_ack, doctor_ack, guardian, general |
| `template_change_proposals` | id, consent_id, template_id, section_id, lang, proposed_text, reason, proposed_by, status `pending/accepted/rejected`, decided_by, decided_at, decision_note | A doctor's suggestion for the central library. Carries the section text only, never patient data. |

**Consents**

| Table | Key columns | Notes |
|---|---|---|
| `treatment_episodes` | id, doctor_id, clinic_id, patient_id, ga_planned, created_at | Groups the main consent with its GA consent |
| `consent_records` | id, number (unique, `DC-2026-000123`, GA: `…-GA`), episode_id, kind `treatment/general/ga/withdrawal/addendum`, parent_id (null), supersedes_id (null), doctor_id, clinic_id, patient_id, specialty_id (null), status, local_anaesthesia, radiography, language_layout, identity_source `ocr/manual`, identity_confirmed_by, identity_confirmed_at, identity_document_checked_by (null), identity_document_checked_at (null), exam_sheet_file_id (null), patient_ack_at (the explicit confirmation), confirmed_revision_no, confirmed_document_sha256, created_by, finalized_by, signed_at, pdf_file_id, pdf_sha256, verification_code, declined_at, withdrawn_at | Composite foreign key (patient_id, doctor_id, clinic_id) → patients. Indexes (doctor_id, clinic_id, status, created_at), (patient_id), (number). |
| `consent_procedures` | id, consent_id, procedure_id, template_version_id, ordinal | The "individual selected procedure references" of brief §7.12 |
| `consent_customizations` | id, consent_id, revision_no, mode `additional_text/advanced/saved_version`, author_id, content (jsonb: the full section list of this revision), is_current, created_at | Unique (consent_id, revision_no). The master template is never written to. |
| `consent_content_changes` | id, customization_id, section_ref, lang, change_type `added/modified/removed`, original_text, new_text, reason, review_flag, created_at | One row per recorded change |
| `consent_signatories` | id, consent_id, role `patient/guardian/representative/doctor`, full_name (encrypted), relation (null), id_number (encrypted, null), signature_file_id (null, cleared when the temporary file is deleted), signature_sha256, signed_at | The brief's `consent_signatures`: metadata only, no reusable image. Unique (consent_id, role). No fingerprint column (K10). |
| `consent_snapshots` | consent_id (PK), content (jsonb: final ordered text in both languages with the source of every section), doctor (jsonb), clinic (jsonb), logo_file_id (null), template_versions (jsonb), created_at | Written once at finalisation. The brief's branding and doctor snapshots. |
| `consent_files` | id, consent_id (null for logos), clinic_id, kind `final_pdf/signature/json_export/logo/logo_snapshot/exam_sheet`, patient_id (null), storage_key, wrapped_key, mime, size_bytes, sha256, created_by, created_at | The brief's `documents` and `storage_objects`. Insert-only, except that a `signature` file is temporary: its content is deleted once the final PDF is stored and verified, and the row keeps only the hash and the deletion time. |
| `consent_events` | id (bigserial), consent_id, occurred_at, actor_id, actor_role, event, metadata (jsonb, no content), prev_hash, hash | Insert-only. Each row's hash covers the previous row's hash, so removing or editing a row is detectable. |
| `digital_signature_records` | id, consent_id, provider, status, reference, certificate_info (jsonb), created_at | Empty until a provider exists (§8.7) |

Existing tables used unchanged: `users`, `dentist_profiles`, `invitations`, `personal_access_tokens`, `audit_logs`, the spatie role tables.

### 4.3 The brief's table list mapped to real tables

| Brief (§18) | Here |
|---|---|
| users, doctor_profiles, audit_logs | Existing `users`, `dentist_profiles`, `audit_logs` |
| subscriptions | None (V1); `ConsentEntitlement` |
| clinics, clinic_memberships, clinic_branding | `clinics`, `clinic_memberships` + `staff_grants`, `clinic_logos` |
| patients (with optional age and file number), patient_identifiers, ocr_jobs | Same names, plus `patient_name_tokens`; the mobile and file number are identifiers |
| dental_specialties, procedures, consent_templates, template_versions, template_sections | Same names |
| template_edit_permissions | Columns on `template_sections` (`edit_policy`, `mandatory`, `review_on_change`) |
| consent_records, consent_procedures, consent_customizations, consent_content_changes, consent_events | Same names |
| consent_signatures | `consent_signatories` (metadata) + a temporary `signature` file. There is no fingerprint table (K10). |
| documents, storage_objects | `consent_files` (X3) |
| consent_branding_snapshots | `consent_snapshots` |
| digital_signature_provider_records | `digital_signature_records` |

### 4.4 Integrity rules enforced by the database

- **No false "signed":** check constraint: `status = 'signed'` requires `signed_at`, `finalized_by`, `pdf_file_id`, `pdf_sha256` and `patient_ack_at`. A deferred trigger also requires a patient or guardian signatory row with a signature and a recorded explicit confirmation (`patient_ack_at`, `confirmed_revision_no`, `confirmed_document_sha256`).
- **Immutability:** once `signed_at` is set, a trigger rejects any update to a consent record except the transitions to `withdrawn` or `superseded` and their timestamps. `consent_snapshots`, `consent_files`, `consent_signatories` (after `signed_at`) and `consent_events` reject UPDATE and DELETE.
- **No reuse of signatures:** a signature whose SHA-256 equals any earlier signature in the platform is refused (the hash outlives the deleted file), and a signatory row can only reference files whose `consent_id` is its own.
- **No cross-doctor links:** composite foreign keys carry (doctor_id, clinic_id) from patients to consents and episodes.
- **GA link:** a `ga` record must have a `parent_id` pointing at a `treatment` record in the same episode.

---

## 5. API outline

Conventions as P1 §4.1 (JSON, error envelope, cursor pagination, idempotency keys on create). Base path `/api/v1/dc`. Middleware on every route: `auth:sanctum`, role `dentist` or `clinic_staff`, `throttle`, and `dc.scope` (resolves the acting doctor and clinic and the caller's permissions). Create and sign routes add `dc.entitled`.

| Group | Endpoints |
|---|---|
| Session (existing) | `POST /auth/login`, `POST /auth/activate`, `POST /auth/logout`, `GET /me` |
| Entitlement | `GET /dc/entitlement` |
| Clinics | `GET /dc/clinics`, `POST /dc/clinics`, `GET/PATCH /dc/clinics/{id}`, `GET /dc/clinics/{id}/branding`, `POST /dc/clinics/{id}/branding/logo`, `PATCH /dc/clinics/{id}/branding` |
| Staff | `GET/POST /dc/clinics/{id}/members`, `PATCH/DELETE /dc/clinics/{id}/members/{member}`, `POST /dc/clinics/{id}/members/{member}/access-code`, `GET/PUT /dc/clinics/{id}/grants` |
| Patients | `POST /dc/patients`, `GET /dc/patients/search` (mobile, national ID, file number, name; optional exact age), `GET /dc/patients/{id}` (mobile masked), `POST /dc/patients/match` (duplicate check before create), `GET /dc/patients/{id}/exam-sheets` (5-minute links) |
| OCR | `POST /dc/ocr/jobs` (image upload), `GET /dc/ocr/jobs/{id}` |
| Library | `GET /dc/specialties`, `GET /dc/procedures`, `GET /dc/templates`, `GET /dc/templates/{id}`, `GET /dc/templates/{id}/versions` |
| Consents | `POST /dc/consents`, `GET /dc/consents`, `GET /dc/consents/{id}`, `POST /dc/consents/{id}/preview`, `POST /dc/consents/{id}/present` (start patient review), `POST /dc/consents/{id}/review-complete`, `POST /dc/consents/{id}/decline`, `POST /dc/consents/{id}/send-back`, `POST /dc/consents/{id}/finalize`, `GET /dc/consents/{id}/pdf` (returns a 5-minute signed link), `POST /dc/consents/{id}/withdrawals`, `POST /dc/consents/{id}/addenda` |
| Customisation | `POST/GET /dc/consents/{id}/customizations`, `PATCH /dc/consents/{id}/customizations/{revision}`, `GET /dc/consents/{id}/customizations/diff`, `POST /dc/consents/{id}/customizations/reset`, `POST /dc/consents/{id}/customizations/submit-for-review` |
| Signing evidence | `POST /dc/consents/{id}/signature` (temporary), `POST /dc/consents/{id}/confirm` (`agreed: true`, revision and document hash), `GET /dc/consents/{id}/signing-evidence`, `GET /dc/consents/{id}/verification` |
| Audit and export | `GET /dc/consents/{id}/audit`, `GET /dc/consents/{id}/export` (JSON) |
| Admin (portal) | `/api/v1/admin/dc/…`: specialties, procedures, templates, versions, sections, publish, retire, proposals, clinics overview, audit, storage usage, settings |

Typical errors: `entitlement_required`, `clinic_membership_required`, `grant_required`, `section_locked`, `mandatory_section`, `reason_required`, `signature_invalid` (blank, too small, bad image, reused), `document_changed`, `revision_conflict`, `placeholder_missing`, `not_awaiting_finalization`, `consent_immutable`, `ga_consent_required`, `template_not_published`.

All endpoints are documented with OpenAPI through the generator already used by the back end.

---

## 6. Templates and the consent engine

### 6.1 Template structure

A template version is an ordered list of sections. Each section has Arabic and English text, a type, a condition, an edit policy and, for general statements, a `dedupe_key`. Text allows a small safe subset (paragraphs, bullet lists, bold) and named placeholders such as the tooth number, which the doctor fills in the wizard.

**Patient placeholders (K15):** `{{patient_name}}`, `{{patient_national_id}}` (masked to the last 4 digits), `{{patient_mobile}}` (masked), `{{patient_age}}` and `{{medical_record_number}}` are filled from the confirmed patient record. A missing optional value (age, file number) removes **the whole line** that holds it: never `null`, an empty value or a leftover `{{…}}`. A missing required value refuses creation (`placeholder_missing`). The admin adds or removes these placeholders in a draft version; published versions never change.

### 6.2 Local anaesthesia, radiography and general anaesthesia

| Topic | Rule | How it is enforced |
|---|---|---|
| Local anaesthesia | Never a standalone consent. General information appears once in the treatment consent when LA is planned; procedure-specific LA notes stay under their procedure. | Exists only as `kind = module` (not selectable by a database check) and as sections with `condition = local_anaesthesia`. |
| Radiography | Same rules. | Same mechanism with `condition = radiography`. |
| Not relevant | No LA or radiography text when the doctor answers "no". | The composer drops conditional sections whose condition is false. |
| General anaesthesia | A separate consent, selectable alone, **required** when GA is planned, linked to the treatment consent, never merged into it, never generated when GA isn't planned. | `kind = ga`; created by the wizard when `ga_planned`; the treatment consent can't be finalised until its GA record exists (`ga_consent_required`); the two are tracked and signed independently. |
| History | No standalone LA or X-ray consent has ever existed in this system. If one is ever imported, it enters as `retired`, and its signed records stay untouched. | `consent_templates.status = retired` hides a template from selection and never touches records. |

### 6.3 Composition rules

1. Start with the header: clinic branding, title, patient, doctor, date, procedures.
2. For each selected procedure, in the doctor's order, add its own sections whole: description, objectives, benefits, risks, alternatives, refusal consequences, aftercare, and its procedure-specific LA and radiography notes when applicable. **Nothing is merged across procedures.**
3. Add the general LA module once if any procedure has LA, and the general radiography module once if imaging is planned.
4. Add general sections. Two sections are treated as the same statement **only when they carry the same `dedupe_key`**. Text similarity is never used, so a specific risk can't be dropped because another procedure uses a similar phrase.
5. Add questions, acknowledgements and the signature block.
6. The preview shows the complete document. Finalisation is refused unless the preview of the current revision was opened (`consent_events` holds the proof).
7. The final ordered text, with the template version and section behind every block, is stored in `consent_snapshots`.

### 6.4 Customisation and change tracking

| Mode | What the doctor can do |
|---|---|
| A. Additional text | Add words, sentences, paragraphs, warnings and clinical notes in a dedicated "additions" block and in `addition_only` sections |
| B. Advanced | Edit sections whose policy allows it |
| C. Save for this patient | Store the result as a numbered revision of this consent |

- The server applies the section rules; the app only mirrors them. `locked` rejects any change. `mandatory` can't be removed. `addition_only` accepts appended text only. `deletion_restricted` needs a reason. `review_on_change` flags the change and adds it to the admin queue (Q-C8 decides whether it also blocks signing).
- Every revision keeps the original text, and each change is a row with its type, both texts, the reason, the author and the time.
- The diff is computed on the server per section and language, at word level, and shown before signing. "Reset to original" creates a new revision equal to the template; nothing is erased.
- "Submit proposed changes" creates `template_change_proposals`. An accepted proposal becomes a **new draft version** of the master template, which still needs approval and publishing. Published versions and signed consents never change.

### 6.5 Statuses

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> awaiting_patient_review: present to patient
  awaiting_patient_review --> awaiting_signature: patient finished reading
  awaiting_signature --> awaiting_doctor_finalization: signed, box ticked, Confirm Consent pressed
  awaiting_patient_review --> declined: patient declines
  awaiting_signature --> declined
  awaiting_doctor_finalization --> signed: doctor finalises, PDF + hash stored and verified
  awaiting_doctor_finalization --> draft: doctor sends back (signature discarded)
  signed --> withdrawn: signed withdrawal consent
  signed --> superseded: corrected consent signed
```

The statuses are `draft`, `awaiting_patient_review`, `awaiting_signature`, `awaiting_doctor_finalization`, `signed`, `declined`, `withdrawn` and `superseded`; any other transition is refused. A signature alone never moves the record on: the explicit confirmation does, and it records the revision and the hash of the text the patient saw. Sending a consent back to draft discards the signature, so a changed text is never paired with an earlier signature.

### 6.6 Template content process

| Step | Who | Output |
|---|---|---|
| 1. Confirm the catalogue (Appendix B) | Client's dentist | The final list of procedures |
| 2. Draft every template in Arabic and English in the fixed section structure | Abdelrahman | Draft versions loaded through the import format |
| 3. Consistency pass: both languages say the same thing; no percentages or complication rates; no legal claims; module text not repeated in procedures | Abdelrahman | QA checklist per template |
| 4. Clinical and legal review | Client's dentist and lawyer | Corrections; one revision round is included (C4.4) |
| 5. Publish | Client's admin in the portal, entering both reviewers' names and the approval date | Published versions |

Safeguards built into the system:
- A draft version can't be used in a normal clinic. Demo clinics can use drafts, and every page of the PDF then carries a «مسودة غير معتمدة · DRAFT – NOT APPROVED» watermark.
- Publishing is refused without both reviewer names and the approval date.
- The drafts state risks qualitatively. They contain no invented statistics and no statement about legal validity.

---

## 7. OCR of the examination sheet

| Step | Where | Detail |
|---|---|---|
| Capture | App | Camera or file. Crop and rotate with handles; an "enhance" option (greyscale and contrast). Maximum 10 MB; long edge reduced to 2,400 px before upload. |
| Read | docgen | Deskew and adaptive threshold, then Tesseract (`ara+eng`) with word boxes and confidences. |
| Find the five fields | docgen | Label anchors in both languages (for example «الاسم», "Name", «رقم الهوية», "ID No", «الجوال», "Mobile", «العمر», «السن», "Age", «رقم الملف», "File No", "MRN") and position rules tuned on the client's blank sheets (B4). National ID: exactly 10 digits starting with 1 or 2, with the checksum used **only** to flag a doubtful read. Mobile: normalised to `05XXXXXXXX` when it reads as a valid Saudi mobile, else returned as read and flagged uncertain. Age: an integer only when written explicitly next to an age label; a birth date is never read or used. The doctor's name, birth dates and addresses are never read. |
| Report | docgen → Laravel | For each field: value or nothing, confidence, an "uncertain" flag and the box on the image. **A missing or unreadable field is returned empty.** No digit or letter is ever filled in by guesswork, and no language model is involved. |
| Review | App | The five fields beside the image with the source area highlighted. Uncertain values are marked and can't be accepted without the user touching the field. Every field is editable. Name, national ID and mobile are required (typed when not read); age and file number may stay empty and never block the consent. For a minor or a patient without a phone, the guardian's mobile is entered and marked as such (K13). The user may record that they checked the patient's ID document. Nothing else from the sheet is read or stored as data. |
| Confirm | App → Laravel | The duplicate check runs (below). The user confirms, and the patient is created or linked. The consent records who confirmed the identity and when, and who checked the ID document and when, if they did. None of this is described as identity verification. |
| Keep the sheet | Laravel | On confirmation the image is linked to the patient, and the consent created from it links to it (`exam_sheet_file_id`). It is **kept indefinitely** (K14; the retention setting defaults to "forever", and a number of days can still be set). Images of jobs never confirmed within 24 hours are deleted. `ocr_jobs` keeps confidences and which fields were corrected, never the values. |

**Duplicate control**

| Match found (same doctor and clinic) | Behaviour |
|---|---|
| Same national ID | The existing patient is shown; the user links to it. A second record with that ID can't be created. |
| Same file number, different or missing ID | The existing patient is shown with a warning; the user links or continues as a new patient after confirming. |
| Same mobile | Shown as "possible matches"; never blocks, because family members share a number. |
| Similar name only | Shown as "possible matches". Never merged or linked automatically. |

A synthetic test set (C2.5) covers printed Arabic, printed English, mixed, rotated, low-light and handwritten sheets, with and without an age and a file number, and reports the read rate per field. The acceptance target is on printed sheets (§17.1).

---

## 8. Signing, PDF and evidence

### 8.1 Signature component

One handwritten signature widget on an in-house ink engine (no third-party signature package, so behaviour is the same on every platform and under our control). It is the only thing the patient draws (K10).

| | Handwritten signature |
|---|---|
| Input | Finger, Apple Pencil, stylus, mouse or trackpad through Flutter pointer events (`touch`, `stylus`, `mouse`) |
| Ink | Thin black, 1.2–2.6 logical px, width varying slightly with speed and, for a stylus, pressure |
| Smoothing | Curve fitting through the sampled points that keeps the drawn shape; no reshaping, never turned into typed text, never generated |
| Controls | Clear, redraw, preview, confirm |
| Output | PNG on white, at least 1,600 px wide |
| Minimum content | Refused if the strokes are shorter or smaller than a threshold, on the device and again on the server |

What is deliberately **not** stored: stroke order, timing, speed or pressure data. **Lifecycle (K11):** the image is held in memory, uploaded once confirmed and kept encrypted in the vault as a temporary file; it is embedded in the final PDF; once that PDF is stored and its hash verified, the separate image is deleted and only its hash stays (to refuse reuse). There is no store of reusable signatures, and a signature is never used to sign in. If the PDF can't be produced or stored, the signing session stays as it is so the finalisation can be retried safely. No text in the app or the PDF calls the signature identity verification.

### 8.2 Patient signing session

- Started by the doctor or a granted employee from a consent whose preview was opened. The app switches to **patient mode**: a full-screen flow with no navigation to other records. Leaving it needs the user's biometric or password (the existing `app_lock`).
- The screen shows the patient's name, national ID, mobile (masked), age and file number when present, the clinic and doctor (taken from the signed-in account, never typed), the procedures, the full text **in Arabic only** (the signatory reads no English: block bodies, title, procedure names, field labels and the screen's own labels are Arabic whatever the app's language; the clinic's preview, review and record screens and the final PDF stay bilingual, and the document and its SHA-256 are the same bilingual document), one signature area, and the confirmation.
- The text must be scrolled to the end first. The patient then draws a fresh signature (and can clear and redraw it), ticks an **unticked** box stating they read and agree to the consent shown, and presses «تأكيد الموافقة». The signature alone is not a confirmation: the button stays disabled until the signature passes the minimum-content check and the box is ticked. The server records the exact revision and the SHA-256 of the text shown, and refuses the confirmation if the text changed meanwhile. "I do not agree" records a decline and discards the signature.
- Guardian or representative (minors and patients who can't sign): name, relationship and ID number are entered, and the signature and confirmation are theirs (Q-C3).
- No OTP, no patient account, no patient email, no fingerprint and no device biometrics at any step. The mobile is shown masked and is never verified.
- The consent records: identity taken from the examination sheet (or typed), reviewed and confirmed by which clinic user, and when. The PDF states exactly that and nothing stronger.
- The signature is uploaded when the patient confirms it. If the upload fails, the app retries from memory; nothing is written to the device, and the session can't move on without the server holding the signature and the explicit confirmation. Every step's time comes from the server clock.

### 8.3 Finalisation

1. The doctor reviews the completed consent (text, signature, confirmation time and revision) and confirms with the app lock (the staff device lock, not part of the patient's consent).
2. Transaction 1 locks the record and checks every precondition: current revision previewed, text present, the patient's explicit confirmation of that revision, the signature, status `awaiting_doctor_finalization`, GA record present if GA is planned, entitlement.
3. The server builds the snapshot, renders the PDF with the signature embedded (§8.4), hashes it, stores PDF, JSON export and logo snapshot in the vault, and reads the stored PDF back to verify the hash.
4. Transaction 2 writes the snapshot, the file rows, the hash, the verification code and `status = signed`, and appends the events. If anything fails, the record returns to `awaiting_doctor_finalization`, the temporary signature is kept for a retry, and no "signed" state exists. Only after the commit is the separate signature image deleted (event recorded).
5. The app shows the completion screen with a secure download.

A GA consent goes through the same steps on its own. The episode view shows both, and the treatment consent can't be finalised while its required GA record is missing.

### 8.4 PDF

- **Renderer (DC-D2):** HTML and CSS rendered to PDF by WeasyPrint in the docgen container. It shapes Arabic through HarfBuzz (connected letters, correct punctuation and digits), handles right-to-left and left-to-right in one page, embeds fonts and supports page headers, footers and page counts. A bake-off on day 1 renders one bilingual sample and checks it by eye and with a font listing; the fallback is headless Chromium in the same container.
- **Layout:** A4. First page: logo centred at the top (proportions kept, never cropped or stretched, height within the clinic's setting), clinic name, consent title, then the patient (name, national ID, mobile masked, age and file number when present; a missing optional value leaves no empty line), doctor, clinic, date and procedures block. Body in two columns (Arabic right, English left) or sequential, per template. Signature block: the patient's full name with the **signature directly beneath it** and the time of the explicit confirmation, guardian details when present, the doctor's acknowledgement. Nothing about a fingerprint. Footer on every page: consent number, template versions, page x of y and the verification reference.
- **No logo:** the clinic name as a text heading.
- **Fixed snapshot:** the PDF is rendered once from the snapshot and never again. Later changes to templates, logos or profiles can't touch it. The archival variant PDF/A is used if the bake-off confirms it (DC-D3).
- **Tests:** fonts embedded, page size, text present in both languages, the signature image present, no empty line for a missing optional field, and an image comparison against approved reference pages.

### 8.5 Evidence repository

Stored for every finalised consent: the final PDF (with the patient's signature embedded), the examination-sheet image (K14), the structured JSON, the template versions, the branding snapshot, the doctor snapshot, the patient's identifiers (encrypted), the times of sheet capture, creation, signature, explicit confirmation and finalisation, the event trail, the SHA-256 and the verification data. **Not stored:** a separate signature image after the PDF is verified, and anything about a fingerprint.

- Files go through the existing vault: one random key per file, wrapped by the master key, bound to the file's own id. Storage keys are UUID paths with no names in them.
- The brief's folder tree (doctor → clinic → patient → consent) is the **logical** organisation, expressed by the columns of `consent_files`, not a public path.
- Access is only through the API: a 5-minute signed link bound to the requesting user, issued after the policy check, with an audit entry for every view and download.
- The storage layer is Laravel's filesystem interface, so an S3-compatible provider, including one in Saudi Arabia, can replace the local disk without code changes.
- A typical consent takes about 1 MB in total, about half of it the examination-sheet image.

### 8.6 Verification and audit

- `GET /dc/consents/{id}/verification` re-hashes the stored PDF and returns the stored hash, whether they match, the number, the signing time and the verification code.
- A public page where anyone holding a PDF can check it by its code and hash, without uploading the file, is a Could item (C8.4b).
- `consent_events` records, each with the server time (UTC, shown in the clinic's time zone) and no readable patient values: exam sheet captured, patient data confirmed (with the corrected field names), identity document checked, exam sheet linked, created, template selected, customised, preview opened, presented, review completed, signature captured, consent confirmed (with the revision), declined, sent back, finalised, PDF generated, signature image deleted, PDF downloaded, document retrieved, withdrawn, addendum created, superseded. Rows are insert-only and hash-chained; a nightly job re-checks the chain and alerts on a break.
- Security events (sign-in, permission refusals, grants, admin actions) continue to go to `audit_logs`.

### 8.7 DigitalSignatureProvider

```php
interface DigitalSignatureProvider
{
    public function id(): string;
    public function isConfigured(): bool;
    public function sign(FinalPdf $pdf, SignerContext $context): SignatureResult;      // certificate-based signature
    public function timestamp(string $sha256): ?TimestampResult;                       // trusted timestamp, if offered
    public function verify(string $reference): VerificationResult;                     // validity and revocation
}
```

Bound to `NoDigitalSignatureProvider` (`isConfigured() = false`). The ordinary signing flow never depends on it. No provider API, licence or approval is assumed. The app, the PDF and the store listing describe the drawn signature and the explicit confirmation as exactly that, never as a certified digital signature, biometric verification or proof of identity.

---

## 9. App plan (Flutter)

### 9.1 Structure

- A new app in `apps/consent/` (feature-first, Riverpod 3, go_router, dio, freezed), with flavours `staging` and `prod`.
- A shared package `packages/dl_core` extracted from `apps/mobile/lib/core`: API client and errors, token store, auth session, theme and fonts, biometric lock, idle sign-out, screenshot guard, dates, connectivity (DC-D1). The DentLegal app imports the same package; its behaviour doesn't change, and its existing tests are the guard.
- Localisation with `gen_l10n` (`app_ar.arb`, `app_en.arb`), a language switch stored on the device, and right-to-left or left-to-right layout following it. Consent documents are bilingual whatever the app language.

### 9.2 Screens

| Menu (brief §20) | Screens |
|---|---|
| Dashboard | Counts by status, consents awaiting signature or finalisation, recent consents, "New consent" |
| New consent | Clinic → examination sheet (camera, crop, enhance) → review the five fields (guardian's mobile when needed; "ID document checked") → duplicate check → specialty → procedures → local anaesthesia, radiography and GA questions → generated preview → customise (modes A, B, C; compare; reset) → patient mode (read, signature, tick the box, «تأكيد الموافقة / Confirm Consent») → doctor review and finalise → done (download, print) |
| Patient records | Search (name, national ID, mobile, file number, age), patient page with identifiers (mobile masked), kept examination sheets and linked consents |
| Consent documents | Search and filters; consent page with PDF preview, history, versions, evidence, audit, verification, linked GA consent; withdraw; addendum |
| Template library | Browse by specialty and procedure, read a template in both languages, see its version |
| Clinic branding | Logos, active logo, size, preview on a sample first page; clinic details; employees and grants |
| Doctor profile | Read-only data from DentLegal with a link to edit it there |
| Settings | Language, app lock, sign out |

### 9.3 Layout and devices

- Phone: bottom navigation, one column. Tablet and desktop: side rail, two-pane lists, and a signing screen laid out for landscape on iPad with a large signature area.
- Web: the same app at `consent.dent-legal.com`, with the camera allowed for that origin only.
- New packages: one for image cropping that works on the web, and `image` for enhancement. PDF viewing, printing, pickers and biometrics come from packages the DentLegal app already uses.

### 9.4 Security in the app

Token in secure storage; biometric or password lock; idle sign-out; screenshots blocked on patient, signing and document screens; patient mode locked to the current consent; no patient data, signatures, sheet images or PDFs cached on the device.

### 9.5 Tests

Unit tests for the ink engine (smoothing, minimum content, export size), mobile normalisation and masking, the status logic and the API layer with real response shapes. Widget tests for the review screen, the wizard and patient mode. One integration test for the full flow against a fake API. Device checks in §17.1.

---

## 10. Portal admin plan

New navigation group «الإقرارات» in `web/dashboard`, for the existing `admin` role.

| Page | Content |
|---|---|
| Overview | Consents per day, by status and specialty; clinics and doctors using the app; storage used. Counts only. |
| Specialties and procedures | Create, edit, order, activate; the LA and radiography defaults per procedure |
| Templates | List by kind and specialty; a version editor with Arabic and English side by side per section; type, condition, edit policy, mandatory and review flags; preview; publish with reviewer names; retire |
| Proposals | Doctor suggestions with the original and proposed text; accept into a new draft version, or reject with a note |
| Clinics and staff | Clinics, members, roles; suspend a membership; create a clinic for a doctor |
| Audit | Consent events and security events by clinic, user, action and date. Metadata only. |
| Settings | Retention periods, examination-image retention (default: keep indefinitely, K14), OCR provider (one option), digital-signature provider (none configured), demo clinics |

Built with the existing patterns: typed HTTP service, mocks, Vitest for the service layer and Playwright smoke tests for the main paths.

---

## 11. Infrastructure and DevOps

| Item | Change |
|---|---|
| Server | The same shared Hostinger VPS (K4). No new server. |
| New container `docgen` | Same image as `ai`, started with `APP_MODE=docgen`: no models loaded, no Anthropic key, memory limit 768 MB, attached to an internal-only network. Adds WeasyPrint and its fonts to the image. |
| New site | `consent.dent-legal.com` in Caddy for the Flutter web build, with the same headers as the existing web app. One DNS record. |
| Storage | New `consent` disk root on the documents volume; a separate pepper for keyed hashes; the vault master key is reused. |
| Queues | OCR runs as a queued job on the existing workers; PDF rendering runs inside the finalise request with a timeout and a retry. |
| CI | Analyse and test the new app and the shared package; build its web bundle; backend and portal jobs cover the new modules. |
| Releases | Copies of the Android and iOS release workflows for the new bundle ID, reusing the existing signing secrets where the stores allow and adding a new upload key for Android. Production deploys stay tag-driven. |
| Backups | The nightly encrypted backup includes the consent disk and tables. A restore test into a scratch database and folder is recorded before acceptance. |
| Monitoring | A health check for docgen; alerts on failed finalisations and on a broken event chain. |

---

## 12. Security and PDPL

### 12.1 Data classification

| Data | Class | Protection |
|---|---|---|
| Patient name, national ID, mobile, age, file number | Personal data linked to health data | Encrypted columns; keyed hashes for search; mobile masked on the patient's screen and in the PDF; never in logs, telemetry or audit metadata |
| Examination-sheet image | Health data (it shows more than the five fields) | Vault only, kept indefinitely by decision (K14); 5-minute links; every access audited |
| Consent text with procedures | Health data | Stored in snapshots and PDFs in the vault and encrypted columns |
| Handwritten signature | Personal data, part of the medical consent record | Embedded in the final PDF; the separate image is temporary and deleted once the PDF is verified; never reused; no stroke data kept. No biometric data of any kind is collected. |
| Logos, templates | Not personal | Normal access control |

### 12.2 Hosting and cross-border position

- Verified fact: the production server and its backups are **outside Saudi Arabia**.
- Decision (K4): Dental Consent uses it. The offer makes this explicit, and the client confirms in writing after their lawyer reviews the Personal Data Protection Law and its regulations for health data stored abroad (B1).
- This plan doesn't state that the arrangement is compliant; that judgement belongs to the client's lawyer. What the build provides (now also covering mobile numbers, ages and kept examination-sheet images): encryption per file and per field, no readable patient names in the database (DC-D4), no third-party processors for patient data, and a storage layer that can move to a Saudi provider.
- If the lawyer's answer is no, hosting inside Saudi Arabia becomes a change request (new server or storage, migration, running cost paid by the client).

### 12.3 PDPL work items included

- A record of processing for Dental Consent: purposes, data types, who can access, retention, where it is stored.
- Roles: the clinic decides why and how patient data is used; DentLegal's operator processes it for the clinic. The wording goes to the client's lawyer.
- Data minimisation: five fields per patient (age and file number optional, age never computed), nothing else read from the examination sheet. The sheet image itself is kept by the owner's decision (K14); the privacy notice says so, and the client's lawyer reviews it against the minimisation and retention rules.
- A patient-facing privacy notice inside every consent (text from the client's lawyer; a placeholder draft is provided).
- Retention: configurable periods; signed consents are never deleted automatically unless a period is set (DC-D9). Deletion requests are handled by the clinic under its legal duties.
- Updated privacy policy and store data-safety answers for the new app.
- Incident handling follows P1 §9.9.

### 12.4 Controls checklist

Server-side authorisation on every route; tenant scoping (§3.3) with the test matrix; rate limits on OCR, uploads and search; upload validation by content, with images re-encoded; SVG never served; signed links of 5 minutes; insert-only evidence and events; hash-chained events; no patient content in logs; backups encrypted; admin area behind two-factor; secrets in the environment, never in the repository; synthetic data everywhere before real use.

---

## 13. Schedule: 2 weeks (set by Abdelrahman, 18 Dec 2026)

### 13.1 Basis

- The stories in §14 total **641 conventional hours** (624 in v0.1; CR-1 removed 8 and added 25). Ten working days at 8 hours are 80. The schedule therefore depends on the AI-assisted pace seen in Project 1 (347 planned hours built in about 3 calendar weeks) and on going faster than that.
- There is **no buffer**. §13.3 lists, in order, what would be raised with the client if a day slips. Nothing is dropped silently.
- Outside the 2 weeks, as in Project 1: store review, Google's closed-test period if it applies, and the client's review and approval of the templates.

### 13.2 Day by day (illustrative start Sun 20 Dec 2026, the day after signing and the first payment)

| Day | Date | Focus | Client inputs due |
|---|---|---|---|
| D1 | Sun 20 Dec | Shared package and new app shell; module skeleton, roles, entitlement; all migrations; PDF bake-off; docgen container | B1 acceptance started; reviewers named (B2) |
| D2 | Mon 21 Dec | Clinics, memberships, grants, staff accounts; logo pipeline; template schema, import format and validator; template drafting starts and continues daily | Catalogue confirmed (B3); blank sheets (B4); Q-C4, Q-C9 |
| D3 | Tue 22 Dec | Patients, identifiers (national ID, mobile, file number), age, blind indexes, duplicate check; five-field OCR route; capture, crop and review screens; sheet kept and linked | — |
| D4 | Wed 23 Dec | Portal: specialties, procedures, template editor, publish and retire; composer with LA, radiography and GA rules | — |
| D5 | Thu 24 Dec | Consent records, episodes, statuses, numbering; patient placeholders; wizard and preview; first half of the templates loaded | Q-C3, Q-C8 |
| D6 | Sun 27 Dec | Customisation modes, section rules, diff, revisions; proposals and the admin review page | App name, icon, store text (Q-C2); Q-C5 |
| D7 | Mon 28 Dec | Ink engine, signature component, patient mode with the explicit confirmation, guardian flow, signature upload | iPad with Pencil available (B5) |
| D8 | Tue 29 Dec | Finalisation, snapshots, PDF, vault, JSON export, verification, deletion of the temporary signature, immutability triggers; decline, withdrawal, addendum | — |
| D9 | Wed 30 Dec | Search, records, dashboards, tablet and desktop layouts; portal overview, audit, settings; remaining templates loaded | — |
| D10 | Thu 31 Dec | Isolation test matrix, device checks, restore test, guides, final report; **full demo** | Demo attended by the client; written acceptance within 3 working days |
| After acceptance | — | Production release, store listings and submission, review follow-up; template corrections from the client's review (one round) | Template approvals; store accounts access; Q-C6, Q-C7 before real data |

### 13.3 If the 2 weeks run short: order of what is raised with the client

Each item below would be proposed to the client as "delivered shortly after the demo", in this order, before anything in the core flow is touched:

1. Public verification page (C8.4b) and the PDF/A variant.
2. Portal storage-usage and overview charts (counts stay).
3. Sequential bilingual layout (side-by-side stays).
4. Templates beyond the general forms and the most common procedures of each specialty: the rest loaded in the days after the demo.
5. Admin review queue for proposals (the doctor-side submission stays).
6. English user interface strings for the less-used screens.

The core flow for the demo is never reduced: sign-in, clinic, OCR, patient, procedures, LA/radiography/GA rules, preview, patient signing with the signature and the explicit confirmation, finalisation, PDF, repository, search, isolation.

---

## 14. Backlog

### 14.1 Summary

| Epic | Hours |
|---|---|
| E0 Foundations | 34 |
| E1 Clinics, staff and branding | 42 |
| E2 Patients and OCR | 76 |
| E3 Template library | 55 |
| E4 Template content | 84 |
| E5 Consent generator | 52 |
| E6 Customisation | 52 |
| E7 Signing | 54 |
| E8 PDF, evidence and verification | 54 |
| E9 Search and records | 40 |
| E10 Portal administration | 26 |
| E11 Security, QA, release and documents | 72 |
| **Total** | **641** |

CR-1 (§1.2a) changed: C7.2 removed (−6 h), C7.4 −2 h; C2.1 +6, C2.2 +6, C2.3 +4, C2.4 +3, C2.5 +1, new C3.5 +5. Net +17 h.

### 14.2 Stories

| ID | Story | Acceptance criteria | h |
|---|---|---|---|
| C0.1 | Shared package and new app shell | `packages/dl_core` used by both apps; DentLegal app tests unchanged and green; new app signs in with a DentLegal account on Android, iOS and web | 12 |
| C0.2 | CI, web host and release workflows | New app analysed, tested and built in CI; `consent.dent-legal.com` serves the web build; release workflows produce signed builds | 8 |
| C0.3 | Back-end skeleton | Consent modules, `clinic_staff` role and ability, `dc.scope` and `dc.entitled` middleware, entitlement adapter with tests, OpenAPI group | 8 |
| C0.4 | Arabic and English app | Every string localised; switch persists; layout direction follows | 6 |
| C1.1 | Clinics and memberships | A doctor creates and edits clinics and belongs to several; the first clinic is seeded from the facility name; a consent requires a selected clinic | 8 |
| C1.2 | Employees and grants | An owner invites an employee with a one-time code; grants per doctor and permission; an employee without a grant sees nothing; staff tokens are refused on every DentLegal route | 12 |
| C1.3 | Logo pipeline | PNG, JPG, WebP accepted and re-encoded; SVG rasterised; size and dimension limits; active logo and display height per clinic | 8 |
| C1.4 | Clinic screens | Clinics, branding with a live first-page preview, employees and grants | 14 |
| C2.1 | Patients | Encrypted name, identifiers (national ID required, mobile required and normalised, file number optional) and optional age; guardian's mobile (`mobile_owner`); keyed hashes; name tokens; create, get (mobile masked), search with the mobile tier and the age filter; duplicate rules of §7; "ID document checked" record | 20 |
| C2.2 | OCR field route | Five fields with confidence and boxes; empty when unreadable; mobile normalised or flagged; age only from an explicit age label, never from a birth date; checksum used for flagging only; no other data returned | 20 |
| C2.3 | OCR jobs and the kept sheet | Job status; on confirmation the image is linked to the patient and to the consent created from it and kept indefinitely; unconfirmed images deleted after 24 h; exam-sheets list with signed links; values never stored in the job | 10 |
| C2.4 | Capture and review screens | Camera and upload; crop, rotate, enhance; five fields, three required and two optional; uncertain fields highlighted and blocked until touched; guardian's mobile switch; "ID document checked"; confirmation creates or links | 19 |
| C2.5 | OCR test set | Synthetic sheets in six conditions, with and without age and file number, and with birth dates that must not be read; read-rate report per field | 7 |
| C3.1 | Template schema and versioning | Tables of §4.2; published versions immutable; module check constraint; retire hides without touching records | 12 |
| C3.2 | Portal template editor | Sections in both languages, flags, preview, publish with reviewers, retire | 24 |
| C3.3 | Modules and rules | LA and radiography modules and conditions; GA template and link rule; tests for each line of §6.2 | 8 |
| C3.4 | Import format | One file per template (structured text), a validator and a loader that creates draft versions | 6 |
| C3.5 | Patient placeholders | The five patient placeholders accepted by the validator and the editor; filled from the confirmed record; national ID and mobile masked; a missing optional value removes its whole line; a missing required one refused at create | 5 |
| C4.1 | Catalogue and writing guide | Appendix B confirmed; section structure and wording rules fixed | 4 |
| C4.2 | Drafting | About 110 templates in Arabic and English | 60 |
| C4.3 | Load and QA | All drafts loaded; bilingual consistency checklist passed; no statistics, no legal claims | 12 |
| C4.4 | One revision round | Corrections from the client's dentist and lawyer applied | 8 |
| C5.1 | Records, episodes, statuses | Tables, status machine of §6.5, numbering, database checks of §4.4 | 12 |
| C5.2 | Composer | Rules of §6.3 with tests: specific risks preserved, keyed dedupe only, conditions, GA separate | 14 |
| C5.3 | Consent API | Create, list, get, preview, present, review-complete, decline, send back | 8 |
| C5.4 | Wizard and preview | The full "New consent" path up to the preview, on phone and tablet | 18 |
| C6.1 | Revisions and rules | Modes A, B, C; section policies enforced on the server; change rows with reasons | 14 |
| C6.2 | Diff, reset, proposals API | Word-level diff per section and language; reset as a new revision; proposals | 8 |
| C6.3 | Editing screens | Editor, compare with original, changes list, reset, save, finalise for signing | 20 |
| C6.4 | Proposal review in the portal | Accept into a new draft version or reject with a note | 10 |
| C7.1 | Signature component | §8.1 on finger, Pencil, stylus and mouse; thin natural ink; export; minimum content | 12 |
| C7.3 | Patient mode | §8.2: full text, masked mobile, one signature area, the unticked box and «تأكيد الموافقة / Confirm Consent», guardian flow and locked navigation | 16 |
| C7.4 | Signature and confirmation API | One temporary signature per signatory and consent; duplicate hash refused; no copy route exists; confirm records the revision and the document hash | 6 |
| C7.5 | Doctor review and finalise | §8.3 with both transactions, the failure path and the deletion of the temporary signature after the PDF is verified | 10 |
| C7.6 | Decline, withdrawal, addendum, supersede | Each creates the right record and transition; the original PDF is untouched | 10 |
| C8.1 | PDF renderer | §8.4 layout; fonts embedded; logo rules; masked mobile, age when present; signature under the name; footer | 20 |
| C8.2 | Snapshots and pipeline | Text, doctor, clinic and logo snapshots; JSON export; hash | 12 |
| C8.3 | Evidence repository | Vault storage, signed links, audit on every access, insert-only files | 8 |
| C8.4 | Verification | Authenticated verification; (b) public page as a Could | 8 |
| C8.5 | PDF tests | Fonts, size, content and image comparison against reference pages | 6 |
| C9.1 | Search API | All criteria of brief §25 within the caller's scope; fast on 50,000 synthetic consents | 10 |
| C9.2 | Records and documents screens | §9.2 lists and detail pages with preview, history, evidence, audit, GA link | 20 |
| C9.3 | Tablet and desktop layouts | Side rail, two panes, landscape signing | 10 |
| C10.1 | Portal oversight pages | Overview, clinics and staff, audit, settings, storage usage | 22 |
| C10.2 | DigitalSignatureProvider | Interface, "none" provider, records table, settings line | 4 |
| C11.1 | Isolation test matrix | Every route tested for other doctor, other clinic, ungranted employee, disabled user, platform admin | 10 |
| C11.2 | PDPL items | §12.3 documents and text placeholders; account purge keeps signed consents (X1) | 6 |
| C11.3 | Events and chain | All events of §8.6 with server times shown in the clinic's time zone; insert-only; nightly chain check | 6 |
| C11.4 | Backup and restore | Consent data in the nightly backup; restore test recorded | 4 |
| C11.5 | Device checks | iPad with and without Pencil, iPhone, Android phone and tablet, desktop browsers | 14 |
| C11.6 | Performance and accessibility | PDF under 5 s; search under 1 s; text scaling and contrast checked | 6 |
| C11.7 | Store listings and submission | Listings, screenshots with synthetic data, data-safety answers, submission | 10 |
| C11.8 | Guides and API documentation | Admin guide, doctor and employee guide (Arabic), deployment notes, OpenAPI | 12 |
| C11.9 | Final report and acceptance run | The four-category report of brief §28; the checklist of §17.1 run end to end | 4 |

---

## 15. Top risks and mitigations

| # | Risk | Likelihood / impact | Mitigation |
|---|---|---|---|
| R1 | **Two weeks for 641 estimated hours.** | High / High | Core flow first; daily progress note; the ordered list in §13.3; anything that moves is agreed with the client in writing, never dropped silently |
| R2 | **Template content is clinical and legal text.** Drafts could be wrong or incomplete; review of 110 templates takes the client's professionals real time. | High / High | Fixed structure; no statistics or legal claims; watermark and publish block until both reviewers approve (§6.6); review time outside the 2 weeks; one revision round included |
| R3 | **Identifiable patient health data on a shared server outside Saudi Arabia.** | Medium / High | Written acceptance after legal review (B1) before any real data; per-file and per-field encryption; no readable names in the database; no third-party processors; storage can move |
| R4 | **OCR on handwriting, stamps or poor photos.** | High / Medium | Printed-sheet target only; empty rather than guessed; uncertain fields must be touched; manual entry always works; tuning on the client's blank sheets |
| R5 | **Store delays**: Google's closed test for a new app on a personal account, Apple's review of an app handling health data. | High / Medium | The second payment doesn't depend on the stores (K6); web app and test builds are usable meanwhile; demo account and review notes prepared; closed test started right after acceptance |
| R6 | **Legal weight of a drawn signature with an explicit confirmation.** It isn't a certified digital signature. | Medium / High | Never described as more than they are; integrity through hash, snapshot and event chain; provider interface ready; the client's lawyer confirms the wording and fitness for purpose |
| R7 | **Extracting shared code breaks the DentLegal app.** | Low / High | Move files without changing behaviour; existing tests and CI as the guard; the DentLegal app is released separately and only when its own tests pass |
| R8 | **Account deletion against record retention (X1).** | Medium / High | Purge skips signed consents; a test proves it; privacy-policy wording approved by the client's lawyer |
| R9 | **Arabic PDF defects** (broken joins, wrong digit or punctuation order in mixed text). | Medium / High | Bake-off on day 1; fallback renderer; reference-page comparison tests |
| R10 | **Signature quality** on low-end Android devices and with Apple Pencil. | Medium / Medium | In-house engine tuned per input type; checks on real devices (B5); minimum-content rule |
| R11 | **Server capacity** on the shared host. | Low / Medium | docgen capped at 768 MB with no models; OCR queued; measured before acceptance |
| R12 | **Scope growth** from a 30-section brief. | Medium / High | §1.1 and §1.4 are the boundary; change log; new items quoted separately. CR-1 was absorbed at no change in terms (+17 h). |
| R13 | **Examination sheets kept indefinitely** (K14): they hold health data beyond the five fields, sit outside Saudi Arabia, and the storage grows without end. | Medium / Medium | Encrypted in the vault, 5-minute links, audited access; the privacy notice and B1 cover it; the setting can still be set to a number of days if the client's lawyer asks |

---

## 16. Running costs

| Item | Change from today |
|---|---|
| Server | None. Same shared VPS. |
| AI usage | None. The consent flow calls no AI provider. |
| OCR and PDF | Self-hosted, no fee. |
| Storage | About 1 MB per consent including the kept examination sheet: 1,000 consents ≈ 1 GB. Within the current disk for a long time; the off-site backup grows by the same amount. |
| Apple and Google | The existing developer accounts cover a second app. No new fee is expected; to verify at submission. |
| Domain | One more subdomain on the existing domain, no cost. |

If the client later chooses hosting inside Saudi Arabia, that server or storage is a new running cost and a separate change request.

---

## 17. Acceptance

### 17.1 Demo acceptance (second payment)

**Format:** a live demo on the production host using **demo clinics and synthetic patients**, with the web app and test builds on real devices. The client confirms in writing within 3 working days. Minor defects are listed and fixed; they don't block acceptance. Items 1–16 must pass.

| # | Item (brief §26) | Pass condition |
|---|---|---|
| 1 | Account integration (A) | An existing DentLegal doctor signs in with the same account; name, specialty and licence number appear without typing; no second registration or subscription |
| 2 | Entitlement gate (A) | With the denying test setting, creation is refused and earlier consents still open and download |
| 3 | Clinics and branding (D) | Two clinics with different logos; each logo centred at the top of its PDFs; an older PDF keeps its original logo after the logo is replaced |
| 4 | OCR (B) | From synthetic printed sheets in Arabic and in English, the five fields are read; an unclear value is flagged and left for the user; a missing age or file number stays empty and doesn't block; the app won't continue without name, national ID and mobile; the age is never computed; nothing else is filled in; the sheet is kept and linked to the patient and the consent |
| 5 | Patients | Duplicate national ID is caught; a shared mobile and similar names are suggested, never merged; a guardian's mobile is recorded as the guardian's |
| 6 | Library (C) | All 14 specialties present; a template opens in both languages; no standalone local-anaesthesia or X-ray consent can be selected |
| 7 | Comprehensive consent (C) | Five procedures combined; each procedure's risks present; LA and radiography text inside the treatment consent only when chosen |
| 8 | General anaesthesia (C) | With GA planned, a separate linked GA consent is required and produced as its own PDF; without GA, none exists |
| 9 | Customisation | Add text, edit an allowed section, fail to edit a locked one, see the differences, reset; the master template is unchanged |
| 10 | No fingerprint (E) | No fingerprint or biometric widget, status, file, column, event or API anywhere; nothing in the PDF |
| 11 | Signature (F) | By finger and by Apple Pencil; smooth and readable; cleared and redrawn; mandatory; under the patient's name in the PDF; a previous signature can't be reused; the separate image is gone once the PDF is verified |
| 12 | Signing flow | No OTP and no patient account anywhere; the consent can't move on without the signature, the ticked box and «تأكيد الموافقة / Confirm Consent»; the confirmed revision is recorded; every step has a server time |
| 13 | PDF (G) | A4, correct Arabic and English, embedded fonts, patient data (masked mobile, age when present, no empty line or `{{…}}` for a missing optional value) and doctor data, the signature under the patient's name, no fingerprint, downloadable and printable, SHA-256 stored and verified |
| 14 | Repository and search | The signed consent found by name, national ID, mobile, file number, number, procedure, date and status; history, evidence and audit visible; the link to the GA consent works |
| 15 | Security (H) | Another doctor and an ungranted employee can't see or download the consent; an expired link fails; a signed consent can't be changed; audit entries exist |
| 16 | Administration | In the portal: edit a template into a new version, publish with reviewer names, retire a template, review a proposal |
| 17 | Operations | Backup includes consent data; restore test record shown |
| 18 | Documents | Guides, OpenAPI, deployment notes and the final report delivered |

### 17.2 After acceptance (included, no further payment)

Production release of the back end, portal and web app; store listings and submission of the Android and iOS apps under the client's accounts; follow-up on store review; loading the template corrections from the client's review (one round). Real patient data starts only after B1 and after the client publishes approved templates.

---

## Appendix A: Decision register

| ID | Decision | Recommendation | Owner | Needed by |
|---|---|---|---|---|
| DC-D1 | Shared Flutter code | A path package `packages/dl_core` used by both apps, instead of copying files or one app with two entry points | Abdelrahman | D1 |
| DC-D2 | PDF renderer | WeasyPrint in the docgen container; headless Chromium as the fallback if the bake-off shows defects | Abdelrahman | D1 |
| DC-D3 | PDF/A archival variant | Use it if the bake-off confirms valid output | Abdelrahman | D8 |
| DC-D4 | Patient-name search | Keyed hashes of name words and prefixes; no readable names in the database. Cost: no fuzzy matching beyond word prefixes. | Abdelrahman | D3 |
| DC-D5 | PostgreSQL row-level security | Add after the demo on the consent tables, once measured against the existing app; composite keys, scoped queries and policies from day 1 | Abdelrahman | After demo |
| DC-D6 | "Needs review" changes | Record and queue for the admin; don't block the patient's signing | Client | D5 |
| DC-D7 | Doctor's signature | Authenticated finalisation with name and licence number on the PDF; a drawn signature per template where the client's lawyer requires it | Client + lawyer | D6 |
| DC-D8 | Bundle ID and name | `sa.dentlegal.consent`; name from the client. Can't change after the first upload. | Client | D6 |
| DC-D9 | Retention of signed consents | No automatic deletion until the client's lawyer sets a period | Client + lawyer | Before real data |
| DC-D10 | Examination-sheet image | **Decided:** kept indefinitely with the patient and the consent (DC-D13). Was: delete after confirmation. | Owner | Decided 19 Dec 2026 |
| DC-D11 | Who creates clinics | Doctors themselves, plus the platform admin | Client | D2 |
| DC-D12 | Public verification page | Build only if time allows; authenticated verification is always there | Abdelrahman | D8 |
| DC-D13 | Revised brief (CR-1): two open points | **Decided by the owner:** (1) for a minor or a patient without a phone, the guardian's mobile is entered and marked `mobile_owner = guardian` (K13); (2) the examination-sheet image is kept indefinitely with the patient and the consent (K14). This resolves Q-C6 for the sheet; retention of signed consents (DC-D9) stays open. Same commercial terms, scope otherwise and 2 weeks. | Owner | Decided 19 Dec 2026 |
| DC-D14 | Who signs for a minor; whether an admin dentist prepares consents | **Decided by the owner:** (1) a minor's consent is signed by the guardian only, never the patient or a representative (`guardian_required`); a representative may still sign for an adult; (2) a dentist whose clinic role is admin also works there as a doctor (creates, presents and finalises their own consents, and can grant staff access to them). Same commercial terms, scope and 2 weeks. | Owner | Decided 19 Dec 2026 |

## Appendix B: Proposed template catalogue (to confirm with the client's dentist, B3)

**General forms (12):** General Dental Treatment · Comprehensive Dental Consent · Treatment Plan Acknowledgement · Refusal of Treatment · Risks and Complications Acknowledgement · Financial Treatment Plan Acknowledgement · Clinical Photography · Minor Patient Consent · Parent or Legal Representative Consent · Withdrawal of Consent · Additional Treatment Consent · General Anaesthesia (GA) Consent.

**Shared modules (not selectable):** local anaesthesia (general information) · radiography: intraoral films, panoramic, cephalometric, cone-beam CT, pregnancy and children.

| # | Specialty | Procedures |
|---|---|---|
| 1 | General Dentistry (8) | Examination and treatment planning · Scaling and polishing · Tooth-coloured filling · Amalgam filling · Temporary filling · Replacement of an old filling · Simple extraction · Fluoride application |
| 2 | Endodontics (7) | Root canal treatment · Root canal retreatment · Emergency pulp treatment · Apical surgery · Internal bleaching · Post and core · Apexification and regenerative treatment |
| 3 | Oral Surgery (9) | Surgical extraction · Impacted wisdom tooth removal · Multiple extractions · Biopsy · Cyst removal · Frenectomy · Pre-prosthetic bone surgery · Incision and drainage · Exposure of an impacted tooth |
| 4 | Dental Implants (8) | Implant placement · Immediate implant · Bone graft · Sinus lift · Guided bone regeneration · Implant crown or bridge · Implant overdenture · Implant removal and peri-implantitis treatment |
| 5 | Orthodontics (7) | Fixed braces · Clear aligners · Removable appliance · Functional appliance · Mini-screws · Extractions for orthodontic reasons · Retainers and retention |
| 6 | Periodontics (7) | Deep cleaning · Gingivectomy · Crown lengthening · Flap surgery · Gum graft · Periodontal regeneration · Supportive periodontal care |
| 7 | Prosthodontics (8) | Crown · Bridge · Inlay and onlay · Complete denture · Removable partial denture · Immediate denture · Denture reline and repair · Full-mouth rehabilitation |
| 8 | Cosmetic Dentistry (7) | In-office whitening · Home whitening · Porcelain veneers · Composite veneers and bonding · Smile makeover · Enamel recontouring · Cosmetic gum contouring |
| 9 | Pediatric Dentistry (9) | Examination and prevention · Fissure sealants · Fluoride varnish · Pulpotomy · Pulpectomy of a primary tooth · Stainless-steel crown · Primary tooth extraction · Space maintainer · Behaviour guidance and protective stabilisation |
| 10 | Pediatric Sedation (4) | Nitrous oxide sedation · Oral sedation · Intravenous sedation · Pre- and post-sedation instructions |
| 11 | Dental Radiology | Modules only (V3) |
| 12 | Oral Medicine (5) | Oral lesion assessment · Treatment of ulcers and mucosal disease · Dry mouth and burning mouth care · Care for medically complex patients · Intralesional injection |
| 13 | TMJ and Occlusion (5) | Occlusal splint · Occlusal adjustment · Conservative TMJ therapy · Joint injection and lavage · Botulinum toxin for the chewing muscles |
| 14 | Emergency Dentistry (6) | Emergency pain relief · Emergency extraction · Dental trauma care · Abscess drainage · Emergency pulp treatment · Post-extraction bleeding and dry socket |

Total: 12 general forms + 90 procedure templates + 6 modules = 108. Additions beyond the confirmed list are made by the client in the portal editor, or quoted.

## Appendix C: Brief traceability

| Brief § | Topic | Plan § | Note |
|---|---|---|---|
| 2 | Inspect the repository first | 2 | This document |
| 3 | Account and subscription | 2.1, 3.3, 3.4 | V1 |
| 4 | Image upload, OCR, five fields | 7, 4.2 | V5; K12–K14 |
| 5 | Patient records | 4.2, 7, 9.2 | Mobile and age; K13 |
| 6 | Template library, LA, X-ray, GA, patient placeholders | 6.1–6.2, 6.6, App. B | V3; K15 |
| 7 | Comprehensive consent | 6.3 | — |
| 8 | Customisation | 6.4 | Q-C8 |
| 9 | Branding | 4.2, 8.4, 9.2 | — |
| 10 | Fingerprint abolished | 1.2a, 1.4, 4.2, 6.5, 8.1, 17.1 #10 | K10; nothing captured or stored |
| 11 | Handwritten signature | 8.1, 8.3, 8.5 | K11; temporary image deleted after the PDF is verified; no stroke data stored |
| 12 | Patient signing screen | 8.2 | Explicit confirmation (K11); Q-C3 |
| 13–14 | Evidence repository, storage structure | 8.5, 4.2 | V4; sheet kept (K14) |
| 15 | PDF | 8.4 | DC-D2 |
| 15A | Timestamps, contact data, audit | 4.2, 8.6 | K16 |
| 16 | Integrity and audit | 4.4, 8.3, 8.6 | — |
| 17 | Digital signature | 8.7 | Interface only |
| 18 | Database | 4 | 4.3 mapping |
| 19 | API | 5, 2.4 | V4 |
| 20 | Interface and workflow | 9.2 | — |
| 21 | Statuses | 6.5, 4.4 | — |
| 22–23 | Security, hosting | 3.5, 11, 12 | V2, B1 |
| 24 | Administrator | 10 | Inside the existing portal |
| 25 | Search | 5, 9.2 | DC-D4 |
| 26 | Acceptance tests | 17.1 | — |
| 27 | Milestones | 13 | V6 |
| 28 | Delivery | 1.1 #12, 17 | — |
| 29 | Non-negotiable rules | Throughout | Rule 2 through V1; rules 20–24 through §6.2 |
