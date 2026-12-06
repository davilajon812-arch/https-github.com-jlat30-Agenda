import 'package:citurno/features/auth/data/auth_repository.dart';
import 'package:citurno/features/auth/presentation/auth_error_messages.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../test_helpers.dart';

void main() {
  final l10n = spanishLocalizations();

  test('un correo ya registrado invita a entrar con contraseña', () {
    expect(
      authErrorMessage(l10n, const GoogleSignInEmailInUse()),
      l10n.authGoogleEmailExists,
    );
  });

  test('un idToken ausente se reporta como Google no disponible', () {
    expect(
      authErrorMessage(l10n, const GoogleSignInTokenUnavailable()),
      l10n.authGoogleUnavailable,
    );
  });

  test('una cuenta que ya existe invita a entrar, no a esperar un correo', () {
    // Supabase devuelve 200 sin sesión y sin identidades cuando el correo ya
    // está registrado; sin este caso el usuario esperaría un correo que nunca
    // se envía.
    expect(
      authErrorMessage(l10n, const EmailAlreadyRegistered()),
      l10n.errorEmailInUse,
    );
  });

  test('el límite de correos de Supabase se explica, no se oculta', () {
    // Durante una prueba cerrada varios registros seguidos disparan el límite
    // del servidor de correo y el usuario debe saber que basta con esperar.
    expect(
      authErrorMessage(
        l10n,
        const AuthException(
          'email rate limit exceeded',
          code: 'over_email_send_rate_limit',
          statusCode: '429',
        ),
      ),
      l10n.errorTooManyAttempts,
    );
  });

  test('un 429 sin código también se reconoce como límite', () {
    expect(
      authErrorMessage(
        l10n,
        const AuthException('Too many requests', statusCode: '429'),
      ),
      l10n.errorTooManyAttempts,
    );
  });
}
