import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';
import '../clients/clients_screen.dart';

/// Create or edit a project: sections A to D of the spec.
class ProjectFormScreen extends ConsumerStatefulWidget {
  const ProjectFormScreen({super.key, this.projectId});
  final String? projectId;
  @override
  ConsumerState<ProjectFormScreen> createState() => _ProjectFormScreenState();
}

class _ProjectFormScreenState extends ConsumerState<ProjectFormScreen> {
  final _form = GlobalKey<FormState>();
  final c = <String, TextEditingController>{
    for (final k in [
      'name', 'objectives', 'lpoNumber', 'quotationNumber', 'location', 'mapsLink', 'siteContactPerson', 'siteContactNumber',
      'advanceAmount', 'advancePaymentMode', 'contractValue', 'scopeOfWork', 'remarks', 'assignmentRemarks', 'retentionAmount',
    ])
      k: TextEditingController(),
  };
  String? _clientId;
  String? _supervisorId;
  final Set<String> _memberIds = {};
  WorkCategory? _category;
  String? _subCategory;
  Priority _priority = Priority.medium;
  bool _advanceReceived = false;
  DateTime? _lpoDate, _advanceDate, _startDate, _endDate, _retentionDate;
  bool _loaded = false;
  bool _saving = false;

  bool get _editing => widget.projectId != null;

  @override
  void dispose() {
    for (final x in c.values) {
      x.dispose();
    }
    super.dispose();
  }

