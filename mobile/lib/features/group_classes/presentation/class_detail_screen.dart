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
import '../domain/group_class.dart';
import 'providers/group_classes_providers.dart';
import 'widgets/class_form_sheet.dart';
import 'widgets/enrollment_form_sheet.dart';

/// Detalle de una clase grupal con sus inscripciones.
class ClassDetailScreen extends ConsumerWidget {
  const ClassDetailScreen({required this.classId, super.key});

  final String classId;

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
        appBar: AppBar(title: Text(l10n.classDetailTitle)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        appBar: AppBar(title: Text(l10n.classDetailTitle)),
        body: ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(businessId)),
        ),
      ),
      data: (config) {
        final enabled = config.features
            .firstWhere((item) => item.code == 'group_classes')
            .enabled;
        if (!enabled) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.classDetailTitle)),
            body: Center(
              child: FilledButton(
                onPressed: () => context.push('/business/features'),
                child: Text(l10n.businessFeaturesTitle),
              ),
            ),
          );
        }
        final query = (businessId: businessId, id: classId);
        final groupClass = ref.watch(groupClassProvider(query));
        return groupClass.when(
          loading: () => Scaffold(
            appBar: AppBar(title: Text(l10n.classDetailTitle)),
            body: const Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => Scaffold(
            appBar: AppBar(title: Text(l10n.classDetailTitle)),
            body: ErrorView(
              message: l10n.errorGeneric,
              retryLabel: l10n.commonRetry,
              onRetry: () => ref.invalidate(groupClassProvider(query)),
            ),
          ),
          data: (item) => _ClassDetail(
            groupClass: item,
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

class _ClassDetail extends ConsumerWidget {
  const _ClassDetail({
    required this.groupClass,
    required this.businessName,
    required this.businessSlug,
    required this.businessId,
    required this.canManage,
  });

  final GroupClass groupClass;
  final String businessName;
  final String businessSlug;
  final String businessId;
  final bool canManage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dateFormat = DateFormat.yMMMd(locale).add_Hm();
    final money = NumberFormat.currency(
      locale: locale,
      symbol: '${groupClass.currency} ',
      decimalDigits: 2,
    );
    final query = (businessId: businessId, id: groupClass.id);
    final enrollQuery = (businessId: businessId, classId: groupClass.id);
    final enrollments = ref.watch(classEnrollmentsProvider(enrollQuery));

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.classDetailTitle),
        actions: [
          if (canManage)
            IconButton(
              tooltip: l10n.commonEdit,
              onPressed: () async {
                final saved = await ClassFormSheet.show(
                  context,
                  businessId: businessId,
                  groupClass: groupClass,
                );
                if (saved) {
                  ref.invalidate(groupClassProvider(query));
                  ref.invalidate(groupClassesProvider(businessId));
                }
              },
              icon: const Icon(Icons.edit_outlined),
            ),
          if (canManage)
            IconButton(
              tooltip: l10n.classDeactivate,
              onPressed: () => _deactivate(context, ref, l10n, query),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(groupClassProvider(query));
          ref.invalidate(classEnrollmentsProvider(enrollQuery));
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Text(
              groupClass.name,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.event_outlined),
                    title: Text(
                      l10n.classStartAt(dateFormat.format(groupClass.startsAt)),
                    ),
                    subtitle: Text(
                      l10n.classEndAt(dateFormat.format(groupClass.endsAt)),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.groups_outlined),
                    title: Text(
                      l10n.classCapacityHint(
                        groupClass.enrolledCount,
                        groupClass.capacity,
                      ),
                    ),
                    subtitle: Text(l10n.classCapacity),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.payments_outlined),
                    title: Text(money.format(groupClass.price)),
                    subtitle: Text(l10n.classPrice),
                  ),
                  if (groupClass.instructor != null &&
                      groupClass.instructor!.isNotEmpty) ...[
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: Text(groupClass.instructor!),
                      subtitle: Text(l10n.classInstructor),
                    ),
                  ],
                ],
              ),
            ),
            if (groupClass.description != null &&
                groupClass.description!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(groupClass.description!),
            ],
            const SizedBox(height: 16),
            Text(
              l10n.classEnrollmentsTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            enrollments.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => ErrorView(
                message: l10n.errorGeneric,
                retryLabel: l10n.commonRetry,
                onRetry: () =>
                    ref.invalidate(classEnrollmentsProvider(enrollQuery)),
              ),
              data: (items) => items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        l10n.classEnrollmentsEmpty,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (final enrollment in items)
                          _EnrollmentTile(
                            enrollment: enrollment,
                            canManage: canManage,
                            onAction: (action) => _enrollmentAction(
                              context,
                              ref,
                              l10n,
                              enrollQuery,
                              enrollment,
                              action,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () async {
                final saved = await EnrollmentFormSheet.show(
                  context,
                  businessId: businessId,
                  classId: groupClass.id,
                );
                if (saved) {
                  ref.invalidate(classEnrollmentsProvider(enrollQuery));
                  ref.invalidate(groupClassProvider(query));
                }
              },
              icon: const Icon(Icons.person_add_alt),
              label: Text(l10n.classEnroll),
            )
          : null,
    );
  }

  Future<void> _deactivate(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ({String businessId, String id}) query,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.classDeactivate),
        content: Text(l10n.classDeactivateConfirm),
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
          .deactivateGroupClass(
            businessId: query.businessId,
            classId: query.id,
          );
      ref.invalidate(groupClassesProvider(businessId));
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.classDeactivated)));
        context.pop();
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

  Future<void> _enrollmentAction(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
    ({String businessId, String classId}) enrollQuery,
    ClassEnrollment enrollment,
    String action,
  ) async {
    if (action == 'share') {
      final token = enrollment.publicToken;
      final link = token == null || token.isEmpty
          ? null
          : '${ref.read(appConfigProvider).publicBase}'
                '/c/$businessSlug/$token';
      final message = [
        '$businessName · ${l10n.classEnrollmentShareHeading}',
        groupClass.name,
        '${l10n.classEnrollmentClient}: ${enrollment.clientName}',
        l10n.classStartAt(
          DateFormat.yMMMd(
            Localizations.localeOf(context).toLanguageTag(),
          ).add_Hm().format(groupClass.startsAt),
        ),
        if (link != null) ...['', l10n.classEnrollmentPublicLinkHint, link],
      ].join('\n');
      try {
        await SharePlus.instance.share(
          ShareParams(subject: groupClass.name, text: message),
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
        }
      }
      return;
    }

    final newStatus = action == 'attended' ? 'asistio' : 'cancelada';
    final label = action == 'attended'
        ? l10n.classEnrollmentMarkAttended
        : l10n.classEnrollmentCancel;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(label),
        content: Text(l10n.classEnrollmentConfirmAction(label)),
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
    if (confirmed != true || !context.mounted) return;

    try {
      await ref
          .read(agendaApiProvider)
          .updateEnrollmentStatus(
            businessId: enrollQuery.businessId,
            classId: enrollQuery.classId,
            enrollmentId: enrollment.id,
            status: newStatus,
          );
      ref.invalidate(classEnrollmentsProvider(enrollQuery));
      ref.invalidate(
        groupClassProvider((
          businessId: enrollQuery.businessId,
          id: enrollQuery.classId,
        )),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              action == 'attended'
                  ? l10n.classEnrollmentAttended
                  : l10n.classEnrollmentCancelled,
            ),
          ),
        );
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

