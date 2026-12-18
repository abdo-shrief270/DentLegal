/// Whether the signed-in doctor may use Dental Consent (DENTAL_CONSENT_PLAN.md §3.4): `GET /dc/entitlement`.
class Entitlement {
  const Entitlement({required this.entitled, this.reason});

  /// `{"entitled": bool, "reason": string|null}`, the `data` of the response. A missing or non-boolean
  /// `entitled` counts as not entitled.
  factory Entitlement.fromJson(Map<String, dynamic> data) => Entitlement(entitled: data['entitled'] == true, reason: data['reason'] as String?);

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
