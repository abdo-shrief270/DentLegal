# App icon and launch screen

The DentLegal mark (tooth + scales, the same drawing as `lib/core/widgets/brand_mark.dart` and the site favicon) on
the brand teal. Edit the `.svg` files, then render them to the `.png` next to them at the same size (any SVG renderer;
`icon.png` and `icon_background.png` must have no alpha channel, App Store Connect rejects icons with transparency) and
regenerate the platform files from `mobile/`:

    dart run flutter_launcher_icons      # iOS AppIcon, Android launcher + adaptive + themed icon, web icons/favicon
    dart run flutter_native_splash:create  # iOS launch screen, Android (incl. 12+) splash

| File | Size | Used for |
| --- | --- | --- |
| `icon.png` | 1024 | iOS, legacy Android and web icon (full bleed; the OS rounds the corners) |
| `icon_background.png` | 1024 | Android adaptive icon background |
| `icon_adaptive.png` | 1024 | Android adaptive foreground and themed (monochrome) icon; drawn larger because Android insets this layer by 16% |
| `icon_foreground.png` | 1024 | Android 12+ splash icon; logo inside the safe circle |
| `splash_logo.png` | 768 | Launch screen logo (drawn at 192 pt), on navy `#0A2E3B` |
