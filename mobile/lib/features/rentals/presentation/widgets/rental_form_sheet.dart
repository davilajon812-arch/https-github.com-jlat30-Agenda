import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/api/agenda_api.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../clients/domain/client.dart';
import '../../../clients/presentation/providers/clients_providers.dart';
import '../../../clients/presentation/widgets/client_form_sheet.dart';
import '../../domain/rental.dart';
import '../providers/rentals_providers.dart';

/// Formulario de alta y edición de alquileres.
class RentalFormSheet extends ConsumerStatefulWidget {
  const RentalFormSheet({required this.businessId, this.booking, super.key});

  final String businessId;
  final RentalBooking? booking;

  static Future<bool> show(
    BuildContext context, {
    required String businessId,
    RentalBooking? booking,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.94,
        child: RentalFormSheet(businessId: businessId, booking: booking),
      ),
    );
    return saved ?? false;
  }

  @override
  ConsumerState<RentalFormSheet> createState() => _RentalFormSheetState();
}

class _RentalFormSheetState extends ConsumerState<RentalFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _notesController;
  late final TextEditingController _totalController;
  late final TextEditingController _clientSearchController;
  String? _clientId;
  String? _selectedClientName;
  String _clientSearch = '';
  String? _resourceId;
  late DateTime _startsAt;
  late DateTime _endsAt;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.booking != null;

  @override
  void initState() {
    super.initState();
    final booking = widget.booking;
    _notesController = TextEditingController(text: booking?.notes ?? '');
    _totalController = TextEditingController(
      text: booking == null ? '' : _formatNumber(booking.total),
    );
    _clientSearchController = TextEditingController();
    _clientId = booking?.clientId;
    _selectedClientName = booking?.clientName;
    _resourceId = booking?.resourceId;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _startsAt =
        booking?.startsAt ??
        DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9);
    _endsAt = booking?.endsAt ?? _startsAt.add(const Duration(hours: 1));
  }

  @override
  void dispose() {
    _notesController.dispose();
    _totalController.dispose();
    _clientSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final clientQuery = (businessId: widget.businessId, search: _clientSearch);
    final clients = ref.watch(clientsProvider(clientQuery));
    final resources = ref.watch(rentalResourcesProvider(widget.businessId));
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
                    _editing ? l10n.rentalEditTitle : l10n.rentalNew,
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
                  clients.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => ErrorView(
                      message: l10n.errorGeneric,
                      retryLabel: l10n.commonRetry,
                      onRetry: () =>
                          ref.invalidate(clientsProvider(clientQuery)),
                    ),
                    data: (items) => _clientField(l10n, items),
                  ),
                  const SizedBox(height: 12),
                  resources.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => ErrorView(
                      message: l10n.errorGeneric,
                      retryLabel: l10n.commonRetry,
                      onRetry: () => ref.invalidate(
                        rentalResourcesProvider(widget.businessId),
                      ),
                    ),
                    data: (items) => _resourceField(l10n, items),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _pickMoment(isStart: true),
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      l10n.rentalStartAt(dateFormat.format(_startsAt)),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _saving
                        ? null
                        : () => _pickMoment(isStart: false),
                    icon: const Icon(Icons.event_available_outlined),
                    label: Text(l10n.rentalEndAt(dateFormat.format(_endsAt))),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _totalController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: InputDecoration(labelText: l10n.rentalTotal),
                    validator: (value) {
                      final parsed = _parseNumber(value);
                      if (parsed == null || parsed < 0) {
                        return l10n.validationRequired;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesController,
                    maxLength: 2000,
                    maxLines: 2,
                    decoration: InputDecoration(labelText: l10n.rentalNotes),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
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

  Widget _clientField(AppLocalizations l10n, List<Client> clients) {
    final containsSelection = clients.any((client) => client.id == _clientId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_clientId != null && !containsSelection)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_selectedClientName ?? l10n.rentalClient),
            trailing: IconButton(
              tooltip: l10n.commonDelete,
              onPressed: _saving
                  ? null
                  : () => setState(() {
                      _clientId = null;
                      _selectedClientName = null;
                    }),
              icon: const Icon(Icons.close),
            ),
          ),
        TextField(
          controller: _clientSearchController,
          enabled: !_saving,
          decoration: InputDecoration(
            hintText: l10n.clientsSearchHint,
            prefixIcon: const Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _clientSearch = value),
        ),
        DropdownButtonFormField<String>(
          key: ValueKey(_clientId),
          initialValue: containsSelection ? _clientId : null,
          decoration: InputDecoration(labelText: l10n.rentalClient),
          items: [
            for (final client in clients)
              DropdownMenuItem(
                value: client.id,
                child: Text(client.fullName, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _saving
              ? null
              : (value) => setState(() {
                  _clientId = value;
                  _selectedClientName = value == null
                      ? null
                      : clients
                            .where((client) => client.id == value)
                            .firstOrNull
                            ?.fullName;
                  _clientSearch = '';
                  _clientSearchController.clear();
                }),
          validator: (_) =>
              _clientId == null ? l10n.rentalClientRequired : null,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _saving ? null : () => _addClient(context),
            icon: const Icon(Icons.person_add_alt),
            label: Text(l10n.clientNew),
          ),
        ),
      ],
    );
  }

  Widget _resourceField(AppLocalizations l10n, List<RentalResource> resources) {
    if (resources.isEmpty) {
      return Text(
        l10n.rentalNoResources,
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }
    return DropdownButtonFormField<String>(
      key: ValueKey(_resourceId),
      initialValue: resources.any((item) => item.id == _resourceId)
          ? _resourceId
          : null,
      decoration: InputDecoration(labelText: l10n.rentalResource),
      items: [
        for (final resource in resources)
          DropdownMenuItem(
            value: resource.id,
            child: Text(resource.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: _saving
          ? null
          : (value) => setState(() => _resourceId = value),
      validator: (value) => value == null ? l10n.rentalResourceRequired : null,
    );
  }

  Future<void> _addClient(BuildContext context) async {
    final client = await ClientFormSheet.show(
      context,
      businessId: widget.businessId,
    );
    if (client == null || !mounted) return;

    setState(() {
      _clientId = client.id;
      _selectedClientName = client.fullName;
      _clientSearch = '';
      _clientSearchController.clear();
      _error = null;
    });
    ref.invalidate(
      clientsProvider((businessId: widget.businessId, search: _clientSearch)),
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
    final clientId = _clientId;
    final resourceId = _resourceId;
    if (clientId == null || resourceId == null) return;
    if (!_endsAt.isAfter(_startsAt)) {
      setState(() => _error = l10n.rentalInvalidRange);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = ref.read(agendaApiProvider);
      final total = _parseNumber(_totalController.text)!;
      if (_editing) {
        await api.updateRentalBooking(
          businessId: widget.businessId,
          bookingId: widget.booking!.id,
          clientId: clientId,
          resourceId: resourceId,
          startsAt: _startsAt,
          endsAt: _endsAt,
          total: total,
          notes: _notesController.text,
        );
      } else {
        await api.createRentalBooking(
          businessId: widget.businessId,
          clientId: clientId,
          resourceId: resourceId,
          startsAt: _startsAt,
          endsAt: _endsAt,
          total: total,
          notes: _notesController.text,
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
