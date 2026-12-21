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
import '../domain/rental.dart';
import 'providers/rentals_providers.dart';
import 'widgets/rental_form_sheet.dart';

/// Detalle, estados y enlace público de un alquiler.
class RentalDetailScreen extends ConsumerWidget {
  const RentalDetailScreen({required this.bookingId, super.key});

  final String bookingId;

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
        appBar: AppBar(title: Text(l10n.rentalDetailTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.rentalDetailTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(businessId)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((item) => item.code == 'rentals')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.rentalDetailTitle)),
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/business/features'),
                child: Text(l10n.businessFeaturesTitle),
              ),
            ),
          );
        }
        final query = (businessId: businessId, id: bookingId);
        final booking = ref.watch(rentalBookingProvider(query));
        return booking.when(
          loading: () => Scaffold(
            appBar: AppBar(title: Text(l10n.rentalDetailTitle)),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: Text(l10n.rentalDetailTitle)),
            body: ErrorView(
              message: l10n.errorGeneric,
              retryLabel: l10n.commonRetry,
              onRetry: () => ref.invalidate(rentalBookingProvider(query)),
            ),
          ),
          data: (item) => _RentalDetail(
            booking: item,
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

class _RentalDetail extends ConsumerWidget {
  const _RentalDetail({
    required this.booking,
    required this.businessName,
    required this.businessSlug,
    required this.businessId,
    required this.canManage,
  });

  final RentalBooking booking;
  final String businessName;
  final String businessSlug;
  final String businessId;
  final bool canManage;

  static const _editableStatuses = {'pendiente', 'confirmada'};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dateFormat = DateFormat.yMMMd(locale).add_Hm();
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '${booking.currency} ',
      decimalDigits: 2,
    );
    final query = (businessId: businessId, id: booking.id);
    final canEdit = _editableStatuses.contains(booking.status);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.rentalDetailTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  booking.resourceName,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              Chip(label: Text(_statusLabel(l10n, booking.status))),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(booking.clientName),
                  subtitle: Text(booking.clientPhone),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: Text(
                    l10n.rentalStartAt(dateFormat.format(booking.startsAt)),
                  ),
                  subtitle: Text(
                    l10n.rentalEndAt(dateFormat.format(booking.endsAt)),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: Text(money.format(booking.total)),
                  subtitle: Text(l10n.rentalTotal),
                ),
              ],
            ),
          ),
          if (booking.notes != null && booking.notes!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              l10n.rentalNotes,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(booking.notes!),
          ],
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => _share(context, ref, l10n, money, dateFormat),
            icon: const Icon(Icons.share_outlined),
            label: Text(l10n.rentalShare),
          ),
          if (canManage && canEdit)
            OutlinedButton.icon(
              onPressed: () async {
                final saved = await RentalFormSheet.show(
                  context,
                  businessId: businessId,
                  booking: booking,
                );
                if (saved) {
                  ref.invalidate(rentalBookingProvider(query));
                  ref.invalidate(rentalBookingsProvider(businessId));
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
    final actions = switch (booking.status) {
      'pendiente' => [
        ('confirmada', l10n.rentalMarkConfirmed),
        ('cancelada', l10n.rentalCancel),
      ],
      'confirmada' => [
        ('entregada', l10n.rentalMarkDelivered),
        ('cancelada', l10n.rentalCancel),
      ],
      'entregada' => [('devuelta', l10n.rentalMarkReturned)],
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
        title: Text(l10n.rentalChangeStatus),
        content: Text(l10n.rentalConfirmStatus(label)),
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
          .updateRentalBookingStatus(
            businessId: query.businessId,
            bookingId: query.id,
            status: status,
          );
      ref.invalidate(rentalBookingProvider(query));
      ref.invalidate(rentalBookingsProvider(businessId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.rentalUpdated)));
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
    DateFormat dateFormat,
  ) async {
    final publicToken = booking.publicToken;
    final link = publicToken == null || publicToken.isEmpty
        ? null
        : '${ref.read(appConfigProvider).publicBase}'
              '/a/$businessSlug/$publicToken';
    final message = [
      '$businessName · ${l10n.rentalShareHeading}',
      booking.resourceName,
      '${l10n.rentalClient}: ${booking.clientName}',
      l10n.rentalStartAt(dateFormat.format(booking.startsAt)),
      l10n.rentalEndAt(dateFormat.format(booking.endsAt)),
      '${l10n.rentalTotal}: ${money.format(booking.total)}',
      if (booking.notes != null && booking.notes!.isNotEmpty)
        '${l10n.rentalNotes}: ${booking.notes}',
      if (link != null) ...['', l10n.rentalPublicLinkHint, link],
    ].join('\n');

    try {
      await SharePlus.instance.share(
        ShareParams(subject: booking.resourceName, text: message),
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

String _statusLabel(AppLocalizations l10n, String status) => switch (status) {
  'pendiente' => l10n.rentalStatusPending,
  'confirmada' => l10n.rentalStatusConfirmed,
  'entregada' => l10n.rentalStatusDelivered,
  'devuelta' => l10n.rentalStatusReturned,
  'cancelada' => l10n.rentalStatusCancelled,
  _ => status,
};
