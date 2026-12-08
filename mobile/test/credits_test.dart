import 'package:dentlegal/features/credits/data/fake_credits_repository.dart';
import 'package:dentlegal/features/credits/domain/credit_models.dart';
import 'package:dentlegal/features/credits/presentation/credits_page.dart';
import 'package:dentlegal/features/credits/presentation/credits_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// AI credits: the API payloads parse as the backend sends them, and the history screen shows where credits went.
void main() {
  test('balance and history lines parse from the API shape', () {
    final b = CreditBalance.fromJson({
      'allowance': 1000,
      'allowance_used': 63.62,
      'allowance_remaining': 936.38,
      'addons': 500,
      'addons_used': 0,
      'addons_remaining': 500,
      'held': 75,
      'balance': 1436.38,
      'available': 1361.38,
      'used': 63.62,
      'credit_usd': 0.01,
      'holds': {'consult': 75, 'case': 400},
    });
    expect(b.available, 1361.38);
    expect(b.total, 1500);
    expect(b.canConsult, isTrue);
    expect(b.caseHold, 400);

    final line = CreditLine.fromJson({
      'id': 'tx-1',
      'type': 'usage',
      'created_at': '2026-12-08T10:00:00Z',
      'amount': -5.13,
      'from_allowance': 5.13,
      'from_addons': 0,
      'balance_after': 94.87,
      'note': null,
      'operation': 'consult',
      'outcome': 'succeeded',
      'waived': false,
      'cost': 5.13,
      'cost_usd': 0.0513,
      'tokens': {'input': 6800, 'output': 800, 'cache_read': 2000, 'cache_write': 400},
      'calls': [
        {'input_tokens': 3400, 'output_tokens': 400, 'cache_read_tokens': 1000, 'cache_write_tokens': 200, 'cost': 4.12, 'cost_usd': 0.0412},
        {'input_tokens': 3400, 'output_tokens': 400, 'cache_read_tokens': 1000, 'cache_write_tokens': 200, 'cost': 1.01, 'cost_usd': 0.0101},
      ],
    });
    expect(line.title, 'استشارة');
    expect(line.inputTokens, 9200); // fresh + cached prompt tokens
    expect(line.outputTokens, 800);
    expect(line.calls, hasLength(2));
    expect(line.calls.first.promptTokens, 4600);

    final grant = CreditLine.fromJson({
      'id': 'tx-2',
      'type': 'addon',
      'created_at': '2026-12-08T10:00:00Z',
      'amount': 500,
      'balance_after': 600,
      'pack_name': 'باقة أساسية',
      'note': null,
    });
    expect(grant.title, 'رصيد إضافي: باقة أساسية');
  });

  test('credits and tokens are formatted for reading', () {
    expect(formatCredits(1361.38), '1,361');
    expect(formatCredits(63.62), '63.6');
    expect(formatCredits(5.13), '5.13');
    expect(formatCredits(-27), '-27');
    expect(formatTokens(24500), '24,500');
  });

  testWidgets('the history screen shows the balance, each request and its calls', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [creditsRepositoryProvider.overrideWithValue(FakeCreditsRepository(now: DateTime(2026, 12, 20, 12)))],
        child: const MaterialApp(
          locale: Locale('ar'),
          home: Directionality(textDirection: TextDirection.rtl, child: CreditsPage()),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(find.text('936'), findsOneWidget);
    expect(find.text('مسودة رد'), findsOneWidget);
    expect(find.text('لم تُخصم'), findsOneWidget); // the refused consultation
    expect(find.textContaining('إدخال 31,900 · إخراج 7,300 رمز'), findsOneWidget);

    await tester.tap(find.text('مسودة رد'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('الاستدعاء 1: إدخال 31,900 (منها 7,400 من الذاكرة) · إخراج 7,300 · 27 نقطة'), findsOneWidget);
  });
}
