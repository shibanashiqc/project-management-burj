import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import 'invoice_form.dart';

class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});
  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  String? _status;
  String _search = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentUserProvider).role;
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';
    final overview = ref.watch(accountsOverviewProvider);
    final filter = (projectId: null, paymentStatus: _status, search: _search.isEmpty ? null : _search);
    final invoices = ref.watch(invoicesProvider(filter));
    String m(num? v) => fmtMoney(v, currency);

    return PageBody(
      title: 'Accounts',
      onRefresh: () async {
        ref.invalidate(accountsOverviewProvider);
        ref.invalidate(invoicesProvider);
      },
      actions: [
        if (role.canWriteFinance)
          FilledButton.icon(
            onPressed: () async {
              final id = await showInvoiceForm(context, ref);
              if (id != null && context.mounted) context.go('/accounts/invoices/$id');
            },
            icon: const Icon(Icons.add, size: 18),
            label: const Text('New invoice'),
          ),
      ],
      children: [
        overview.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(accountsOverviewProvider)),
          data: (o) {
            final followUps = (o['followUps'] as List).cast<Map<String, dynamic>>();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ResponsiveGrid(minItemWidth: 200, children: [
                StatTile(label: 'Total invoiced', value: m(o['totalInvoiced'] as num)),
                StatTile(label: 'Received', value: m(o['totalReceived'] as num), color: AppColors.successFg),
                StatTile(label: 'Outstanding', value: m(o['totalOutstanding'] as num), color: AppColors.warningFg),
                StatTile(label: 'Overdue invoices', value: '${o['overdueCount']}', color: (o['overdueCount'] as num) > 0 ? AppColors.critical : null),
              ]),
              if (followUps.isNotEmpty) ...[
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Follow-ups this week',
                  child: Column(children: [
                    for (final f in followUps)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.phone_callback_outlined),
                        title: Text('${f['invoiceNumber']} · ${f['companyName']}'),
                        subtitle: Text('Follow up ${fmtDate(DateTime.parse(f['followUpDate']))} · outstanding ${m((f['totalAmount'] as num) - (f['amountReceived'] as num))}'),
                        onTap: () => context.go('/accounts/invoices/${f['id']}'),
                      ),
                  ]),
                ),
              ],
            ]);
          },
        ),
        Card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text('Invoices', style: Theme.of(context).textTheme.titleMedium),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Row(children: [
                for (final s in <PaymentStatus?>[null, ...PaymentStatus.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(label: Text(s?.label ?? 'All'), selected: _status == s?.api, onSelected: (_) => setState(() => _status = s?.api)),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Search invoice number or company'),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _search = v.trim()));
                },
              ),
            ),
            const Divider(height: 1),
            invoices.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(e),
              data: (list) => list.isEmpty
                  ? const EmptyState('No invoices found')
                  : Column(children: [
                      for (final (idx, i) in list.indexed) ...[
                        if (idx > 0) const Divider(height: 1),
                        ListTile(
                          title: Text('${i.invoiceNumber} · ${i.companyName}'),
                          subtitle: Text('${i.projectCode ?? ''} ${i.projectName ?? ''}\n${fmtDate(i.invoiceDate)} · total ${m(i.totalAmount)} · outstanding ${m(i.outstanding)}'
                              '${i.expectedPaymentDate == null ? '' : ' · expected ${fmtDate(i.expectedPaymentDate)}'}'),
                          isThreeLine: true,
                          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                            StatusBadge.payment(i.paymentStatus),
                            if (i.isOverdue) const Padding(padding: EdgeInsets.only(top: 4), child: StatusBadge('Overdue', tone: BadgeTone.critical)),
                          ]),
                          onTap: () => context.go('/accounts/invoices/${i.id}'),
                        ),
                      ],
                    ]),
            ),
          ]),
        ),
      ],
    );
  }
}
