import 'dart:math';

import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/consent_theme.dart';
import '../../../../core/time/clinic_time.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../clinics/domain/clinic_models.dart';
import '../../../clinics/presentation/clinic_ui.dart';
import '../../../library/domain/library_models.dart';
import '../../../library/presentation/template_page.dart' show sectionTypeLabel;
import '../../../library/presentation/widgets/template_body_view.dart';
import '../../../patients/domain/patient.dart' show MobileOwner;
import '../../../patients/presentation/widgets/patient_card.dart' show patientSexLabel;
import '../../domain/consent_models.dart';

/// A part of the document: one procedure, the LA module, the radiography module, the general statements, or the
/// closing questions, acknowledgements and signatures.
class BlockSection {
  const BlockSection({required this.kind, this.procedureIndex, required this.blocks});

  final BlockSectionKind kind;
  final int? procedureIndex;
  final List<ConsentBlock> blocks;
}

enum BlockSectionKind { procedure, la, radiography, general, closing }

/// The blocks in reading order, grouped: each procedure in turn, then the modules (LA, radiography), the general
/// statements, then the acknowledgements. The server's order is kept inside each group; an additions block goes with
/// the block before it.
List<BlockSection> groupBlocks(List<ConsentBlock> blocks) {
  final byProcedure = <int, List<ConsentBlock>>{};
  final la = <ConsentBlock>[];
  final rad = <ConsentBlock>[];
  final general = <ConsentBlock>[];
  final closing = <ConsentBlock>[];
  // A doctor's additions block (§10) follows the block it was inserted after, in that block's part.
  List<ConsentBlock>? last;
  for (final b in blocks) {
    if (b.group == BlockGroup.additions) {
      (last ?? general).add(b);
      continue;
    }
    final List<ConsentBlock> part;
    if (b.isClosing) {
      part = closing;
    } else if (b.group == BlockGroup.procedure && b.procedureIndex != null) {
      part = byProcedure.putIfAbsent(b.procedureIndex!, () => []);
    } else if (b.group == BlockGroup.module) {
      part = b.module == 'rad' ? rad : la;
    } else {
      part = general;
    }
    part.add(b);
    last = part;
  }
  final indexes = byProcedure.keys.toList()..sort();
  return [
    for (final i in indexes) BlockSection(kind: BlockSectionKind.procedure, procedureIndex: i, blocks: byProcedure[i]!),
    if (la.isNotEmpty) BlockSection(kind: BlockSectionKind.la, blocks: la),
    if (rad.isNotEmpty) BlockSection(kind: BlockSectionKind.radiography, blocks: rad),
    if (general.isNotEmpty) BlockSection(kind: BlockSectionKind.general, blocks: general),
    if (closing.isNotEmpty) BlockSection(kind: BlockSectionKind.closing, blocks: closing),
  ];
}

/// The composed document as slivers: the header page, then the grouped blocks, each in both languages whatever the
/// app's language (side by side with Arabic on the right, or Arabic then English, per [ConsentDocument.layout]).
/// Each block carries badges for its edit policy, mandatory and condition.
///
/// With [arabicOnly] (patient mode) only the Arabic text is shown: block bodies, title, clinic name, procedure names
/// and field labels. The document itself (and so its hash and the bilingual PDF) is unchanged.
class ConsentDocumentView extends StatelessWidget {
  const ConsentDocumentView({
    super.key,
    required this.document,
    this.leading = const [],
    this.trailing = const [],
    this.showEditBadges = true,
    this.arabicOnly = false,
  });

  final ConsentDocument document;

  /// The edit-policy and condition badges are for the clinic; patient mode hides them.
  final bool showEditBadges;

  /// The signatory reads the consent in Arabic only; the clinic's screens show both languages.
  final bool arabicOnly;

