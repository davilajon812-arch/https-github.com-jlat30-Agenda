import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/agenda_api.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/membership.dart';
import 'providers/memberships_providers.dart';
import 'widgets/membership_plan_form_sheet.dart';

/// Catálogo de planes de membresía del negocio activo.
class MembershipPlansScreen extends ConsumerWidget {
  const MembershipPlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final membership = ref.watch(activeBusinessProvider);
    if (membership == null) {
      return Scaffold(body: Center(child: Text(l10n.errorGeneric)));
    }
    final businessId = membership.business.id;
    final currency = membership.business.currency;
    final plans = ref.watch(membershipPlansProvider(businessId));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.membershipPlansTitle)),
      body: RefreshIndicator(
        onRefresh: () async =>
            ref.invalidate(membershipPlansProvider(businessId)),
        child: plans.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ErrorView(
            message: l10n.errorGeneric,
            retryLabel: l10n.commonRetry,
            onRetry: () => ref.invalidate(membershipPlansProvider(businessId)),
          ),
          data: (items) => items.isEmpty
              ? ListView(
                  children: [
                    const SizedBox(height: 96),
                    Icon(
                      Icons.sell_outlined,
                      size: 56,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l10n.membershipPlansEmpty,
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
                  itemBuilder: (context, index) => _PlanTile(
                    plan: items[index],
                    currency: currency,
                    onEdit: () async {
                      final saved = await MembershipPlanFormSheet.show(
                        context,
                        businessId: businessId,
                        plan: items[index],
                      );
                      if (saved) {
                        ref.invalidate(membershipPlansProvider(businessId));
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
          final saved = await MembershipPlanFormSheet.show(
            context,
            businessId: businessId,
          );
          if (saved) ref.invalidate(membershipPlansProvider(businessId));
        },
        icon: const Icon(Icons.add),
        label: Text(l10n.membershipPlanNew),
      ),
    );
  }

  Future<void> _deactivate(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    String businessId,
    MembershipPlan plan,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.membershipPlanDeactivate),
        content: Text(l10n.membershipPlanDeactivateConfirm),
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
          .deactivateMembershipPlan(businessId: businessId, planId: plan.id);
      ref.invalidate(membershipPlansProvider(businessId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.membershipPlanDeactivated)));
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

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.plan,
    required this.currency,
    required this.onEdit,
    required this.onDeactivate,
  });

  final MembershipPlan plan;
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
      title: Text(plan.name),
      subtitle: Text(
        '${money.format(plan.price)} · '
        '${l10n.membershipPlanDurationHint(plan.durationDays)}',
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (value) {
          if (value == 'edit') onEdit();
          if (value == 'deactivate') onDeactivate();
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: 'edit', child: Text(l10n.commonEdit)),
          PopupMenuItem(
            value: 'deactivate',
            child: Text(l10n.membershipPlanDeactivate),
          ),
        ],
      ),
      onTap: onEdit,
    );
  }
}
