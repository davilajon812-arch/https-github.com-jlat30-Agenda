import 'dart:async';
import 'dart:convert';

import 'package:citurno/core/api/agenda_api.dart';
import 'package:citurno/core/providers/app_providers.dart';
import 'package:citurno/features/billing/data/play_billing.dart';
import 'package:citurno/features/billing/domain/plan.dart';
import 'package:citurno/features/billing/presentation/providers/billing_providers.dart';
import 'package:citurno/features/billing/presentation/purchase_sync.dart';
import 'package:citurno/features/business/domain/business.dart';
import 'package:citurno/features/business/presentation/providers/business_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _business = Business(
  id: 'b1',
  name: 'Barbería Demo',
  slug: 'barberia-demo',
  countryCode: 'NI',
  currency: 'NIO',
  timezone: 'America/Managua',
);

final _membership = const BusinessMembership(business: _business, role: 'owner');

Entitlements _proPlan() {
  return Entitlements.fromJson({
    'business_id': 'b1',
    'plan': {'id': 'pro', 'name': 'Pro', 'features': {'ads': false}},
    'status': 'active',
    'source': 'play',
    'auto_renewing': true,
    'current_period_end': null,
    'product_id': 'citurno_pro_mensual',
    'usage': {
      'staff_count': 1,
      'appointments_this_month': 1,
      'messages_this_month': 0,
    },
    'remaining': {
      'staff': null,
      'appointments_per_month': null,
      'messages_per_month': 0,
    },
    'upgrade_to': null,
  });
}

/// API falsa: cuenta las verificaciones y decide si funcionan.
class _FakeAgendaApi extends AgendaApi {
  _FakeAgendaApi({required super.supabaseClient})
      : super(baseUrl: 'https://api.test');

  bool fails = false;
  int verifyCalls = 0;
  String? lastToken;

  @override
  Future<List<Plan>> plans() async => const [
        Plan(id: 'free', name: 'Gratis'),
        Plan(id: 'pro', name: 'Pro', playProductId: 'citurno_pro_mensual'),
      ];

  @override
  Future<Entitlements> verifyPurchase({
    required String businessId,
    required String productId,
    required String purchaseToken,
  }) async {
    verifyCalls++;
    lastToken = purchaseToken;
    if (fails) {
      throw AgendaApiException('La compra no existe en Google Play', statusCode: 404);
    }
    return _proPlan();
  }
}

/// Play Billing falso: el test decide qué eventos llegan por el stream.
class _FakeBilling implements PlayBilling {
  final _purchases = StreamController<List<PurchaseDetails>>.broadcast();
  int restoreCalls = 0;
  final List<String> completed = [];

  /// Productos que la app pidió precargar.
  final List<String> loadedIds = [];

  void emit(PurchaseDetails purchase) => _purchases.add([purchase]);

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _purchases.stream;

  @override
  Map<String, ProductDetails> get products => const {};

  @override
  ProductDetails? productFor(String? productId) => null;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> loadProducts(Iterable<String> productIds) async {
    loadedIds.addAll(productIds);
    return false;
  }

  @override
  Future<PurchaseStartResult> buySubscription(String productId) async =>
      PurchaseStartResult.unavailable;

  @override
  Future<void> restore() async => restoreCalls++;

  @override
  Future<void> complete(PurchaseDetails purchase) async {
    completed.add(purchase.productID);
  }
}

PurchaseDetails _purchase({
  String token = 'tok-1',
  PurchaseStatus status = PurchaseStatus.purchased,
  IAPError? error,
}) {
  return PurchaseDetails(
    productID: 'citurno_pro_mensual',
    verificationData: PurchaseVerificationData(
      localVerificationData: '{}',
      serverVerificationData: token,
      source: 'google_play',
    ),
    transactionDate: '1',
    status: status,
  )..error = error;
}

Future<_FakeBilling> _pump(WidgetTester tester, _FakeAgendaApi api) async {
  final billing = _FakeBilling();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        playBillingProvider.overrideWithValue(billing),
        agendaApiProvider.overrideWithValue(api),
        activeBusinessProvider.overrideWithValue(_membership),
      ],
      child: const MaterialApp(
        home: PurchaseSync(child: Scaffold(body: SizedBox.shrink())),
      ),
    ),
  );
  await tester.pump();
  return billing;
}

