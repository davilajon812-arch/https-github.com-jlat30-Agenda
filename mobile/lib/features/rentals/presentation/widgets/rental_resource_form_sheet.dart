import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/agenda_api.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/rental.dart';

/// Formulario de alta y edición de recursos alquilables.
class RentalResourceFormSheet extends ConsumerStatefulWidget {
  const RentalResourceFormSheet({
    required this.businessId,
    this.resource,
    super.key,
  });

  final String businessId;
  final RentalResource? resource;

  static Future<bool> show(
    BuildContext context, {
    required String businessId,
    RentalResource? resource,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          RentalResourceFormSheet(businessId: businessId, resource: resource),
    );
    return saved ?? false;
  }

  @override
  ConsumerState<RentalResourceFormSheet> createState() =>
      _RentalResourceFormSheetState();
}

class _RentalResourceFormSheetState
    extends ConsumerState<RentalResourceFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _priceController;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.resource != null;

  @override
  void initState() {
    super.initState();
    final resource = widget.resource;
    _nameController = TextEditingController(text: resource?.name ?? '');
    _descriptionController = TextEditingController(
      text: resource?.description ?? '',
    );
    _priceController = TextEditingController(
      text: resource == null ? '' : _formatNumber(resource.price),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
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
              _editing ? l10n.rentalResourceEditTitle : l10n.rentalResourceNew,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 120,
              decoration: InputDecoration(labelText: l10n.rentalResourceName),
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
                labelText: l10n.rentalResourceDescription,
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
              decoration: InputDecoration(labelText: l10n.rentalResourcePrice),
              validator: (value) {
                final price = _parseNumber(value);
                if (price == null || price < 0) return l10n.validationRequired;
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
        await api.updateRentalResource(
          businessId: widget.businessId,
          resourceId: widget.resource!.id,
          name: _nameController.text,
          description: description.isEmpty ? null : description,
          price: _parseNumber(_priceController.text)!,
        );
      } else {
        await api.createRentalResource(
          businessId: widget.businessId,
          name: _nameController.text,
          description: description.isEmpty ? null : description,
          price: _parseNumber(_priceController.text)!,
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
