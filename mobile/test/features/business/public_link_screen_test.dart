import 'package:citurno/core/config/app_config.dart';
import 'package:citurno/core/providers/app_providers.dart';
import 'package:citurno/features/billing/presentation/providers/billing_providers.dart';
import 'package:citurno/features/business/data/business_repository.dart';
import 'package:citurno/features/business/domain/business.dart';
import 'package:citurno/features/business/presentation/providers/business_providers.dart';
import 'package:citurno/features/business/presentation/public_link_screen.dart';
import 'package:citurno/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

const _business = Business(
  id: 'business-id',
  name: 'Floristería Arreglos',
  slug: 'prueba',
  countryCode: 'NI',
  currency: 'NIO',
  timezone: 'America/Managua',
);

class _BusinessRepositoryFake implements BusinessRepository {
  _BusinessRepositoryFake({this.fail = false});

  final bool fail;
  bool? requestedEnabled;

  @override
  Future<List<BusinessMembership>> fetchMemberships() async => const [];

  @override
  Future<Business> createBusiness({
    required String name,
    required String? industry,
    required String countryCode,
    required String currency,
    required String timezone,
    String? phone,
    String? address,
  }) async => throw UnimplementedError();

  @override
  Future<Business> updateBusiness({
    required String businessId,
    required String name,
    required String? industry,
    required String countryCode,
    required String currency,
    required String timezone,
    String? phone,
    String? address,
  }) async => throw UnimplementedError();

  @override
  Future<Business> setPublicBookingEnabled({
    required String businessId,
    required bool enabled,
  }) async {
    requestedEnabled = enabled;
    if (fail) throw PostgrestException(message: 'test failure');
    return const Business(
      id: 'business-id',
      name: 'Floristería Arreglos',
      slug: 'prueba',
      countryCode: 'NI',
      currency: 'NIO',
      timezone: 'America/Managua',
      publicBookingEnabled: true,
    );
  }
}

Future<void> _pumpPublicLinkScreen(
  WidgetTester tester, {
  required _BusinessRepositoryFake repository,
  required Future<void> Function(ShareParams params) share,
  bool bookingEnabled = false,
}) async {
  final business = Business(
    id: _business.id,
    name: _business.name,
    slug: _business.slug,
    countryCode: _business.countryCode,
    currency: _business.currency,
    timezone: _business.timezone,
    publicBookingEnabled: bookingEnabled,
  );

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
          BusinessMembership(business: business, role: 'owner'),
        ),
        businessRepositoryProvider.overrideWithValue(repository),
        entitelementsProvider.overrideWith((ref) async => null),
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: PublicLinkScreen(share: share),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('activa las reservas antes de compartir el enlace', (
    tester,
  ) async {
    final repository = _BusinessRepositoryFake();
    ShareParams? sharedParams;

    await _pumpPublicLinkScreen(
      tester,
      repository: repository,
      share: (params) async {
        sharedParams = params;
      },
    );

    expect(find.text('https://citurno.app/r/prueba'), findsOneWidget);
    await tester.tap(find.text('Compartir'));
    await tester.pumpAndSettle();

    expect(repository.requestedEnabled, isTrue);
    expect(sharedParams?.text, contains('https://citurno.app/r/prueba'));
  });

  testWidgets('no comparte si no pudo activar las reservas', (tester) async {
    final repository = _BusinessRepositoryFake(fail: true);
    var shareCalls = 0;

    await _pumpPublicLinkScreen(
      tester,
      repository: repository,
      share: (_) async {
        shareCalls++;
      },
    );

    await tester.tap(find.text('Compartir'));
    await tester.pumpAndSettle();

    expect(repository.requestedEnabled, isTrue);
    expect(shareCalls, 0);
    expect(find.text('No se pudo guardar. Intenta de nuevo.'), findsOneWidget);
  });

  testWidgets('si ya está activo comparte sin modificarlo', (tester) async {
    final repository = _BusinessRepositoryFake();
    var shareCalls = 0;

    await _pumpPublicLinkScreen(
      tester,
      repository: repository,
      share: (_) async {
        shareCalls++;
      },
      bookingEnabled: true,
    );

    await tester.tap(find.text('Compartir'));
    await tester.pumpAndSettle();

    expect(repository.requestedEnabled, isNull);
    expect(shareCalls, 1);
  });
}
