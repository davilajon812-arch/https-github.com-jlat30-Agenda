import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../business/presentation/providers/business_feature_providers.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/order.dart';
import 'providers/orders_providers.dart';
import 'widgets/order_form_sheet.dart';

/// Pedidos del negocio activo.
class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final membership = ref.watch(activeBusinessProvider);
    if (membership == null) {
      return Scaffold(body: Center(child: Text(l10n.errorGeneric)));
    }

    final business = membership.business;
    final features = ref.watch(businessFeaturesProvider(business.id));

    return features.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.ordersTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.ordersTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(business.id)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((feature) => feature.code == 'orders')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.ordersTitle)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.receipt_long_outlined, size: 52),
                    const SizedBox(height: 16),
                    Text(l10n.orderModuleDisabled, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.push('/business/features'),
                      child: Text(l10n.businessFeaturesTitle),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final orders = ref.watch(ordersProvider(business.id));
        return Scaffold(
          appBar: AppBar(title: Text(l10n.ordersTitle)),
          body: RefreshIndicator(
            onRefresh: () async => ref.invalidate(ordersProvider(business.id)),
            child: orders.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ErrorView(
                message: l10n.errorGeneric,
                retryLabel: l10n.commonRetry,
                onRetry: () => ref.invalidate(ordersProvider(business.id)),
              ),
              data: (items) => items.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 96),
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 56,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.ordersEmpty,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.only(bottom: 96),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) => _OrderTile(
                        order: items[index],
                        onTap: () => context.push('/orders/${items[index].id}'),
                      ),
                    ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final saved = await OrderFormSheet.show(
                context,
                businessId: business.id,
              );
              if (saved) ref.invalidate(ordersProvider(business.id));
            },
            icon: const Icon(Icons.add),
            label: Text(l10n.orderNew),
          ),
        );
      },
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order, required this.onTap});

  final OrderSummary order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '${order.currency} ',
      decimalDigits: 2,
    );

    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.receipt_long_outlined)),
      title: Text(order.title),
      subtitle: Text(
        '${order.clientName} · ${_statusLabel(l10n, order.status)}',
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(money.format(order.total)),
          Text(
            DateFormat.yMMMd(locale).format(order.createdAt),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

String _statusLabel(AppLocalizations l10n, String status) => switch (status) {
  'pendiente' => l10n.orderStatusPending,
  'confirmado' => l10n.orderStatusConfirmed,
  'en_preparacion' => l10n.orderStatusPreparing,
  'listo' => l10n.orderStatusReady,
  'entregado' => l10n.orderStatusDelivered,
  'cancelado' => l10n.orderStatusCancelled,
  _ => status,
};
