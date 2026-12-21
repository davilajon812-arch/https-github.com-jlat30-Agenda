import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/quotation.dart';

final quotationsProvider = FutureProvider.autoDispose
    .family<List<QuotationSummary>, String>(
      (ref, businessId) => ref.watch(agendaApiProvider).quotations(businessId),
    );

final quotationProvider = FutureProvider.autoDispose
    .family<Quotation, ({String businessId, String id})>(
      (ref, query) => ref
          .watch(agendaApiProvider)
          .quotation(businessId: query.businessId, quotationId: query.id),
    );
