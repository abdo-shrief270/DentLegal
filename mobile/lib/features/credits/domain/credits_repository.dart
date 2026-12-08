import 'credit_models.dart';

/// The dentist's AI credits: balance and where credits went.
abstract interface class CreditsRepository {
  Future<CreditBalance> balance();

  Future<CreditHistoryPage> history({String? cursor});
}
