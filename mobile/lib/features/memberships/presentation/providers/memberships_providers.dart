import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/membership.dart';

final membershipPlansProvider = FutureProvider.autoDispose
    .family<List<MembershipPlan>, String>(
      (ref, businessId) =>
          ref.watch(agendaApiProvider).membershipPlans(businessId),
    );

final membershipsProvider = FutureProvider.autoDispose
    .family<List<Membership>, String>(
      (ref, businessId) => ref.watch(agendaApiProvider).memberships(businessId),
    );

final membershipProvider = FutureProvider.autoDispose
    .family<Membership, ({String businessId, String id})>(
      (ref, query) => ref
          .watch(agendaApiProvider)
          .membership(businessId: query.businessId, membershipId: query.id),
    );
