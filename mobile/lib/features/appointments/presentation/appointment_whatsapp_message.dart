/// Mensaje de recordatorio de una cita para abrir WhatsApp.
///
/// [publicLinkLine] es el texto con el enlace de reservas del negocio (opcional).
String appointmentWhatsAppMessage({
  required String clientName,
  required String whenLabel,
  required String businessName,
  String? serviceName,
  String? publicLinkLine,
}) {
  final service = serviceName == null || serviceName.isEmpty
      ? ''
      : 'de $serviceName ';
  final message =
      'Hola $clientName, te recordamos tu cita '
      '${service}el $whenLabel en $businessName. ¡Te esperamos!';
  if (publicLinkLine == null || publicLinkLine.isEmpty) return message;
  return '$message\n\n$publicLinkLine';
}
