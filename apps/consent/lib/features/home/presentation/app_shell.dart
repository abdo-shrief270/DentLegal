import 'package:dl_core/theme/app_colors.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/adaptive_layout.dart';
import '../../../l10n/app_localizations.dart';
import 'sections.dart';

/// The frame of the signed-in screens (plan §9.3, C9.3). On a phone the screens are shown as they are and the
/// dashboard leads to each section. From [AppLayout.wide] a navigation rail stays on the start side: the dashboard,
/// records, patients, templates and settings, with «إقرار جديد» on top.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  /// The current path, for the rail's selection.
  final String location;
  final Widget child;

  /// The rail's destinations, in order.
  static const destinations = <HomeSection?>[null, HomeSection.records, HomeSection.patients, HomeSection.templates, HomeSection.settings];

  /// The destination [path] is under, or -1 (the dashboard is index 0; the wizard and other pushed screens select
  /// nothing).
  static int indexFor(String path) {
    if (path == '/home' || path == '/home/') return 0;
    for (final (i, s) in destinations.indexed) {
      if (s == null) continue;
      if (path == s.location || path.startsWith('${s.location}/')) return i;
    }
    return -1;
  }

  @override
  Widget build(BuildContext context) {
    if (!AppLayout.isWide(context)) return child;
    final l10n = AppLocalizations.of(context);
    final index = indexFor(location);
    return Material(
      color: AppColors.bg,
      child: Row(
        children: [
          SafeArea(
            right: Directionality.of(context) == TextDirection.rtl,
            left: Directionality.of(context) == TextDirection.ltr,
            child: NavigationRail(
              key: const Key('app-rail'),
              backgroundColor: AppColors.surface,
              selectedIndex: index < 0 ? null : index,
              labelType: NavigationRailLabelType.all,
              groupAlignment: -0.85,
              indicatorColor: BrandColors.soft,
              selectedIconTheme: IconThemeData(color: BrandColors.primary),
              selectedLabelTextStyle: TextStyle(color: BrandColors.primary, fontWeight: FontWeight.w700, fontSize: 12.5),
              unselectedLabelTextStyle: TextStyle(color: AppColors.muted, fontSize: 12.5),
              leading: Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 12),
                child: FloatingActionButton(
                  key: const Key('app-rail-new'),
                  heroTag: null,
                  elevation: 0,
                  tooltip: l10n.sectionNewConsent,
                  backgroundColor: BrandColors.primary,
                  foregroundColor: BrandColors.onPrimary,
                  onPressed: () => context.push(HomeSection.newConsent.location),
                  child: const Icon(LucideIcons.filePlus2),
                ),
              ),
              onDestinationSelected: (i) => context.go(destinations[i]?.location ?? '/home'),
              destinations: [
                for (final s in destinations)
                  NavigationRailDestination(
                    icon: Icon(s?.icon ?? LucideIcons.house, key: Key('app-rail-${s?.path ?? 'home'}')),
                    label: Text(s == null ? l10n.searchNavHome : s.title(l10n)),
                  ),
              ],
            ),
          ),
          VerticalDivider(width: 1, thickness: 1, color: AppColors.line),
          Expanded(child: child),
        ],
      ),
    );
  }
}
