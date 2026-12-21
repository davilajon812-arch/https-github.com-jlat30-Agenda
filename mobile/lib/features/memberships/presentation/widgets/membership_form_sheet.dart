import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/api/agenda_api.dart';
import '../../../../core/providers/app_providers.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../clients/domain/client.dart';
import '../../../clients/presentation/providers/clients_providers.dart';
import '../../../clients/presentation/widgets/client_form_sheet.dart';
import '../../domain/membership.dart';
import '../providers/memberships_providers.dart';

/// Formulario para vender una membresía a un cliente.
class MembershipFormSheet extends ConsumerStatefulWidget {
  const MembershipFormSheet({required this.businessId, super.key});

  final String businessId;

  static Future<bool> show(
    BuildContext context, {
    required String businessId,
  }) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => MembershipFormSheet(businessId: businessId),
    );
    return saved ?? false;
  }

  @override
  ConsumerState<MembershipFormSheet> createState() =>
      _MembershipFormSheetState();
}

class _MembershipFormSheetState extends ConsumerState<MembershipFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _clientSearchController;
  String? _clientId;
  String? _selectedClientName;
  String _clientSearch = '';
  String? _planId;
  late DateTime _startsOn;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _clientSearchController = TextEditingController();
    _startsOn = DateTime.now();
  }

  @override
  void dispose() {
    _clientSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final clientQuery = (businessId: widget.businessId, search: _clientSearch);
    final clients = ref.watch(clientsProvider(clientQuery));
    final plans = ref.watch(membershipPlansProvider(widget.businessId));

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
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.membershipNew,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: _saving ? null : () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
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
                  plans.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (error, _) => ErrorView(
                      message: l10n.errorGeneric,
                      retryLabel: l10n.commonRetry,
                      onRetry: () => ref.invalidate(
                        membershipPlansProvider(widget.businessId),
                      ),
                    ),
                    data: (items) => _planField(l10n, items),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _pickStartsOn,
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      l10n.membershipStartsOn(
                        DateFormat.yMMMd(
                          Localizations.localeOf(context).toLanguageTag(),
                        ).format(_startsOn),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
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

  Widget _clientField(AppLocalizations l10n, List<Client> clients) {
    final containsSelection = clients.any((client) => client.id == _clientId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_clientId != null && !containsSelection)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_selectedClientName ?? l10n.membershipClient),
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
          decoration: InputDecoration(labelText: l10n.membershipClient),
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
              _clientId == null ? l10n.membershipClientRequired : null,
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

  Widget _planField(AppLocalizations l10n, List<MembershipPlan> plans) {
    if (plans.isEmpty) {
      return Text(
        l10n.membershipNoPlans,
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }
    return DropdownButtonFormField<String>(
      key: ValueKey(_planId),
      initialValue: plans.any((plan) => plan.id == _planId) ? _planId : null,
      decoration: InputDecoration(labelText: l10n.membershipPlan),
      items: [
        for (final plan in plans)
          DropdownMenuItem(
            value: plan.id,
            child: Text(
              '${plan.name} · '
              '${l10n.membershipPlanDurationHint(plan.durationDays)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: _saving ? null : (value) => setState(() => _planId = value),
      validator: (value) => value == null ? l10n.membershipPlanRequired : null,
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

  Future<void> _pickStartsOn() async {
    final now = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: _startsOn,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10),
    );
    if (selected != null && mounted) {
      setState(() => _startsOn = selected);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final clientId = _clientId;
    final planId = _planId;
    if (clientId == null || planId == null) return;

    final l10n = AppLocalizations.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(agendaApiProvider)
          .createMembership(
            businessId: widget.businessId,
            clientId: clientId,
            planId: planId,
            startsOn: _startsOn,
          );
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
