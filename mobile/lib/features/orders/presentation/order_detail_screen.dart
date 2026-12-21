import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/agenda_api.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../business/presentation/providers/business_feature_providers.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/order.dart';
import 'providers/orders_providers.dart';
import 'widgets/order_form_sheet.dart';

/// Detalle, avance y seguimiento de un pedido.
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({required this.orderId, super.key});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final membership = ref.watch(activeBusinessProvider);
    if (membership == null) {
      return Scaffold(body: Center(child: Text(l10n.errorGeneric)));
    }

    final businessId = membership.business.id;
    final feature = ref.watch(businessFeaturesProvider(businessId));
    return feature.when(
      loading: () => Scaffold(
        appBar: AppBar(title: Text(l10n.orderDetailTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.orderDetailTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(businessId)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((item) => item.code == 'orders')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.orderDetailTitle)),
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/business/features'),
                child: Text(l10n.businessFeaturesTitle),
              ),
            ),
          );
        }
        final query = (businessId: businessId, id: orderId);
        final order = ref.watch(orderProvider(query));
        return order.when(
          loading: () => Scaffold(
            appBar: AppBar(title: Text(l10n.orderDetailTitle)),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: Text(l10n.orderDetailTitle)),
            body: ErrorView(
              message: l10n.errorGeneric,
              retryLabel: l10n.commonRetry,
              onRetry: () => ref.invalidate(orderProvider(query)),
            ),
          ),
          data: (item) => _OrderDetail(
            order: item,
            businessName: membership.business.name,
            businessSlug: membership.business.slug,
            businessId: businessId,
            canManage: membership.role == 'owner' || membership.role == 'staff',
          ),
        );
      },
    );
  }
}

class _OrderDetail extends ConsumerWidget {
  const _OrderDetail({
    required this.order,
    required this.businessName,
    required this.businessSlug,
    required this.businessId,
    required this.canManage,
  });

  final Order order;
  final String businessName;
  final String businessSlug;
  final String businessId;
  final bool canManage;

  static const _editableStatuses = {'pendiente', 'confirmado'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '${order.currency} ',
      decimalDigits: 2,
    );
    final query = (businessId: businessId, id: order.id);
    final canEdit = _editableStatuses.contains(order.status);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.orderDetailTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              Chip(label: Text(_orderStatusLabel(l10n, order.status))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            order.clientName,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(order.clientPhone),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                for (final item in order.items)
                  ListTile(
                    title: Text(item.description),
                    subtitle: Text(
                      '${_quantity(item.quantity)} × '
                      '${money.format(item.unitPrice)}',
                    ),
                    trailing: Text(money.format(item.total)),
                  ),
                const Divider(height: 1),
                ListTile(
                  title: Text(
                    l10n.orderTotal,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  trailing: Text(
                    money.format(order.total),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          if (order.notes != null && order.notes!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              l10n.orderNotes,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(order.notes!),
          ],
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => _share(context, ref, l10n, money),
            icon: const Icon(Icons.share_outlined),
            label: Text(l10n.orderShare),
          ),
          if (canManage && canEdit)
            OutlinedButton.icon(
              onPressed: () async {
                final saved = await OrderFormSheet.show(
                  context,
                  businessId: businessId,
                  order: order,
                );
                if (saved) {
                  ref.invalidate(orderProvider(query));
                  ref.invalidate(ordersProvider(businessId));
                }
              },
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.commonEdit),
            ),
          if (canManage) ..._statusActions(context, ref, l10n, query),
        ],
      ),
    );
  }

  List<Widget> _statusActions(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ({String businessId, String id}) query,
  ) {
    final actions = switch (order.status) {
      'pendiente' => [
        ('confirmado', l10n.orderMarkConfirmed),
        ('cancelado', l10n.orderCancel),
      ],
      'confirmado' => [
        ('en_preparacion', l10n.orderMarkPreparing),
        ('cancelado', l10n.orderCancel),
      ],
      'en_preparacion' => [
        ('listo', l10n.orderMarkReady),
        ('cancelado', l10n.orderCancel),
      ],
      'listo' => [
        ('entregado', l10n.orderMarkDelivered),
        ('cancelado', l10n.orderCancel),
      ],
      _ => <(String, String)>[],
    };

    return [
      for (final (nextStatus, label) in actions)
        TextButton(
          onPressed: () =>
              _changeStatus(context, ref, l10n, query, nextStatus, label),
          child: Text(label),
        ),
    ];
  }

  Future<void> _changeStatus(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ({String businessId, String id}) query,
    String status,
    String label,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.orderChangeStatus),
        content: Text(l10n.orderConfirmStatus(label)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (confirm != true || !context.mounted) return;

    try {
      await ref
          .read(agendaApiProvider)
          .updateOrderStatus(
            businessId: query.businessId,
            orderId: query.id,
            status: status,
          );
      ref.invalidate(orderProvider(query));
      ref.invalidate(ordersProvider(businessId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.orderUpdated)));
      }
    } on AgendaApiException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
      }
    }
  }

  Future<void> _share(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    NumberFormat money,
  ) async {
    final publicToken = order.publicToken;
    final link = publicToken == null || publicToken.isEmpty
        ? null
        : '${ref.read(appConfigProvider).publicBase}'
              '/p/$businessSlug/$publicToken';
    final message = [
      '$businessName · ${l10n.orderShareHeading}',
      order.title,
      '${l10n.orderClient}: ${order.clientName}',
      '',
      for (final item in order.items)
        '${_quantity(item.quantity)} × ${item.description}: '
            '${money.format(item.total)}',
      '',
      '${l10n.orderTotal}: ${money.format(order.total)}',
      if (order.notes != null && order.notes!.isNotEmpty)
        '${l10n.orderNotes}: ${order.notes}',
      if (link != null) ...['', l10n.orderPublicLinkHint, link],
    ].join('\n');

    try {
      await SharePlus.instance.share(
        ShareParams(subject: order.title, text: message),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
      }
    }
  }
}

String _quantity(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';

String _orderStatusLabel(AppLocalizations l10n, String status) =>
    switch (status) {
      'pendiente' => l10n.orderStatusPending,
      'confirmado' => l10n.orderStatusConfirmed,
      'en_preparacion' => l10n.orderStatusPreparing,
      'listo' => l10n.orderStatusReady,
      'entregado' => l10n.orderStatusDelivered,
      'cancelado' => l10n.orderStatusCancelled,
      _ => status,
    };
