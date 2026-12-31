import 'package:dl_core/fake/fake_latency.dart';

import '../domain/credit_models.dart';
import '../domain/credits_repository.dart';

/// Synthetic credits for the demo build: a one-time allowance of 1,000 and a few requests.
class FakeCreditsRepository implements CreditsRepository {
  FakeCreditsRepository({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;

  List<CreditLine> get _lines {
    CreditCall call(int input, int output, int cacheRead, double cost) =>
        CreditCall(inputTokens: input, outputTokens: output, cacheReadTokens: cacheRead, cacheWriteTokens: 0, cost: cost);
    CreditLine usage(String id, CreditOperation op, int daysAgo, List<CreditCall> calls, double balanceAfter, {bool waived = false}) {
      final cost = calls.fold(0.0, (s, c) => s + c.cost);
      return CreditLine(
        id: id,
        type: CreditLineType.usage,
        createdAt: _now.subtract(Duration(days: daysAgo, hours: 2)),
        amount: waived ? 0 : -cost,
        balanceAfter: balanceAfter,
        operation: op,
        waived: waived,
        cost: cost,
        inputTokens: calls.fold(0, (s, c) => s + c.promptTokens),
        outputTokens: calls.fold(0, (s, c) => s + c.outputTokens),
        calls: calls,
      );
    }

    return [
      usage('u6', CreditOperation.caseAsk, 0, [call(9800, 410, 5200, 4.86)], 931.52),
      usage('u5', CreditOperation.consult, 1, [call(2900, 150, 5200, 1.72)], 936.38, waived: true),
      usage('u4', CreditOperation.draft, 5, [call(24500, 7300, 7400, 27)], 936.38),
      usage('u3', CreditOperation.analysis, 5, [call(28400, 6100, 0, 26.73)], 963.38),
      usage('u2', CreditOperation.consult, 8, [call(3100, 840, 5200, 3.29), call(4400, 700, 5200, 3.63)], 990.11),
      usage('u1', CreditOperation.consult, 10, [call(3400, 620, 5200, 2.97)], 997.03),
      CreditLine(
        id: 'a1',
        type: CreditLineType.allowance,
        createdAt: _now.subtract(const Duration(days: 18)),
        amount: 1000,
        balanceAfter: 1000,
        note: 'الرصيد الابتدائي',
      ),
    ];
  }

  @override
  Future<CreditBalance> balance() async {
    await fakeLatency();
    return const CreditBalance(
      allowance: 1000,
      allowanceRemaining: 936.38,
      addons: 0,
      addonsRemaining: 0,
      held: 0,
      available: 936.38,
      used: 63.62,
      consultHold: 75,
      caseHold: 400,
    );
  }

  @override
  Future<CreditHistoryPage> history({String? cursor}) async {
    await fakeLatency();
    return CreditHistoryPage(_lines, null);
  }
}
