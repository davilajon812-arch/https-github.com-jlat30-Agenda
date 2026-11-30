import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Abre el marcador del teléfono con el número dado.
///
/// Devuelve `false` si el número no es válido o el dispositivo no puede
/// manejar el intent (tablet sin telefonía, emulador sin app de teléfono).
Future<bool> openPhone(String phone) async {
  final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  if (digits.isEmpty) return false;

  final uri = Uri(scheme: 'tel', path: digits);

  try {
    return await launchUrl(uri);
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  } on SocketException {
    return false;
  }
}
