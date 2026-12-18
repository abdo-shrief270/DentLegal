import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';

/// The app's shell until it is wired to the shared `dl_core` package (API client, session, theme, security).
void main() => runApp(const DentalConsentApp());

/// Brand indigo from the app icon (assets/branding/README.md).
const brandSeed = Color(0xFF3B44B8);

class DentalConsentApp extends StatefulWidget {
  const DentalConsentApp({super.key, this.initialLocale = const Locale('ar')});

  /// Arabic by default; the layout direction follows the locale (right to left for Arabic).
  final Locale initialLocale;

  @override
  State<DentalConsentApp> createState() => _DentalConsentAppState();
}

class _DentalConsentAppState extends State<DentalConsentApp> {
  late Locale _locale = widget.initialLocale;

  void _toggleLocale() => setState(() => _locale = Locale(_locale.languageCode == 'ar' ? 'en' : 'ar'));

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appName,
    debugShowCheckedModeBanner: false,
    locale: _locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: brandSeed),
      fontFamily: 'Tajawal',
    ),
    darkTheme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: brandSeed, brightness: Brightness.dark),
      fontFamily: 'Tajawal',
    ),
    home: HomePlaceholder(onToggleLocale: _toggleLocale),
  );
}

/// Placeholder home: the logo, the app's name and a note that the features are coming.
class HomePlaceholder extends StatelessWidget {
  const HomePlaceholder({super.key, required this.onToggleLocale});

  final VoidCallback onToggleLocale;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        actions: [TextButton(onPressed: onToggleLocale, child: Text(l10n.languageSwitch))],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset('assets/branding/splash_logo.png', width: 176, height: 176, semanticLabel: l10n.appName),
              Text(l10n.appName, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(l10n.appTagline, textAlign: TextAlign.center, style: text.titleMedium),
              const SizedBox(height: 24),
              Text(l10n.homeComingSoon, textAlign: TextAlign.center, style: text.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }
}
