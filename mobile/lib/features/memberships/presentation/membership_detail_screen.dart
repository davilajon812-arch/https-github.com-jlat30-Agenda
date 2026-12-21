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
import '../domain/membership.dart';
import 'membership_labels.dart';
import 'providers/memberships_providers.dart';

/// Detalle de una membresía con opción de cancelarla y compartirla.
class MembershipDetailScreen extends ConsumerWidget {
  const MembershipDetailScreen({required this.membershipId, super.key});

  final String membershipId;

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
        appBar: AppBar(title: Text(l10n.membershipDetailTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.membershipDetailTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(businessId)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((item) => item.code == 'memberships')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.membershipDetailTitle)),
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/business/features'),
                child: Text(l10n.businessFeaturesTitle),
              ),
            ),
          );
        }
        final query = (businessId: businessId, id: membershipId);
        final item = ref.watch(membershipProvider(query));
        return item.when(
          loading: () => Scaffold(
            appBar: AppBar(title: Text(l10n.membershipDetailTitle)),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: Text(l10n.membershipDetailTitle)),
            body: ErrorView(
              message: l10n.errorGeneric,
              retryLabel: l10n.commonRetry,
              onRetry: () => ref.invalidate(membershipProvider(query)),
            ),
          ),
          data: (value) => _MembershipDetail(
            membership: value,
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

class _MembershipDetail extends ConsumerWidget {
  const _MembershipDetail({
    required this.membership,
    required this.businessName,
    required this.businessSlug,
    required this.businessId,
    required this.canManage,
  });

  final Membership membership;
  final String businessName;
  final String businessSlug;
  final String businessId;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dateFormat = DateFormat.yMMMd(locale);
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '${membership.currency} ',
      decimalDigits: 2,
    );
    final query = (businessId: businessId, id: membership.id);
    final canCancel = membership.status == 'activa';

    return Scaffold(
      appBar: AppBar(title: Text(l10n.membershipDetailTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  membership.planName,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              Chip(label: Text(membershipStatusLabel(l10n, membership))),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(membership.clientName),
                  subtitle: Text(membership.clientPhone),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.event_outlined),
                  title: Text(
                    l10n.membershipStartsOn(
                      dateFormat.format(membership.startsOn),
                    ),
                  ),
                  subtitle: Text(
                    l10n.membershipValidUntil(
                      dateFormat.format(membership.endsOn),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.payments_outlined),
                  title: Text(money.format(membership.price)),
                  subtitle: Text(l10n.membershipPrice),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => _share(context, ref, l10n, money, dateFormat),
            icon: const Icon(Icons.share_outlined),
            label: Text(l10n.membershipShare),
          ),
          if (canManage && canCancel)
            TextButton(
              onPressed: () => _cancel(context, ref, l10n, query),
              child: Text(l10n.membershipCancel),
            ),
        ],
      ),
    );
  }

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ({String businessId, String id}) query,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.membershipCancel),
        content: Text(l10n.membershipCancelConfirm),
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
          .cancelMembership(
            businessId: query.businessId,
            membershipId: query.id,
          );
      ref.invalidate(membershipProvider(query));
      ref.invalidate(membershipsProvider(businessId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.membershipCancelled)));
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
    final publicToken = membership.publicToken;
    final link = publicToken == null || publicToken.isEmpty
        ? null
        : '${ref.read(appConfigProvider).publicBase}'
              '/m/$businessSlug/$publicToken';
    final message = [
      '$businessName · ${l10n.membershipShareHeading}',
      membership.planName,
      '${l10n.membershipClient}: ${membership.clientName}',
      l10n.membershipStartsOn(dateFormat.format(membership.startsOn)),
      l10n.membershipValidUntil(dateFormat.format(membership.endsOn)),
      '${l10n.membershipPrice}: ${money.format(membership.price)}',
      if (link != null) ...['', l10n.membershipPublicLinkHint, link],
    ].join('\n');

    try {
      await SharePlus.instance.share(
        ShareParams(subject: membership.planName, text: message),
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
