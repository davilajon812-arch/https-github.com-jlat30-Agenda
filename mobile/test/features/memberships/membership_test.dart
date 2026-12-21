import 'package:citurno/features/memberships/domain/membership.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parsea membresía y plan con su vigencia', () {
    final plan = MembershipPlan.fromJson({
      'id': 'plan-1',
      'name': 'Mensual',
      'description': null,
      'price': 500,
      'duration_days': 30,
      'is_active': true,
    });
    final membership = Membership.fromJson({
      'id': 'membership-1',
      'client_id': null,
      'client_name': 'Cliente anterior',
      'client_phone': '50588880000',
      'plan_id': plan.id,
      'plan_name': plan.name,
      'price': 500,
      'currency': 'NIO',
      'starts_on': '2026-12-01',
      'ends_on': '2026-12-30',
      'status': 'activa',
      'active': true,
      'public_token': 'tok-membresia',
    });

    expect(plan.durationDays, 30);
    expect(membership.startsOn, DateTime(2026, 12, 1));
    expect(membership.endsOn, DateTime(2026, 12, 30));
    expect(membership.active, isTrue);
    expect(membership.publicToken, 'tok-membresia');
  });
}
