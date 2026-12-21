import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../business/presentation/providers/business_feature_providers.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/rental.dart';
import 'providers/rentals_providers.dart';
import 'widgets/rental_form_sheet.dart';

/// Alquileres del negocio activo.
class RentalsScreen extends ConsumerWidget {
  const RentalsScreen({super.key});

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
        appBar: AppBar(title: Text(l10n.rentalsTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.rentalsTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(business.id)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((feature) => feature.code == 'rentals')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.rentalsTitle)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.meeting_room_outlined, size: 52),
                    const SizedBox(height: 16),
                    Text(
                      l10n.rentalModuleDisabled,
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

        final bookings = ref.watch(rentalBookingsProvider(business.id));
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.rentalsTitle),
            actions: [
              IconButton(
                tooltip: l10n.rentalResourcesTitle,
                onPressed: () => context.push('/rentals/resources'),
                icon: const Icon(Icons.inventory_2_outlined),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(rentalBookingsProvider(business.id)),
            child: bookings.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ErrorView(
                message: l10n.errorGeneric,
                retryLabel: l10n.commonRetry,
                onRetry: () =>
                    ref.invalidate(rentalBookingsProvider(business.id)),
              ),
              data: (items) => items.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 96),
                        Icon(
                          Icons.meeting_room_outlined,
                          size: 56,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.rentalsEmpty,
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
                      itemBuilder: (context, index) => _RentalTile(
                        booking: items[index],
                        onTap: () =>
                            context.push('/rentals/${items[index].id}'),
                      ),
                    ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final saved = await RentalFormSheet.show(
                context,
                businessId: business.id,
              );
              if (saved) ref.invalidate(rentalBookingsProvider(business.id));
            },
            icon: const Icon(Icons.add),
            label: Text(l10n.rentalNew),
          ),
        );
      },
    );
  }
}

class _RentalTile extends StatelessWidget {
  const _RentalTile({required this.booking, required this.onTap});

  final RentalBooking booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dateFormat = DateFormat.yMMMd(locale).add_Hm();

    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.meeting_room_outlined)),
      title: Text(booking.resourceName),
      subtitle: Text(
        '${booking.clientName} · ${dateFormat.format(booking.startsAt)} · '
        '${_statusLabel(l10n, booking.status)}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

String _statusLabel(AppLocalizations l10n, String status) => switch (status) {
  'pendiente' => l10n.rentalStatusPending,
  'confirmada' => l10n.rentalStatusConfirmed,
  'entregada' => l10n.rentalStatusDelivered,
  'devuelta' => l10n.rentalStatusReturned,
  'cancelada' => l10n.rentalStatusCancelled,
  _ => status,
};
