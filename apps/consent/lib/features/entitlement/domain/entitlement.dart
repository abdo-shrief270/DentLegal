/// Whether the signed-in doctor may use Dental Consent (DENTAL_CONSENT_PLAN.md §3.4): `GET /dc/entitlement`.
class Entitlement {
  const Entitlement({required this.entitled, this.reason});

  /// `{"allowed": bool, "entitled": bool, "reason": string|null}`, the `data` of the response. The API has always
  /// sent `allowed` (`entitled` was added later as an alias); either being true is enough. Anything else, missing
  /// or not a boolean, counts as not entitled.
  factory Entitlement.fromJson(Map<String, dynamic> data) =>
      Entitlement(entitled: data['allowed'] == true || data['entitled'] == true, reason: data['reason'] as String?);

  final bool entitled;

  /// The server's reason code when not entitled (e.g. `entitlement_required`); informational only.
  final String? reason;

  @override
  bool operator ==(Object other) => other is Entitlement && other.entitled == entitled && other.reason == reason;

  @override
  int get hashCode => Object.hash(entitled, reason);
}

abstract interface class EntitlementRepository {
  /// Throws `ApiError` when the check itself fails (network, server).
  Future<Entitlement> check();
}
