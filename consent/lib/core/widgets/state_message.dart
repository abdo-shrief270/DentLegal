import 'package:dl_core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/consent_theme.dart';

/// A centred icon, title, text and optional action: the empty, offline and error states.
class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.icon, required this.title, this.body, this.action, this.color});

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  final Color? color;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: BrandColors.soft,
            child: Icon(icon, size: 26, color: color ?? BrandColors.primary),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 14), action!],
        ],
      ),
    ),
  );
}