  /// Widgets above the document (the draft banner, the linked GA card).
  final List<Widget> leading;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final sections = groupBlocks(document.blocks);
    final sideBySide = document.layout == LanguageLayout.sideBySide;
    final view = ListView(
      key: const Key('consent-document'),
      padding: EdgeInsets.fromLTRB(14, 10, 14, 24 + MediaQuery.paddingOf(context).bottom),
      children: [
        ...leading,
        _HeaderPage(document: document, arabicOnly: arabicOnly),
        const SizedBox(height: 14),
        for (final section in sections) ...[
          _SectionHeading(section: section, document: document, arabicOnly: arabicOnly),
          for (final block in section.blocks) ...[
            _BlockCard(block: block, sideBySide: sideBySide, showBadges: showEditBadges, arabicOnly: arabicOnly),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 10),
        ],
        ...trailing,
      ],
    );
    // The headings and labels follow the text: Arabic whatever the app's language.
    return arabicOnly ? Localizations.override(context: context, locale: const Locale('ar'), child: view) : view;
  }
}

/// The patient's details as the document shows them (contract §9.5), one line each: the national ID in full (or its last
/// four from older data) with the file number, the mobile always masked (labelled as the guardian's when it is), and the
/// age and sex when known.
List<String> patientDetails(AppLocalizations l10n, DocumentHeader h) => [
  [
    if (h.patientNationalId != null) ltr(h.patientNationalId!) else if (h.patientNationalIdLast4 != null) ltr('•••• ${h.patientNationalIdLast4}'),
    if (h.patientFileNo != null) ltr(h.patientFileNo!),
  ].join('  ·  '),
  if (h.patientMobileMasked != null)
    '${h.patientMobileOwner == MobileOwner.guardian ? l10n.cr1PatientMobileGuardian : l10n.cr1PatientMobile} ${ltr(h.patientMobileMasked!)}',
  if (h.patientAge != null) '${l10n.cr1PatientAge} ${l10n.cr1AgeYears(h.patientAge!)}',
  if (h.patientSex != null) '${l10n.patientSexLabel} ${patientSexLabel(l10n, h.patientSex!)}',
].where((l) => l.isNotEmpty).toList();

/// The first page's header: clinic names around the logo, the bilingual title, then doctor, patient, date, number
/// and the procedures.
class _HeaderPage extends StatelessWidget {
  const _HeaderPage({required this.document, required this.arabicOnly});

