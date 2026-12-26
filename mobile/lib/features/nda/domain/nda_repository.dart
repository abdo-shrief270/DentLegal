import 'nda_models.dart';

/// «اتفاقية عدم الإفصاح»: `GET /nda` and `POST /nda/accept`.
abstract interface class NdaRepository {
  Future<NdaStatus> status();

  /// Records the acceptance of [document] as shown. Throws ApiError `nda_outdated` (409) when a newer version was
  /// published meanwhile.
  Future<NdaAcceptance> accept(NdaDocument document);
}
