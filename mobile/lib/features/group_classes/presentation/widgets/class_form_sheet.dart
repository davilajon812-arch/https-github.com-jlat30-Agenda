import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/api/agenda_api.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/group_class.dart';

/// Formulario de alta y edición de clases grupales.
class ClassFormSheet extends ConsumerStatefulWidget {
  const ClassFormSheet({required this.businessId, this.groupClass, super.key});

  final String businessId;
  final GroupClass? groupClass;

  static Future<bool> show(
    BuildContext context, {
    required String businessId,
    GroupClass? groupClass,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.94,
        child: ClassFormSheet(businessId: businessId, groupClass: groupClass),
      ),
    );
    return saved ?? false;
  }

  @override
  ConsumerState<ClassFormSheet> createState() => _ClassFormSheetState();
}

class _ClassFormSheetState extends ConsumerState<ClassFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _instructorController;
  late final TextEditingController _capacityController;
  late final TextEditingController _priceController;
  late DateTime _startsAt;
  late DateTime _endsAt;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.groupClass != null;

  @override
  void initState() {
    super.initState();
    final groupClass = widget.groupClass;
    _nameController = TextEditingController(text: groupClass?.name ?? '');
    _descriptionController = TextEditingController(
      text: groupClass?.description ?? '',
    );
    _instructorController = TextEditingController(
      text: groupClass?.instructor ?? '',
    );
    _capacityController = TextEditingController(
      text: groupClass == null ? '10' : '${groupClass.capacity}',
    );
    _priceController = TextEditingController(
      text: groupClass == null ? '' : _formatNumber(groupClass.price),
    );
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _startsAt =
        groupClass?.startsAt ??
        DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9);
    _endsAt = groupClass?.endsAt ?? _startsAt.add(const Duration(hours: 1));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _instructorController.dispose();
    _capacityController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final dateFormat = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    ).add_Hm();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _editing ? l10n.classEditTitle : l10n.classNew,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                children: [
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 120,
                    decoration: InputDecoration(labelText: l10n.className),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? l10n.validationRequired
                        : null,
                  ),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: _descriptionController,
                    maxLength: 500,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: l10n.classDescription,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TextFormField(
                    controller: _instructorController,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: l10n.classInstructor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _pickMoment(isStart: true),
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      l10n.classStartAt(dateFormat.format(_startsAt)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _pickMoment(isStart: false),
                    icon: const Icon(Icons.event_available_outlined),
                    label: Text(l10n.classEndAt(dateFormat.format(_endsAt))),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _capacityController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: InputDecoration(
                            labelText: l10n.classCapacity,
                          ),
                          validator: (value) {
                            final parsed = int.tryParse(value ?? '');
                            if (parsed == null || parsed < 1) {
                              return l10n.classCapacityInvalid;
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _priceController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                          decoration: InputDecoration(
                            labelText: l10n.classPrice,
                          ),
                          validator: (value) {
                            final parsed = _parseNumber(value);
                            if (parsed == null || parsed < 0) {
                              return l10n.validationRequired;
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.commonSave),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickMoment({required bool isStart}) async {
    final initial = isStart ? _startsAt : _endsAt;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(initial.year + 10),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;

    setState(() {
      final chosen = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (isStart) {
        final duration = _endsAt.difference(_startsAt);
        _startsAt = chosen;
        _endsAt = chosen.add(
          duration.isNegative || duration == Duration.zero
              ? const Duration(hours: 1)
              : duration,
        );
      } else {
        _endsAt = chosen;
      }
      _error = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    if (!_endsAt.isAfter(_startsAt)) {
      setState(() => _error = l10n.classInvalidRange);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = ref.read(agendaApiProvider);
      final description = _descriptionController.text.trim();
      final instructor = _instructorController.text.trim();
      final capacity = int.parse(_capacityController.text);
      final price = _parseNumber(_priceController.text)!;
      if (_editing) {
        await api.updateGroupClass(
          businessId: widget.businessId,
          classId: widget.groupClass!.id,
          name: _nameController.text,
          description: description.isEmpty ? null : description,
          instructor: instructor.isEmpty ? null : instructor,
          startsAt: _startsAt,
          endsAt: _endsAt,
          capacity: capacity,
          price: price,
        );
      } else {
        await api.createGroupClass(
          businessId: widget.businessId,
          name: _nameController.text,
          description: description.isEmpty ? null : description,
          instructor: instructor.isEmpty ? null : instructor,
          startsAt: _startsAt,
          endsAt: _endsAt,
          capacity: capacity,
          price: price,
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
