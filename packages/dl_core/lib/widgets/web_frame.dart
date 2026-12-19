import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

/// In a wide browser window the app keeps a phone-like column in the middle instead of stretching across the screen.
/// Phones and narrow windows (and the store apps) get the child unchanged. An app with its own tablet and desktop
/// layouts passes [fullWindowFrom]: from that window width it gets the whole window again (the column is kept only
/// between a phone's width and that one).
class WebFrame extends StatelessWidget {
  const WebFrame({required this.child, this.fullWindowFrom, super.key});

  final Widget child;

  /// The window width from which the app lays itself out across the whole window; null (the default) keeps the
  /// column at any width.
  final double? fullWindowFrom;

  static const double maxWidth = 480;

  /// SCREENSHOTS=true (store and site captures) gives the whole window to the app, so a tablet-sized window shows the
  /// tablet layouts.
  static const _fullWindow = bool.fromEnvironment('SCREENSHOTS');

  /// Whether a browser window [width] wide gets the column: wider than a phone, and below [fullWindowFrom] if given.
  static bool framed(double width, {double? fullWindowFrom}) => width > maxWidth + 120 && (fullWindowFrom == null || width < fullWindowFrom);

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb || _fullWindow) return child;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!framed(constraints.maxWidth, fullWindowFrom: fullWindowFrom)) return child;
        final media = MediaQuery.of(context);
        final size = Size(maxWidth, constraints.maxHeight);
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF061F28), Color(0xFF0A2E3B), Color(0xFF0D4A4A)], begin: Alignment.topRight, end: Alignment.bottomLeft),
          ),
          child: Center(
            child: Container(
              width: maxWidth,
              height: constraints.maxHeight,
              decoration: const BoxDecoration(boxShadow: [BoxShadow(color: Color(0x66000000), blurRadius: 40)]),
              child: ClipRect(
                // Dialogs, sheets and layouts see the column's size, not the window's.
                child: MediaQuery(
                  data: media.copyWith(size: size),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
