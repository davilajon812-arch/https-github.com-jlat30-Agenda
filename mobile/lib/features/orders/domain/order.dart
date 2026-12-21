/// Resumen de pedido para listados.
class OrderSummary {
  const OrderSummary({
    required this.id,
    required this.clientName,
    required this.title,
    required this.status,
    required this.currency,
    required this.total,
    required this.createdAt,
    this.publicToken,
  });

  factory OrderSummary.fromJson(Map<String, dynamic> json) {
    return OrderSummary(
      id: json['id'] as String,
      clientName: json['client_name'] as String,
      title: json['title'] as String,
      status: json['status'] as String,
      currency: json['currency'] as String,
      total: (json['total'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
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

  /// Token opaco para que el cliente siga el pedido desde el enlace público.
  final String? publicToken;
}

/// Concepto individual del pedido.
class OrderItem {
  const OrderItem({
    required this.id,
    required this.position,
    required this.description,
    required this.quantity,
    required this.unitPrice,
    required this.total,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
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

/// Pedido completo, incluyendo la instantánea del cliente.
class Order extends OrderSummary {
  const Order({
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
    super.publicToken,
    this.notes,
    this.updatedAt,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] as String,
      clientId: json['client_id'] as String?,
      clientName: json['client_name'] as String,
      clientPhone: json['client_phone'] as String,
      title: json['title'] as String,
      notes: json['notes'] as String?,
      status: json['status'] as String,
      currency: json['currency'] as String,
      publicToken: json['public_token'] as String?,
      total: (json['total'] as num).toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
      items: [
        for (final item in json['items'] as List<dynamic>)
          OrderItem.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  final String? clientId;
  final String clientPhone;
  final String? notes;
  final DateTime? updatedAt;
  final List<OrderItem> items;
}

/// Concepto editable enviado al backend.
class OrderItemDraft {
  const OrderItemDraft({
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
