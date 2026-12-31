import 'package:dentlegal/app_overrides.dart';
import 'package:dentlegal/core/router/app_router.dart';
import 'package:dentlegal/features/auth/data/fake_auth_repository.dart';
import 'package:dentlegal/features/auth/data/http_auth_repository.dart';
import 'package:dentlegal/features/auth/domain/auth_models.dart';
import 'package:dentlegal/features/auth/presentation/auth_controller.dart';
import 'package:dentlegal/features/nda/data/fake_nda_repository.dart';
import 'package:dentlegal/features/nda/data/http_nda_repository.dart';
import 'package:dentlegal/features/nda/domain/nda_models.dart';
import 'package:dentlegal/features/nda/domain/nda_repository.dart';
import 'package:dentlegal/features/nda/presentation/nda_page.dart';
import 'package:dentlegal/features/nda/presentation/nda_providers.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/api_providers.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'api/fake_adapter.dart';
import 'flows/consult_flow.dart';

class _NoBiometrics implements Biometrics {
  @override
  Future<bool> available() async => false;

  @override
  Future<bool> authenticate(String reason) async => false;
}

/// Records acceptances at a fixed server time; [outdatedOnce] answers the first accept with 409 `nda_outdated`.
class _Repo implements NdaRepository {
  _Repo(this.document, {this.outdatedOnce = false});

  NdaDocument document;
  bool outdatedOnce;
  final accepted = <NdaDocument>[];
  int statusCalls = 0;

  @override
  Future<NdaStatus> status() async {
    statusCalls++;
    return NdaStatus(required: true, current: document);
  }

  @override
  Future<NdaAcceptance> accept(NdaDocument d) async {
    if (outdatedOnce) {
      outdatedOnce = false;
      throw const ApiError('nda_outdated', 'تغيّر نص الاتفاقية. اقرأ الإصدار الحالي ثم وافق عليه.', status: 409);
    }
    accepted.add(d);
    return NdaAcceptance(version: d.version, acceptedAt: DateTime.utc(2026, 12, 26, 14, 42));
  }
}

NdaDocument _doc({int version = 3, int paragraphs = 40}) => NdaDocument(
  id: 'nda-$version',
  version: version,
  title: 'اتفاقية عدم الإفصاح (نص تجريبي)',
  bodyAr: List.generate(paragraphs, (i) => '${i + 1}. بند تجريبي عن سرية المعلومات وعدم الإفصاح عنها لأي طرف.').join('\n\n'),
  sha256: 'b' * 64,
);

