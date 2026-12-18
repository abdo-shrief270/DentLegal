import 'package:go_router/go_router.dart';

import 'library_pages.dart';
import 'template_page.dart';

/// The template library, under `/home/templates`: specialties → procedures → template, and the general forms.
abstract final class LibraryRoutes {
  static const root = '/home/templates';
  static const general = '/home/templates/general';
  static String specialty(String id) => '/home/templates/specialty/${Uri.encodeComponent(id)}';
  static String template(String id) => '/home/templates/template/${Uri.encodeComponent(id)}';

  static GoRoute route() => GoRoute(
    path: 'templates',
    builder: (_, _) => const LibraryPage(),
    routes: [
      GoRoute(path: 'general', builder: (_, _) => const GeneralFormsPage()),
      GoRoute(
        path: 'specialty/:specialtyId',
        builder: (_, state) => SpecialtyPage(specialtyId: state.pathParameters['specialtyId']!),
      ),
      GoRoute(
        path: 'template/:templateId',
        builder: (_, state) => TemplatePage(templateId: state.pathParameters['templateId']!),
      ),
    ],
  );
}
