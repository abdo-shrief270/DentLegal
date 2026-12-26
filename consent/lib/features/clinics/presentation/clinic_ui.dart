import 'package:dl_core/api/api_error.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/clinic_mappers.dart' show ClinicServerText;
import '../domain/clinic_models.dart';

/// A localised message for a failed clinic, member, grant, logo or activation call (the API's error codes).
String clinicErrorText(AppLocalizations l10n, Object error) {
  if (error is! ApiError) return l10n.errorUnexpected;
  final fields = (error.details['fields'] as Map?)?.cast<String, dynamic>() ?? const {};
  List<String> messages(String name) => [for (final m in (fields[name] as List? ?? const [])) '$m'];
  bool has(String name, String text) => messages(name).any((m) => m.startsWith(text));
  return switch (error.code) {
    'last_owner' => l10n.clinicErrorLastOwner,
    'clinic_role_required' => l10n.clinicErrorRoleRequired,
    'clinic_membership_required' || 'grant_required' || 'forbidden' => l10n.clinicErrorNoAccess,
    'not_found' => l10n.clinicErrorNotFound,
    'entitlement_required' => l10n.gateBody,
    'access_code_invalid' => l10n.staffActivateCodeInvalid,
    'logo_invalid' => switch (error.details['reason']) {
      'unsupported_type' => l10n.brandingErrorType,
      'too_large' => l10n.brandingErrorSize,
      'too_small' => l10n.brandingErrorTooSmall,
      'dimensions_too_large' => l10n.brandingErrorTooBig,
      'svg_unsafe' => l10n.brandingErrorSvgUnsafe,
      'svg_no_size' => l10n.brandingErrorSvgNoSize,
      'svg_unavailable' => l10n.brandingErrorSvgUnavailable,
      _ => l10n.brandingErrorUnreadable,
    },
    'validation_failed' when has('login', ClinicServerText.alreadyMember) || has('phone', ClinicServerText.alreadyMember) => l10n.clinicMemberAlreadyMember,
    'validation_failed' when messages('login').isNotEmpty => l10n.clinicMemberLoginNotFound,
    'validation_failed' when has('phone', ClinicServerText.phoneTaken) => l10n.clinicMemberPhoneTaken,
    'validation_failed' when messages('phone').isNotEmpty => l10n.clinicMemberPhoneInvalid,
    'validation_failed' when messages('password').isNotEmpty => l10n.staffActivatePasswordShort,
    'validation_failed' => l10n.clinicErrorValidation,
    'network_error' || 'timeout' => l10n.signInNetworkError,
    'rate_limited' => l10n.signInRateLimited,
    _ => l10n.errorUnexpected,
  };
}

void showClinicError(BuildContext context, Object error) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(clinicErrorText(AppLocalizations.of(context), error))));
}

