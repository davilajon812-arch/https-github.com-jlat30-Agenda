import 'package:citurno/features/quotations/domain/quotation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parsea una cotización con conceptos e instantánea del cliente', () {
    final quotation = Quotation.fromJson({
      'id': 'quote-1',
      'business_id': 'business-1',
      'client_id': null,
      'client_name': 'Cliente anterior',
      'client_phone': '50588880000',
      'title': 'Reparación',
      'notes': null,
      'status': 'enviada',
      'valid_until': '2027-01-20',
      'currency': 'NIO',
      'public_token': 'tok-publico-123',
      'total': 125.5,
      'created_at': '2026-12-20T12:00:00Z',
      'updated_at': '2026-12-20T12:00:00Z',
      'items': [
        {
          'id': 'item-1',
          'position': 0,
          'description': 'Mano de obra',
          'quantity': 2.5,
          'unit_price': 50.2,
          'total': 125.5,
        },
      ],
    });

    expect(quotation.clientId, isNull);
    expect(quotation.clientName, 'Cliente anterior');
    expect(quotation.items.single.quantity, 2.5);
    expect(quotation.items.single.total, 125.5);
    expect(quotation.validUntil, DateTime(2027, 1, 20));
    expect(quotation.publicToken, 'tok-publico-123');
  });
}