  void _fill(Project p) {
    if (_loaded) return;
    _loaded = true;
    String s(String? v) => v ?? '';
    c['name']!.text = p.name;
    c['objectives']!.text = s(p.objectives);
    c['lpoNumber']!.text = s(p.lpoNumber);
    c['quotationNumber']!.text = s(p.quotationNumber);
    c['location']!.text = s(p.location);
    c['mapsLink']!.text = s(p.mapsLink);
    c['siteContactPerson']!.text = s(p.siteContactPerson);
    c['siteContactNumber']!.text = s(p.siteContactNumber);
    c['advanceAmount']!.text = p.advanceAmount?.toStringAsFixed(2) ?? '';
    c['advancePaymentMode']!.text = s(p.advancePaymentMode);
    c['contractValue']!.text = p.contractValue?.toStringAsFixed(2) ?? '';
    c['scopeOfWork']!.text = s(p.scopeOfWork);
    c['remarks']!.text = s(p.remarks);
    c['assignmentRemarks']!.text = s(p.assignmentRemarks);
    c['retentionAmount']!.text = p.retentionAmount?.toStringAsFixed(2) ?? '';
    _clientId = p.clientId;
    _supervisorId = p.supervisorId;
    _memberIds.addAll(p.members.map((m) => m.id));
    _category = p.workCategory;
    _subCategory = p.workSubCategory;
    _priority = p.priority;
    _advanceReceived = p.advanceReceived;
    _lpoDate = p.lpoDate;
    _advanceDate = p.advanceReceivedDate;
    _startDate = p.startDate;
    _endDate = p.expectedCompletionDate;
    _retentionDate = p.retentionDueDate;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_startDate != null && _endDate != null && _endDate!.isBefore(_startDate!)) {
      showSnack(context, 'Expected completion must be after the start date', error: true);
      return;
    }
    String? t(String k) => nullIfEmpty(c[k]!.text);
    String? d(DateTime? v) => v == null ? null : apiDate(v);
    final body = <String, dynamic>{
      'name': t('name'),
      'clientId': _clientId,
      'objectives': t('objectives'),
      'lpoNumber': t('lpoNumber'),
      'lpoDate': d(_lpoDate),
      'quotationNumber': t('quotationNumber'),
      'location': t('location'),
      'mapsLink': t('mapsLink'),
      'siteContactPerson': t('siteContactPerson'),
      'siteContactNumber': t('siteContactNumber'),
      'advanceReceived': _advanceReceived,
      'advanceAmount': _advanceReceived ? parseAmount(c['advanceAmount']!.text) : null,
      'advancePaymentMode': _advanceReceived ? t('advancePaymentMode') : null,
      'advanceReceivedDate': _advanceReceived ? d(_advanceDate) : null,
      'contractValue': parseAmount(c['contractValue']!.text),
      'workCategory': _category?.api,
      'workSubCategory': _subCategory,
      'scopeOfWork': t('scopeOfWork'),
      'remarks': t('remarks'),
      'supervisorId': _supervisorId,
      'memberIds': _memberIds.toList(),
      'priority': _priority.api,
      'startDate': d(_startDate),
      'expectedCompletionDate': d(_endDate),
      'assignmentRemarks': t('assignmentRemarks'),
      'retentionAmount': parseAmount(c['retentionAmount']!.text),
      'retentionDueDate': d(_retentionDate),
    };
    if (!_editing) body.removeWhere((k, v) => v == null);
    setState(() => _saving = true);
    final api = ref.read(apiProvider);
    String? id = widget.projectId;
    final ok = await runAction(context, () async {
      if (_editing) {
        await api.patch('/projects/$id', body);
      } else {
        final res = await api.post<Map<String, dynamic>>('/projects', body);
        id = res['id'] as String;
      }
    }, success: _editing ? 'Project updated' : 'Project created');
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      ref.invalidate(projectsProvider);
      ref.invalidate(dashboardProvider);
      if (id != null) ref.invalidate(projectProvider(id!));
      context.go('/projects/$id');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      final p = ref.watch(projectProvider(widget.projectId!));
      if (p.isLoading && !_loaded) return const LoadingView();
      if (p.hasError && !_loaded) return ErrorView(p.error!);
      if (p.hasValue) _fill(p.value!);
    }
    final clients = ref.watch(clientsProvider).value ?? const <Client>[];
    final users = (ref.watch(usersProvider).value ?? const <AppUser>[]).where((u) => u.active).toList();
    final supervisors = users.where((u) => u.role == Role.supervisor || u.role == Role.manager || u.role == Role.admin).toList();
    final employees = users.where((u) => u.role == Role.employee || u.role == Role.supervisor).toList();
    final currency = ref.watch(settingsProvider).value?.currency;

    return Form(
      key: _form,
      child: PageBody(
        title: _editing ? 'Edit project' : 'New project',
        actions: [
          OutlinedButton(onPressed: () => context.canPop() ? context.pop() : context.go('/projects'), child: const Text('Cancel')),
          FilledButton(key: const Key('save-project'), onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
        ],
        children: [
          SectionCard(
            title: 'Client',
            action: TextButton.icon(
              onPressed: () async {
                final created = await showClientDialog(context, ref);
                if (created != null) setState(() => _clientId = created.id);
              },
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('New client'),
            ),
            child: FormGrid(children: [
              FullWidth(DropdownField<String>(
                key: ValueKey('client-$_clientId-${clients.length}'),
                label: 'Client / company',
                required: true,
                value: clients.any((x) => x.id == _clientId) ? _clientId : null,
                items: clients.map((x) => x.id).toList(),
                itemLabel: (id) => clients.firstWhere((x) => x.id == id).companyName,
                onChanged: (v) => setState(() => _clientId = v),
              )),
            ]),
          ),
          SectionCard(
            title: 'Project details',
            child: FormGrid(children: [
              FullWidth(LabeledField(label: 'Project name', controller: c['name']!, required: true)),
              FullWidth(LabeledField(label: 'Objectives', controller: c['objectives']!, maxLines: 3)),
              LabeledField(label: 'LPO / contract number', controller: c['lpoNumber']!),
              DateField(label: 'LPO date', value: _lpoDate, onChanged: (v) => setState(() => _lpoDate = v)),
              LabeledField(label: 'Quotation number', controller: c['quotationNumber']!),
              MoneyField(label: 'Contract value', controller: c['contractValue']!, currency: currency),
              LabeledField(label: 'Project location', controller: c['location']!),
              LabeledField(
                label: 'Google Maps link',
                controller: c['mapsLink']!,
                keyboardType: TextInputType.url,
                validator: (v) => v == null || v.isEmpty || Uri.tryParse(v)?.hasScheme == true ? null : 'Enter a full link starting with https://',
              ),
              LabeledField(label: 'Site contact person', controller: c['siteContactPerson']!),
              LabeledField(label: 'Site contact number', controller: c['siteContactNumber']!, keyboardType: TextInputType.phone),
            ]),
          ),
          SectionCard(
            title: 'Advance payment',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Advance received'),
                value: _advanceReceived,
                onChanged: (v) => setState(() => _advanceReceived = v),
              ),
              if (_advanceReceived)
                FormGrid(children: [
                  MoneyField(label: 'Amount', controller: c['advanceAmount']!, currency: currency, required: true),
                  LabeledField(label: 'Payment mode', controller: c['advancePaymentMode']!, hint: 'Cheque, bank transfer, cash…'),
                  DateField(label: 'Received date', value: _advanceDate, onChanged: (v) => setState(() => _advanceDate = v)),
                ]),
            ]),
          ),
          SectionCard(
            title: 'Scope of work',
            child: FormGrid(children: [
              DropdownField<WorkCategory>(
                label: 'Work category',
                value: _category,
                items: WorkCategory.values,
                itemLabel: (w) => w.label,
                onChanged: (v) => setState(() {
                  _category = v;
                  _subCategory = null;
                }),
              ),
              DropdownField<String>(
                key: ValueKey('sub-$_category'),
                label: 'Type of work',
                value: _category?.subCategories.contains(_subCategory) == true ? _subCategory : null,
                items: _category?.subCategories ?? const [],
                onChanged: (v) => setState(() => _subCategory = v),
              ),
              FullWidth(LabeledField(label: 'Scope of work', controller: c['scopeOfWork']!, maxLines: 5)),
              FullWidth(LabeledField(label: 'Remarks', controller: c['remarks']!, maxLines: 3)),
              const FullWidth(Text('Attach the LPO copy, quotation, scope document, drawings and photos from the project\'s Files tab after saving.')),
            ]),
          ),
          SectionCard(
            title: 'Assign employees and deadlines',
            child: FormGrid(children: [
              DropdownField<String>(
                key: ValueKey('sup-${supervisors.length}'),
                label: 'Supervisor',
                value: supervisors.any((u) => u.id == _supervisorId) ? _supervisorId : null,
                items: supervisors.map((u) => u.id).toList(),
                itemLabel: (id) {
                  final u = supervisors.firstWhere((x) => x.id == id);
                  return '${u.name} (${u.role.label})';
                },
                onChanged: (v) => setState(() => _supervisorId = v),
              ),
              DropdownField<Priority>(label: 'Priority', required: true, value: _priority, items: Priority.values, itemLabel: (p) => p.label, onChanged: (v) => setState(() => _priority = v ?? Priority.medium)),
              DateField(label: 'Start date', value: _startDate, onChanged: (v) => setState(() => _startDate = v)),
              DateField(label: 'Expected completion', value: _endDate, onChanged: (v) => setState(() => _endDate = v)),
              FullWidth(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Employees', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w500)),
                const SizedBox(height: 6),
                if (employees.isEmpty) Text('Add employees under Team first.', style: Theme.of(context).textTheme.bodySmall),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final u in employees)
                    FilterChip(
                      label: Text(u.designation == null ? u.name : '${u.name} · ${u.designation}'),
                      selected: _memberIds.contains(u.id),
                      onSelected: (s) => setState(() => s ? _memberIds.add(u.id) : _memberIds.remove(u.id)),
                    ),
                ]),
              ])),
              FullWidth(LabeledField(label: 'Comments / remarks', controller: c['assignmentRemarks']!, maxLines: 2)),
            ]),
          ),
          SectionCard(
            title: 'Retention',
            child: FormGrid(children: [
              MoneyField(label: 'Retention amount', controller: c['retentionAmount']!, currency: currency),
              DateField(label: 'Retention due date', value: _retentionDate, onChanged: (v) => setState(() => _retentionDate = v)),
            ]),
          ),
        ],
      ),
    );
  }
}
