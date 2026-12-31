import 'package:flutter/widgets.dart';

/// Brand palette from the approved prototype (docs/prototype/assets/tokens.css), with a dark counterpart.
///
/// The colours are getters that follow the brightness the app is drawn in ([use], called by the app root before the
/// theme is built). The root re-keys the tree when the brightness changes, so every widget is rebuilt with the new
/// palette, including those that do not depend on the theme. Navy stays navy in both: it is the brand surface of the
/// hero cards, the login screen and the snack bar.
abstract final class AppColors {
  static bool _dark = false;

  static bool get isDark => _dark;

  static void use(Brightness brightness) => _dark = brightness == Brightness.dark;

  static Color _pick(int light, int dark) => Color(_dark ? dark : light);

  static const navy950 = Color(0xFF061F28);
  static const navy900 = Color(0xFF0A2E3B);
  static const navy800 = Color(0xFF0F3D4C);
  static const navy700 = Color(0xFF16505F);

  static Color get teal700 => _pick(0xFF0D6B5D, 0xFF5CC6B3);
  static Color get teal600 => _pick(0xFF12806F, 0xFF16927F);
  static Color get teal500 => _pick(0xFF16A08A, 0xFF2BB59E);
  static Color get teal300 => _pick(0xFF7FD1C2, 0xFF2D6E65);
  static Color get teal100 => _pick(0xFFD3EFE9, 0xFF1B4640);
  static Color get teal50 => _pick(0xFFEBF7F4, 0xFF13302C);
  static Color get gold600 => _pick(0xFFA07A3C, 0xFFD8B474);
  static Color get gold500 => _pick(0xFFB8924F, 0xFFC9A361);
  static Color get gold100 => _pick(0xFFF5ECDC, 0xFF352B1B);

  /// Dark brown text on [gold100] (the lawyer's approval stamp).
  static Color get goldInk => _pick(0xFF5D4419, 0xFFEAD3A8);
  static Color get goldInk2 => _pick(0xFF7A6232, 0xFFCDB68A);

  static Color get ink => _pick(0xFF10242C, 0xFFE4ECEE);
  static Color get ink2 => _pick(0xFF33474F, 0xFFC3D0D4);
  static Color get muted => _pick(0xFF5D7079, 0xFF97A9B0);
  static Color get faint => _pick(0xFF8A9AA1, 0xFF6C7E85);
  static Color get line => _pick(0xFFE2E9EB, 0xFF22353C);
  static Color get line2 => _pick(0xFFD3DDE0, 0xFF2F454D);
  static Color get bg => _pick(0xFFF3F6F7, 0xFF0B171C);
  static Color get bg2 => _pick(0xFFE9EFF1, 0xFF132329);
  static Color get surface => _pick(0xFFFFFFFF, 0xFF132228);

  static Color get green600 => _pick(0xFF15803D, 0xFF5CC98B);
  static Color get green50 => _pick(0xFFE9F7EE, 0xFF12301F);
  static Color get amber600 => _pick(0xFFB26B00, 0xFFF0B44C);
  static Color get amber50 => _pick(0xFFFFF4DC, 0xFF33280F);
  static Color get amberLine => _pick(0xFFF3D79B, 0xFF5A4518);

  /// Dark amber text on [amber50].
  static Color get amberInk => _pick(0xFF7A4A00, 0xFFF3CB82);
  static Color get red600 => _pick(0xFFC43C3C, 0xFFF07E7E);
  static Color get red50 => _pick(0xFFFDECEC, 0xFF3A1B1B);
  static Color get redLine => _pick(0xFFF5C9C9, 0xFF5C2A2A);
  static Color get blue600 => _pick(0xFF2459C9, 0xFF84A9F5);
  static Color get blue50 => _pick(0xFFEAF0FD, 0xFF16233E);
  static Color get blueLine => _pick(0xFFD6E2FB, 0xFF2A3C63);
  static Color get violet600 => _pick(0xFF6A45C2, 0xFFB79DF0);
  static Color get violet50 => _pick(0xFFF1ECFC, 0xFF241B3B);
  static Color get violetLine => _pick(0xFFD9CDF5, 0xFF3D3063);

  /// A draft paragraph with no supporting source: yellow marker and its underline.
  static Color get highlight => _pick(0xFFFFF6DC, 0xFF3A3013);
  static Color get highlightLine => _pick(0xFFD39B14, 0xFFC8930F);
}
