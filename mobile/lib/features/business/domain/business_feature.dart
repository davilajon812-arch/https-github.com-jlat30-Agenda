/// Preferencia de un módulo para un negocio.
class BusinessFeature {
  const BusinessFeature({
    required this.code,
    required this.enabled,
    required this.includedInPlan,
    required this.recommended,
    required this.core,
    required this.implemented,
  });

  factory BusinessFeature.fromJson(Map<String, dynamic> json) {
    return BusinessFeature(
      code: json['code'] as String,
      enabled: json['enabled'] as bool,
      includedInPlan: json['included_in_plan'] as bool,
      recommended: json['recommended'] as bool,
      core: json['core'] as bool,
      implemented: json['implemented'] as bool,
    );
  }

  final String code;
  final bool enabled;
  final bool includedInPlan;
  final bool recommended;
  final bool core;
  final bool implemented;
}

/// Configuración de módulos y plan efectivo del negocio.
class BusinessFeatures {
  const BusinessFeatures({
    required this.businessId,
    required this.planId,
    required this.configured,
    required this.features,
  });

  factory BusinessFeatures.fromJson(Map<String, dynamic> json) {
    return BusinessFeatures(
      businessId: json['business_id'] as String,
      planId: json['plan_id'] as String,
      configured: json['configured'] as bool,
      features: [
        for (final feature in json['features'] as List<dynamic>)
          BusinessFeature.fromJson(feature as Map<String, dynamic>),
      ],
    );
  }

  final String businessId;
  final String planId;
  final bool configured;
  final List<BusinessFeature> features;

  Set<String> get enabledCodes => {
    for (final feature in features)
      if (feature.enabled) feature.code,
  };
}
