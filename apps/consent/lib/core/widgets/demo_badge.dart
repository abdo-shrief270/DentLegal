import 'package:dl_core/widgets/mock_badge.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// dl_core's fake-data badge with the label in the app's language.
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key});

  @override
  Widget build(BuildContext context) => MockBadge(label: AppLocalizations.of(context).mockBadge);
}
