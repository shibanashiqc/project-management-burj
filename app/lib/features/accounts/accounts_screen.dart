import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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

    final wide = MediaQuery.sizeOf(context).width >= 900;
    final pal = context.pal;

    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final s in <PaymentStatus?>[null, ...PaymentStatus.values])
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterPill(label: s?.label ?? 'All', selected: _status == s?.api, onTap: () => setState(() => _status = s?.api)),
          ),
      ]),
    );
    final search = TextField(
      decoration: const InputDecoration(prefixIcon: Icon(LucideIcons.search, size: 20), hintText: 'Search invoice number or company', isDense: true),
      onChanged: (v) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _search = v.trim()));
      },
    );

    final statuses = <PaymentStatus?>[null, ...PaymentStatus.values];
    final tableHeader = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 0),
        child: Row(children: [
          Text('Invoices', style: context.tt.titleMedium),
          const Spacer(),
          SizedBox(width: 300, child: search),
        ]),
      ),
      TableTabs(
        labels: [for (final s in statuses) s?.label ?? 'All invoices'],
        selected: statuses.indexWhere((s) => s?.api == _status),
        onSelect: (i) => setState(() => _status = statuses[i]?.api),
      ),
    ]);

    Widget invoiceList(List<Invoice> list) {
      if (list.isEmpty && wide) {
        return Material(
          color: pal.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radius), side: BorderSide(color: pal.border)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            tableHeader,
            Divider(height: 1, color: pal.border),
            const EmptyState('Try another status or search.', title: 'No invoices found', icon: LucideIcons.receiptText, tone: BadgeTone.brand),
          ]),
        );
      }
      if (list.isEmpty) {
        return const EmptyState('Invoices you raise against projects will appear here.', title: 'No invoices found', icon: LucideIcons.receiptText, tone: BadgeTone.brand);
      }
      if (wide) {
        return DataTableCard(
          header: tableHeader,
          selectable: true,
          itemLabel: 'invoices',
          bulkActions: (sel, clear) => [
            Text('Outstanding ${m([for (final i in sel) list[i].outstanding].fold<double>(0, (a, b) => a + b))}', style: context.tt.bodyMedium),
          ],
          columns: const [
            TableCol('Invoice', flex: 3),
            TableCol('Client / project', flex: 4),
            TableCol('Date', flex: 2),
            TableCol('Total', flex: 2, align: TextAlign.right),
            TableCol('Outstanding', flex: 2, align: TextAlign.right),
            TableCol('Status', flex: 3, align: TextAlign.right),
          ],
          onRowTap: (idx) => context.go('/accounts/invoices/${list[idx].id}'),
          rows: [
            for (final i in list)
              [
                Text(i.invoiceNumber, style: context.tt.titleSmall),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.companyName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text('${i.projectCode ?? ''} ${i.projectName ?? ''}', style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
                Text(fmtDate(i.invoiceDate)),
                Text(m(i.totalAmount), style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
                Text(m(i.outstanding),
                    style: TextStyle(fontWeight: FontWeight.w600, color: i.outstanding > 0 ? pal.text : pal.success, fontFeatures: const [FontFeature.tabularFigures()])),
                i.isOverdue ? const StatusBadge('Overdue', tone: BadgeTone.critical) : StatusBadge.payment(i.paymentStatus),
              ],
          ],
        );
      }
      return Column(children: [for (final i in list) _InvoiceCard(i, m)]);
    }

    return PageBody(
      title: wide ? 'Accounts' : null,
      subtitle: wide ? 'Invoices, payments and what is still owed' : null,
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
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('New invoice'),
          ),
      ],
      children: [
        overview.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(accountsOverviewProvider)),
          data: (o) {
            final followUps = (o['followUps'] as List).cast<Map<String, dynamic>>();
            final invoiced = (o['totalInvoiced'] as num).toDouble();
            final received = (o['totalReceived'] as num).toDouble();
            final outstanding = (o['totalOutstanding'] as num).toDouble();
            final overdue = o['overdueCount'] as num;
            final pct = invoiced <= 0 ? 0 : (received / invoiced * 100).round();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (wide)
                ResponsiveGrid(minItemWidth: 220, children: [
                  StatTile(label: 'Total invoiced', value: m(invoiced), icon: LucideIcons.receiptText, tone: BadgeTone.brand),
                  StatTile(label: 'Received', value: m(received), icon: LucideIcons.wallet, tone: BadgeTone.success, footnote: '$pct% collected'),
                  StatTile(label: 'Outstanding', value: m(outstanding), icon: LucideIcons.hourglass, tone: BadgeTone.warning),
                  StatTile(
                      label: 'Overdue invoices',
                      value: '$overdue',
                      icon: LucideIcons.circleAlert,
                      tone: overdue > 0 ? BadgeTone.critical : BadgeTone.neutral,
                      footnote: overdue > 0 ? 'Needs follow-up' : 'All on track'),
                ])
              else
                _MoneyHero(outstanding: m(outstanding), received: m(received), invoiced: m(invoiced), pct: pct, overdue: overdue.toInt()),
              if (followUps.isNotEmpty) ...[
                SizedBox(height: wide ? 20 : 14),
                SectionCard(
                  title: 'Follow-ups this week',
                  icon: LucideIcons.phoneCall,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(children: [
                    for (final f in followUps)
                      ListTile(
                        leading: AppAvatar(f['companyName'] as String, size: 34),
                        title: Text('${f['invoiceNumber']} · ${f['companyName']}', style: context.tt.titleSmall),
                        subtitle: Text('Follow up ${fmtDate(DateTime.parse(f['followUpDate']))} · ${m((f['totalAmount'] as num) - (f['amountReceived'] as num))} due'),
                        trailing: Icon(LucideIcons.chevronRight, color: pal.faint),
                        onTap: () => context.go('/accounts/invoices/${f['id']}'),
                      ),
                  ]),
                ),
              ],
            ]);
          },
        ),
        if (!wide) ...[
          Padding(padding: const EdgeInsets.only(left: 4, top: 6), child: Text('Invoices', style: context.tt.titleLarge)),
          search,
          chips,
        ],
        invoices.when(
          loading: () => const LoadingView(rows: 4),
          error: (e, _) => ErrorView(e),
          data: invoiceList,
        ),
      ],
    );
  }
}