void showClinicMessage(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

extension ClinicRoleText on ClinicRole {
  String label(AppLocalizations l10n) => switch (this) {
    ClinicRole.owner => l10n.clinicRoleOwner,
    ClinicRole.admin => l10n.clinicRoleAdmin,
    ClinicRole.doctor => l10n.clinicRoleDoctor,
    ClinicRole.staff => l10n.clinicRoleStaff,
  };

  Tone get tone => switch (this) {
    ClinicRole.owner => Tone.violet,
    ClinicRole.admin => Tone.blue,
    ClinicRole.doctor => Tone.teal,
    ClinicRole.staff => Tone.gray,
  };
}

extension MemberStatusText on MemberStatus {
  String label(AppLocalizations l10n) => switch (this) {
    MemberStatus.active => l10n.clinicMemberActive,
    MemberStatus.suspended => l10n.clinicMemberSuspended,
    MemberStatus.pending => l10n.clinicMemberPending,
  };

  Tone get tone => switch (this) {
    MemberStatus.active => Tone.green,
    MemberStatus.suspended => Tone.red,
    MemberStatus.pending => Tone.amber,
  };
}

extension StaffPermissionText on StaffPermission {
  String label(AppLocalizations l10n) => switch (this) {
    StaffPermission.patientsManage => l10n.staffPermPatientsManage,
    StaffPermission.consentsPrepare => l10n.staffPermConsentsPrepare,
    StaffPermission.consentsSignSession => l10n.staffPermConsentsSignSession,
    StaffPermission.consentsView => l10n.staffPermConsentsView,
    StaffPermission.consentsDownload => l10n.staffPermConsentsDownload,
  };

  String hint(AppLocalizations l10n) => switch (this) {
    StaffPermission.patientsManage => l10n.staffPermPatientsManageHint,
    StaffPermission.consentsPrepare => l10n.staffPermConsentsPrepareHint,
    StaffPermission.consentsSignSession => l10n.staffPermConsentsSignSessionHint,
    StaffPermission.consentsView => l10n.staffPermConsentsViewHint,
    StaffPermission.consentsDownload => l10n.staffPermConsentsDownloadHint,
  };

  IconData get icon => switch (this) {
    StaffPermission.patientsManage => LucideIcons.userPlus,
    StaffPermission.consentsPrepare => LucideIcons.filePen,
    StaffPermission.consentsSignSession => LucideIcons.signature,
    StaffPermission.consentsView => LucideIcons.eye,
    StaffPermission.consentsDownload => LucideIcons.download,
  };
}

/// A clinic logo: the uploaded bytes (fake mode), the built-in sample logos (`fake:` links), or the signed link.
class ClinicLogoImage extends StatelessWidget {
  const ClinicLogoImage({super.key, required this.logo, this.fit = BoxFit.contain});

  final ClinicLogo logo;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (logo.bytes case final bytes?) return Image.memory(bytes, fit: fit, gaplessPlayback: true);
    if (logo.url.startsWith('fake:')) return _SampleLogo(wide: logo.aspectRatio > 1.4);
    return Image.network(
      logo.url,
      fit: fit,
      gaplessPlayback: true,
      // The signed link lasts five minutes; a broken image shows the placeholder until the screen reloads it.
      errorBuilder: (_, _, _) => Icon(LucideIcons.imageOff, color: AppColors.faint),
    );
  }
}

/// The fake data's sample logos, drawn so the demo needs no image files or network: a tooth mark, with the
/// clinic's initials beside it on the wide version.
class _SampleLogo extends StatelessWidget {
  const _SampleLogo({required this.wide});

  final bool wide;

  @override
  Widget build(BuildContext context) {
    // The sample clinic's own colour, whatever the app's palette.
    const color = Color(0xFF3B44B8);
    final mark = AspectRatio(
      aspectRatio: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
        child: const FittedBox(
          child: Padding(
            padding: EdgeInsets.all(6),
            child: Icon(LucideIcons.smile, color: Colors.white),
          ),
        ),
      ),
    );
    if (!wide) return Center(child: mark);
    return FittedBox(
      fit: BoxFit.contain,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 30, height: 30, child: mark),
            const SizedBox(width: 6),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'IBTISAMA',
                  style: TextStyle(fontSize: 14, height: 1.1, fontWeight: FontWeight.w800, color: color, letterSpacing: 1.2),
                ),
                Text(
                  'ابتسامة',
                  style: TextStyle(fontSize: 11, height: 1.1, fontWeight: FontWeight.w700, color: Color(0xFF6B70C9)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A role and, when not active, a status badge.
class MemberBadges extends StatelessWidget {
  const MemberBadges({super.key, required this.role, this.status = MemberStatus.active});

  final ClinicRole role;
  final MemberStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        ToneBadge(role.label(l10n), tone: role.tone),
        if (status != MemberStatus.active) ToneBadge(status.label(l10n), tone: status.tone),
      ],
    );
  }
}

/// Keeps the last data on screen while a provider reloads after a change, instead of a spinner.
AsyncValue<T> keepData<T>(AsyncValue<T> value) => value.hasValue ? AsyncData(value.requireValue) : value;
