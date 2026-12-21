import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/order.dart';

final ordersProvider = FutureProvider.autoDispose
    .family<List<OrderSummary>, String>(
      (ref, businessId) => ref.watch(agendaApiProvider).orders(businessId),
    );

final orderProvider = FutureProvider.autoDispose
    .family<Order, ({String businessId, String id})>(
      (ref, query) => ref
          .watch(agendaApiProvider)
          .order(businessId: query.businessId, orderId: query.id),
    );
