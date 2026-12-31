import 'package:go_router/go_router.dart';

import 'compare_page.dart';
import 'customize_page.dart';
import 'review_page.dart';

/// Customisation, under a record's preview: the editor, the comparison with the original, and submit for review.
abstract final class CustomizeRoutes {
  static String editor(String consentId) => '/home/records/${Uri.encodeComponent(consentId)}/preview/customize';
  static String compare(String consentId, {bool unsaved = false}) => '${editor(consentId)}/compare${unsaved ? '?unsaved=1' : ''}';
  static String review(String consentId) => '${editor(consentId)}/review';

  /// Nested under the preview route (`:consentId/preview`).
  static GoRoute route() => GoRoute(
    path: 'customize',
    builder: (_, state) => CustomizePage(consentId: state.pathParameters['consentId']!),
    routes: [
      GoRoute(
        path: 'compare',
        builder: (_, state) => ComparePage(consentId: state.pathParameters['consentId']!, unsaved: state.uri.queryParameters['unsaved'] == '1'),
      ),
      GoRoute(
        path: 'review',
        builder: (_, state) => ReviewPage(consentId: state.pathParameters['consentId']!),
      ),
    ],
  );
}
