import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/agenda_api.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/error_view.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/business_feature.dart';
import 'providers/business_feature_providers.dart';
import 'providers/business_providers.dart';

/// Preferencias de funciones para el negocio activo.
class BusinessFeaturesScreen extends ConsumerStatefulWidget {
  const BusinessFeaturesScreen({super.key});

  @override
  ConsumerState<BusinessFeaturesScreen> createState() =>
      _BusinessFeaturesScreenState();
}

class _BusinessFeaturesScreenState
    extends ConsumerState<BusinessFeaturesScreen> {
  String? _businessId;
  Set<String>? _selectedFeatures;
  bool _saving = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final membership = ref.watch(activeBusinessProvider);
    if (membership == null) {
      return Scaffold(body: Center(child: Text(l10n.errorGeneric)));
    }

    final business = membership.business;
    final isOwner = membership.isOwner;
    final featuresAsync = ref.watch(businessFeaturesProvider(business.id));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.businessFeaturesTitle)),
      body: featuresAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => ErrorView(
          message: l10n.errorGeneric,
          retryLabel: l10n.commonRetry,
          onRetry: () => ref.invalidate(businessFeaturesProvider(business.id)),
        ),
        data: (configuration) {
          if (_businessId != business.id || _selectedFeatures == null) {
            _businessId = business.id;
            _selectedFeatures = configuration.enabledCodes;
          }
          final selected = _selectedFeatures!;

          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  l10n.businessFeaturesDescription,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              if (!configuration.configured)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    l10n.businessFeaturesInitialHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (!isOwner)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    l10n.businessFeaturesOwnerOnly,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: isOwner && !_saving
                        ? () => _applyRecommendations(configuration.features)
                        : null,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(l10n.businessFeaturesUseRecommendations),
                  ),
                ),
              ),
              const Divider(),
              for (final feature in configuration.features)
                _featureTile(context, l10n, feature, selected, isOwner),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: FilledButton(
                  onPressed: isOwner && !_saving ? _save : null,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.businessFeaturesSave),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _featureTile(
    BuildContext context,
    AppLocalizations l10n,
    BusinessFeature feature,
    Set<String> selected,
    bool isOwner,
  ) {
    final canChange =
        isOwner && !_saving && !feature.core && feature.includedInPlan;
    final subtitle = feature.core
        ? l10n.businessFeatureCore
        : !feature.includedInPlan
        ? l10n.businessFeatureNotIncluded
        : feature.implemented
        ? l10n.businessFeatureReady
        : l10n.businessFeatureComingSoon;
    final label = switch (feature.code) {
      'appointments' => l10n.businessFeatureAppointments,
      'orders' => l10n.businessFeatureOrders,
      'quotations' => l10n.businessFeatureQuotations,
      'group_classes' => l10n.businessFeatureGroupClasses,
      'rentals' => l10n.businessFeatureRentals,
      'memberships' => l10n.businessFeatureMemberships,
      _ => feature.code,
    };

    return CheckboxListTile(
      value: selected.contains(feature.code),
      title: Text(label),
      subtitle: Text(
        feature.recommended && !feature.core
            ? '${l10n.businessFeatureRecommended} · $subtitle'
            : subtitle,
      ),
      secondary: feature.core
          ? const Icon(Icons.event_available_outlined)
          : null,
      onChanged: canChange
          ? (value) => setState(() {
              if (value == true) {
                selected.add(feature.code);
              } else {
                selected.remove(feature.code);
              }
              _error = null;
            })
          : null,
    );
  }

  void _applyRecommendations(List<BusinessFeature> features) {
    setState(() {
      _selectedFeatures = {
        for (final feature in features)
          if (feature.core || (feature.recommended && feature.includedInPlan))
            feature.code,
      };
      _error = null;
    });
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final membership = ref.read(activeBusinessProvider);
    if (membership == null || _selectedFeatures == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(agendaApiProvider)
          .updateBusinessFeatures(
            businessId: membership.business.id,
            enabledFeatures: _selectedFeatures!,
          );
      if (!mounted) return;
      setState(() {
        _selectedFeatures = saved.enabledCodes;
        _saving = false;
      });
      ref.invalidate(businessFeaturesProvider(membership.business.id));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.businessFeaturesSaved)));
    } on AgendaApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _saving = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = l10n.errorGeneric;
        _saving = false;
      });
    }
  }
}
