import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/rental.dart';

final rentalResourcesProvider = FutureProvider.autoDispose
    .family<List<RentalResource>, String>(
      (ref, businessId) =>
          ref.watch(agendaApiProvider).rentalResources(businessId),
    );

final rentalBookingsProvider = FutureProvider.autoDispose
    .family<List<RentalBooking>, String>(
      (ref, businessId) =>
          ref.watch(agendaApiProvider).rentalBookings(businessId),
    );

final rentalBookingProvider = FutureProvider.autoDispose
    .family<RentalBooking, ({String businessId, String id})>(
      (ref, query) => ref
          .watch(agendaApiProvider)
          .rentalBooking(businessId: query.businessId, bookingId: query.id),
    );
