import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../core/l10n/access_errors.dart';
import '../../../core/widgets/state_message.dart';
import '../domain/library_models.dart';
import 'library_providers.dart';
import 'library_routes.dart';

String _lang(BuildContext context) => Localizations.localeOf(context).languageCode;

/// Loading, error with retry, or the data.
class _Async<T> extends StatelessWidget {
  const _Async({required this.value, required this.onRetry, required this.builder});

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) => switch (value) {
    AsyncValue(value: final T data, isLoading: false, hasValue: true) => builder(data),
    AsyncValue(error: final error?, isLoading: false) => StateMessage(
      key: const Key('library-error'),
      icon: LucideIcons.triangleAlert,
      color: AppColors.amber600,
      title: accessErrorMessage(AppLocalizations.of(context), error) ?? AppLocalizations.of(context).libraryLoadError,
      action: OutlinedButton(onPressed: onRetry, child: Text(AppLocalizations.of(context).retry)),
    ),
    _ => const Center(child: CircularProgressIndicator()),
  };
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.icon, required this.title, this.subtitle, this.badges = const [], this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> badges;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final enabled = onTap != null;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: enabled ? BrandColors.soft : AppColors.bg2, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: enabled ? BrandColors.primary : AppColors.faint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: enabled ? AppColors.ink : AppColors.muted),
                ),
                if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: TextStyle(color: AppColors.muted, fontSize: 12.5))],
                if (badges.isNotEmpty) ...[const SizedBox(height: 6), Wrap(spacing: 6, runSpacing: 4, children: badges)],
              ],
            ),
          ),
          if (enabled) Icon(rtl ? LucideIcons.chevronLeft : LucideIcons.chevronRight, color: AppColors.faint),
        ],
      ),
    );
  }
}

List<Widget> _templateBadges(AppLocalizations l10n, TemplateSummary t) => [
  if (t.currentVersionNo != null) ToneBadge(l10n.libraryVersion(t.currentVersionNo!), tone: Tone.blue, icon: LucideIcons.gitCommitVertical),
  if (t.isDraft) ToneBadge(l10n.libraryDraft, tone: Tone.amber, icon: LucideIcons.flaskConical),
  if (t.isGa) ToneBadge(l10n.libraryKindGa, tone: Tone.red, icon: LucideIcons.bedDouble),
];

/// The library's first screen: the general forms, then the specialties.
class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = _lang(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.sectionTemplates)),
      body: SafeArea(
        child: _Async(
          value: ref.watch(specialtiesProvider),
          onRetry: () => ref.invalidate(specialtiesProvider),
          builder: (specialties) => ListView(
            key: const Key('library-specialties'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(l10n.libraryIntro, style: TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              _Row(
                key: const Key('library-general'),
                icon: LucideIcons.files,
                title: l10n.libraryGeneralForms,
                subtitle: l10n.libraryGeneralFormsHint,
                onTap: () => context.push(LibraryRoutes.general),
              ),
              SectionTitle(l10n.librarySpecialties, icon: LucideIcons.stethoscope),
              for (final s in specialties) ...[
                _Row(
                  key: Key('library-specialty-${s.id}'),
                  icon: LucideIcons.folder,
                  title: s.name(lang),
                  subtitle: s.name(lang == 'ar' ? 'en' : 'ar'),
                  onTap: () => context.push(LibraryRoutes.specialty(s.id)),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A specialty's procedures; those with a template open it.
class SpecialtyPage extends ConsumerWidget {
  const SpecialtyPage({super.key, required this.specialtyId});

  final String specialtyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = _lang(context);
    final specialty = ref.watch(specialtiesProvider).value?.where((s) => s.id == specialtyId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(specialty?.name(lang) ?? l10n.sectionTemplates)),
      body: SafeArea(
        child: _Async(
          value: ref.watch(specialtyProceduresProvider(specialtyId)),
          onRetry: () => ref.invalidate(specialtyProceduresProvider(specialtyId)),
          builder: (rows) => rows.isEmpty
              ? StateMessage(icon: LucideIcons.folderOpen, title: l10n.libraryNoProcedures)
              : ListView.separated(
                  key: const Key('library-procedures'),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final (p, t) = rows[i];
                    return _Row(
                      key: Key('library-procedure-${p.id}'),
                      icon: p.templateId == null ? LucideIcons.fileMinus : LucideIcons.fileText,
                      title: p.name(lang),
                      subtitle: p.templateId == null ? l10n.libraryNoTemplate : (t?.title(lang) ?? p.code),
                      badges: [
                        if (t != null) ..._templateBadges(l10n, t),
                        if (p.localAnaesthesiaDefault) ToneBadge(l10n.libraryLaBadge, tone: Tone.violet, icon: LucideIcons.syringe),
                        if (p.radiographyDefault) ToneBadge(l10n.libraryRadiographyBadge, tone: Tone.teal, icon: LucideIcons.scan),
                      ],
                      onTap: p.templateId == null ? null : () => context.push(LibraryRoutes.template(p.templateId!)),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

/// The general forms (`kind=general`).
class GeneralFormsPage extends ConsumerWidget {
  const GeneralFormsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = _lang(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.libraryGeneralForms)),
      body: SafeArea(
        child: _Async(
          value: ref.watch(generalTemplatesProvider),
          onRetry: () => ref.invalidate(generalTemplatesProvider),
          builder: (templates) => templates.isEmpty
              ? StateMessage(icon: LucideIcons.files, title: l10n.libraryNoTemplate)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: templates.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final t = templates[i];
                    return _Row(
                      key: Key('library-template-${t.id}'),
                      icon: LucideIcons.fileText,
                      title: t.title(lang),
                      subtitle: t.code,
                      badges: _templateBadges(l10n, t),
                      onTap: () => context.push(LibraryRoutes.template(t.id)),
                    );
                  },
                ),
        ),
      ),
    );
  }
}
