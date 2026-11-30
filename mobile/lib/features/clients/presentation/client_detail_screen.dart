import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/phone_launcher.dart';
import '../../../core/utils/whatsapp_launcher.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../appointments/domain/appointment.dart';
import '../../appointments/presentation/providers/agenda_providers.dart';
import '../../appointments/presentation/widgets/status_chip.dart';
import '../../business/presentation/providers/business_providers.dart';
import './providers/clients_providers.dart';
import 'widgets/client_form_sheet.dart';

/// Ficha del cliente con historial de visitas.
class ClientDetailScreen extends ConsumerWidget {
  const ClientDetailScreen({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final membership = ref.watch(activeBusinessProvider);
    final client = ref.watch(clientProvider(clientId));

    if (membership == null) {
      return Scaffold(body: Center(child: Text(l10n.errorGeneric)));
    }

    final visitsQuery = (
      businessId: membership.business.id,
      clientId: clientId,
    );
    final visits = ref.watch(clientVisitsProvider(visitsQuery));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        title: Text(client.value?.fullName ?? l10n.appointmentClient),
        actions: [
          if (client.value != null)
            PopupMenuButton<String>(
              iconColor: Colors.white,
              onSelected: (value) async {
                final current = client.value!;
                if (value == 'edit') {
                  final saved = await ClientFormSheet.show(
                    context,
                    businessId: membership.business.id,
                    client: current,
                  );
                  if (saved != null) {
                    ref.invalidate(clientProvider(clientId));
                    ref.invalidate(clientsProvider(
                      (businessId: membership.business.id, search: ''),
                    ));
                  }
                } else if (value == 'delete') {
                  await _delete(context, ref, current.id, visitsQuery);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(value: 'edit', child: Text(l10n.commonEdit)),
                PopupMenuItem(value: 'delete', child: Text(l10n.commonDelete)),
              ],
            ),
        ],
      ),
      body: client.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          message: l10n.errorNotFound,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(clientProvider(clientId)),
        ),
        data: (data) => ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            _ClientHeader(fullName: data.fullName),
            const SizedBox(height: 12),
            Center(
              child: Text(
                data.phone,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            if (data.notes != null && data.notes!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  data.notes!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _ActionPill(
                      icon: Icons.call,
                      label: l10n.commonCall,
                      background: AppTheme.primary,
                      onPressed: () async {
                        final opened = await openPhone(data.phone);
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.errorGeneric)),
                          );
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionPill(
                      icon: Icons.chat_bubble_outline,
                      label: l10n.agendaWhatsapp,
                      background: AppTheme.success,
                      onPressed: () async {
                        final businessName = membership.business.name.isEmpty
                            ? l10n.appTitle
                            : membership.business.name;
                        final opened = await openWhatsApp(
                          phone: data.whatsappNumber,
                          message:
                              'Hola ${data.fullName}, te escribimos de $businessName.',
                        );
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.errorGeneric)),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                l10n.clientHistory,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: visits.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, _) => Text(l10n.errorGeneric),
                data: (items) => items.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          l10n.clientNoVisits,
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          for (final visit in items) _VisitTile(visit: visit),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    String id,
    ({String businessId, String clientId}) visitsQuery,
  ) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.clientDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.commonDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await ref.read(clientsRepositoryProvider).delete(id);
      ref.invalidate(clientsProvider(
        (businessId: visitsQuery.businessId, search: ''),
      ));
      if (!context.mounted) return;
      context.pop();
    } on PostgrestException catch (error) {
      if (!context.mounted) return;
      final message =
          error.code == '23503' ? l10n.clientHasVisits : l10n.errorSave;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }
}

/// Cabecera azul con esquinas inferiores redondeadas y avatar superpuesto.
class _ClientHeader extends StatelessWidget {
  const _ClientHeader({required this.fullName});

  final String fullName;

  String get _initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: 190,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            height: 140,
            width: double.infinity,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(28),
              ),
            ),
          ),
          Positioned(
            top: 92,
            child: CircleAvatar(
              radius: 46,
              backgroundColor: scheme.surface,
              child: Text(
                _initials,
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botón de acción rápida en forma de píldora.
class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.background,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color background;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: background,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size.fromHeight(48),
        shape: const StadiumBorder(),
      ),
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

class _VisitTile extends StatelessWidget {
  const _VisitTile({required this.visit});

  final Appointment visit;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: StatusChip(status: visit.status),
      title: Text(DateFormat('d MMM yyyy · HH:mm', locale).format(visit.startsAt)),
      subtitle: Text([
        if (visit.serviceName != null) visit.serviceName!,
        if (visit.staffName != null) visit.staffName!,
      ].join(' · ')),
      trailing: visit.price == null
          ? null
          : Text(visit.price!.toStringAsFixed(2)),
      onTap: () => context.push('/appointments/${visit.id}'),
    );
  }
}