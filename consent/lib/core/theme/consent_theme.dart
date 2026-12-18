import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// The brand indigo of the app icon (assets/branding/README.md), with a lighter tone for dark mode.
abstract final class BrandColors {
  static const indigo = Color(0xFF3B44B8);
  static const indigoLight = Color(0xFF9AA1F2);

  static Color get primary => AppColors.isDark ? indigoLight : indigo;
  static Color get onPrimary => AppColors.isDark ? const Color(0xFF0E1240) : Colors.white;
  static Color get soft => AppColors.isDark ? const Color(0xFF1E2250) : const Color(0xFFE9EAFB);
  static Color get disabled => AppColors.isDark ? const Color(0xFF3A3F72) : const Color(0xFFA9AEE6);
}

/// dl_core's theme (fonts, surfaces, shapes; [AppColors.use] is called first) in the consent app's indigo.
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