void main() {
  late SupabaseClient supabase;

  setUpAll(() {
    supabase = SupabaseClient('https://proyecto.supabase.co', 'anon-key');
  });

  testWidgets('al iniciar recupera las compras sin confirmar', (tester) async {
    final billing = await _pump(tester, _FakeAgendaApi(supabaseClient: supabase));

    expect(
      billing.restoreCalls,
      1,
      reason: 'sin esto una compra interrumpida queda sin confirmar y se reembolsa',
    );
  });

  testWidgets('al iniciar deja precargado el producto de Play', (tester) async {
    final billing = await _pump(tester, _FakeAgendaApi(supabaseClient: supabase));
    await tester.pumpAndSettle();

    expect(
      billing.loadedIds,
      ['citurno_pro_mensual'],
      reason: 'así la pantalla de Planes abre con el precio ya resuelto',
    );
  });

  testWidgets('una compra cobrada se verifica y recién entonces se completa',
      (tester) async {
    final api = _FakeAgendaApi(supabaseClient: supabase);
    final billing = await _pump(tester, api);

    billing.emit(_purchase());
    await tester.pumpAndSettle();

    expect(api.verifyCalls, 1);
    expect(api.lastToken, 'tok-1');
    expect(billing.completed, ['citurno_pro_mensual']);
  });

  testWidgets('si la verificación falla la compra NO se completa', (tester) async {
    final api = _FakeAgendaApi(supabaseClient: supabase)..fails = true;
    final billing = await _pump(tester, api);

    billing.emit(_purchase());
    await tester.pumpAndSettle();

    expect(api.verifyCalls, 1);
    expect(billing.completed, isEmpty);
  });

  testWidgets('una compra sin token no se envía al backend', (tester) async {
    final api = _FakeAgendaApi(supabaseClient: supabase);
    final billing = await _pump(tester, api);

    billing.emit(_purchase(token: ''));
    await tester.pumpAndSettle();

    expect(api.verifyCalls, 0);
    expect(billing.completed, isEmpty);
  });

  testWidgets('una compra pendiente con token se verifica y se reconoce',
      (tester) async {
    final api = _FakeAgendaApi(supabaseClient: supabase);
    final billing = await _pump(tester, api);

    // Play deja las suscripciones de prueba en "pending" hasta el reconocimiento.
    billing.emit(_purchase(status: PurchaseStatus.pending));
    await tester.pumpAndSettle();

    expect(api.verifyCalls, 1);
    expect(billing.completed, ['citurno_pro_mensual']);
  });

  testWidgets('si la pendiente no está vigente se queda esperando a Google',
      (tester) async {
    final api = _FakeAgendaApi(supabaseClient: supabase)..fails = true;
    final billing = await _pump(tester, api);

    billing.emit(_purchase(status: PurchaseStatus.pending));
    await tester.pumpAndSettle();

    expect(api.verifyCalls, 1);
    expect(billing.completed, isEmpty);
  });

  test('un fallo de Play deja un mensaje claro, no el código crudo', () {
    final container = ProviderContainer(
      overrides: [
        agendaApiProvider.overrideWithValue(_FakeAgendaApi(supabaseClient: supabase)),
      ],
    );
    addTearDown(container.dispose);

    container.read(purchaseControllerProvider.notifier).markPlayError();

    final state = container.read(purchaseControllerProvider);
    expect(state.error, isNotNull);
    expect(state.error, isNot(contains('BillingResponse')));
    expect(state.processing, isFalse);
  });

  test('una petición que no responde falla por tiempo', () async {
    final api = AgendaApi(
      baseUrl: 'https://api.test',
      supabaseClient: supabase,
      httpClient: _SilentClient(),
      timeout: const Duration(milliseconds: 50),
    );

    await expectLater(
      api.plans(),
      throwsA(
        isA<AgendaApiException>()
            .having((error) => error.statusCode, 'statusCode', 408),
      ),
    );
  });
}

/// Cliente HTTP que nunca responde, para probar el límite de tiempo.
class _SilentClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return Future<http.StreamedResponse>.delayed(
      const Duration(seconds: 5),
      () => http.StreamedResponse(Stream.value(utf8.encode('[]')), 200),
    );
  }
}
