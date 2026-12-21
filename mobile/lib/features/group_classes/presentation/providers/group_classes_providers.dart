import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/group_class.dart';

final groupClassesProvider = FutureProvider.autoDispose
    .family<List<GroupClass>, String>(
      (ref, businessId) =>
          ref.watch(agendaApiProvider).groupClasses(businessId),
    );

final groupClassProvider = FutureProvider.autoDispose
    .family<GroupClass, ({String businessId, String id})>(
      (ref, query) => ref
          .watch(agendaApiProvider)
          .groupClass(businessId: query.businessId, classId: query.id),
    );

final classEnrollmentsProvider = FutureProvider.autoDispose
    .family<List<ClassEnrollment>, ({String businessId, String classId})>(
      (ref, query) => ref
          .watch(agendaApiProvider)
          .classEnrollments(
            businessId: query.businessId,
            classId: query.classId,
          ),
    );