  final ConsentDocument document;
  final bool arabicOnly;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final h = document.header;
    return Container(
      key: const Key('consent-header'),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
        boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      padding: const EdgeInsets.all(14),
      child: LayoutBuilder(
        builder: (context, box) {
          // The page is drawn as an A4 width (210 mm), so the logo appears at its chosen height in millimetres.
          final mm = box.maxWidth / 210;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        arabicOnly ? '' : h.clinicNameEn ?? '',
                        key: const Key('consent-clinic-en'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (h.logo != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: _Logo(logo: h.logo!, mm: mm),
                      ),
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.rtl,
                        child: Text(
                          h.clinicNameAr,
                          key: const Key('consent-clinic-ar'),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 22, color: AppColors.line),
              Directionality(
                textDirection: TextDirection.rtl,
                child: Text(
                  h.titleAr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              if (!arabicOnly)
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    h.titleEn,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: AppColors.ink2),
                  ),
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _Meta(
                    icon: LucideIcons.stethoscope,
                    label: l10n.consentHeaderDoctor,
                    value: h.doctorName,
                    extra: h.doctorLicenceNo == null ? null : l10n.consentHeaderLicence(ltr(h.doctorLicenceNo!)),
                  ),
                  _Meta(
                    key: const Key('consent-header-patient'),
                    icon: LucideIcons.user,
                    label: l10n.consentHeaderPatient,
                    value: h.patientName,
                    extra: patientDetails(l10n, h).join('\n'),
                  ),
                  if (h.department != null)
                    _Meta(key: const Key('consent-header-department'), icon: LucideIcons.building2, label: l10n.consentHeaderDepartment, value: h.department!),
                  if (h.date != null) _Meta(icon: LucideIcons.calendar, label: l10n.consentHeaderDate, value: ltr(h.date!)),
                  _Meta(icon: LucideIcons.hash, label: l10n.consentHeaderNumber, value: ltr(document.number)),
                  // A withdrawal or addendum: the signed consent it refers to (§12.3).
                  if (h.parentNumber != null)
                    _Meta(
                      key: const Key('consent-header-parent'),
                      icon: LucideIcons.fileSignature,
                      label: l10n.finalHeaderParent,
                      value: ltr(h.parentNumber!),
                      extra: h.parentSignedAt == null ? null : l10n.finalHeaderParentSigned(ltr(ClinicTime.date(h.parentSignedAt, null))),
                    ),
                ],
              ),
              if (h.procedures.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.consentHeaderProcedures,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.faint),
                ),
                const SizedBox(height: 4),
                for (final (i, p) in h.procedures.indexed)
                  Padding(
                    key: Key('consent-header-procedure-$i'),
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ProcedureLine(index: i + 1, nameAr: p.nameAr, nameEn: arabicOnly ? null : p.nameEn, placeholders: p.placeholders),
                        if (p.fields.isNotEmpty) ProcedureFieldsView(key: Key('consent-header-fields-$i'), fields: p.fields, arabicOnly: arabicOnly),
                      ],
                    ),
                  ),
              ],
              // A general consent's own template fields (none on other records or older documents).
              if (h.fields.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.procedureFieldsTitle,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.faint),
                ),
                ProcedureFieldsView(key: const Key('consent-header-general-fields'), fields: h.fields, arabicOnly: arabicOnly, indent: 0),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.logo, required this.mm});

  final HeaderLogo logo;
  final double mm;

  /// The widest a logo may be drawn, so the names keep room beside it (as on the branding preview).
  static const maxWidthMm = 70.0;

  @override
  Widget build(BuildContext context) {
    final height = logo.heightMm * mm;
    final maxWidth = maxWidthMm * mm;
    if (logo.url.startsWith('fake:')) {
      final wide = logo.url != 'fake:mark';
      final sample = ClinicLogo(id: 'header', url: logo.url, widthPx: wide ? 1200 : 800, heightPx: wide ? 360 : 800);
      return SizedBox(
        key: const Key('consent-logo'),
        height: height,
        width: min(sample.aspectRatio * height, maxWidth),
        child: ClinicLogoImage(logo: sample),
      );
    }
    return ConstrainedBox(
      key: const Key('consent-logo'),
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: height),
      child: Image.network(
        logo.url,
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Icon(LucideIcons.imageOff, color: AppColors.faint),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({super.key, required this.icon, required this.label, required this.value, this.extra});

  final IconData icon;
  final String label;
  final String value;
  final String? extra;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minWidth: 130, maxWidth: 320),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 15, color: BrandColors.primary),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 11, color: AppColors.faint, fontWeight: FontWeight.w700),
              ),
              Text(value, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
              if (extra != null && extra!.isNotEmpty) Text(extra!, style: TextStyle(fontSize: 12, color: AppColors.muted)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A procedure's template fields as the document froze them, like the paper form: each label (Arabic · English, or
/// Arabic alone with [arabicOnly]), then every option with its box, ticked or not, «Other» with its text, and a text
/// field's value. A general consent's fields use the same view without the procedure's indent.
class ProcedureFieldsView extends StatelessWidget {
  const ProcedureFieldsView({super.key, required this.fields, this.arabicOnly = false, this.indent = 26});

  final List<HeaderField> fields;
  final bool arabicOnly;
  final double indent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = arabicOnly ? 'ar' : Localizations.localeOf(context).languageCode;
    Widget box(bool on) => Icon(on ? LucideIcons.squareCheck : LucideIcons.square, size: 15, color: on ? BrandColors.primary : AppColors.faint);
    Widget option(Key key, bool on, String label) => Row(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        box(on),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: TextStyle(fontSize: 12.5, fontWeight: on ? FontWeight.w700 : FontWeight.w400, color: on ? AppColors.ink : AppColors.ink2),
          ),
        ),
      ],
    );
    return Container(
      margin: EdgeInsetsDirectional.only(start: indent, top: 4, bottom: 2),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final f in fields)
            Padding(
              key: Key('consent-field-${f.key}'),
              padding: const EdgeInsets.only(top: 4),
              child: Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: arabicOnly ? '${f.labelAr}:' : f.labelAr,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        if (!arabicOnly)
                          TextSpan(
                            text: ' · ${f.labelEn}:',
                            style: TextStyle(color: AppColors.ink2),
                          ),
                      ],
                    ),
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  if (f.isText)
                    Text(
                      f.text ?? l10n.procedureFieldsNone,
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: f.text == null ? AppColors.faint : AppColors.ink),
                    )
                  else ...[
                    for (final o in f.options) option(Key('consent-field-${f.key}-${o.key}'), o.checked, o.label(lang)),
                    if (f.other != null) option(Key('consent-field-${f.key}-other'), true, '${l10n.procedureFieldsOther} (${f.other})'),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// «1. علاج قناة الجذر · Root canal treatment» with the tooth and area chips; the Arabic name alone when [nameEn] is
/// null (patient mode).
class _ProcedureLine extends StatelessWidget {
  const _ProcedureLine({required this.index, required this.nameAr, required this.nameEn, required this.placeholders});

  final int index;
  final String nameAr;
  final String? nameEn;
  final ProcedurePlaceholders placeholders;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        CircleAvatar(
          radius: 10,
          backgroundColor: BrandColors.soft,
          child: Text(
            '$index',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: BrandColors.primary),
          ),
        ),
        Text(
          nameAr,
          textDirection: TextDirection.rtl,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
        ),
        if (nameEn != null)
          Text(
            '· $nameEn',
            textDirection: TextDirection.ltr,
            style: TextStyle(fontSize: 12.5, color: AppColors.ink2),
          ),
        if (placeholders.tooth != null) ToneBadge(l10n.consentTooth(ltr(placeholders.tooth!)), tone: Tone.blue, icon: LucideIcons.hash),
        if (placeholders.area != null) ToneBadge(l10n.consentArea(placeholders.area!), tone: Tone.teal, icon: LucideIcons.mapPin),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.section, required this.document, required this.arabicOnly});

  final BlockSection section;
  final ConsentDocument document;
  final bool arabicOnly;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (IconData icon, String title, Color color) = switch (section.kind) {
      BlockSectionKind.procedure => (LucideIcons.clipboardList, l10n.consentGroupProcedure(section.procedureIndex ?? 0), BrandColors.primary),
      BlockSectionKind.la => (LucideIcons.syringe, l10n.consentGroupLa, AppColors.violet600),
      BlockSectionKind.radiography => (LucideIcons.scan, l10n.consentGroupRad, AppColors.teal700),
      BlockSectionKind.general => (LucideIcons.listChecks, l10n.consentGroupGeneral, AppColors.ink2),
      BlockSectionKind.closing => (LucideIcons.signature, l10n.consentGroupClosing, AppColors.ink2),
    };
    final procedures = document.header.procedures;
    final procedure = section.kind == BlockSectionKind.procedure && section.procedureIndex != null && section.procedureIndex! <= procedures.length
        ? procedures[section.procedureIndex! - 1]
        : null;
    return Padding(
      key: Key('consent-group-${section.kind.name}${section.procedureIndex ?? ''}'),
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Flexible(
                flex: 4,
                child: Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: color),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: Divider(color: color.withValues(alpha: 0.25))),
            ],
          ),
          if (procedure != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4, start: 4),
              child: _ProcedureLine(
                index: section.procedureIndex!,
                nameAr: procedure.nameAr,
                nameEn: arabicOnly ? null : procedure.nameEn,
                placeholders: procedure.placeholders,
              ),
            ),
        ],
      ),
    );
  }
}

