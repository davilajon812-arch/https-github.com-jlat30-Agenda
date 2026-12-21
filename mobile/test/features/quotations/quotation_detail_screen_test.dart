import 'package:citurno/core/api/agenda_api.dart';
import 'package:citurno/core/config/app_config.dart';
import 'package:citurno/core/providers/app_providers.dart';
import 'package:citurno/features/business/domain/business.dart';
import 'package:citurno/features/business/domain/business_feature.dart';
import 'package:citurno/features/business/presentation/providers/business_providers.dart';
import 'package:citurno/features/quotations/domain/quotation.dart';
import 'package:citurno/features/quotations/presentation/quotation_detail_screen.dart';
import 'package:citurno/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

const _business = Business(
  id: 'business-id',
  name: 'Floristería Arreglos',
  slug: 'prueba',
  countryCode: 'NI',
  currency: 'NIO',
  timezone: 'America/Managua',
);

Quotation _quotation(String status) => Quotation(
  id: 'quote-id',
  clientId: null,
  clientName: 'Ana Lopez',
  clientPhone: '50588881234',
  title: 'Ramo de prueba',
  status: status,
  currency: 'NIO',
  publicToken: 'tok-publico-123',
  total: 150,
  createdAt: DateTime(2026, 12, 20, 12),
  items: const [
    QuotationItem(
      id: 'item-1',
      position: 0,
      description: 'Ramo de prueba QA',
      quantity: 1,
      unitPrice: 150,
      total: 150,
    ),
  ],
);

class _FakeAgendaApi extends AgendaApi {
  _FakeAgendaApi(
    SupabaseClient supabase,
    this.current, {
    this.failStatusChange = false,
  }) : super(baseUrl: 'https://api.test', supabaseClient: supabase);

  Quotation current;
  final bool failStatusChange;
  final List<String> statusChanges = [];

  @override
  Future<BusinessFeatures> businessFeatures(String businessId) async =>
      const BusinessFeatures(
        businessId: 'business-id',
        planId: 'free',
        configured: true,
        features: [
          BusinessFeature(
            code: 'quotations',
            enabled: true,
            includedInPlan: true,
            recommended: false,
            core: false,
            implemented: true,
          ),
        ],
      );

  @override
  Future<Quotation> quotation({
    required String businessId,
    required String quotationId,
  }) async => current;

  @override
  Future<List<QuotationSummary>> quotations(String businessId) async =>
      const [];

  @override
  Future<Quotation> updateQuotationStatus({
    required String businessId,
    required String quotationId,
    required String status,
  }) async {
    statusChanges.add(status);
    if (failStatusChange) {
      throw AgendaApiException('No se pudo guardar.');
    }
    current = _quotation(status);
    return current;
  }
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required _FakeAgendaApi api,
  required Future<void> Function(ShareParams params) share,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(
            flavor: AppFlavor.prod,
            supabaseUrl: 'https://example.supabase.co',
            supabaseAnonKey: 'anon',
            apiBaseUrl: 'https://agendapro-api-469f.onrender.com',
            publicBaseUrl: 'https://citurno.app',
          ),
        ),
        activeBusinessProvider.overrideWithValue(
          const BusinessMembership(business: _business, role: 'owner'),
        ),
        agendaApiProvider.overrideWithValue(api),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: QuotationDetailScreen(quotationId: 'quote-id', share: share),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapShare(WidgetTester tester) async {
  final button = find.text('Compartir cotización');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  late SupabaseClient supabase;

  setUpAll(() {
    supabase = SupabaseClient('https://proyecto.supabase.co', 'anon-key');
  });

  testWidgets(
    'compartir un borrador lo marca como enviada antes de compartir',
    (tester) async {
      final api = _FakeAgendaApi(supabase, _quotation('borrador'));
      ShareParams? shared;

      await _pumpDetail(
        tester,
        api: api,
        share: (params) async {
          shared = params;
        },
      );

      await _tapShare(tester);

      expect(api.statusChanges, ['enviada']);
      expect(
        shared?.text,
        contains('https://citurno.app/q/prueba/tok-publico-123'),
      );
      expect(find.text('Enviada'), findsOneWidget);
    },
  );

  testWidgets('una cotización ya enviada se comparte sin tocar el estado', (
    tester,
  ) async {
    final api = _FakeAgendaApi(supabase, _quotation('enviada'));
    var shareCalls = 0;

    await _pumpDetail(
      tester,
      api: api,
      share: (_) async {
        shareCalls++;
      },
    );

    await _tapShare(tester);

    expect(api.statusChanges, isEmpty);
    expect(shareCalls, 1);
  });

  testWidgets('si no se puede marcar como enviada no se comparte', (
    tester,
  ) async {
    final api = _FakeAgendaApi(
      supabase,
      _quotation('borrador'),
      failStatusChange: true,
    );
    var shareCalls = 0;

    await _pumpDetail(
      tester,
      api: api,
      share: (_) async {
        shareCalls++;
      },
    );

    await _tapShare(tester);

    expect(api.statusChanges, ['enviada']);
    expect(shareCalls, 0);
    expect(find.text('No se pudo guardar. Intenta de nuevo.'), findsOneWidget);
  });
}
