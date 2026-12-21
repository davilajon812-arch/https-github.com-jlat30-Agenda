import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../business/presentation/providers/business_feature_providers.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/membership.dart';
import 'membership_labels.dart';
import 'providers/memberships_providers.dart';
import 'widgets/membership_form_sheet.dart';

/// Membresías vendidas del negocio activo.
class MembershipsScreen extends ConsumerWidget {
  const MembershipsScreen({super.key});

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
        appBar: AppBar(title: Text(l10n.membershipsTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.membershipsTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(business.id)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((feature) => feature.code == 'memberships')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.membershipsTitle)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.workspace_premium_outlined, size: 52),
                    const SizedBox(height: 16),
                    Text(
                      l10n.membershipModuleDisabled,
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

        final memberships = ref.watch(membershipsProvider(business.id));
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.membershipsTitle),
            actions: [
              IconButton(
                tooltip: l10n.membershipPlansTitle,
                onPressed: () => context.push('/memberships/plans'),
                icon: const Icon(Icons.sell_outlined),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(membershipsProvider(business.id)),
            child: memberships.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ErrorView(
                message: l10n.errorGeneric,
                retryLabel: l10n.commonRetry,
                onRetry: () => ref.invalidate(membershipsProvider(business.id)),
              ),
              data: (items) => items.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 96),
                        Icon(
                          Icons.workspace_premium_outlined,
                          size: 56,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.membershipsEmpty,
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
                      itemBuilder: (context, index) => _MembershipTile(
                        membership: items[index],
                        onTap: () =>
                            context.push('/memberships/${items[index].id}'),
                      ),
                    ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final saved = await MembershipFormSheet.show(
                context,
                businessId: business.id,
              );
              if (saved) ref.invalidate(membershipsProvider(business.id));
            },
            icon: const Icon(Icons.add),
            label: Text(l10n.membershipNew),
          ),
        );
      },
    );
  }
}

class _MembershipTile extends StatelessWidget {
  const _MembershipTile({required this.membership, required this.onTap});

  final Membership membership;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dateFormat = DateFormat.yMMMd(locale);

    return ListTile(
      leading: const CircleAvatar(
        child: Icon(Icons.workspace_premium_outlined),
      ),
      title: Text(membership.planName),
      subtitle: Text(
        '${membership.clientName} · '
        '${dateFormat.format(membership.endsOn)} · '
        '${membershipStatusLabel(l10n, membership)}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
