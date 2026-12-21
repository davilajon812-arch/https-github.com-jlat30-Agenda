/// Clase grupal programada por el negocio.
class GroupClass {
  const GroupClass({
    required this.id,
    required this.name,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.price,
    required this.currency,
    required this.isActive,
    required this.enrolledCount,
    this.description,
    this.instructor,
  });

  factory GroupClass.fromJson(Map<String, dynamic> json) {
    return GroupClass(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      instructor: json['instructor'] as String?,
      startsAt: DateTime.parse(json['starts_at'] as String).toLocal(),
      endsAt: DateTime.parse(json['ends_at'] as String).toLocal(),
      capacity: (json['capacity'] as num).toInt(),
      price: (json['price'] as num).toDouble(),
      currency: json['currency'] as String,
      isActive: json['is_active'] as bool? ?? true,
      enrolledCount: (json['enrolled_count'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String name;
  final String? description;
  final String? instructor;
  final DateTime startsAt;
  final DateTime endsAt;
  final int capacity;
  final double price;
  final String currency;
  final bool isActive;
  final int enrolledCount;
}

/// Inscripción de un cliente a una clase grupal.
class ClassEnrollment {
  const ClassEnrollment({
    required this.id,
    required this.classId,
    required this.clientName,
    required this.clientPhone,
    required this.status,
    this.clientId,
    this.publicToken,
  });

  factory ClassEnrollment.fromJson(Map<String, dynamic> json) {
    return ClassEnrollment(
      id: json['id'] as String,
      classId: json['class_id'] as String,
      clientId: json['client_id'] as String?,
      clientName: json['client_name'] as String,
      clientPhone: json['client_phone'] as String,
      status: json['status'] as String,
      publicToken: json['public_token'] as String?,
    );
  }

  final String id;
  final String classId;
  final String? clientId;
  final String clientName;
  final String clientPhone;
  final String status;

  /// Token opaco para consultar la inscripción desde el enlace público.
  final String? publicToken;
}
