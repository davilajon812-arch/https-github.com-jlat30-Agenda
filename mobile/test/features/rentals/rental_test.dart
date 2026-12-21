import 'package:citurno/features/rentals/domain/rental.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parsea recurso y alquiler con sus fechas', () {
    final resource = RentalResource.fromJson({
      'id': 'resource-1',
      'name': 'Cancha 1',
      'description': null,
      'price': 300,
      'is_active': true,
    });
    final booking = RentalBooking.fromJson({
      'id': 'booking-1',
      'resource_id': resource.id,
      'resource_name': resource.name,
      'client_id': null,
      'client_name': 'Cliente anterior',
      'client_phone': '50588880000',
      'starts_at': '2026-12-22T15:00:00Z',
      'ends_at': '2026-12-22T17:00:00Z',
      'status': 'confirmada',
      'total': 300,
      'currency': 'NIO',
      'notes': 'Llevar balón',
      'public_token': 'tok-alquiler',
    });

    expect(resource.price, 300);
    expect(booking.resourceName, 'Cancha 1');
    expect(booking.startsAt.toUtc(), DateTime.utc(2026, 12, 22, 15));
    expect(booking.endsAt.toUtc(), DateTime.utc(2026, 12, 22, 17));
    expect(booking.status, 'confirmada');
    expect(booking.publicToken, 'tok-alquiler');
  });
}
