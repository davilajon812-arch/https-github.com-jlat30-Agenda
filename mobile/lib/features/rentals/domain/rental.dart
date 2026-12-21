/// Recurso alquilable del negocio (cancha, salón, equipo).
class RentalResource {
  const RentalResource({
    required this.id,
    required this.name,
    required this.price,
    required this.isActive,
    this.description,
  });

  factory RentalResource.fromJson(Map<String, dynamic> json) {
    return RentalResource(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      price: (json['price'] as num).toDouble(),
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  final String id;
  final String name;
  final String? description;
  final double price;
  final bool isActive;
}

/// Reserva de alquiler de un recurso.
class RentalBooking {
  const RentalBooking({
    required this.id,
    required this.resourceName,
    required this.clientName,
    required this.clientPhone,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.total,
    required this.currency,
    this.resourceId,
    this.clientId,
    this.notes,
    this.publicToken,
  });

  factory RentalBooking.fromJson(Map<String, dynamic> json) {
    return RentalBooking(
      id: json['id'] as String,
      resourceId: json['resource_id'] as String?,
      resourceName: json['resource_name'] as String,
      clientId: json['client_id'] as String?,
      clientName: json['client_name'] as String,
      clientPhone: json['client_phone'] as String,
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
      status: json['status'] as String,
      total: (json['total'] as num).toDouble(),
      currency: json['currency'] as String,
      notes: json['notes'] as String?,
      publicToken: json['public_token'] as String?,
    );
  }

  final String id;
  final String? resourceId;
  final String resourceName;
  final String? clientId;
  final String clientName;
  final String clientPhone;
  final DateTime startsAt;
  final DateTime endsAt;
  final String status;
  final double total;
  final String currency;
  final String? notes;

  /// Token opaco para consultar el alquiler desde el enlace público.
  final String? publicToken;
}
