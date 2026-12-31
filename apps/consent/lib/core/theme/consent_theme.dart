import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// One brand colour direction: the primary and its tones, in light and in dark mode.
@immutable
class BrandPalette {
  const BrandPalette({
    required this.primary,
    required this.primaryDark,
    required this.soft,
    required this.softDark,
    required this.disabled,
    required this.disabledDark,
    required this.onPrimaryDark,
    this.onPrimary = Colors.white,
  });

  /// Buttons, links and selected states on the light surfaces, and the dark-mode tone on the dark ones.
  final Color primary;
  final Color primaryDark;

  /// Tonal containers (chips, selected segments, icon wells).
  final Color soft;
  final Color softDark;

  /// A disabled filled button.
  final Color disabled;
  final Color disabledDark;

  /// Text and icons on a primary fill.
  final Color onPrimary;
  final Color onPrimaryDark;

  /// The indigo of the app icon (assets/branding/README.md).
  static const indigo = BrandPalette(
    primary: Color(0xFF3B44B8),
    primaryDark: Color(0xFF9AA1F2),
    soft: Color(0xFFE9EAFB),
    softDark: Color(0xFF1E2250),
    disabled: Color(0xFFA9AEE6),
    disabledDark: Color(0xFF3A3F72),
    onPrimaryDark: Color(0xFF0E1240),
  );

  // The other directions offered to the clinic (tool/palette_screens renders the app in each). Every one keeps text
  // on a primary button and primary text on the surfaces and tonal containers at a contrast of 4.5:1 or more.

  /// Petrol teal: a deep blue-green.
  static const petrol = BrandPalette(
    primary: Color(0xFF0B6477),
    primaryDark: Color(0xFF6CCBDD),
    soft: Color(0xFFE1F1F4),
    softDark: Color(0xFF123A44),
    disabled: Color(0xFF9DC6CF),
    disabledDark: Color(0xFF28505A),
    onPrimaryDark: Color(0xFF042A33),
  );

  /// Emerald green.
  static const emerald = BrandPalette(
    primary: Color(0xFF0B7350),
    primaryDark: Color(0xFF63D3A6),
    soft: Color(0xFFE2F4EC),
    softDark: Color(0xFF113A2C),
    disabled: Color(0xFF9CCDB8),
    disabledDark: Color(0xFF285244),
    onPrimaryDark: Color(0xFF032B1D),
  );

  /// Warm plum.
  static const plum = BrandPalette(
    primary: Color(0xFF7B3A78),
    primaryDark: Color(0xFFDDA6DA),
    soft: Color(0xFFF5E8F4),
    softDark: Color(0xFF3A1F39),
    disabled: Color(0xFFCDA8CB),
    disabledDark: Color(0xFF553A54),
    onPrimaryDark: Color(0xFF341332),
  );

  /// Navy on sand in light mode; sand on navy-black in dark mode.
  static const navySand = BrandPalette(
    primary: Color(0xFF1F3A60),
    primaryDark: Color(0xFFE0C48F),
    soft: Color(0xFFF3EADB),
    softDark: Color(0xFF3A3222),
    disabled: Color(0xFFA9B4C4),
    disabledDark: Color(0xFF5A5038),
    onPrimaryDark: Color(0xFF2A1F0A),
  );

  static const all = {'indigo': indigo, 'petrol': petrol, 'emerald': emerald, 'plum': plum, 'navySand': navySand};
}

/// The app's brand colours, from [palette] in the current mode ([AppColors.isDark]).
abstract final class BrandColors {
  /// The palette the app is drawn in. Rebranding is this one line; set it before the theme is built.
  static BrandPalette palette = BrandPalette.indigo;

  static Color get primary => AppColors.isDark ? palette.primaryDark : palette.primary;
  static Color get onPrimary => AppColors.isDark ? palette.onPrimaryDark : palette.onPrimary;
  static Color get soft => AppColors.isDark ? palette.softDark : palette.soft;
  static Color get disabled => AppColors.isDark ? palette.disabledDark : palette.disabled;
}

/// dl_core's theme (fonts, surfaces, shapes; [AppColors.use] is called first) in the consent app's brand [BrandColors.palette].
ThemeData buildConsentTheme(Brightness brightness) {
  final base = buildAppTheme(brightness);
  final primary = BrandColors.primary;
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(
      primary: primary,
      onPrimary: BrandColors.onPrimary,
      primaryContainer: BrandColors.soft,
      // Selected segments (settings) and other tonal surfaces.
      secondaryContainer: BrandColors.soft,
      onSecondaryContainer: primary,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style?.copyWith(
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.disabled) ? BrandColors.disabled : primary),
        foregroundColor: WidgetStatePropertyAll(BrandColors.onPrimary),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: base.textButtonTheme.style?.copyWith(foregroundColor: WidgetStatePropertyAll(primary))),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primary, width: 1.6),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: primary),
  );
}
