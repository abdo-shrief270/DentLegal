# App Store listing (`sa.dentlegal.consent`)

Draft text for Dental Consent's own App Store app, laid out like [`apps/mobile/store/app-store`](../../../mobile/store/app-store/README.md)
so the same release workflow can send it with a submission (`submit: app_store_review`). The app name and texts wait
for the client's confirmation (plan Q-C2).

- **Description:** shared with Google Play, [`../google-play/full-description-ar.txt`](../google-play/full-description-ar.txt) (≤ 4000).
- **Keywords (≤ 100 characters), promotional text (≤ 170), support and marketing URLs:** [`ar-SA.json`](ar-SA.json).
- **Name, subtitle, category, privacy policy URL, age rating, screenshots:** [`../listing.json`](../listing.json), sent by **Store listing** (below).
- **What's new:** the workflow's `whats_new` input. Leave it empty for the app's first App Store version (Apple
  doesn't accept it there).

**Screenshots** (the app's own screens on fake data, synthetic patients only; made with the Play set by
`node tools/store-screens.cjs consent`): 6.9" iPhone `iphone-69-1-preview.png` … `iphone-69-6-records.png`
(1320×2868) and 13" iPad `ipad-13-1-preview.png` … `ipad-13-6-records.png` (2064×2752, the tablet layouts), in this
order: preview, procedures, exam-sheet, customise, signing, records.

## Listing from GitHub Actions

Actions → **Store listing** → app `consent`, store `app_store` (or `both`), `dry_run` on first. It sets the content
rights declaration, name and subtitle, privacy policy URL, primary category, age rating answers, the version's
Arabic text, App Review information (from the `STORE_REVIEW_*` secrets) and the 6.9" iPhone (`APP_IPHONE_67`) and
13" iPad (`APP_IPAD_PRO_3GEN_129`) screenshots; sets with no files yet are skipped with a warning. Details:
[`apps/mobile/store/app-store/README.md`](../../../mobile/store/app-store/README.md).

The primary category is `BUSINESS` by default; if the client chooses Medical, change `app_store.primary_category` in
`listing.json` to `MEDICAL` (and the category in Play Console).

## Set once in App Store Connect

What the API can't do: register the bundle ID `sa.dentlegal.consent` and create the app record for it (same team as
DentLegal), and the **App Privacy** answers (same data as Play's Data safety, in `../google-play/README.md`). Also by
hand once: **Pricing and Availability**. The privacy policy at `https://dent-legal.com/privacy` needs the Dental
Consent additions the client's lawyer approves before the first submission.

**Secrets:** the same as DentLegal's: `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`,
`APP_STORE_CONNECT_KEY_P8`, and the optional `STORE_REVIEW_*` ones (a synthetic test doctor account for the reviewers).
