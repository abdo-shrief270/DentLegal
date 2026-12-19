import 'package:go_router/go_router.dart';

import '../../customize/presentation/customize_routes.dart';
import 'consent_detail_page.dart';
import 'consent_preview_page.dart';
import 'records_page.dart';

/// The records, under `/home/records`: the list, a record, and its preview.
abstract final class ConsentRoutes {
  static const records = '/home/records';
  static String detail(String id) => '/home/records/${Uri.encodeComponent(id)}';
  static String preview(String id) => '/home/records/${Uri.encodeComponent(id)}/preview';

  static GoRoute route() => GoRoute(
    path: 'records',
    builder: (_, _) => const RecordsPage(),
    routes: [
      GoRoute(
        path: ':consentId',
        builder: (_, state) => ConsentDetailPage(consentId: state.pathParameters['consentId']!),
        routes: [
          GoRoute(
            path: 'preview',
            builder: (_, state) => ConsentPreviewPage(consentId: state.pathParameters['consentId']!),
            routes: [CustomizeRoutes.route()],
          ),
        ],
      ),
    ],
  );
}
