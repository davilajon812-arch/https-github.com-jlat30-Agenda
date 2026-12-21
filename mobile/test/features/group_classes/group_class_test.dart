import 'package:citurno/features/group_classes/domain/group_class.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parsea clase grupal e inscripción con su cupo', () {
    final groupClass = GroupClass.fromJson({
      'id': 'class-1',
      'name': 'Yoga',
      'description': null,
      'instructor': 'Ana',
      'starts_at': '2026-12-23T15:00:00Z',
      'ends_at': '2026-12-23T16:00:00Z',
      'capacity': 10,
      'price': 200,
      'currency': 'NIO',
      'is_active': true,
      'enrolled_count': 3,
    });
    final enrollment = ClassEnrollment.fromJson({
      'id': 'enrollment-1',
      'class_id': groupClass.id,
      'client_id': null,
      'client_name': 'Cliente anterior',
      'client_phone': '50588880000',
      'status': 'inscrita',
      'public_token': 'tok-clase',
    });

    expect(groupClass.enrolledCount, 3);
    expect(groupClass.startsAt.toUtc(), DateTime.utc(2026, 12, 23, 15));
    expect(enrollment.status, 'inscrita');
    expect(enrollment.publicToken, 'tok-clase');
  });
}
