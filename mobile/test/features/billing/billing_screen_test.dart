import 'dart:async';

import 'package:citurno/core/providers/app_providers.dart';
import 'package:citurno/features/billing/data/play_billing.dart';
import 'package:citurno/features/billing/domain/plan.dart';
import 'package:citurno/features/billing/presentation/billing_screen.dart';
import 'package:citurno/features/billing/presentation/providers/billing_providers.dart';
import 'package:citurno/features/business/domain/business.dart';
import 'package:citurno/features/business/presentation/providers/business_providers.dart';
import 'package:citurno/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../test_helpers.dart';

const _business = Business(
  id: 'b1',
  name: 'Barbería Demo',
  slug: 'barberia-demo',
  countryCode: 'NI',
  currency: 'NIO',
  timezone: 'America/Managua',
);

/// Play Billing falso: el test decide qué eventos llegan por el stream.
class _FakeBilling implements PlayBilling {
  final _purchases = StreamController<List<PurchaseDetails>>.broadcast();

  void emitError() {
    final purchase = PurchaseDetails(
      productID: 'citurno_pro_mensual',
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: 'tok',
        source: 'google_play',
      ),
      transactionDate: '1',
      status: PurchaseStatus.error,
    )..error = IAPError(
        source: 'google_play',
        code: 'billingUnavailable',
        message: 'BillingResponse.billingUnavailable',
      );
    _purchases.add([purchase]);
  }

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _purchases.stream;

  @override
  Map<String, ProductDetails> get products => const {};

  @override
  ProductDetails? productFor(String? productId) => null;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> loadProducts(Iterable<String> productIds) async => false;

  @override
  Future<PurchaseStartResult> buySubscription(String productId) async =>
      PurchaseStartResult.productNotFound;

  @override
  Future<void> restore() async {}

  @override
  Future<void> complete(PurchaseDetails purchase) async {}
}

Future<_FakeBilling> _pumpBillingScreen(WidgetTester tester) async {
  final billing = _FakeBilling();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(testAppConfig()),
        playBillingProvider.overrideWithValue(billing),
        activeBusinessProvider.overrideWithValue(
          const BusinessMembership(business: _business, role: 'owner'),
        ),
        plansProvider.overrideWith((ref) async => const <Plan>[]),
        entitelementsProvider.overrideWith(
          (ref) async => null as Entitlements?,
        ),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: BillingScreen()),
      ),
    ),
  );
  await tester.pump();

  return billing;
}

void main() {
  testWidgets('un fallo de Play muestra un mensaje claro, no el código crudo',
      (tester) async {
    final billing = await _pumpBillingScreen(tester);

    billing.emitError();
    await tester.pump();

    expect(find.text('No se pudo completar la compra.'), findsOneWidget);
    expect(find.textContaining('BillingResponse'), findsNothing);
  });
}
