import 'package:dental_consent/core/router/app_router.dart';
import 'package:dental_consent/features/auth/data/fake_auth_repository.dart';
import 'package:dental_consent/features/clinics/data/fake_clinic_store.dart';
import 'package:dental_consent/features/clinics/data/http_clinic_repository.dart';
import 'package:dental_consent/features/clinics/presentation/clinic_providers.dart';
import 'package:dental_consent/features/clinics/presentation/consent_page_preview.dart';
import 'package:dental_consent/features/staff/presentation/access_code_sheet.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';
import 'support/fake_adapter.dart';

/// The clinic screens: branding with its live preview, members with the one-time access code, and the grants
/// switches. Fake data, except the grants test, which runs over the HTTP repository and a fake server.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  const main = FakeClinicStore.mainClinicId;

  Future<void> openAsDemoDoctor(WidgetTester tester, ProviderContainer c, String location) async {
    await startApp(tester, c);
    await signIn(tester, FakeAuthRepository.demoPhone, FakeAuthRepository.demoPassword);
    await waitFor(tester, find.byKey(const Key('clinic-switcher')));
    c.read(appRouterProvider).push(location);
    // The page transition.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('branding: the first-page preview follows the height slider, and the height is saved', (tester) async {
    final c = makeContainer();
    await openAsDemoDoctor(tester, c, '/clinics/$main/branding');
    await waitFor(tester, find.byKey(const Key('branding-height-slider')));

    final mm = tester.getSize(find.byKey(const Key('branding-preview'))).width / ConsentFirstPagePreview.pageWidthMm;
    double logoHeight() => tester.getSize(find.byKey(const Key('branding-preview-logo'))).height;
    expect(logoHeight(), moreOrLessEquals(18 * mm, epsilon: 0.01));
    expect(find.text('18 مم'), findsOneWidget);
    expect(find.byKey(const Key('branding-preview-name-en')), findsOneWidget);
    final preview = tester.getSize(find.byKey(const Key('branding-preview')));
    expect(preview.height / preview.width, moreOrLessEquals(297 / 210, epsilon: 0.01));

    final slider = tester.widget<Slider>(find.byKey(const Key('branding-height-slider')));
    slider.onChanged!(27);
    await tester.pump();
    expect(logoHeight(), moreOrLessEquals(27 * mm, epsilon: 0.01));
    expect(find.text('27 مم'), findsOneWidget);

    slider.onChanged!(12);
    await tester.pump();
    expect(logoHeight(), moreOrLessEquals(12 * mm, epsilon: 0.01));
    slider.onChangeEnd!(12);
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(fakeClinicStoreProvider).clinics[main]!.logoMaxHeightMm, 12);

    // Another logo becomes the active one.
    await tester.scrollUntilVisible(find.byKey(const Key('branding-activate-l-mark')), 300);
    await tester.tap(find.byKey(const Key('branding-activate-l-mark')));
    await tester.pump(const Duration(seconds: 1));
    expect(c.read(fakeClinicStoreProvider).activeLogo[main], 'l-mark');
  });

  testWidgets('branding is read-only for a doctor who doesn\'t manage the clinic', (tester) async {
    final c = makeContainer();
    await openAsDemoDoctor(tester, c, '/clinics/${FakeClinicStore.branchClinicId}/branding');
    await waitFor(tester, find.byKey(const Key('branding-height-slider')));
    expect(tester.widget<Slider>(find.byKey(const Key('branding-height-slider'))).onChanged, isNull);
    expect(find.byKey(const Key('clinic-read-only')), findsOneWidget);
    expect(find.byKey(const Key('branding-upload')), findsNothing);
  });

  testWidgets('inviting an employee shows the access code once, with copy, share and the warning', (tester) async {
    final shared = <String>[];
    final c = makeContainer(extra: [shareTextProvider.overrideWithValue((text) async => shared.add(text))]);
    await openAsDemoDoctor(tester, c, '/clinics/$main/members');
    await waitFor(tester, find.byKey(const Key('members-add')));

    await tester.tap(find.byKey(const Key('members-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('members-invite-staff')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('invite-staff-name')), 'هند التجريبية');
    await tester.enterText(find.byKey(const Key('invite-staff-phone')), '0551239901');
    await tester.tap(find.byKey(const Key('invite-staff-submit')));
    await waitFor(tester, find.byKey(const Key('access-code-value')));
    await tester.pumpAndSettle();
    final code = tester.widget<SelectableText>(find.byKey(const Key('access-code-value'))).data!;
    expect(code, matches(RegExp(r'^[A-Z0-9]{4}-[A-Z0-9]{4}$')));
    final store = c.read(fakeClinicStoreProvider);
    expect(store.codes.values.map((x) => x.code), contains(code));
    expect(find.textContaining('يظهر هذا الرمز مرة واحدة فقط'), findsOneWidget);
    expect(find.text('رمز دخول هند التجريبية'), findsOneWidget);

    await tester.tap(find.byKey(const Key('access-code-share')));
    await tester.pump();
    expect(shared.single, contains(code));

    await tester.tap(find.byKey(const Key('access-code-done')));
    await tester.pumpAndSettle();
    expect(find.text(code), findsNothing);
    expect(find.byKey(const Key('access-code-sheet')), findsNothing);
    await tester.scrollUntilVisible(find.text('هند التجريبية'), 300);
    expect(find.text('بانتظار التفعيل'), findsWidgets);

    // Reopening the screen never shows the code again.
    c.read(appRouterProvider).pop();
    await tester.pumpAndSettle();
    c.read(appRouterProvider).push('/clinics/$main/members');
    await waitFor(tester, find.byKey(const Key('members-add')));
    await tester.pump(const Duration(seconds: 1));
    await tester.scrollUntilVisible(find.text('هند التجريبية'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.textContaining(code), findsNothing);
  });

  testWidgets('removing the last owner is refused with the last-owner message', (tester) async {
    final c = makeContainer();
    await openAsDemoDoctor(tester, c, '/clinics/$main/members');
    await waitFor(tester, find.byKey(const Key('member-menu-m-1')));

    await tester.tap(find.byKey(const Key('member-menu-m-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('member-action-remove')));
    await tester.pumpAndSettle();
    expect(find.text('إزالة العضو؟'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await waitFor(tester, find.textContaining('آخر مالك نشط للعيادة'));
    expect(c.read(fakeClinicStoreProvider).memberships.any((m) => m.id == 'm-1'), isTrue);
  });

  testWidgets('a grants switch PUTs the employee\'s full permission list for the doctor, in the clinic scope', (tester) async {
    final tokens = MemoryTokenStore();
    final clinic = {'id': main, 'name_ar': 'عيادة الاختبار', 'name_en': 'Test Clinic', 'my_role': 'owner', 'logo_max_height_mm': 18};
    var permissions = <String>['consents.view'];
    final adapter = FakeAdapter({
      'GET /dc/me/context': (_) => {
        'data': {
          'role': 'dentist',
          'clinics': [
            {
              'clinic': clinic,
              'doctors': [
                {'id': 'u-me', 'name': 'د. تجريبي', 'permissions': <String>[]},
              ],
            },
          ],
        },
      },
      'GET /dc/clinics/$main': (_) => {'data': clinic},
      'GET /dc/clinics/$main/members': (_) => {
        'data': [
          {
            'id': 'm-1',
            'user': {'id': 'u-me', 'name': 'د. تجريبي'},
            'role': 'owner',
            'status': 'active',
          },
          {
            'id': 'm-2',
            'user': {'id': 'u-staff', 'name': 'موظفة تجريبية', 'phone_last4': '0002'},
            'role': 'staff',
            'status': 'active',
          },
        ],
      },
      'GET /dc/clinics/$main/grants': (_) => {
        'data': [
          {'id': 'g-1', 'doctor_user_id': 'u-me', 'staff_user_id': 'u-staff', 'permissions': permissions},
        ],
      },
      'PUT /dc/clinics/$main/grants': (r) {
        permissions = List<String>.from((r.data as Map)['permissions'] as List);
        return {
          'data': {'id': 'g-1', 'doctor_user_id': 'u-me', 'staff_user_id': 'u-staff', 'permissions': permissions},
        };
      },
    });
    final api = ApiClient(tokens: tokens, baseUrl: 'http://api.test')..dio.httpClientAdapter = adapter;
    final c = makeContainer(
      tokens: tokens,
      extra: [apiClientProvider.overrideWithValue(api), clinicRepositoryProvider.overrideWith((ref) => HttpClinicRepository(ref.watch(dcApiClientProvider)))],
    );
    await openAsDemoDoctor(tester, c, '/clinics/$main/grants');

    const download = Key('grant-u-staff-consents.download');
    await waitFor(tester, find.byKey(download));
    expect(tester.widget<SwitchListTile>(find.byKey(const Key('grant-u-staff-consents.view'))).value, isTrue);
    expect(tester.widget<SwitchListTile>(find.byKey(download)).value, isFalse);
    expect(find.text('تنزيل الإقرارات'), findsOneWidget);
    expect(find.text('تنزيل ملفات PDF وطباعتها.'), findsOneWidget);

    await tester.ensureVisible(find.byKey(download));
    await tester.tap(find.byKey(download));
    await waitFor(tester, find.byWidgetPredicate((w) => w is SwitchListTile && w.key == download && w.value && w.onChanged != null));
    expect(adapter.bodies('PUT', '/grants').single, {
      'doctor_user_id': 'u-me',
      'staff_user_id': 'u-staff',
      'permissions': ['consents.view', 'consents.download'],
    });
    final put = adapter.sent.lastWhere((r) => r.method == 'PUT');
    expect(put.headers['X-Clinic-Id'], main);
    expect(put.headers.containsKey('X-Doctor-Id'), isFalse);

    // Turning the last one off sends an empty list (revokes).
    await tester.ensureVisible(find.byKey(const Key('grant-u-staff-consents.view')));
    await tester.tap(find.byKey(const Key('grant-u-staff-consents.view')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.byKey(download));
    await tester.tap(find.byKey(download));
    await tester.pump(const Duration(milliseconds: 400));
    expect(adapter.bodies('PUT', '/grants').last, {'doctor_user_id': 'u-me', 'staff_user_id': 'u-staff', 'permissions': <String>[]});
  });
}
