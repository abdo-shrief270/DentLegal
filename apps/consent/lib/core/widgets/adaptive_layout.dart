import 'package:dl_core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Tablet and desktop layouts (plan §9.3, C9.3): from [wide] window widths the app shows a navigation rail and puts
/// lists and their detail side by side; below it, one column as on a phone.
abstract final class AppLayout {
  /// The window width from which the rail and the two-pane lists are used (the browser's phone-width frame stops
  /// there too, see `WebFrame.fullWindowFrom`).
  static const double wide = 900;

  /// The list's width in a two-pane layout.
  static const double listWidth = 400;

  static bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= wide;
}

/// A list and the selected item's page side by side: the list at [AppLayout.listWidth] on the start side, the
/// [detail] in the rest, or [placeholder] when nothing is selected.
class TwoPane extends StatelessWidget {
  const TwoPane({super.key, required this.list, required this.detail, required this.placeholder});

  final Widget list;
  final Widget? detail;
  final Widget placeholder;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(width: AppLayout.listWidth, child: list),
      VerticalDivider(width: 1, thickness: 1, color: AppColors.line),
      Expanded(child: detail ?? placeholder),
    ],
  );
}

/// The detail side of a [TwoPane]: [child] (a page with its own app bar) in a navigator of its own, so its app bar
/// shows no back button (there is nothing to go back to in the pane). [pageKey] identifies the item shown; a new one
/// replaces the page without a transition. Pages the detail opens go through the app's router as usual.
class DetailPane extends StatelessWidget {
  const DetailPane({super.key, required this.pageKey, required this.child});

  final String pageKey;
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroControllerScope.none(
    child: Navigator(
      pages: [_PanePage(key: ValueKey(pageKey), child: child)],
      onDidRemovePage: (_) {},
    ),
  );
}

class _PanePage extends Page<void> {
  const _PanePage({required super.key, required this.child});

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) =>
      PageRouteBuilder<void>(settings: this, transitionDuration: Duration.zero, reverseTransitionDuration: Duration.zero, pageBuilder: (_, _, _) => child);
}

/// What the detail side shows before anything is chosen.
class PanePlaceholder extends StatelessWidget {
  const PanePlaceholder({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.bg,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: AppColors.faint),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 15),
            ),
          ],
        ),
      ),
    ),
  );
}
