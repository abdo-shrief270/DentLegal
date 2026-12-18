import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../config/core_config.dart';
import '../theme/app_colors.dart';
import 'connectivity.dart';

/// A strip over every screen while the phone has no network. What the user typed stays on screen; uploads and
/// questions can be sent again once the network is back.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(onlineProvider).value == false;
    final message = ref.watch(coreConfigProvider).strings.offline;
    return Column(
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: offline
              ? Material(
                  color: AppColors.amber50,
                  child: SafeArea(
                    bottom: false,
                    child: Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            Icon(LucideIcons.wifiOff, size: 16, color: AppColors.amberInk),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                message,
                                style: TextStyle(fontSize: 12.5, color: AppColors.amberInk, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        // The banner already covers the status bar.
        Expanded(
          child: offline ? MediaQuery.removePadding(context: context, removeTop: true, child: child) : child,
        ),
      ],
    );
  }
}