class _MoneyHero extends StatelessWidget {
  const _MoneyHero({required this.outstanding, required this.received, required this.invoiced, required this.pct, required this.overdue});
  final String outstanding, received, invoiced;
  final int pct, overdue;
  @override
  Widget build(BuildContext context) {
    final white70 = Colors.white.withValues(alpha: 0.72);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Outstanding', style: TextStyle(color: white70, fontSize: 13, fontWeight: FontWeight.w500)),
          const Spacer(),
          if (overdue > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFFEF4444).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(99)),
              child: Text('$overdue overdue', style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12, fontWeight: FontWeight.w600)),
            ),
        ]),
        const SizedBox(height: 6),
        Text(outstanding, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
        const SizedBox(height: 18),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(value: pct / 100, minHeight: 8, color: const Color(0xFF34D399), backgroundColor: Colors.white.withValues(alpha: 0.12)),
        ),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _kv('Received', received, white70)),
          Expanded(child: _kv('Invoiced', invoiced, white70)),
          _kv('Collected', '$pct%', white70),
        ]),
      ]),
    );
  }

  Widget _kv(String k, String v, Color muted) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 2),
        Text(v, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
      ]);
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard(this.i, this.m);
  final Invoice i;
  final String Function(num?) m;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: i.isOverdue ? p.danger.withValues(alpha: 0.35) : p.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.go('/accounts/invoices/${i.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              IconBadge(LucideIcons.receiptText, tone: i.isOverdue ? BadgeTone.critical : BadgeTone.brand, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.companyName, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text('${i.invoiceNumber} · ${fmtDate(i.invoiceDate)}', style: context.tt.bodySmall),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(m(i.totalAmount), style: context.tt.titleSmall),
                const SizedBox(height: 4),
                i.isOverdue ? const StatusBadge('Overdue', tone: BadgeTone.critical) : StatusBadge.payment(i.paymentStatus),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}
