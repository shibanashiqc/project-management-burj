import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../../accounts/invoice_form.dart';

/// Section G: expenses, invoices, payments and profit for one project.
class FinanceTab extends ConsumerWidget {
  const FinanceTab({super.key, required this.project});
  final Project project;

  void _refresh(WidgetRef ref) {
    ref.invalidate(projectFinanceProvider(project.id));
    ref.invalidate(expensesProvider(project.id));
    ref.invalidate(invoicesProvider);
    ref.invalidate(accountsOverviewProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentUserProvider).role;
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';
    final summary = ref.watch(projectFinanceProvider(project.id));
    final expenses = ref.watch(expensesProvider(project.id));
    final invoices = ref.watch(invoicesProvider((projectId: project.id, paymentStatus: null, search: null)));
    String m(num? v) => fmtMoney(v, currency);

    return PageBody(
      onRefresh: () async => _refresh(ref),
      children: [
        summary.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(e),
          data: (s) {
            final costs = s['costs'] as Map<String, dynamic>;
            final profit = s['actualProfit'] as num;
            return ResponsiveGrid(minItemWidth: 380, children: [
              SectionCard(
                title: 'Project expenses',
                child: Column(children: [
                  InfoRow('Material purchase cost', m(costs['material'])),
                  InfoRow('Labour cost', m(costs['labour'])),
                  InfoRow('Transportation cost', m(costs['transportation'])),
                  InfoRow('Equipment rental', m(costs['equipmentRental'])),
                  InfoRow('Other expenses', m(costs['other'])),
                  const Divider(),
                  InfoRow('Total cost', m(s['totalCost'])),
                ]),
              ),
              SectionCard(
                title: 'Profit',
                child: Column(children: [
                  InfoRow('Contract value', m(s['contractValue'])),
                  InfoRow('Advance received', m(s['advanceReceived'])),
                  InfoRow('Total invoiced', m(s['totalInvoiced'])),
                  InfoRow('Total payment received', m(s['totalPaymentReceived'])),
                  InfoRow('Outstanding', m(s['outstandingAmount'])),
                  const Divider(),
                  Row(children: [
                    Expanded(child: Text('Actual project profit', style: Theme.of(context).textTheme.titleSmall)),
                    Text('${m(profit)}  (${s['profitMargin']}%)', style: TextStyle(fontWeight: FontWeight.w700, color: profit >= 0 ? context.pal.success : context.pal.danger)),
                  ]),
                ]),
              ),
            ]);
          },
        ),
        SectionCard(
          title: 'Invoices',
          action: role.canWriteFinance
              ? FilledButton.icon(
                  onPressed: () async {
                    if (await showInvoiceForm(context, ref, projectId: project.id) != null) _refresh(ref);
                  },
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('New invoice'))
              : null,
          child: invoices.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(e),
            data: (list) => list.isEmpty
                ? const EmptyState('No invoices yet')
                : Column(children: [
                    for (final i in list)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(i.invoiceNumber),
                        subtitle: Text('${fmtDate(i.invoiceDate)} · ${m(i.totalAmount)} · outstanding ${m(i.outstanding)}'),
                        trailing: StatusBadge.payment(i.paymentStatus),
                        onTap: () => context.go('/accounts/invoices/${i.id}'),
                      ),
                  ]),
          ),
        ),
        SectionCard(
          title: 'Expenses',
          action: role.canWriteFinance ? FilledButton.icon(onPressed: () => _addExpense(context, ref, currency), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('Add expense')) : null,
          child: expenses.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(e),
            data: (list) => list.isEmpty
                ? const EmptyState('No expenses recorded. Site purchases count as material cost automatically.')
                : Column(children: [
                    for (final e in list)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(ExpenseCategory.parse(e['category']).label),
                        subtitle: Text([fmtDate(DateTime.parse(e['expenseDate'])), e['description']].whereType<String>().join(' · ')),
                        trailing: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
                          Text(m(e['amount'] as num)),
                          if (role.canWriteFinance)
                            IconButton(
                              icon: const Icon(LucideIcons.trash2, size: 18),
                              onPressed: () async {
                                if (await confirm(context, 'Delete expense', 'Delete this expense?', destructive: true, confirmLabel: 'Delete') && context.mounted) {
                                  await runAction(context, () async {
                                    await ref.read(apiProvider).delete('/expenses/${e['id']}');
                                    _refresh(ref);
                                  });
                                }
                              },
                            ),
                        ]),
                      ),
                  ]),
          ),
        ),
      ],
    );
  }

  Future<void> _addExpense(BuildContext context, WidgetRef ref, String currency) async {
    ExpenseCategory cat = ExpenseCategory.labour;
    final amount = TextEditingController(), desc = TextEditingController();
    DateTime date = DateTime.now();
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AppDialog(
          title: const Text('Add expense'),
          content: SizedBox(
            width: 480,
            child: Form(
              key: form,
              child: FormGrid(children: [
                DropdownField<ExpenseCategory>(label: 'Category', required: true, value: cat, items: ExpenseCategory.values, itemLabel: (e) => e.label, onChanged: (v) => set(() => cat = v ?? cat)),
                MoneyField(label: 'Amount', controller: amount, required: true, currency: currency),
                DateField(label: 'Date', value: date, required: true, onChanged: (v) => set(() => date = v ?? date)),
                LabeledField(label: 'Description', controller: desc),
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
      await ref.read(apiProvider).post('/projects/${project.id}/expenses', {
        'category': cat.api,
        'amount': parseAmount(amount.text),
        'expenseDate': apiDate(date),
        'description': ?nullIfEmpty(desc.text),
      });
      _refresh(ref);
    });
  }
}
