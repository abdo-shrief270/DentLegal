import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/async_view.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/presentation/auth_controller.dart';
import '../domain/nda_models.dart';
import 'nda_providers.dart';
import 'nda_text.dart';

/// «اتفاقية عدم الإفصاح» before the app opens (router: `Session.needsNda`). The dentist scrolls to the end of the
/// text, ticks the box and accepts; the server records the time, which is shown in Riyadh time.
class NdaPage extends ConsumerStatefulWidget {
  const NdaPage({super.key});

  @override
  ConsumerState<NdaPage> createState() => _NdaPageState();
}

class _NdaPageState extends ConsumerState<NdaPage> {
  final _scroll = ScrollController();
  bool _reachedEnd = false;
  bool _checked = false;
  bool _saving = false;
  NdaAcceptance? _recorded;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_checkEnd);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Reached once the end of the text is on screen (also when the whole text fits).
  void _checkEnd() {
    if (_reachedEnd || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter <= 24) setState(() => _reachedEnd = true);
  }

  Future<void> _accept(NdaDocument document) async {
    setState(() => _saving = true);
    try {
      final acceptance = await ref.read(ndaRepositoryProvider).accept(document);
      if (mounted) setState(() => _recorded = acceptance);
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'nda_outdated') {
        // A newer version was published meanwhile: show it from the top.
        setState(() => _reachedEnd = _checked = false);
        ref.invalidate(ndaStatusProvider);
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _continue() {
    ref.invalidate(ndaStatusProvider);
    ref.read(authControllerProvider.notifier).ndaAccepted();
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(ndaStatusProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('اتفاقية عدم الإفصاح'),
        automaticallyImplyLeading: false,
        actions: [TextButton(onPressed: () => ref.read(authControllerProvider.notifier).logout(), child: const Text('تسجيل الخروج'))],
      ),
      body: SafeArea(
        child: AsyncView(
          value: status,
          onRetry: () => ref.invalidate(ndaStatusProvider),
          builder: (s) {
            final document = s.current;
            if (document == null) {
              // Nothing published (any more): nothing to accept.
              WidgetsBinding.instance.addPostFrameCallback((_) => _continue());
              return const SizedBox.shrink();
            }
            if (_recorded != null) return _done(_recorded!);
            if (!_reachedEnd) WidgetsBinding.instance.addPostFrameCallback((_) => _checkEnd());
            return _content(document);
          },
        ),
      ),
    );
  }

  Widget _content(NdaDocument document) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: Scrollbar(
          controller: _scroll,
          child: SingleChildScrollView(
            key: const Key('nda-text'),
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: NdaText(document: document),
          ),
        ),
      ),
      Material(
        color: AppColors.surface,
        shape: Border(top: BorderSide(color: AppColors.line)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_reachedEnd)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(LucideIcons.arrowDown, size: 16, color: AppColors.amber600),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text('مرّر حتى نهاية النص لتفعيل الموافقة.', style: TextStyle(color: AppColors.muted, fontSize: 13)),
                      ),
                    ],
                  ),
                ),
              CheckboxListTile(
                key: const Key('nda-check'),
                value: _checked,
                onChanged: _reachedEnd ? (v) => setState(() => _checked = v ?? false) : null,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('قرأت اتفاقية عدم الإفصاح وأوافق عليها', style: TextStyle(fontSize: 14)),
              ),
              Text(
                'الإصدار ${document.version}. سيُسجَّل وقت موافقتك على الخادم (بتوقيت الرياض) مع إصدار التطبيق.',
                style: TextStyle(color: AppColors.muted, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              FilledButton(
                key: const Key('nda-accept'),
                onPressed: _reachedEnd && _checked && !_saving ? () => _accept(document) : null,
                child: _saving
                    ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('أوافق'),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _done(NdaAcceptance acceptance) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.circleCheck, size: 48, color: AppColors.teal700),
          const SizedBox(height: 12),
          const Text('سُجّلت موافقتك', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          const SizedBox(height: 8),
          ToneBadge('الإصدار ${acceptance.version}', tone: Tone.teal, icon: LucideIcons.fileLock),
          const SizedBox(height: 8),
          Text(
            acceptance.acceptedAtLabel,
            key: const Key('nda-recorded-at'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _continue, child: const Text('متابعة')),
        ],
      ),
    ),
  );
}
