/// Resumen de cotización para listados.
class QuotationSummary {
  const QuotationSummary({
    required this.id,
    required this.clientName,
    required this.title,
    required this.status,
    required this.currency,
    required this.total,
    required this.createdAt,
    this.validUntil,
    this.publicToken,
  });

  factory QuotationSummary.fromJson(Map<String, dynamic> json) {
    return QuotationSummary(
      id: json['id'] as String,
      clientName: json['client_name'] as String,
      title: json['title'] as String,
      status: json['status'] as String,
      currency: json['currency'] as String,
      total: (json['total'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      validUntil: json['valid_until'] == null
          ? null
          : DateTime.parse(json['valid_until'] as String),
      publicToken: json['public_token'] as String?,
    );
  }

  final String id;
  final String clientName;
  final String title;
  final String status;
  final String currency;
  final double total;
  final DateTime createdAt;
  final DateTime? validUntil;

  /// Token opaco para que el cliente responda desde el enlace público.
  final String? publicToken;
}

/// Concepto individual de la cotización.
class QuotationItem {
  const QuotationItem({
    required this.id,
    required this.position,
    required this.description,
    required this.quantity,
    required this.unitPrice,
    required this.total,
  });

  factory QuotationItem.fromJson(Map<String, dynamic> json) {
    return QuotationItem(
      id: json['id'] as String,
      position: (json['position'] as num).toInt(),
      description: json['description'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      unitPrice: (json['unit_price'] as num).toDouble(),
      total: (json['total'] as num).toDouble(),
    );
  }

  final String id;
  final int position;
  final String description;
  final double quantity;
  final double unitPrice;
  final double total;
}

/// Cotización completa, incluyendo la instantánea del cliente.
class Quotation extends QuotationSummary {
  const Quotation({
    required super.id,
    required super.clientName,
    required this.clientPhone,
    required super.title,
    required super.status,
    required super.currency,
    required super.total,
    required super.createdAt,
    required this.clientId,
    required this.items,
    super.validUntil,
    super.publicToken,
    this.notes,
    this.updatedAt,
  });

  factory Quotation.fromJson(Map<String, dynamic> json) {
    return Quotation(
      id: json['id'] as String,
      clientId: json['client_id'] as String?,
      clientName: json['client_name'] as String,
      clientPhone: json['client_phone'] as String,
      title: json['title'] as String,
      notes: json['notes'] as String?,
      status: json['status'] as String,
      validUntil: json['valid_until'] == null
          ? null
          : DateTime.parse(json['valid_until'] as String),
      currency: json['currency'] as String,
      publicToken: json['public_token'] as String?,
      total: (json['total'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
      items: [
        for (final item in json['items'] as List<dynamic>)
          QuotationItem.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  final String? clientId;
  final String clientPhone;
  final String? notes;
  final DateTime? updatedAt;
  final List<QuotationItem> items;
}

/// Concepto editable enviado al backend.
class QuotationItemDraft {
  const QuotationItemDraft({
    required this.description,
    required this.quantity,
    required this.unitPrice,
  });

  final String description;
  final double quantity;
  final double unitPrice;

  Map<String, dynamic> toJson() => {
    'description': description.trim(),
    'quantity': quantity,
    'unit_price': unitPrice,
  };
}
