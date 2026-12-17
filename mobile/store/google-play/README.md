# Google Play listing (`sa.dentlegal.dentlegal`)

What was entered in Play Console, so the next update starts from the same text. Images use the app's demo screens
(synthetic data only, from `web/site/public/screens`). Change the listing here first, then paste it into Play Console.

## Store listing (Arabic, default language)

- **App name:** DentLegal
- **Short description (≤ 80):** استشارات نظامية وتحليل للشكاوى وردود يعتمدها محامٍ لأطباء الأسنان بالسعودية
- **Full description (≤ 4000):** [`full-description-ar.txt`](full-description-ar.txt)
- **App icon:** `dentlegal-icon-512.png` (512×512, from `mobile/assets/branding/icon.png`)
- **Feature graphic:** `feature-graphic-1024x500.png`
- **Phone screenshots:** `screenshot-1-home.png` … `screenshot-6-documents.png` (1080×1920, in this order)
- **AI asset declaration:** the two descriptions are labelled AI-assisted; the images are not (real app screens laid out by a script).

## Store settings

- **Category:** Business. **Tags:** Business, Books & reference, Productivity.
- **Contact:** the support email (the deploy variable `CONTACT_EMAIL`), website `https://dent-legal.com`.
- **External marketing:** on.

## App content

- **Privacy policy:** `https://dent-legal.com/privacy`
- **Ads:** none. **Government app:** no. **Financial features:** none (credits are a usage allowance, nothing is sold in the app).
- **Health features:** Other: «Legal guidance for licensed dentists in Saudi Arabia: answers on health-practice laws with
  cited articles and lawyer-reviewed responses to complaints. No diagnosis, treatment or clinical decision support.»
- **Target audience:** 18 and over.
- **App access:** sign-in required; give the reviewers a synthetic test dentist account (activation code from «الأطباء» → دعوة).

### Data safety

- Collects data: yes. Encrypted in transit: yes. Shared with third parties: no (Claude, hosting and crash reporting are
  service providers). Not processed ephemerally.
- **Account creation:** username, password and other authentication (activation code from the admin).
- **Delete account URL:** `https://dent-legal.com/support#delete-title` (in-app: «حسابي» → «حذف الحساب»; deleted within 30 days).
- **Partial deletion without deleting the account:** no.

| Data type | Required | Purposes |
|---|---|---|
| Name | yes | App functionality, Account management |
| Email address | optional | App functionality, Account management |
| Phone number | yes | App functionality, Account management, Fraud prevention and security |
| Other info (licence number, facility) | optional | App functionality, Account management |
| Health info (case details) | yes | App functionality |
| Other in-app messages (consultations) | yes | App functionality |
| Photos (photographed documents) | optional | App functionality |
| Files and docs | optional | App functionality |
| Other user-generated content (ratings, notes) | yes | App functionality |
| Crash logs, Diagnostics: only while `ERROR_TRACKING_DSN` is set | yes | Analytics |

Update this table, and the Data safety form, whenever the app starts collecting something new.

## Releases

A personal developer account needs a closed test with at least 12 opted-in testers for 14 days before production.
Builds come from Actions → **Mobile release** (from a `v*` tag); the version code is the run number + 2, so every
upload is higher than the last. Upload the `.aab` to a testing track, or promote the internal release.