void main() {
  group('redirect', () {
    const gated = Session(
      phone: '551234417',
      needsNda: true,
      profile: DentistProfile(name: 'د. أحمد', specialty: 'جراحة الفم', city: 'جدة', facility: 'عيادة تجريبية'),
    );

    test('a session that owes the NDA is held on the NDA page; the profile comes first', () {
      expect(redirectFor(gated, '/home'), '/nda');
      expect(redirectFor(gated, '/cases/c-1/draft'), '/nda');
      expect(redirectFor(gated, '/account/nda'), '/nda');
      expect(redirectFor(gated, '/nda'), isNull);
      expect(redirectFor(const Session(phone: '551234417', needsNda: true), '/nda'), '/profile/complete');
      expect(redirectFor(gated.copyWith(needsNda: false), '/nda'), '/home');
      expect(redirectFor(gated.copyWith(needsNda: false), '/account/nda'), isNull);
    });
  });

  group('http', () {
    test('status, acceptance echo, needs_nda and the nda_required hook', () async {
      final adapter = FakeAdapter({
        'GET /nda': (_) => {
          'data': {
            'required': true,
            'accepted': false,
            'current': {
              'id': 'v2',
              'version': 2,
              'title': 'اتفاقية',
              'body_ar': 'نص',
              'body_en': null,
              'content_sha256': 'c' * 64,
              'published_at': '2026-12-25T09:00:00Z',
            },
            'acceptance': {'id': 1, 'version': 1, 'nda_version_id': 'v1', 'content_sha256': 'd' * 64, 'accepted_at': '2026-12-20T07:15:00Z'},
          },
        },
        'POST /nda/accept': (_) => FakeAdapter.status(201, {
          'data': {'id': 2, 'version': 2, 'nda_version_id': 'v2', 'content_sha256': 'c' * 64, 'accepted_at': '2026-12-26T14:42:00Z'},
        }),
        'GET /cases': (_) => FakeAdapter.status(403, {
          'error': {
            'code': 'nda_required',
            'message': 'يلزم الموافقة على اتفاقية عدم الإفصاح للمتابعة.',
            'details': {'version': 2},
          },
        }),
      });
      final api = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test')..dio.httpClientAdapter = adapter;
      final seen = <String>[];
      api.onApiError = (e) => seen.add(e.code);
      final repo = HttpNdaRepository(api);

      final status = await repo.status();
      expect(status.required, isTrue);
      expect(status.current!.version, 2);
      expect(status.acceptance!.version, 1);
      expect(status.acceptedCurrent, isFalse);

      final acceptance = await repo.accept(status.current!);
      expect(adapter.sent.last.data, {'nda_version_id': 'v2', 'content_sha256': 'c' * 64});
      expect(acceptance.acceptedAt, DateTime.utc(2026, 12, 26, 14, 42));
      expect(acceptance.acceptedAtLabel, contains('5:42 م بتوقيت الرياض'));

      await expectLater(api.get<Json>('/cases'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'nda_required')));
      expect(seen, ['nda_required']);

      expect(HttpAuthRepository.sessionFromMe({'phone': '+966551234417', 'needs_profile': true, 'needs_nda': true}).needsNda, isTrue);
      expect(HttpAuthRepository.sessionFromMe({'phone': '+966551234417', 'needs_profile': true}).needsNda, isFalse);
    });

    test('Riyadh time is UTC+3 whatever the phone zone', () {
      expect(NdaTime.toRiyadh(DateTime.utc(2026, 12, 26, 22, 30)), DateTime(2026, 12, 27, 1, 30));
    });
  });

  group('page', () {
    Future<_Repo> pumpPage(WidgetTester tester, _Repo repo) async {
      await tester.binding.setSurfaceSize(const Size(430, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final container = ProviderContainer(
        overrides: [...dentLegalOverrides, ndaRepositoryProvider.overrideWithValue(repo), tokenStoreProvider.overrideWithValue(MemoryTokenStore())],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            locale: Locale('ar'),
            supportedLocales: [Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: NdaPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return repo;
    }

    FilledButton acceptButton(WidgetTester tester) => tester.widget<FilledButton>(find.byKey(const Key('nda-accept')));
    CheckboxListTile checkbox(WidgetTester tester) => tester.widget<CheckboxListTile>(find.byKey(const Key('nda-check')));

    testWidgets('the agreement is enabled only after scrolling to the end and ticking the box', (tester) async {
      final repo = await pumpPage(tester, _Repo(_doc()));

      expect(find.text('الإصدار 3'), findsOneWidget);
      expect(find.textContaining('سيُسجَّل وقت موافقتك'), findsOneWidget);
      expect(find.text('مرّر حتى نهاية النص لتفعيل الموافقة.'), findsOneWidget);
      expect(checkbox(tester).onChanged, isNull);
      expect(acceptButton(tester).onPressed, isNull);

      await tester.drag(find.byKey(const Key('nda-text')), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(checkbox(tester).onChanged, isNull, reason: 'not at the end yet');

      await tester.fling(find.byKey(const Key('nda-text')), const Offset(0, -20000), 5000);
      await tester.pumpAndSettle();
      expect(checkbox(tester).onChanged, isNotNull);
      expect(acceptButton(tester).onPressed, isNull, reason: 'the box is not ticked');

      await tester.tap(find.byKey(const Key('nda-check')));
      await tester.pump();
      expect(acceptButton(tester).onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('nda-accept')));
      await tester.pumpAndSettle();
      expect(repo.accepted.single.sha256, 'b' * 64);
      expect(find.text('سُجّلت موافقتك'), findsOneWidget);
      expect(find.byKey(const Key('nda-recorded-at')), findsOneWidget);
      expect(find.textContaining('الساعة 5:42 م بتوقيت الرياض'), findsOneWidget);
    });

    testWidgets('a text that fits on screen needs no scrolling', (tester) async {
      await pumpPage(tester, _Repo(_doc(paragraphs: 2)));
      expect(checkbox(tester).onChanged, isNotNull);
    });

    testWidgets('an outdated version is reloaded and has to be read again', (tester) async {
      final repo = await pumpPage(tester, _Repo(_doc(paragraphs: 2), outdatedOnce: true));
      await tester.tap(find.byKey(const Key('nda-check')));
      await tester.pump();
      repo.document = _doc(version: 4, paragraphs: 2);
      await tester.tap(find.byKey(const Key('nda-accept')));
      await tester.pumpAndSettle();

      expect(find.textContaining('تغيّر نص الاتفاقية'), findsOneWidget);
      expect(repo.statusCalls, 2);
      expect(find.text('الإصدار 4'), findsOneWidget);
      expect(checkbox(tester).value, isFalse);
      expect(repo.accepted, isEmpty);
    });
  });

  testWidgets('an nda_required answer mid-session moves the app to the NDA page, and accepting returns home', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        ...dentLegalOverrides,
        tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
        ndaRepositoryProvider.overrideWithValue(FakeNdaRepository(document: _doc(version: 2, paragraphs: 2))),
        biometricsProvider.overrideWithValue(_NoBiometrics()),
        lockSettingsProvider.overrideWithValue(MemoryLockSettings(false)),
      ],
    );
    addTearDown(container.dispose);
    await startApp(tester, container);

    await waitFor(tester, find.text('تسجيل الدخول'));
    await tester.tap(find.text('تسجيل الدخول'));
    await waitFor(tester, find.text('لديّ رمز تفعيل'));
    await tester.pump(const Duration(seconds: 1));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(fields.evaluate().length - 2), FakeAuthRepository.demoPhone);
    await tester.enterText(fields.last, FakeAuthRepository.demoPassword);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'دخول'));
    await waitFor(tester, find.text('حسابي'));

    // A new version was published: the next API call answers 403 nda_required.
    final api = container.read(apiClientProvider)
      ..dio.httpClientAdapter = FakeAdapter({
        'GET /cases': (_) => FakeAdapter.status(403, {
          'error': {'code': 'nda_required', 'message': 'يلزم الموافقة على اتفاقية عدم الإفصاح للمتابعة.'},
        }),
      });
    // Real I/O (Dio) outside the fake clock.
    final error = await tester.runAsync(() => api.get<Json>('/cases').then<Object?>((_) => null, onError: (Object e) => e));
    expect(error, isA<ApiError>());
    await waitFor(tester, find.byKey(const Key('nda-accept')));
    await tester.pump(const Duration(seconds: 1)); // let the page transition finish
    expect(find.text('الإصدار 2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nda-check')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('nda-accept')));
    await waitFor(tester, find.text('متابعة'));
    await tester.tap(find.text('متابعة'));
    await waitFor(tester, find.text('حسابي'));
    expect(container.read(authControllerProvider)?.needsNda, isFalse);

    // «حسابي» shows the accepted version.
    await tester.tap(find.text('حسابي').last);
    await waitFor(tester, find.text('الرصيد'));
    await tester.pump(const Duration(seconds: 1));
    final page = find.ancestor(of: find.text('الرصيد'), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.byKey(const Key('account-nda')), 300, scrollable: page);
    expect(find.descendant(of: find.byKey(const Key('account-nda')), matching: find.textContaining('الإصدار 2')), findsOneWidget);
  });
}
