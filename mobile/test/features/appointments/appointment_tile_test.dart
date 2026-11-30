import 'package:citurno/core/theme/app_theme.dart';

import '../../test_helpers.dart';
import 'package:citurno/features/appointments/domain/appointment.dart';
import 'package:citurno/features/appointments/presentation/widgets/appointment_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Appointment _appointment(AppointmentStatus status) {
  return Appointment(
    id: 'a1',
    businessId: 'b1',
    clientId: 'c1',
    startsAt: DateTime(2026, 11, 30, 10),
    endsAt: DateTime(2026, 11, 30, 11),
    status: status,
    clientName: 'Ana Pérez',
    serviceName: 'Corte',
    staffName: 'Luis',
  );
}

/// Borde izquierdo de 4 px que resume el estado de la cita.
Color? _accentColor(WidgetTester tester) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byType(AppointmentTile),
          matching: find.byType(Container),
        )
        .first,
  );
  final decoration = container.decoration as BoxDecoration?;
  final border = decoration?.border as Border?;
  return border?.left.color;
}

void main() {
  testWidgets('una cita confirmada lleva el borde azul', (tester) async {
    await tester.pumpWidget(
      wrapWidget(
        theme: AppTheme.light,
        Scaffold(
          body: AppointmentTile(
            appointment: _appointment(AppointmentStatus.confirmada),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(_accentColor(tester), AppTheme.primary);
  });

  testWidgets('una cita completada lleva el borde verde', (tester) async {
    await tester.pumpWidget(
      wrapWidget(
        theme: AppTheme.light,
        Scaffold(
          body: AppointmentTile(
            appointment: _appointment(AppointmentStatus.completada),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(_accentColor(tester), AppTheme.success);
  });

  testWidgets('el borde siempre mide 4 px', (tester) async {
    await tester.pumpWidget(
      wrapWidget(
        theme: AppTheme.light,
        Scaffold(
          body: AppointmentTile(
            appointment: _appointment(AppointmentStatus.confirmada),
            onTap: () {},
          ),
        ),
      ),
    );

    final container = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(AppointmentTile),
            matching: find.byType(Container),
          )
          .first,
    );
    final border = (container.decoration! as BoxDecoration).border! as Border;

    expect(border.left.width, 4);
  });
}
