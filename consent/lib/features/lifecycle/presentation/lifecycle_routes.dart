import 'package:go_router/go_router.dart';

import '../../consents/presentation/consent_routes.dart';
import 'finalised_page.dart';
import 'follow_up_pages.dart';

/// Under a record (`/home/records/:consentId/…`): the completion screen after the final approval, and the withdrawal
/// and addendum forms of a signed consent. The corrected consent opens the wizard (`WizardRoutes.correction`).
abstract final class LifecycleRoutes {
  static String done(String id) => '${ConsentRoutes.detail(id)}/signed';
  static String withdraw(String id) => '${ConsentRoutes.detail(id)}/withdraw';
  static String addendum(String id) => '${ConsentRoutes.detail(id)}/addendum';

  static List<GoRoute> routes() => [
    GoRoute(
      path: 'signed',
      builder: (_, state) => FinalisedPage(consentId: state.pathParameters['consentId']!),
    ),
    GoRoute(
      path: 'withdraw',
      builder: (_, state) => WithdrawalPage(consentId: state.pathParameters['consentId']!),
    ),
    GoRoute(
      path: 'addendum',
      builder: (_, state) => AddendumPage(consentId: state.pathParameters['consentId']!),
    ),
  ];
}