class _EnrollmentTile extends StatelessWidget {
  const _EnrollmentTile({
    required this.enrollment,
    required this.canManage,
    required this.onAction,
  });

  final ClassEnrollment enrollment;
  final bool canManage;
  final void Function(String action) onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = switch (enrollment.status) {
      'inscrita' => l10n.classEnrollmentStatusInscribed,
      'asistio' => l10n.classEnrollmentStatusAttended,
      'cancelada' => l10n.classEnrollmentStatusCancelled,
      _ => enrollment.status,
    };

    return ListTile(
      title: Text(enrollment.clientName),
      subtitle: Text('${enrollment.clientPhone} · $label'),
      trailing: canManage
          ? PopupMenuButton<String>(
              onSelected: onAction,
              itemBuilder: (_) => [
                if (enrollment.status == 'inscrita')
                  PopupMenuItem(
                    value: 'attended',
                    child: Text(l10n.classEnrollmentMarkAttended),
                  ),
                if (enrollment.status == 'inscrita')
                  PopupMenuItem(
                    value: 'cancelled',
                    child: Text(l10n.classEnrollmentCancel),
                  ),
                if (enrollment.publicToken != null)
                  PopupMenuItem(
                    value: 'share',
                    child: Text(l10n.classEnrollmentShare),
                  ),
              ],
            )
          : null,
    );
  }
}