class _BlockCard extends StatelessWidget {
  const _BlockCard({required this.block, required this.sideBySide, required this.showBadges, required this.arabicOnly});

  final ConsentBlock block;
  final bool sideBySide;
  final bool showBadges;
  final bool arabicOnly;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ar = _Language(languageCode: 'ar', label: l10n.libraryArabic, source: block.bodyAr);
    final en = _Language(languageCode: 'en', label: l10n.libraryEnglish, source: block.bodyEn);
    return Container(
      key: Key('consent-block-${block.key}'),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(sectionTypeLabel(l10n, block.sectionType), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
              if (showBadges) BlockBadges(block: block),
            ],
          ),
          const SizedBox(height: 8),
          if (arabicOnly)
            // Patient mode: the Arabic text alone, without a language label.
            Directionality(
              key: const Key('consent-body-ar'),
              textDirection: TextDirection.rtl,
              child: TemplateBodyView(source: block.bodyAr, languageCode: 'ar'),
            )
          else if (sideBySide)
            // Arabic on the right and English on the left, whatever the app's direction.
            Directionality(
              key: const Key('consent-side-by-side'),
              textDirection: TextDirection.ltr,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: en),
                  Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 10), color: AppColors.line, height: 40),
                  Expanded(child: ar),
                ],
              ),
            )
          else
            Column(
              key: const Key('consent-sequential'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ar,
                Divider(height: 20, color: AppColors.line),
                en,
              ],
            ),
        ],
      ),
    );
  }
}

