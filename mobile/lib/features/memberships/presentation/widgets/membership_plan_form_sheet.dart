import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/agenda_api.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/membership.dart';

/// Formulario de alta y edición de planes de membresía.
class MembershipPlanFormSheet extends ConsumerStatefulWidget {
  const MembershipPlanFormSheet({
    required this.businessId,
    this.plan,
    super.key,
  });

  final String businessId;
  final MembershipPlan? plan;

  static Future<bool> show(
    BuildContext context, {
    required String businessId,
    MembershipPlan? plan,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          MembershipPlanFormSheet(businessId: businessId, plan: plan),
    );
    return saved ?? false;
  }

  @override
  ConsumerState<MembershipPlanFormSheet> createState() =>
      _MembershipPlanFormSheetState();
}

class _MembershipPlanFormSheetState
    extends ConsumerState<MembershipPlanFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  late final TextEditingController _durationController;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.plan != null;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _nameController = TextEditingController(text: plan?.name ?? '');
    _descriptionController = TextEditingController(
      text: plan?.description ?? '',
    );
    _priceController = TextEditingController(
      text: plan == null ? '' : _formatNumber(plan.price),
    );
    _durationController = TextEditingController(
      text: plan == null ? '30' : plan.durationDays.toString(),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: ListView(
          shrinkWrap: true,
          children: [
            Text(
              _editing ? l10n.membershipPlanEditTitle : l10n.membershipPlanNew,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 120,
              decoration: InputDecoration(labelText: l10n.membershipPlanName),
              validator: (value) => value == null || value.trim().isEmpty
                  ? l10n.validationRequired
                  : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descriptionController,
              maxLength: 500,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: l10n.membershipPlanDescription,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: InputDecoration(labelText: l10n.membershipPlanPrice),
              validator: (value) {
                final price = _parseNumber(value);
                if (price == null || price < 0) return l10n.validationRequired;
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _durationController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: l10n.membershipPlanDuration,
              ),
              validator: (value) {
                final days = int.tryParse(value ?? '');
                if (days == null || days < 1 || days > 3650) {
                  return l10n.validationRequired;
                }
                return null;
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.commonSave),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = ref.read(agendaApiProvider);
      final description = _descriptionController.text.trim();
      if (_editing) {
        await api.updateMembershipPlan(
          businessId: widget.businessId,
          planId: widget.plan!.id,
          name: _nameController.text,
          description: description.isEmpty ? null : description,
          price: _parseNumber(_priceController.text)!,
          durationDays: int.parse(_durationController.text),
        );
      } else {
        await api.createMembershipPlan(
          businessId: widget.businessId,
          name: _nameController.text,
          description: description.isEmpty ? null : description,
          price: _parseNumber(_priceController.text)!,
          durationDays: int.parse(_durationController.text),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AgendaApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.errorSave);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

double? _parseNumber(String? value) =>
    double.tryParse((value ?? '').replaceAll(',', '.'));

String _formatNumber(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';
