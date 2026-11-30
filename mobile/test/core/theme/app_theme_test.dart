import 'package:citurno/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('paleta', () {
    test('usa los colores de marca del design system', () {
      expect(AppTheme.primary, const Color(0xFF1A73E8));
      expect(AppTheme.success, const Color(0xFF34A853));
      expect(AppTheme.background, const Color(0xFFF8F9FA));
      expect(AppTheme.surface, const Color(0xFFFFFFFF));
      expect(AppTheme.textPrimary, const Color(0xFF202124));
      expect(AppTheme.textSecondary, const Color(0xFF5F6368));
      expect(AppTheme.border, const Color(0xFFE0E0E0));
    });
  });

  group('tema claro', () {
    final theme = AppTheme.light;

    test('el fondo del scaffold es el gris ultra claro', () {
      expect(theme.scaffoldBackgroundColor, AppTheme.background);
    });

    test('la AppBar es blanca, con texto oscuro y sin elevación', () {
      expect(theme.appBarTheme.backgroundColor, AppTheme.surface);
      expect(theme.appBarTheme.foregroundColor, AppTheme.textPrimary);
      expect(theme.appBarTheme.elevation, 0);
      expect(theme.appBarTheme.scrolledUnderElevation, 0);
    });

    test('las tarjetas son planas, con borde y radio 16', () {
      final shape = theme.cardTheme.shape! as RoundedRectangleBorder;

      expect(theme.cardTheme.elevation, 0);
      expect(shape.borderRadius, BorderRadius.circular(AppTheme.radius));
      expect(shape.side.color, AppTheme.border);
    });

    test('los botones principales usan el azul de marca', () {
      final filled = theme.filledButtonTheme.style!.backgroundColor!;
      final elevated = theme.elevatedButtonTheme.style!.backgroundColor!;

      expect(filled.resolve({}), AppTheme.primary);
      expect(elevated.resolve({}), AppTheme.primary);
    });

    test('el progreso y la navegación activa son azules', () {
      expect(theme.progressIndicatorTheme.color, AppTheme.primary);
      expect(theme.navigationBarTheme.indicatorColor, isNotNull);
    });
  });

  group('tema oscuro', () {
    final theme = AppTheme.dark;

    test('aclara el azul para mantener el contraste', () {
      expect(theme.colorScheme.primary, const Color(0xFF8AB4F8));
      expect(theme.colorScheme.primary, isNot(AppTheme.primary));
    });

    test('sigue sin elevación en tarjetas y AppBar', () {
      expect(theme.cardTheme.elevation, 0);
      expect(theme.appBarTheme.elevation, 0);
    });
  });
}
