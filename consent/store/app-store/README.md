# App Store listing (`sa.dentlegal.consent`)

Draft text for Dental Consent's own App Store app, laid out like [`mobile/store/app-store`](../../../mobile/store/app-store/README.md)
so the same release workflow can send it with a submission (`submit: app_store_review`). The app name and texts wait
for the client's confirmation (plan Q-C2).

- **Description:** shared with Google Play, [`../google-play/full-description-ar.txt`](../google-play/full-description-ar.txt) (≤ 4000).
- **Keywords (≤ 100 characters), promotional text (≤ 170), support and marketing URLs:** [`ar-SA.json`](ar-SA.json).
- **What's new:** the workflow's `whats_new` input. Leave it empty for the app's first App Store version (Apple
  doesn't accept it there).

**No screenshots yet.** They are made from the finished app's screens with synthetic patients only (6.9" iPhone,
1320×2868, `iphone-69-*.png`, plus 13" iPad since the app is used on iPads), once the features exist.

## Set once in App Store Connect (Apple's API can't)

Create the app record for `sa.dentlegal.consent` (same team as DentLegal). Before the first submission: the
**screenshots**, **App Privacy** answers (same data as Play's Data safety, in `../google-play/README.md`), **age
rating**, **category** (Medical or Business, to decide with the client), the **privacy policy URL**
`https://dent-legal.com/privacy` (with the Dental Consent additions the client's lawyer approves), and **App Review
information** with a synthetic test doctor account.
