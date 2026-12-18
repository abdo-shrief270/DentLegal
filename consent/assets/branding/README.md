# App icon and launch screen

The Dental Consent mark: a clipboard with a tooth and a signature line, and a mint check badge on its corner, on an
indigo gradient (`#5562E0` → `#2F3596`). It is deliberately unlike the DentLegal mark (tooth and scales on teal), while
the mint badge (`#5FE3C8`) keeps a family link to DentLegal's teal. The mark is drawn on a 24-unit grid like DentLegal's,
and a gap is cut around the badge and the check is cut out of it, so it still reads as a single-colour silhouette
(Android themed icons) and at 48 px.

| Colour | Use |
| --- | --- |
| `#5562E0` → `#2F3596` | Icon background gradient |
| `#3B44B8` | Brand seed for the app theme (`brandSeed` in `lib/main.dart`), Android 12 splash icon background |
| `#141B4D` | Launch screen and web loading screen, web theme colour |
| `#5FE3C8` | Check badge |

Edit the `.svg` files, then render them to the `.png` next to them at the same size (any SVG renderer, e.g. headless
Chromium; `icon.png` and `icon_background.png` must have no alpha channel, App Store Connect rejects icons with
transparency) and regenerate the platform files from `consent/`:

    dart run flutter_launcher_icons      # iOS AppIcon, Android launcher + adaptive + themed icon, web icons/favicon
    dart run flutter_native_splash:create  # iOS launch screen, Android (incl. 12+) splash

| File | Size | Used for |
| --- | --- | --- |
| `icon.png` | 1024 | iOS, legacy Android and web icon (full bleed; the OS rounds the corners) |
| `icon_background.png` | 1024 | Android adaptive icon background |
| `icon_adaptive.png` | 1024 | Android adaptive foreground and themed (monochrome) icon, all white; drawn larger because Android insets this layer by 16% |
| `icon_foreground.png` | 1024 | Android 12+ splash icon; logo inside the safe circle |
| `splash_logo.png` | 768 | Launch screen logo (drawn at 192 pt), on `#141B4D`; also the logo on the app's placeholder home |
