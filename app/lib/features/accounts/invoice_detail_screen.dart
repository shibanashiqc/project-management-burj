import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/files.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';
import 'invoice_form.dart';

class InvoiceDetailScreen extends ConsumerWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});
  final String invoiceId;

  void _refresh(WidgetRef ref, Invoice i) {
    ref.invalidate(invoiceProvider(invoiceId));
    ref.invalidate(invoicesProvider);
    ref.invalidate(accountsOverviewProvider);
    ref.invalidate(projectFinanceProvider(i.projectId));
    ref.invalidate(dashboardProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentUserProvider).role;
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';
    String m(num? v) => fmtMoney(v, currency);
    final async = ref.watch(invoiceProvider(invoiceId));

    return async.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(invoiceProvider(invoiceId))),
      data: (i) {
        final sentVia = [if (i.sentByMail) 'Mail', if (i.sentHardCopy) 'Hard copy', if (i.sentWhatsApp) 'WhatsApp', ?i.sentOtherRemarks].join(', ');
        return PageBody(
          title: 'Invoice ${i.invoiceNumber}',
          subtitle: '${i.companyName} · ${i.projectCode ?? ''} ${i.projectName ?? ''}',
          onRefresh: () async => _refresh(ref, i),
          actions: [
            OutlinedButton.icon(onPressed: () => context.go('/accounts'), icon: const Icon(LucideIcons.arrowLeft, size: 18), label: const Text('Accounts')),
            OutlinedButton(onPressed: () => context.go('/projects/${i.projectId}'), child: const Text('Open project')),
            if (role.canWriteFinance) ...[
              OutlinedButton.icon(
                onPressed: () async {
                  if (await showInvoiceForm(context, ref, invoice: i) != null) _refresh(ref, i);
                },
                icon: const Icon(LucideIcons.pencil, size: 18),
                label: const Text('Edit'),
              ),
              if (i.paymentStatus != PaymentStatus.received)
                FilledButton.icon(onPressed: () => _addPayment(context, ref, i, currency), icon: const Icon(LucideIcons.banknote, size: 18), label: const Text('Record payment')),
            ],
          ],
          children: [
            ResponsiveGrid(minItemWidth: 380, children: [
              SectionCard(
                title: 'Amounts',
                action: StatusBadge.payment(i.paymentStatus),
                child: Column(children: [
                  InfoRow('Amount before VAT', m(i.subtotal)),
                  InfoRow('VAT (${i.vatRate.toStringAsFixed(2)}%)', m(i.vatAmount)),
                  InfoRow('Invoice total', m(i.totalAmount)),
                  InfoRow('Received', m(i.amountReceived)),
                  InfoRow('Outstanding', m(i.outstanding)),
                ]),
              ),
              SectionCard(
                title: 'Details',
                child: Column(children: [
                  InfoRow('Invoice date', fmtDate(i.invoiceDate)),
                  InfoRow('LPO number', i.lpoNumber),
                  InfoRow('Sent to client', i.sentDate == null ? 'Not sent' : '${fmtDate(i.sentDate)} · $sentVia'),
                  InfoRow('Expected payment', fmtDate(i.expectedPaymentDate)),
                  InfoRow('Follow-up date', fmtDate(i.followUpDate)),
                  InfoRow('Remarks', i.remarks),
                ]),
              ),
            ]),
            SectionCard(
              title: 'Payments',
              child: i.payments.isEmpty
                  ? const EmptyState('No payments received yet')
                  : Column(children: [
                      for (final p in i.payments)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(m(p['amount'] as num)),
                          subtitle: Text([fmtDate(DateTime.parse(p['paymentDate'])), p['mode'], p['reference']].whereType<String>().join(' · ')),
                          trailing: role.canWriteFinance
                              ? IconButton(
                                  icon: const Icon(LucideIcons.trash2, size: 18),
                                  onPressed: () async {
                                    if (await confirm(context, 'Delete payment', 'Remove this payment record?', destructive: true, confirmLabel: 'Delete') && context.mounted) {
                                      await runAction(context, () async {
                                        await ref.read(apiProvider).delete('/payments/${p['id']}');
                                        _refresh(ref, i);
                                      });
                                    }
                                  },
                                )
                              : null,
                        ),
                    ]),
            ),
            SectionCard(
              title: 'Invoice copy and attachments',
              action: role.canWriteFinance
                  ? TextButton.icon(
                      onPressed: () async {
                        if (await pickAndUpload(context, ref, projectId: i.projectId, category: AttachmentCategory.invoice, invoiceId: i.id)) _refresh(ref, i);
                      },
                      icon: const Icon(LucideIcons.fileUp, size: 16),
                      label: const Text('Upload'),
                    )
                  : null,
              child: i.attachments.isEmpty
                  ? const EmptyState('No files attached')
                  : Column(children: [
                      for (final a in i.attachments)
                        ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(LucideIcons.paperclip), title: Text(a.fileName), subtitle: Text(fmtSize(a.size)), onTap: () => openAttachment(context, ref, a)),
                    ]),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addPayment(BuildContext context, WidgetRef ref, Invoice i, String currency) async {
    final amount = TextEditingController(text: i.outstanding.toStringAsFixed(2));
    final mode = TextEditingController(), reference = TextEditingController();
    DateTime date = DateTime.now();
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AppDialog(
          title: const Text('Record payment'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: form,
              child: FormGrid(children: [
                MoneyField(label: 'Amount', controller: amount, required: true, currency: currency),
                DateField(label: 'Date', value: date, required: true, onChanged: (v) => set(() => date = v ?? date)),
                LabeledField(label: 'Payment mode', controller: mode, hint: 'Cheque, transfer, cash'),
                LabeledField(label: 'Reference', controller: reference),
              ]),
            ),
          ),
          actions: [
            OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => form.currentState!.validate() ? Navigator.pop(c, true) : null, child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await runAction(context, () async {
      await ref.read(apiProvider).post('/invoices/${i.id}/payments', {
        'amount': parseAmount(amount.text),
        'paymentDate': apiDate(date),
        'mode': ?nullIfEmpty(mode.text),
        'reference': ?nullIfEmpty(reference.text),
      });
      _refresh(ref, i);
    }, success: 'Payment recorded');
  }
}
