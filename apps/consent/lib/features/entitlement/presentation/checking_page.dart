import 'package:dl_core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';

/// Shown while `GET /dc/entitlement` runs after sign-in or at start.
class CheckingPage extends StatelessWidget {
  const CheckingPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(AppLocalizations.of(context).checkingSubscription, style: TextStyle(color: AppColors.muted)),
        ],
      ),
    ),
  );
}
