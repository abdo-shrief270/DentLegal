import 'package:material_ui/material_ui.dart';

import '../api/api_config.dart';
import 'tone_badge.dart';

/// Shown while the app runs on fake data, like the dashboard's «بيانات تجريبية» badge.
class MockBadge extends StatelessWidget {
  const MockBadge({super.key, this.label = 'بيانات تجريبية'});

  final String label;

  static const enabled = ApiConfig.mockData;

  /// SCREENSHOTS=true hides the badge and the demo hints for the marketing site's screen captures (still fake data).
  static const visible = enabled && !bool.fromEnvironment('SCREENSHOTS');

  @override
  Widget build(BuildContext context) => visible ? ToneBadge(label, tone: Tone.amber) : const SizedBox.shrink();
}
