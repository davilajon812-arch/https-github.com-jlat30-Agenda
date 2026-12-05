import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../../core/providers/app_providers.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/plan.dart';
import 'providers/billing_providers.dart';

/// Escucha la cola de compras de Play durante toda la sesión.
///
/// Vive por encima de las pestañas para que ninguna compra se pierda si el
/// usuario vuelve del diálogo de pago en otra pantalla, y para recuperar las
/// compras que quedaron sin confirmar: Play reembolsa a los 3 días las
/// suscripciones que la app no reconoce.
class PurchaseSync extends ConsumerStatefulWidget {
  const PurchaseSync({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PurchaseSync> createState() => _PurchaseSyncState();
}

class _PurchaseSyncState extends ConsumerState<PurchaseSync> {
  StreamSubscription<List<PurchaseDetails>>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = ref.read(playBillingProvider).purchaseStream.listen(
          _onPurchases,
          onError: (Object error) => debugPrint('Play Billing stream: $error'),
        );
    WidgetsBinding.instance.addPostFrameCallback((_) => _startBilling());
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// Recupera compras sin confirmar y deja el precio de los planes cacheado.
  ///
  /// El catálogo de planes se pide en paralelo (es HTTP al backend) pero la
  /// consulta a Play va después del `restore`: ambas usan el mismo cliente de
  /// facturación y se turnan, así que lanzarlas juntas solo las frena.
  Future<void> _startBilling() async {
    final plans = ref.read(plansProvider.future).then<List<Plan>?>(
          (value) => value,
          onError: (Object error) {
            debugPrint('Play Billing planes: $error');
            return null;
          },
        );
    await _recoverPending();
    await _warmProducts(plans);
  }

  /// Pregunta a Play por compras sin confirmar; llegan por el stream.
  Future<void> _recoverPending() async {
    try {
      await ref.read(playBillingProvider).restore();
    } catch (error) {
      // Sin Play Store o sin red: se reintenta en la próxima apertura.
      debugPrint('Play Billing restore: $error');
    }
  }

  /// Deja cacheados los productos de Play para que la pantalla de Planes abra
  /// con el precio ya resuelto en vez de esperar a la tienda.
  Future<void> _warmProducts(Future<List<Plan>?> plans) async {
    final loaded = await plans;
    if (loaded == null) return;
    final ids =
        loaded.map((plan) => plan.playProductId).whereType<String>().toSet();
    if (ids.isEmpty) return;
    try {
      await ref.read(playBillingProvider).loadProducts(ids);
    } catch (error) {
      debugPrint('Play Billing productos: $error');
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    final membership = ref.read(activeBusinessProvider);
    if (membership == null) return;

    final billing = ref.read(playBillingProvider);
    final controller = ref.read(purchaseControllerProvider.notifier);

    for (final purchase in purchases) {
      final token = purchase.verificationData.serverVerificationData;
      debugPrint(
        'Play Billing: ${purchase.productID} status=${purchase.status.name} '
        'token=${token.isEmpty ? 'vacio' : 'ok'}',
      );

      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          if (token.isEmpty) {
            debugPrint('Play Billing: ${purchase.productID} sin token');
            controller.markVerificationFailed();
            continue;
          }
          await controller.verifyAndComplete(
            businessId: membership.business.id,
            productId: purchase.productID,
            purchaseToken: token,
            complete: () => billing.complete(purchase),
          );
        case PurchaseStatus.pending:
          // Play deja las suscripciones de prueba pendientes hasta que la app
          // las reconoce. Si el backend confirma que está vigente, se activa;
          // si de verdad falta el pago, se queda esperando a Google.
          if (token.isEmpty) {
            controller.markPaymentPending();
            continue;
          }
          final verified = await controller.verifyAndComplete(
            businessId: membership.business.id,
            productId: purchase.productID,
            purchaseToken: token,
            complete: () => billing.complete(purchase),
          );
          if (!verified) controller.markPaymentPending();
        case PurchaseStatus.error:
          final failure = purchase.error;
          if (failure != null) {
            debugPrint('Play Billing: ${failure.code} — ${failure.message}');
          }
          controller.markPlayError();
        case PurchaseStatus.canceled:
          break;
      }
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
