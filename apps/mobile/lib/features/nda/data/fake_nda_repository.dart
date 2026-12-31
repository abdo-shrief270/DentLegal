import 'package:dl_core/fake/fake_latency.dart';

import '../domain/nda_models.dart';
import '../domain/nda_repository.dart';

/// Fake mode: version 1 of a synthetic NDA text, already accepted by the demo dentist; a new dentist accepts it after
/// profile completion (FakeAuthRepository sets `needsNda`).
class FakeNdaRepository implements NdaRepository {
  FakeNdaRepository({NdaDocument? document, NdaAcceptance? accepted}) : _document = document ?? demoDocument, _acceptance = accepted ?? demoAcceptance;

  static final demoDocument = NdaDocument(
    id: '0194a000-0000-7000-8000-000000000001',
    version: 1,
    title: 'اتفاقية عدم الإفصاح (نص تجريبي)',
    sha256: 'a' * 64,
    publishedAt: DateTime.utc(2026, 12, 20, 9),
    bodyAr: [
      'هذا نص تجريبي لاتفاقية عدم الإفصاح، يُستبدل بالنص المعتمد عند نشره من لوحة الإدارة.',
      '1. يلتزم الطبيب بالمحافظة على سرية المعلومات التي يطّلع عليها من خلال التطبيق، وعدم الإفصاح عنها لأي طرف ثالث.',
      '2. تشمل المعلومات السرية الردود القانونية والتحليلات والمستندات وأي محتوى تقدّمه المنصة.',
      '3. لا يجوز نسخ المحتوى أو نشره أو استخدامه لغير الغرض المهني الذي قُدّم من أجله.',
      '4. يبقى هذا الالتزام قائمًا طوال مدة استخدام التطبيق وبعد انتهائها.',
      '5. تُسجَّل موافقتك مع وقتها وإصدار الاتفاقية وإصدار التطبيق.',
    ].join('\n\n'),
  );

  static final demoAcceptance = NdaAcceptance(version: 1, acceptedAt: DateTime.utc(2026, 12, 21, 7, 15));

  final NdaDocument _document;
  NdaAcceptance? _acceptance;

  @override
  Future<NdaStatus> status() async {
    await fakeLatency(250);
    return NdaStatus(required: _acceptance?.version != _document.version, current: _document, acceptance: _acceptance);
  }

  @override
  Future<NdaAcceptance> accept(NdaDocument document) async {
    await fakeLatency();
    return _acceptance = NdaAcceptance(version: document.version, acceptedAt: DateTime.now().toUtc());
  }
}
