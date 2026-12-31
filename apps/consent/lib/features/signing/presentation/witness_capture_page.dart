import 'dart:typed_data';

import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_errors.dart' show validationCodes;
import 'signing_errors.dart';
import 'signing_providers.dart';
import 'widgets/signature_capture.dart';

/// Adds one optional witness (§11.1) from the doctor's review: the clinic user types the witness's full name (or lets
/// the witness type it), then hands the device over and the witness signs on the same pad as the patient. «اعتماد
/// التوقيع» uploads both; the page closes with the new witness. Screenshots are blocked.
class WitnessCapturePage extends ConsumerStatefulWidget {
  const WitnessCapturePage({super.key, required this.consentId});

  final String consentId;

  /// Opens the page over the current one; the added witness, or null when the user went back.
  static Future<ConsentWitness?> open(BuildContext context, String consentId) => Navigator.of(
    context,
    rootNavigator: true,
  ).push<ConsentWitness>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => WitnessCapturePage(consentId: consentId)));

  @override
  ConsumerState<WitnessCapturePage> createState() => _WitnessCapturePageState();
}

class _WitnessCapturePageState extends ConsumerState<WitnessCapturePage> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _nameError;
  Object? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// The name as the server keeps it: trimmed, inner spaces collapsed; null with the reason when it can't be used.
  String? _checkedName(AppLocalizations l10n) {
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final problem = name.isEmpty
        ? l10n.witnessNameRequired
        : !RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(name)
        ? l10n.witnessNameInvalid
        : null;
    setState(() => _nameError = problem);
    return problem == null ? name : null;
  }

  Future<bool> _submit(Uint8List png) async {
    final l10n = AppLocalizations.of(context);
    final name = _checkedName(l10n);
    if (name == null) return false;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final witness = await ref.read(signingRepositoryProvider).addWitness(widget.consentId, fullName: name, png: png);
      if (!mounted) return true;
      Navigator.of(context).pop(witness);
      return true;
    } on Object catch (e) {
      if (!mounted) return false;
      final nameCodes = e is ApiError && e.code == 'validation_failed' ? validationCodes(e)['full_name'] : null;
      setState(() {
        _busy = false;
        if (nameCodes != null) {
          _nameError = nameCodes.contains('required') ? l10n.witnessNameRequired : l10n.witnessNameInvalid;
        } else {
          _error = e;
        }
      });
      return false;
    }
  }

  String _errorText(AppLocalizations l10n, Object e) => e is ApiError && e.code == 'invalid_state' ? l10n.witnessErrorState : signingErrorMessage(l10n, e);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_busy,
      child: ScreenGuard(
        child: Scaffold(
          appBar: AppBar(title: Text(l10n.witnessCaptureTitle)),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  key: const Key('witness-capture'),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: BrandColors.soft, borderRadius: BorderRadius.circular(12)),
                      child: Row(
                        children: [
                          Icon(LucideIcons.handshake, color: BrandColors.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.witnessCaptureIntro,
                              style: TextStyle(color: AppColors.ink2, fontWeight: FontWeight.w600, fontSize: 13.5, height: 1.45),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('witness-name'),
                      controller: _name,
                      enabled: !_busy,
                      maxLength: 160,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) {
                        if (_nameError != null) setState(() => _nameError = null);
                      },
                      decoration: InputDecoration(
                        labelText: l10n.witnessNameLabel,
                        prefixIcon: const Icon(LucideIcons.userRound),
                        errorText: _nameError,
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 14),
                    AppCard(
                      child: SignatureCapture(title: l10n.witnessPadTitle, accepted: false, busy: _busy, onConfirm: _submit, onRedraw: () {}),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          _errorText(l10n, _error!),
                          key: const Key('witness-error'),
                          style: TextStyle(color: AppColors.red600, fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
