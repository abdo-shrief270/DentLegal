# App Store listing (`sa.dentlegal.consent`)

Draft text for Dental Consent's own App Store app, laid out like [`mobile/store/app-store`](../../../mobile/store/app-store/README.md)
so the same release workflow can send it with a submission (`submit: app_store_review`). The app name and texts wait
for the client's confirmation (plan Q-C2).

- **Description:** shared with Google Play, [`../google-play/full-description-ar.txt`](../google-play/full-description-ar.txt) (≤ 4000).
- **Keywords (≤ 100 characters), promotional text (≤ 170), support and marketing URLs:** [`ar-SA.json`](ar-SA.json).
- **What's new:** the workflow's `whats_new` input. Leave it empty for the app's first App Store version (Apple
  doesn't accept it there).

**Screenshots** (the app's own screens on fake data, synthetic patients only; made with the Play set by
`node tools/store-screens.cjs consent`): 6.9" iPhone `iphone-69-1-preview.png` … `iphone-69-6-records.png`
(1320×2868) and 13" iPad `ipad-13-1-preview.png` … `ipad-13-6-records.png` (2064×2752, the tablet layouts), in this
order: preview, procedures, exam-sheet, customise, signing, records.

## Set once in App Store Connect (Apple's API can't)

Create the app record for `sa.dentlegal.consent` (same team as DentLegal). Before the first submission: the
**screenshots**, **App Privacy** answers (same data as Play's Data safety, in `../google-play/README.md`), **age
rating**, **category** (Medical or Business, to decide with the client), the **privacy policy URL**
`https://dent-legal.com/privacy` (with the Dental Consent additions the client's lawyer approves), and **App Review
information** with a synthetic test doctor account.
