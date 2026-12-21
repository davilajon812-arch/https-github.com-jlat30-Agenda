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
import '../domain/quotation.dart';
import 'providers/quotations_providers.dart';
import 'widgets/quotation_form_sheet.dart';

/// Detalle, envío y seguimiento de una cotización.
class QuotationDetailScreen extends ConsumerWidget {
  const QuotationDetailScreen({
    required this.quotationId,
    super.key,
    this.share,
  });

  final String quotationId;

  /// Permite comprobar el contenido compartido en las pruebas.
  final Future<void> Function(ShareParams params)? share;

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
        appBar: AppBar(title: Text(l10n.quotationDetailTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.quotationDetailTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(businessId)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((item) => item.code == 'quotations')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.quotationDetailTitle)),
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/business/features'),
                child: Text(l10n.businessFeaturesTitle),
              ),
            ),
          );
        }
        final query = (businessId: businessId, id: quotationId);
        final quotation = ref.watch(quotationProvider(query));
        return quotation.when(
          loading: () => Scaffold(
            appBar: AppBar(title: Text(l10n.quotationDetailTitle)),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: Text(l10n.quotationDetailTitle)),
            body: ErrorView(
              message: l10n.errorGeneric,
              retryLabel: l10n.commonRetry,
              onRetry: () => ref.invalidate(quotationProvider(query)),
            ),
          ),
          data: (item) => _QuotationDetail(
            quotation: item,
            businessName: membership.business.name,
            businessSlug: membership.business.slug,
            businessId: businessId,
            canManage: membership.role == 'owner' || membership.role == 'staff',
            share: share,
          ),
        );
      },
    );
  }
}

class _QuotationDetail extends ConsumerWidget {
  const _QuotationDetail({
    required this.quotation,
    required this.businessName,
    required this.businessSlug,
    required this.businessId,
    required this.canManage,
    this.share,
  });

  final Quotation quotation;
  final String businessName;
  final String businessSlug;
  final String businessId;
  final bool canManage;
  final Future<void> Function(ShareParams params)? share;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '${quotation.currency} ',
      decimalDigits: 2,
    );
    final query = (businessId: businessId, id: quotation.id);
    final isDraft = quotation.status == 'borrador';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.quotationDetailTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  quotation.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              Chip(label: Text(_quotationStatusLabel(l10n, quotation.status))),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            quotation.clientName,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(quotation.clientPhone),
          if (quotation.validUntil != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l10n.quotationValidUntil(
                  DateFormat.yMMMd(locale).format(quotation.validUntil!),
                ),
              ),
            ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                for (final item in quotation.items)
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
                    l10n.quotationTotal,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  trailing: Text(
                    money.format(quotation.total),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          if (quotation.notes != null && quotation.notes!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              l10n.quotationNotes,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(quotation.notes!),
          ],
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => _share(context, ref, l10n, money),
            icon: const Icon(Icons.share_outlined),
            label: Text(l10n.quotationShare),
          ),
          if (canManage && isDraft)
            OutlinedButton.icon(
              onPressed: () async {
                final saved = await QuotationFormSheet.show(
                  context,
                  businessId: businessId,
                  quotation: quotation,
                );
                if (saved) {
                  ref.invalidate(quotationProvider(query));
                  ref.invalidate(quotationsProvider(businessId));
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
    final actions = switch (quotation.status) {
      'borrador' => [
        ('enviada', l10n.quotationMarkSent),
        ('cancelada', l10n.quotationCancel),
      ],
      'enviada' => [
        ('aceptada', l10n.quotationMarkAccepted),
        ('rechazada', l10n.quotationMarkRejected),
        ('cancelada', l10n.quotationCancel),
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
        title: Text(l10n.quotationChangeStatus),
        content: Text(l10n.quotationConfirmStatus(label)),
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
          .updateQuotationStatus(
            businessId: query.businessId,
            quotationId: query.id,
            status: status,
          );
      ref.invalidate(quotationProvider(query));
      ref.invalidate(quotationsProvider(businessId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.quotationUpdated)));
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
    final publicToken = quotation.publicToken;
    final link = publicToken == null || publicToken.isEmpty
        ? null
        : '${ref.read(appConfigProvider).publicBase}'
              '/q/$businessSlug/$publicToken';
    final message = [
      '$businessName · ${l10n.quotationShareHeading}',
      quotation.title,
      '${l10n.quotationClient}: ${quotation.clientName}',
      '',
      for (final item in quotation.items)
        '${_quantity(item.quantity)} × ${item.description}: '
            '${money.format(item.total)}',
      '',
      '${l10n.quotationTotal}: ${money.format(quotation.total)}',
      if (quotation.validUntil != null)
        l10n.quotationValidUntil(
          DateFormat.yMMMd(
            Localizations.localeOf(context).toLanguageTag(),
          ).format(quotation.validUntil!),
        ),
      if (quotation.notes != null && quotation.notes!.isNotEmpty)
        '${l10n.quotationNotes}: ${quotation.notes}',
      if (link != null) ...['', l10n.quotationPublicLinkHint, link],
    ].join('\n');

    // El cliente solo puede aceptar la cotización cuando está enviada, así que
    // compartir un borrador lo marca como enviada antes de mandar el enlace.
    if (canManage && quotation.status == 'borrador') {
      try {
        await ref
            .read(agendaApiProvider)
            .updateQuotationStatus(
              businessId: businessId,
              quotationId: quotation.id,
              status: 'enviada',
            );
        ref.invalidate(
          quotationProvider((businessId: businessId, id: quotation.id)),
        );
        ref.invalidate(quotationsProvider(businessId));
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.errorSave)));
        }
        return;
      }
    }

    try {
      final params = ShareParams(subject: quotation.title, text: message);
      final share = this.share;
      if (share != null) {
        await share(params);
      } else {
        await SharePlus.instance.share(params);
      }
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

String _quotationStatusLabel(AppLocalizations l10n, String status) =>
    switch (status) {
      'borrador' => l10n.quotationStatusDraft,
      'enviada' => l10n.quotationStatusSent,
      'aceptada' => l10n.quotationStatusAccepted,
      'rechazada' => l10n.quotationStatusRejected,
      'cancelada' => l10n.quotationStatusCancelled,
      _ => status,
    };
