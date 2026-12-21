import 'package:citurno/features/business/presentation/widgets/onboarding_options.dart';
import 'package:citurno/features/business/presentation/widgets/business_form_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test_helpers.dart';

void main() {
  group('categorías de negocio', () {
    test('ofrece los códigos estables acordados', () {
      expect(industries.map((option) => option.code), [
        'beauty',
        'automotive',
        'food',
        'events',
        'sports',
        'home_services',
        'professional',
        'pets',
        'rentals',
        'other',
      ]);
    });

    test('interpreta códigos existentes sin reescribirlos', () {
      expect(industryCategoryFor('barberia'), 'beauty');
      expect(industryCategoryFor('salon_belleza'), 'beauty');
      expect(industryCategoryFor('taller_mecanico'), 'automotive');
      expect(industryCategoryFor('veterinaria'), 'pets');
      expect(industryCategoryFor('gimnasio'), 'sports');
      expect(industryCategoryFor('academia'), 'sports');
      expect(industryCategoryFor('fotografia'), 'professional');
      expect(industryCategoryFor('otro'), 'other');
      expect(industryCategoryFor('legacy_unknown'), 'other');
    });

    test('conserva el código previo si no cambió la categoría', () {
      expect(
        industryCodeForSave(
          selectedCategory: 'beauty',
          originalCode: 'barberia',
          selectionChanged: false,
          isEditing: true,
        ),
        'barberia',
      );
    });

    test('guarda el código nuevo al cambiar la categoría', () {
      expect(
        industryCodeForSave(
          selectedCategory: 'food',
          originalCode: 'barberia',
          selectionChanged: true,
          isEditing: true,
        ),
        'food',
      );
    });

    testWidgets('exige elegir categoría al registrar un negocio', (
      tester,
    ) async {
      final fieldsKey = GlobalKey<BusinessFormFieldsState>();
      await tester.pumpWidget(
        wrapWidget(
          Material(
            child: SingleChildScrollView(
              child: BusinessFormFields(key: fieldsKey),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextFormField).first, 'Café Central');

      expect(fieldsKey.currentState!.validate(), isNull);

      await tester.tap(find.byType(DropdownButtonFormField<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gastronomía').last);
      await tester.pumpAndSettle();

      expect(fieldsKey.currentState!.validate()?.industry, 'food');
    });
  });
}
