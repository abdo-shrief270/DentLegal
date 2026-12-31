import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../settings/locale_setting.dart';

/// Switches to the other language; shows that language's own name («English» in Arabic, «العربية» in English).
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(localeSettingProvider);
    final other = LocaleSetting.supported.firstWhere((l) => l != current);
    return TextButton.icon(
      onPressed: () => ref.read(localeSettingProvider.notifier).set(other),
      icon: const Icon(LucideIcons.languages, size: 18),
      label: Text(lookupAppLocalizations(other).languageName),
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    );
  }
}
