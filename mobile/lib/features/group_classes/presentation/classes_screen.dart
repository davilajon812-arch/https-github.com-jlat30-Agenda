import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../../business/presentation/providers/business_feature_providers.dart';
import '../../business/presentation/providers/business_providers.dart';
import '../domain/group_class.dart';
import 'providers/group_classes_providers.dart';
import 'widgets/class_form_sheet.dart';

/// Clases grupales del negocio activo.
class ClassesScreen extends ConsumerWidget {
  const ClassesScreen({super.key});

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
        appBar: AppBar(title: Text(l10n.classesTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.classesTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(business.id)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((feature) => feature.code == 'group_classes')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.classesTitle)),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.groups_outlined, size: 52),
                    const SizedBox(height: 16),
                    Text(l10n.classModuleDisabled, textAlign: TextAlign.center),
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

        final classes = ref.watch(groupClassesProvider(business.id));
        return Scaffold(
          appBar: AppBar(title: Text(l10n.classesTitle)),
          body: RefreshIndicator(
            onRefresh: () async =>
                ref.invalidate(groupClassesProvider(business.id)),
            child: classes.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => ErrorView(
                message: l10n.errorGeneric,
                retryLabel: l10n.commonRetry,
                onRetry: () =>
                    ref.invalidate(groupClassesProvider(business.id)),
              ),
              data: (items) => items.isEmpty
                  ? ListView(
                      children: [
                        const SizedBox(height: 96),
                        Icon(
                          Icons.groups_outlined,
                          size: 56,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.classesEmpty,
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
                      itemBuilder: (context, index) => _ClassTile(
                        groupClass: items[index],
                        onTap: () =>
                            context.push('/classes/${items[index].id}'),
                      ),
                    ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () async {
              final saved = await ClassFormSheet.show(
                context,
                businessId: business.id,
              );
              if (saved) ref.invalidate(groupClassesProvider(business.id));
            },
            icon: const Icon(Icons.add),
            label: Text(l10n.classNew),
          ),
        );
      },
    );
  }
}

class _ClassTile extends StatelessWidget {
  const _ClassTile({required this.groupClass, required this.onTap});

  final GroupClass groupClass;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dateFormat = DateFormat.yMMMd(locale).add_Hm();
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '${groupClass.currency} ',
      decimalDigits: 2,
    );

    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.groups_outlined)),
      title: Text(groupClass.name),
      subtitle: Text(
        '${dateFormat.format(groupClass.startsAt)} · '
        '${l10n.classCapacityHint(groupClass.enrolledCount, groupClass.capacity)} · '
        '${money.format(groupClass.price)}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
