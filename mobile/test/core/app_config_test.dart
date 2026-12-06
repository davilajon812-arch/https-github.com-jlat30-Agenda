import 'package:citurno/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppConfig', () {
    test('usa el flavor dev y el host del emulador por defecto', () {
      final config = AppConfig.fromEnvironment();

      expect(config.flavor, AppFlavor.dev);
      expect(config.isDev, isTrue);
      expect(config.apiBaseUrl, 'http://10.0.2.2:8000');
      expect(config.androidPackageName, 'com.jlaburto.citurno');
    });

    test('sin variables de compilación Supabase no está configurado', () {
      final config = AppConfig.fromEnvironment();

      expect(config.supabaseUrl, isEmpty);
      expect(config.isSupabaseConfigured, isFalse);
    });

    test('respeta el flavor indicado explícitamente', () {
      final config = AppConfig.fromEnvironment(defaultFlavor: AppFlavor.prod);

      expect(config.flavor, AppFlavor.prod);
      expect(config.isDev, isFalse);
    });

    test('sin ADMOB_TEST_DEVICE_IDS no hay dispositivos de prueba', () {
      final config = AppConfig.fromEnvironment();

      expect(config.admobTestDeviceIds, isEmpty);
    });

    test('el enlace de recuperación no depende de la Site URL', () {
      final config = AppConfig.fromEnvironment();

      expect(config.passwordResetUrl, 'https://citurno.app/restablecer');
    });

    test('el interruptor de Google apaga el botón aunque haya Client ID', () {      const conClientId = AppConfig(
        flavor: AppFlavor.prod,
        supabaseUrl: '',
        supabaseAnonKey: '',
        apiBaseUrl: '',
        googleServerClientId: '309065900074-abc.apps.googleusercontent.com',
      );
      const apagado = AppConfig(
        flavor: AppFlavor.prod,
        supabaseUrl: '',
        supabaseAnonKey: '',
        apiBaseUrl: '',
        googleServerClientId: '309065900074-abc.apps.googleusercontent.com',
        googleSignInEnabled: false,
      );

      expect(conClientId.isGoogleSignInConfigured, isTrue);
      expect(apagado.isGoogleSignInConfigured, isFalse);
    });
  });
}
