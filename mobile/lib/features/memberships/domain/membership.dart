/// Plan de membresía que vende el negocio.
class MembershipPlan {
  const MembershipPlan({
    required this.id,
    required this.name,
    required this.price,
    required this.durationDays,
    required this.isActive,
    this.description,
  });

  factory MembershipPlan.fromJson(Map<String, dynamic> json) {
    return MembershipPlan(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      price: (json['price'] as num).toDouble(),
      durationDays: (json['duration_days'] as num).toInt(),
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  final String id;
  final String name;
  final String? description;
  final double price;
  final int durationDays;
  final bool isActive;
}

/// Membresía vendida a un cliente.
class Membership {
  const Membership({
    required this.id,
    required this.clientName,
    required this.clientPhone,
    required this.planName,
    required this.price,
    required this.currency,
    required this.startsOn,
    required this.endsOn,
    required this.status,
    required this.active,
    this.clientId,
    this.planId,
    this.publicToken,
  });

  factory Membership.fromJson(Map<String, dynamic> json) {
    return Membership(
      id: json['id'] as String,
      clientId: json['client_id'] as String?,
      clientName: json['client_name'] as String,
      clientPhone: json['client_phone'] as String,
      planId: json['plan_id'] as String?,
      planName: json['plan_name'] as String,
      price: (json['price'] as num).toDouble(),
      currency: json['currency'] as String,
      startsOn: DateTime.parse(json['starts_on'] as String),
      endsOn: DateTime.parse(json['ends_on'] as String),
      status: json['status'] as String,
      active: json['active'] as bool? ?? false,
      publicToken: json['public_token'] as String?,
    );
  }

  final String id;
  final String? clientId;
  final String clientName;
  final String clientPhone;
  final String? planId;
  final String planName;
  final double price;
  final String currency;
  final DateTime startsOn;
  final DateTime endsOn;
  final String status;
  final bool active;

  /// Token opaco para consultar la vigencia desde el enlace público.
  final String? publicToken;
}
