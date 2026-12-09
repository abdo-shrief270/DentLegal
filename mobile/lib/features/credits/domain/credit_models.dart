/// AI credits (1 credit = $0.01 of AI usage). The allowance is granted once; add-ons from the administration come on
/// top and are used after it. Before each request the app's server reserves the most it can cost and charges the
/// exact cost afterwards; failed or refused requests are not charged.
class CreditBalance {
  const CreditBalance({
    required this.allowance,
    required this.allowanceRemaining,
    required this.addons,
    required this.addonsRemaining,
    required this.held,
    required this.available,
    required this.used,
    required this.consultHold,
    required this.caseHold,
  });

  factory CreditBalance.fromJson(Map<String, dynamic> j) {
    final holds = (j['holds'] as Map?)?.cast<String, dynamic>() ?? const {};
    return CreditBalance(
      allowance: _d(j['allowance']),
      allowanceRemaining: _d(j['allowance_remaining']),
      addons: _d(j['addons']),
      addonsRemaining: _d(j['addons_remaining']),
      held: _d(j['held']),
      available: _d(j['available']),
      used: _d(j['used']),
      consultHold: (holds['consult'] as num?)?.toInt() ?? 0,
      caseHold: (holds['case'] as num?)?.toInt() ?? 0,
    );
  }

  final double allowance;
  final double allowanceRemaining;
  final double addons;
  final double addonsRemaining;

  /// Reserved by requests still running.
  final double held;
  final double available;
  final double used;

  /// What one consultation / one case analysis reserves while it runs.
  final int consultHold;
  final int caseHold;

  double get total => allowance + addons;

  /// Share of all credits already used, 0–1.
  double get usedShare => total <= 0 ? 1 : (used / total).clamp(0, 1).toDouble();

  bool get canConsult => available >= consultHold;
  bool get canAnalyze => available >= caseHold;
}

enum CreditLineType { allowance, addon, usage }

enum CreditOperation {
  consult('consult', 'استشارة'),
  caseAsk('case_ask', 'سؤال عن قضية'),
  analysis('analysis', 'تحليل قضية'),
  draft('draft', 'مسودة رد');

  const CreditOperation(this.wire, this.label);

  /// The `operation` value in the API.
  final String wire;
  final String label;
}

/// One Claude call inside a usage line.
class CreditCall {
  const CreditCall({required this.inputTokens, required this.outputTokens, required this.cacheReadTokens, required this.cacheWriteTokens, required this.cost});

  factory CreditCall.fromJson(Map<String, dynamic> j) => CreditCall(
    inputTokens: _i(j['input_tokens']),
    outputTokens: _i(j['output_tokens']),
    cacheReadTokens: _i(j['cache_read_tokens']),
    cacheWriteTokens: _i(j['cache_write_tokens']),
    cost: _d(j['cost']),
  );

  final int inputTokens;
  final int outputTokens;
  final int cacheReadTokens;
  final int cacheWriteTokens;
  final double cost;

  int get promptTokens => inputTokens + cacheReadTokens + cacheWriteTokens;
}

/// A line of the credit history: a grant, or one AI request with the tokens it used.
class CreditLine {
  const CreditLine({
    required this.id,
    required this.type,
    required this.createdAt,
    required this.amount,
    required this.balanceAfter,
    this.operation,
    this.waived = false,
    this.cost = 0,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.calls = const [],
    this.packName,
    this.note,
  });

  factory CreditLine.fromJson(Map<String, dynamic> j) {
    final tokens = (j['tokens'] as Map?)?.cast<String, dynamic>() ?? const {};
    return CreditLine(
      id: j['id'] as String,
      type: CreditLineType.values.byName(j['type'] as String),
      createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      amount: _d(j['amount']),
      balanceAfter: _d(j['balance_after']),
      operation: CreditOperation.values.where((o) => o.wire == j['operation']).firstOrNull,
      waived: j['waived'] == true,
      cost: _d(j['cost']),
      inputTokens: _i(tokens['input']) + _i(tokens['cache_read']) + _i(tokens['cache_write']),
      outputTokens: _i(tokens['output']),
      calls: [for (final c in (j['calls'] as List? ?? const [])) CreditCall.fromJson((c as Map).cast<String, dynamic>())],
      packName: j['pack_name'] as String?,
      note: j['note'] as String?,
    );
  }

  final String id;
  final CreditLineType type;
  final DateTime createdAt;

  /// Change to the balance: positive for grants, negative for usage, 0 when not charged.
  final double amount;
  final double balanceAfter;
  final CreditOperation? operation;

  /// Failed or refused: shown, but nothing was deducted.
  final bool waived;

  /// What the request really cost, charged or not.
  final double cost;
  final int inputTokens;
  final int outputTokens;
  final List<CreditCall> calls;
  final String? packName;
  final String? note;

  String get title => switch (type) {
    CreditLineType.usage => operation?.label ?? 'استخدام',
    CreditLineType.addon => packName == null ? 'رصيد إضافي' : 'رصيد إضافي: $packName',
    CreditLineType.allowance => 'الرصيد الأساسي',
  };
}

class CreditHistoryPage {
  const CreditHistoryPage(this.lines, this.nextCursor);

  final List<CreditLine> lines;
  final String? nextCursor;
}

/// «1,234.5»: credits with up to 2 decimals.
String formatCredits(double n) {
  final fixed = n.abs() >= 100 || n == n.roundToDouble() ? n.round().toString() : n.toStringAsFixed(n.abs() < 10 ? 2 : 1);
  final parts = fixed.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return parts.length > 1 ? '$whole.${parts[1]}' : whole;
}

/// «12,400»
String formatTokens(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
int _i(Object? v) => (v as num?)?.toInt() ?? 0;