/// Small badges: the edit policy (locked, editable, addition only, deletion restricted), mandatory, and the condition
/// (LA, radiography, minor) the block depends on.
class BlockBadges extends StatelessWidget {
  const BlockBadges({super.key, required this.block});

  final ConsentBlock block;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (policyIcon, policyLabel, policyTone) = switch (block.editPolicy) {
      EditPolicy.locked => (LucideIcons.lock, l10n.libraryPolicyLocked, Tone.gray),
      EditPolicy.editable => (LucideIcons.pencil, l10n.libraryPolicyEditable, Tone.green),
      EditPolicy.additionOnly => (LucideIcons.listPlus, l10n.libraryPolicyAdditionOnly, Tone.blue),
      EditPolicy.deletionRestricted => (LucideIcons.shieldMinus, l10n.libraryPolicyDeletionRestricted, Tone.amber),
      EditPolicy.other => (LucideIcons.circleHelp, l10n.libraryPolicyOther, Tone.gray),
    };
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        ToneBadge(policyLabel, key: Key('consent-policy-${block.editPolicy.name}'), tone: policyTone, icon: policyIcon),
        if (block.mandatory) ToneBadge(l10n.libraryMandatory, key: const Key('consent-mandatory'), tone: Tone.red, icon: LucideIcons.asterisk),
        if (block.condition == SectionCondition.localAnaesthesia)
          ToneBadge(l10n.libraryLaBadge, key: const Key('consent-condition-la'), tone: Tone.violet, icon: LucideIcons.syringe),
        if (block.condition == SectionCondition.radiography)
          ToneBadge(l10n.libraryRadiographyBadge, key: const Key('consent-condition-radiography'), tone: Tone.teal, icon: LucideIcons.scan),
        if (block.condition == SectionCondition.minor)
          ToneBadge(l10n.libraryMinorBadge, key: const Key('consent-condition-minor'), tone: Tone.gold, icon: LucideIcons.baby),
      ],
    );
  }
}

class _Language extends StatelessWidget {
  const _Language({required this.languageCode, required this.label, required this.source});

  final String languageCode;
  final String label;
  final String source;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr,
    child: Column(
      key: Key('consent-body-$languageCode'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.faint, letterSpacing: 0.3),
        ),
        const SizedBox(height: 4),
        TemplateBodyView(source: source, languageCode: languageCode),
      ],
    ),
  );
}

/// A faint diagonal «مسودة غير معتمدة · DRAFT» across the page.
class DraftWatermark extends StatelessWidget {
  const DraftWatermark({super.key, this.arabicOnly = false});

  /// Patient mode: «مسودة غير معتمدة» without the English word.
  final bool arabicOnly;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: Center(
        key: const Key('consent-watermark'),
        child: Transform.rotate(
          angle: -0.6,
          child: FittedBox(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                arabicOnly ? lookupAppLocalizations(const Locale('ar')).patientWatermark : AppLocalizations.of(context).consentWatermark,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontSize: 52, fontWeight: FontWeight.w800, color: AppColors.red600.withValues(alpha: 0.10)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The banner above a draft document.
class DraftBanner extends StatelessWidget {
  const DraftBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      key: const Key('consent-draft-banner'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.amber50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.amberLine, width: 1.4),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.flaskConical, color: AppColors.amberInk),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.consentDraftBanner,
                  style: TextStyle(color: AppColors.amberInk, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(l10n.consentDraftBannerBody, style: TextStyle(color: AppColors.amberInk, fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
