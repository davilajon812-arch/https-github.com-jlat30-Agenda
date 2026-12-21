import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../domain/business_feature.dart';

final businessFeaturesProvider =
    FutureProvider.family<BusinessFeatures, String>((ref, businessId) {
      return ref.watch(agendaApiProvider).businessFeatures(businessId);
    });
