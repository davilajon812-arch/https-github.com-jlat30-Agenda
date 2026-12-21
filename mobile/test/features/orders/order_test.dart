import 'package:citurno/features/orders/domain/order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parsea un pedido con conceptos y token público', () {
    final order = Order.fromJson({
      'id': 'order-1',
      'business_id': 'business-1',
      'client_id': null,
      'client_name': 'Cliente anterior',
      'client_phone': '50588880000',
      'title': 'Pedido para llevar',
      'notes': 'Sin cebolla',
      'status': 'en_preparacion',
      'currency': 'NIO',
      'public_token': 'tok-pedido-123',
      'total': 240,
      'created_at': '2026-12-20T12:00:00Z',
      'updated_at': '2026-12-20T12:05:00Z',
      'items': [
        {
          'id': 'item-1',
          'position': 0,
          'description': 'Hamburguesa',
          'quantity': 2,
          'unit_price': 120,
          'total': 240,
        },
      ],
    });

    expect(order.clientId, isNull);
    expect(order.status, 'en_preparacion');
    expect(order.publicToken, 'tok-pedido-123');
    expect(order.items.single.description, 'Hamburguesa');
    expect(order.items.single.total, 240);
  });
}
