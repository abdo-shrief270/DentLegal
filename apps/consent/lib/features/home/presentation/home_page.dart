import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/demo_badge.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../clinics/presentation/clinic_picker.dart';
import 'sections.dart';

/// The dashboard: a greeting and one card per section.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(authControllerProvider);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/branding/splash_logo.png', width: 34, height: 34, excludeFromSemantics: true),
            const SizedBox(width: 8),
            Flexible(child: Text(l10n.appName, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          const DemoBadge(),
          IconButton(tooltip: l10n.sectionSettings, icon: const Icon(LucideIcons.settings), onPressed: () => context.push(HomeSection.settings.location)),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: ListView(
          // On a wide screen the cards keep a readable width in the middle (C9.3).
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding(MediaQuery.sizeOf(context).width), vertical: 8).copyWith(bottom: 24),
          children: [
            Text(l10n.homeGreeting(session?.displayName ?? ''), style: text.headlineSmall),
            const SizedBox(height: 4),
            Text(l10n.homeSubtitle, style: TextStyle(color: AppColors.muted)),
            const SizedBox(height: 14),
            // The clinic (and, for an employee, the doctor) the app works in; tap to switch.
            const ClinicSwitcher(),
            const SizedBox(height: 14),
            _SectionCard(section: HomeSection.newConsent, primary: true),
            const SizedBox(height: 12),
            for (final section in HomeSection.values.skip(1)) ...[_SectionCard(section: section), const SizedBox(height: 10)],
          ],
        ),
      ),
    );
  }
}

/// 18 on a phone; on a wider screen, enough to keep the content about 760 wide.
double horizontalPadding(double width) => width <= 796 ? 18 : (width - 760) / 2;

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section, this.primary = false});

  final HomeSection section;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final fg = primary ? BrandColors.onPrimary : AppColors.ink;
    return Semantics(
      button: true,
      child: AppCard(
        key: Key('section-${section.path}'),
        color: primary ? BrandColors.primary : null,
        borderColor: primary ? BrandColors.primary : null,
        padding: EdgeInsets.all(primary ? 18 : 14),
        onTap: () => context.push(section.location),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: primary ? Colors.white.withValues(alpha: 0.16) : BrandColors.soft, borderRadius: BorderRadius.circular(14)),
              child: Icon(section.icon, color: primary ? fg : BrandColors.primary, size: 23),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.title(l10n),
                    style: TextStyle(fontSize: primary ? 17 : 15.5, fontWeight: FontWeight.w700, color: fg),
                  ),
                  const SizedBox(height: 2),
                  Text(section.hint(l10n), style: TextStyle(fontSize: 12.5, color: primary ? fg.withValues(alpha: 0.85) : AppColors.muted)),
                ],
              ),
            ),
            Icon(Directionality.of(context) == TextDirection.rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, color: primary ? fg : AppColors.faint),
          ],
        ),
      ),
    );
  }
}
