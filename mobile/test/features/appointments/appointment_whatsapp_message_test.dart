import 'package:citurno/features/appointments/presentation/appointment_whatsapp_message.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('mensaje de WhatsApp de la cita', () {
    test('incluye el enlace público cuando está disponible', () {
      final message = appointmentWhatsAppMessage(
        clientName: 'Marta',
        serviceName: 'Corte',
        whenLabel: 'lun 22 dic a las 10:00',
        businessName: 'Barbería El Buen Corte',
        publicLinkLine:
            'Reserva tu cita en Barbería El Buen Corte aquí: '
            'https://citurno.app/r/barberia-demo',
      );

      expect(
        message,
        contains(
          'Hola Marta, te recordamos tu cita de Corte el lun 22 dic a las '
          '10:00 en Barbería El Buen Corte. ¡Te esperamos!',
        ),
      );
      expect(message, contains('https://citurno.app/r/barberia-demo'));
    });

    test('sin enlace conserva solo el recordatorio', () {
      final message = appointmentWhatsAppMessage(
        clientName: 'Marta',
        whenLabel: 'lun 22 dic a las 10:00',
        businessName: 'Barbería El Buen Corte',
      );

      expect(
        message,
        'Hola Marta, te recordamos tu cita el lun 22 dic a las 10:00 en '
        'Barbería El Buen Corte. ¡Te esperamos!',
      );
    });
  });
}
