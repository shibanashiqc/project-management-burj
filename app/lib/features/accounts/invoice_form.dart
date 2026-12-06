import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';

/// Create or edit an invoice (section F). Returns the saved invoice id.
Future<String?> showInvoiceForm(BuildContext context, WidgetRef ref, {String? projectId, Invoice? invoice}) {
  return showDialog<String>(context: context, builder: (_) => _InvoiceDialog(projectId: projectId ?? invoice?.projectId, invoice: invoice));
}

class _InvoiceDialog extends ConsumerStatefulWidget {
  const _InvoiceDialog({this.projectId, this.invoice});
  final String? projectId;
  final Invoice? invoice;
  @override
  ConsumerState<_InvoiceDialog> createState() => _InvoiceDialogState();
}

class _InvoiceDialogState extends ConsumerState<_InvoiceDialog> {
  final _form = GlobalKey<FormState>();
  late final Invoice? i = widget.invoice;
  late String? _projectId = widget.projectId;
  late final _number = TextEditingController(text: i?.invoiceNumber);
  late final _company = TextEditingController(text: i?.companyName);
  late final _lpo = TextEditingController(text: i?.lpoNumber);
  late final _subtotal = TextEditingController(text: i?.subtotal.toStringAsFixed(2));
  late final _vat = TextEditingController(text: i?.vatRate.toStringAsFixed(2));
  late final _other = TextEditingController(text: i?.sentOtherRemarks);
  late final _remarks = TextEditingController(text: i?.remarks);
  late DateTime _date = i?.invoiceDate ?? DateTime.now();
  late DateTime? _sent = i?.sentDate, _expected = i?.expectedPaymentDate, _followUp = i?.followUpDate;
  late bool _mail = i?.sentByMail ?? false, _hard = i?.sentHardCopy ?? false, _whatsapp = i?.sentWhatsApp ?? false;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    final currency = settings?.currency ?? 'AED';
    if (_vat.text.isEmpty && settings != null) _vat.text = settings.vatRate.toStringAsFixed(2);
    final subtotal = parseAmount(_subtotal.text) ?? 0;
    final vatRate = double.tryParse(_vat.text) ?? 0;
    final vat = (subtotal * vatRate / 100 * 100).roundToDouble() / 100;
    final projects = widget.projectId == null ? ref.watch(projectsProvider((status: null, search: null, clientId: null))).value ?? const <Project>[] : const <Project>[];

    return AppDialog(
      title: Text(i == null ? 'New invoice' : 'Edit invoice ${i!.invoiceNumber}'),
      content: SizedBox(
        width: 600,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: FormGrid(children: [
              if (widget.projectId == null)
                FullWidth(DropdownField<String>(
                  label: 'Project',
                  required: true,
                  value: _projectId,
                  items: projects.map((p) => p.id).toList(),
                  itemLabel: (id) {
                    final p = projects.firstWhere((x) => x.id == id);
                    return '${p.code} · ${p.name}';
                  },
                  onChanged: (v) => setState(() => _projectId = v),
                )),
              LabeledField(label: 'Invoice number', controller: _number, required: true),
              DateField(label: 'Invoice date', value: _date, required: true, onChanged: (v) => setState(() => _date = v ?? _date)),
              LabeledField(label: 'Company name', controller: _company, hint: 'Defaults to the client'),
              LabeledField(label: 'LPO number', controller: _lpo, hint: 'Defaults to the project LPO'),
              MoneyField(label: 'Amount before VAT', controller: _subtotal, required: true, currency: currency),
              LabeledField(
                label: 'VAT %',
                controller: _vat,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final n = double.tryParse(v ?? '');
                  return n == null || n < 0 || n > 100 ? 'Enter 0 to 100' : null;
                },
              ),
              FullWidth(Text('VAT ${fmtMoney(vat, currency)} · Invoice total ${fmtMoney(subtotal + vat, currency)}', style: Theme.of(context).textTheme.titleSmall)),
              DateField(label: 'Sent to client on', value: _sent, onChanged: (v) => setState(() => _sent = v)),
              const SizedBox.shrink(),
              FullWidth(Wrap(spacing: 8, children: [
                FilterChip(label: const Text('By mail'), selected: _mail, onSelected: (v) => setState(() => _mail = v)),
                FilterChip(label: const Text('Hard copy'), selected: _hard, onSelected: (v) => setState(() => _hard = v)),
                FilterChip(label: const Text('WhatsApp'), selected: _whatsapp, onSelected: (v) => setState(() => _whatsapp = v)),
              ])),
              FullWidth(LabeledField(label: 'Sent by other means (remarks)', controller: _other)),
              DateField(label: 'Expected payment date', value: _expected, onChanged: (v) => setState(() => _expected = v)),
              DateField(label: 'Follow-up date', value: _followUp, onChanged: (v) => setState(() => _followUp = v)),
              FullWidth(LabeledField(label: 'Remarks', controller: _remarks, maxLines: 2)),
            ]),
          ),
        ),
      ),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save')),
      ],
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    String? d(DateTime? v) => v == null ? null : apiDate(v);
    final body = <String, dynamic>{
      if (i == null) 'projectId': _projectId,
      'invoiceNumber': _number.text.trim(),
      'invoiceDate': apiDate(_date),
      'companyName': nullIfEmpty(_company.text),
      'lpoNumber': nullIfEmpty(_lpo.text),
      'subtotal': parseAmount(_subtotal.text),
      'vatRate': double.parse(_vat.text),
      'sentDate': d(_sent),
      'sentByMail': _mail,
      'sentHardCopy': _hard,
      'sentWhatsApp': _whatsapp,
      'sentOtherRemarks': nullIfEmpty(_other.text),
      'expectedPaymentDate': d(_expected),
      'followUpDate': d(_followUp),
      'remarks': nullIfEmpty(_remarks.text),
    }..removeWhere((k, v) => v == null);
    setState(() => _saving = true);
    String? id;
    final ok = await runAction(context, () async {
      final api = ref.read(apiProvider);
      final res = i == null ? await api.post<Map<String, dynamic>>('/invoices', body) : await api.patch<Map<String, dynamic>>('/invoices/${i!.id}', body);
      id = res['id'] as String;
    }, success: 'Invoice saved');
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      ref.invalidate(invoicesProvider);
      ref.invalidate(accountsOverviewProvider);
      ref.invalidate(dashboardProvider);
      if (id != null) ref.invalidate(invoiceProvider(id!));
      Navigator.pop(context, id);
    }
  }
}
