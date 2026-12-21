import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../business/presentation/providers/business_feature_providers.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/quotation.dart';
import 'providers/quotations_providers.dart';
import 'widgets/quotation_form_sheet.dart';

/// Cotizaciones del negocio activo.
class QuotationsScreen extends ConsumerWidget {
  const QuotationsScreen({super.key});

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
        appBar: AppBar(title: Text(l10n.quotationsTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.quotationsTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(business.id)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((feature) => feature.code == 'quotations')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.quotationsTitle)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.request_quote_outlined, size: 52),
                    const SizedBox(height: 16),
                    Text(
                      l10n.quotationModuleDisabled,
                      textAlign: TextAlign.center,
                    ),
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

        final quotations = ref.watch(quotationsProvider(business.id));
        return Scaffold(
          appBar: AppBar(title: Text(l10n.quotationsTitle)),
          body: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(quotationsProvider(business.id)),
            child: quotations.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ErrorView(
                message: l10n.errorGeneric,
                retryLabel: l10n.commonRetry,
                onRetry: () => ref.invalidate(quotationsProvider(business.id)),
              ),
              data: (items) => items.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 96),
                        Icon(
                          Icons.request_quote_outlined,
                          size: 56,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.quotationsEmpty,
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
                      itemBuilder: (context, index) => _QuotationTile(
                        quotation: items[index],
                        onTap: () =>
                            context.push('/quotations/${items[index].id}'),
                      ),
                    ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final saved = await QuotationFormSheet.show(
                context,
                businessId: business.id,
              );
              if (saved) ref.invalidate(quotationsProvider(business.id));
            },
            icon: const Icon(Icons.add),
            label: Text(l10n.quotationNew),
          ),
        );
      },
    );
  }
}

class _QuotationTile extends StatelessWidget {
  const _QuotationTile({required this.quotation, required this.onTap});

  final QuotationSummary quotation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '${quotation.currency} ',
      decimalDigits: 2,
    );

    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.request_quote_outlined)),
      title: Text(quotation.title),
      subtitle: Text(
        '${quotation.clientName} · ${_statusLabel(l10n, quotation.status)}',
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(money.format(quotation.total)),
          Text(
            DateFormat.yMMMd(locale).format(quotation.createdAt),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      onTap: onTap,
    );
  }
}

String _statusLabel(AppLocalizations l10n, String status) => switch (status) {
  'borrador' => l10n.quotationStatusDraft,
  'enviada' => l10n.quotationStatusSent,
  'aceptada' => l10n.quotationStatusAccepted,
  'rechazada' => l10n.quotationStatusRejected,
  'cancelada' => l10n.quotationStatusCancelled,
  _ => status,
};
