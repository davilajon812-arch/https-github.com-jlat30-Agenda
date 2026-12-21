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
import '../../domain/quotation.dart';

/// Formulario de cotización y conceptos.
class QuotationFormSheet extends ConsumerStatefulWidget {
  const QuotationFormSheet({
    required this.businessId,
    this.quotation,
    super.key,
  });

  final String businessId;
  final Quotation? quotation;

  static Future<bool> show(
    BuildContext context, {
    required String businessId,
    Quotation? quotation,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.94,
        child: QuotationFormSheet(businessId: businessId, quotation: quotation),
      ),
    );
    return saved ?? false;
  }

  @override
  ConsumerState<QuotationFormSheet> createState() => _QuotationFormSheetState();
}

class _QuotationFormSheetState extends ConsumerState<QuotationFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late final TextEditingController _clientSearchController;
  late final List<_QuotationLineControllers> _items;
  String? _clientId;
  String? _selectedClientName;
  String _clientSearch = '';
  DateTime? _validUntil;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.quotation != null;

  @override
  void initState() {
    super.initState();
    final quotation = widget.quotation;
    _titleController = TextEditingController(text: quotation?.title ?? '');
    _notesController = TextEditingController(text: quotation?.notes ?? '');
    _clientSearchController = TextEditingController();
    _clientId = quotation?.clientId;
    _selectedClientName = quotation?.clientName;
    _validUntil = quotation?.validUntil;
    _items = quotation == null || quotation.items.isEmpty
        ? [_QuotationLineControllers()]
        : [
            for (final item in quotation.items)
              _QuotationLineControllers(
                description: item.description,
                quantity: _formatNumber(item.quantity),
                unitPrice: _formatNumber(item.unitPrice),
              ),
          ];
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _clientSearchController.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final clientQuery = (businessId: widget.businessId, search: _clientSearch);
    final clients = ref.watch(clientsProvider(clientQuery));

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
                    _editing ? l10n.quotationEditTitle : l10n.quotationNew,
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
                    controller: _titleController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 120,
                    decoration: InputDecoration(
                      labelText: l10n.quotationTitleField,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? l10n.validationRequired
                        : null,
                  ),
                  const SizedBox(height: 8),
                  clients.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => ErrorView(
                      message: l10n.errorGeneric,
                      retryLabel: l10n.commonRetry,
                      onRetry: () =>
                          ref.invalidate(clientsProvider(clientQuery)),
                    ),
                    data: (items) => _clientField(l10n, items, clientQuery),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pickValidUntil,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      _validUntil == null
                          ? l10n.quotationValidityOptional
                          : l10n.quotationValidUntil(
                              DateFormat.yMMMd(
                                Localizations.localeOf(context).toLanguageTag(),
                              ).format(_validUntil!),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.quotationItemsTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  for (final entry in _items.asMap().entries)
                    _itemFields(context, l10n, entry.key, entry.value),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _saving ? null : _addItem,
                      icon: const Icon(Icons.add),
                      label: Text(l10n.quotationAddItem),
                    ),
                  ),
                  TextFormField(
                    controller: _notesController,
                    maxLength: 2000,
                    maxLines: 3,
                    decoration: InputDecoration(labelText: l10n.quotationNotes),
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

  Widget _clientField(
    AppLocalizations l10n,
    List<Client> clients,
    ({String businessId, String search}) clientQuery,
  ) {
    final containsSelection = clients.any((client) => client.id == _clientId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_clientId != null && !containsSelection)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_selectedClientName ?? l10n.quotationClient),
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
          decoration: InputDecoration(labelText: l10n.quotationClient),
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
              _clientId == null ? l10n.quotationClientRequired : null,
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

  Widget _itemFields(
    BuildContext context,
    AppLocalizations l10n,
    int index,
    _QuotationLineControllers item,
  ) {
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.quotationItemNumber(index + 1),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (_items.length > 1)
                  IconButton(
                    tooltip: l10n.commonDelete,
                    onPressed: _saving ? null : () => _removeItem(index),
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            TextFormField(
              controller: item.description,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 180,
              decoration: InputDecoration(
                labelText: l10n.quotationItemDescription,
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? l10n.validationRequired
                  : null,
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: item.quantity,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: InputDecoration(
                      labelText: l10n.quotationQuantity,
                    ),
                    validator: (value) {
                      final parsed = _parseNumber(value);
                      return parsed == null ||
                              parsed <= 0 ||
                              !_hasAtMostDecimalPlaces(value, 3)
                          ? l10n.validationRequired
                          : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: item.unitPrice,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    decoration: InputDecoration(
                      labelText: l10n.quotationUnitPrice,
                    ),
                    validator: (value) {
                      final parsed = _parseNumber(value);
                      return parsed == null ||
                              parsed < 0 ||
                              !_hasAtMostDecimalPlaces(value, 2)
                          ? l10n.validationRequired
                          : null;
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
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

  Future<void> _pickValidUntil() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _validUntil ?? now.add(const Duration(days: 30)),
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10),
    );
    if (selected != null && mounted) {
      setState(() => _validUntil = selected);
    }
  }

  void _addItem() {
    setState(() => _items.add(_QuotationLineControllers()));
  }

  void _removeItem(int index) {
    setState(() => _items.removeAt(index).dispose());
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final clientId = _clientId;
    if (clientId == null) return;

    final l10n = AppLocalizations.of(context);
    final items = [
      for (final item in _items)
        QuotationItemDraft(
          description: item.description.text,
          quantity: _parseNumber(item.quantity.text)!,
          unitPrice: _parseNumber(item.unitPrice.text)!,
        ),
    ];
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      final api = ref.read(agendaApiProvider);
      if (_editing) {
        await api.updateQuotation(
          businessId: widget.businessId,
          quotationId: widget.quotation!.id,
          clientId: clientId,
          title: _titleController.text,
          notes: _notesController.text,
          validUntil: _validUntil,
          items: items,
        );
      } else {
        await api.createQuotation(
          businessId: widget.businessId,
          clientId: clientId,
          title: _titleController.text,
          notes: _notesController.text,
          validUntil: _validUntil,
          items: items,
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

class _QuotationLineControllers {
  _QuotationLineControllers({
    String description = '',
    String quantity = '1',
    String unitPrice = '',
  }) : description = TextEditingController(text: description),
       quantity = TextEditingController(text: quantity),
       unitPrice = TextEditingController(text: unitPrice);

  final TextEditingController description;
  final TextEditingController quantity;
  final TextEditingController unitPrice;

  void dispose() {
    description.dispose();
    quantity.dispose();
    unitPrice.dispose();
  }
}

double? _parseNumber(String? value) =>
    double.tryParse((value ?? '').replaceAll(',', '.'));

bool _hasAtMostDecimalPlaces(String? value, int maximum) {
  final parts = (value ?? '').replaceAll(',', '.').split('.');
  return parts.length == 1 || parts[1].length <= maximum;
}

String _formatNumber(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';
