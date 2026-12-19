# Store listing tools

Push an app's store listing from the repo to Google Play and App Store Connect. Run from GitHub Actions →
**Store listing** (`.github/workflows/store-listing.yml`); CI (**Store tools**) lints, tests and dry-runs them.

```sh
pip install -r tools/store/requirements.txt
python tools/store/play_listing.py --app mobile --dry-run          # Google Play
python tools/store/asc_listing.py  --app consent --dry-run --only images   # App Store Connect
```

Flags: `--app mobile|consent`, `--only all|texts|images`, `--dry-run` (prints every call, needs no credentials,
sends nothing), `--strict` (fail when an image group has no files instead of skipping it); Play:
`--changes-not-sent-for-review`; App Store: `--whats-new TEXT`.

## `<app>/store/listing.json`

Paths are relative to `<app>/store/`. Texts the release workflows also use are not repeated: the full description
is `google-play/full-description-ar.txt` (both stores), and keywords, promotional text and support/marketing URLs
are `app-store/ar-SA.json`.

| Key | Meaning |
|---|---|
| `google_play.package`, `language` (`ar`) | app and listing language |
| `google_play.title` (≤ 30), `short_description` (≤ 80), `full_description_file` (≤ 4000) | listing texts |
| `google_play.contact_website` | website; the support email comes from `CONTACT_EMAIL` |
| `google_play.images` | `icon`, `featureGraphic`, `phoneScreenshots`, `sevenInchScreenshots`, `tenInchScreenshots` → glob patterns |
| `google_play.images_ai_generated` | declared with each image upload (false: real app screens) |
| `app_store.bundle_id`, `locale` (`ar-SA`) | app and localization |
| `app_store.name`, `subtitle` (≤ 30 each), `privacy_policy_url` | app information (locale) |
| `app_store.primary_category` | App Store category id, e.g. `BUSINESS`, `MEDICAL` |
| `app_store.content_rights_declaration` | `DOES_NOT_USE_THIRD_PARTY_CONTENT` or `USES_THIRD_PARTY_CONTENT` |
| `app_store.description_file`, `version_localization_file` | the shared text files above (keywords ≤ 100, promotional text ≤ 170) |
| `app_store.age_rating` | every `AgeRatingDeclaration` answer (Apple's 2025 questionnaire): levels `NONE` … `FREQUENT_OR_INTENSE`, booleans, `ageRatingOverrideV2` |
| `app_store.screenshots` | `APP_IPHONE_67` (6.9": 1320×2868, 1290×2796, 1260×2736) and `APP_IPAD_PRO_3GEN_129` (13": 2064×2752, 2048×2732) → glob patterns |

Image patterns match in natural file-name order (`screenshot-2` before `screenshot-10`); each group with files
replaces the store's group as a whole, and a group with no files is left untouched (a warning). Sizes are checked
before anything is sent: Play icon 512×512, feature graphic 1024×500, screenshots 320–3840 px with the long side at
most twice the short; App Store sizes as above (portrait or landscape).

## Calls

**Google Play** (androidpublisher v3): `edits.insert` → `edits.listings.update` → per image type
`edits.images.deleteall`, then `edits.images.upload` per file → `edits.details.patch` → `edits.commit`
(`edits.delete` on failure). Auth: the service-account key signs a JWT exchanged for an OAuth token.

**App Store Connect**: `GET /v1/apps?filter[bundleId]` → `PATCH /v1/apps/{id}` (content rights) →
`GET /v1/apps/{id}/appInfos` (the one in `PREPARE_FOR_SUBMISSION` or another editable state) → `PATCH /v1/appInfos/{id}`
(primary category) → app info localization `PATCH`/`POST` → `GET …/ageRatingDeclaration`, `PATCH
/v1/ageRatingDeclarations/{id}` → editable `appStoreVersions` (or `POST` one for pubspec's version) → version
localization `PATCH`/`POST` → `appStoreReviewDetail` `PATCH`/`POST` → per display type: screenshot set (get or `POST`),
`DELETE` its screenshots, then per file `POST /v1/appScreenshots` → the upload operations' `PUT`s → `PATCH` uploaded +
MD5 → poll `assetDeliveryState` → `PATCH …/relationships/appScreenshots` (order). Auth: an ES256 JWT from the API key.

Only field names are printed, never values; registered secrets are also masked in any output.
