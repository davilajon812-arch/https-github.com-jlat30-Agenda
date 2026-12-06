import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// El usuario tenía una cuenta creada con correo y contraseña; Google no se
/// enlaza solo para evitar que alguien entre a una cuenta ajena.
class GoogleSignInEmailInUse implements Exception {
  const GoogleSignInEmailInUse();
}

/// Google autenticó al usuario pero no devolvió idToken (configuración
/// incompleta del proyecto).
class GoogleSignInTokenUnavailable implements Exception {
  const GoogleSignInTokenUnavailable();
}

/// El correo ya tiene cuenta. Supabase no lo dice explícitamente (protección
/// de enumeración), pero devuelve un usuario sin identidades.
class EmailAlreadyRegistered implements Exception {
  const EmailAlreadyRegistered();
}

/// Operaciones de autenticación contra Supabase Auth.
class AuthRepository {
  AuthRepository(this._client, {String? passwordResetUrl})
      : _passwordResetUrl = passwordResetUrl;

  /// `initialize()` debe ocurrir una sola vez por proceso.
  static Future<void>? _googleInitialization;

  final SupabaseClient _client;

  /// Destino del enlace de recuperación; vacío usa la Site URL del proyecto.
  final String? _passwordResetUrl;

  Session? get currentSession => _client.auth.currentSession;

  User? get currentUser => _client.auth.currentUser;

  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Inicia sesión con la cuenta de Google del teléfono.
  ///
  /// Devuelve `false` si el usuario cerró el selector de cuentas (no es un
  /// error que merezca un mensaje). La cuenta creada aquí queda sin negocio:
  /// `AppGate` manda al onboarding igual que con el registro por correo.
  Future<bool> signInWithGoogle({required String serverClientId}) async {
    final googleSignIn = GoogleSignIn.instance;

    try {
      await (_googleInitialization ??=
          googleSignIn.initialize(serverClientId: serverClientId));
    } catch (_) {
      // Un fallo de configuración no debe quedar cacheado: el siguiente
      // intento vuelve a inicializar.
      _googleInitialization = null;
      rethrow;
    }

    final GoogleSignInAccount account;
    try {
      account = await googleSignIn.authenticate();
    } on GoogleSignInException catch (error) {
      // El código y la descripción distinguen "el usuario cerró el selector"
      // de "el cliente OAuth no autoriza este paquete/firma", que Credential
      // Manager también entrega como cancelación.
      debugPrint('Google Sign-In: ${error.code} — ${error.description}');
      if (error.code == GoogleSignInExceptionCode.canceled) return false;
      rethrow;
    }

    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const GoogleSignInTokenUnavailable();
    }

    try {
      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      );
    } on AuthException catch (error) {
      if (_isExistingAccount(error)) throw const GoogleSignInEmailInUse();
      rethrow;
    }

    return true;
  }

  /// Supabase rechaza el idToken de Google cuando ese correo ya tiene cuenta
  /// con contraseña y el enlazado automático está apagado.
  bool _isExistingAccount(AuthException error) {
    final code = (error.code ?? '').toLowerCase();
    final message = error.message.toLowerCase();
    return code == 'email_exists' ||
        code == 'identity_already_exists' ||
        message.contains('already registered') ||
        message.contains('already exists') ||
        message.contains('already linked');
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String locale = 'es',
  }) async {
    final response = await _client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {
        'full_name': fullName.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        'locale': locale,
      },
    );

    // Con la protección de enumeración activada, Supabase responde 200 sin
    // sesión cuando el correo ya existe, para no revelar qué cuentas hay. La
    // única señal es que el usuario vuelve sin identidades: sin esto la app
    // diría "revisa tu correo" a alguien que ya tiene cuenta.
    final identities = response.user?.identities;
    if (identities != null && identities.isEmpty) {
      throw const EmailAlreadyRegistered();
    }
  }

  Future<void> sendPasswordReset(String email) async {
    await _client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: _passwordResetUrl,
    );
  }

  Future<void> signOut() async {
    // Sin esto el teléfono recuerda la cuenta elegida y el próximo "Continuar
    // con Google" entra directo, sin dejar cambiar de cuenta.
    if (_googleInitialization != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Cerrar la sesión local de Google nunca debe impedir salir de la app.
      }
    }
    await _client.auth.signOut();
  }
}
