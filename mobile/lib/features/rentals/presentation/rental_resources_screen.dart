import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/agenda_api.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/rental.dart';
import 'providers/rentals_providers.dart';
import 'widgets/rental_resource_form_sheet.dart';

/// Recursos alquilables del negocio activo.
class RentalResourcesScreen extends ConsumerWidget {
  const RentalResourcesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final membership = ref.watch(activeBusinessProvider);
    if (membership == null) {
      return Scaffold(body: Center(child: Text(l10n.errorGeneric)));
    }
    final businessId = membership.business.id;
    final currency = membership.business.currency;
    final resources = ref.watch(rentalResourcesProvider(businessId));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.rentalResourcesTitle)),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.invalidate(rentalResourcesProvider(businessId)),
        child: resources.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ErrorView(
            message: l10n.errorGeneric,
            retryLabel: l10n.commonRetry,
            onRetry: () => ref.invalidate(rentalResourcesProvider(businessId)),
          ),
          data: (items) => items.isEmpty
              ? ListView(
                  children: [
                    const SizedBox(height: 96),
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 56,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.rentalResourcesEmpty,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 96),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) => _ResourceTile(
                    resource: items[index],
                    currency: currency,
                    onEdit: () async {
                      final saved = await RentalResourceFormSheet.show(
                        context,
                        businessId: businessId,
                        resource: items[index],
                      );
                      if (saved) {
                        ref.invalidate(rentalResourcesProvider(businessId));
                      }
                    },
                    onDeactivate: () => _deactivate(
                      context,
                      ref,
                      l10n,
                      businessId,
                      items[index],
                    ),
                  ),
                ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final saved = await RentalResourceFormSheet.show(
            context,
            businessId: businessId,
          );
          if (saved) ref.invalidate(rentalResourcesProvider(businessId));
        },
        icon: const Icon(Icons.add),
        label: Text(l10n.rentalResourceNew),
      ),
    );
  }

  Future<void> _deactivate(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    String businessId,
    RentalResource resource,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.rentalResourceDeactivate),
        content: Text(l10n.rentalResourceDeactivateConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(agendaApiProvider)
          .deactivateRentalResource(
            businessId: businessId,
            resourceId: resource.id,
          );
      ref.invalidate(rentalResourcesProvider(businessId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.rentalResourceDeactivated)));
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
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({
    required this.resource,
    required this.currency,
    required this.onEdit,
    required this.onDeactivate,
  });

  final RentalResource resource;
  final String currency;
  final VoidCallback onEdit;
  final VoidCallback onDeactivate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '$currency ',
      decimalDigits: 2,
    );

    return ListTile(
      title: Text(resource.name),
      subtitle: Text(money.format(resource.price)),
      trailing: PopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'edit') onEdit();
          if (value == 'deactivate') onDeactivate();
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: 'edit', child: Text(l10n.commonEdit)),
          PopupMenuItem(
            value: 'deactivate',
            child: Text(l10n.rentalResourceDeactivate),
          ),
        ],
      ),
      onTap: onEdit,
    );
  }
}
