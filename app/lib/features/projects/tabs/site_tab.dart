import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data.dart';
import '../../../core/files.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../project_detail_screen.dart';

/// Execute work: daily reports, purchases with bills, and the snag list.
class SiteTab extends ConsumerWidget {
  const SiteTab({super.key, required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final open = project.status != ProjectStatus.closed && project.status != ProjectStatus.archived;
    final canWrite = open && (user.role.canManageProjects || (user.role == Role.supervisor && project.supervisorId == user.id));
    return PageBody(
      onRefresh: () async {
        ref.invalidate(reportsProvider(project.id));
        ref.invalidate(purchasesProvider(project.id));
        ref.invalidate(snagsProvider(project.id));
      },
      children: [
        _DailyReports(project: project, canWrite: canWrite),
        _Purchases(project: project, canWrite: canWrite),
        _Snags(project: project, canWrite: canWrite),
      ],
    );
  }
}

class _DailyReports extends ConsumerWidget {
  const _DailyReports({required this.project, required this.canWrite});
  final Project project;
  final bool canWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(reportsProvider(project.id));
    return SectionCard(
      title: 'Supervisor daily reports',
      action: canWrite ? FilledButton.icon(onPressed: () => _add(context, ref), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('Add report')) : null,
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(e),
        data: (list) {
          if (list.isEmpty) return const EmptyState('No daily reports yet');
          final days = list.length;
          final manDays = list.fold<int>(0, (s, r) => s + r.employeesWorked);
          final hours = list.fold<double>(0, (s, r) => s + r.employeesWorked * r.workingHours);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('$days report days · $manDays man-days · ${hours.toStringAsFixed(0)} man-hours', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            for (final r in list)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(fmtDate(r.reportDate)),
                subtitle: Text('${r.employeesWorked} workers · ${r.workingHours.toStringAsFixed(1)} h/day · ${r.progressPercent}% · ${r.authorName}'),
                childrenPadding: const EdgeInsets.only(bottom: 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.workDone),
                  if (r.remarks != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Remarks: ${r.remarks}', style: Theme.of(context).textTheme.bodySmall)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final a in r.attachments) ActionChip(avatar: Icon(a.isImage ? LucideIcons.image : LucideIcons.fileText, size: 16), label: Text(a.fileName), onPressed: () => openAttachment(context, ref, a)),
                    if (canWrite)
                      ActionChip(
                        avatar: const Icon(LucideIcons.imagePlus, size: 16),
                        label: const Text('Add photos'),
                        onPressed: () async {
                          if (await pickAndUpload(context, ref, projectId: project.id, category: AttachmentCategory.dailyReport, dailyReportId: r.id)) {
                            ref.invalidate(reportsProvider(project.id));
                            ref.invalidate(attachmentsProvider(project.id));
                          }
                        },
                      ),
                  ]),
                ],
              ),
          ]);
        },
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final work = TextEditingController();
    final remarks = TextEditingController();
    final workers = TextEditingController();
    final hours = TextEditingController(text: '8');
    DateTime date = DateTime.now();
    double progress = project.progress.toDouble();
    final form = GlobalKey<FormState>();
    String? intValidator(String? v) => int.tryParse(v ?? '') == null ? 'Enter a whole number' : null;

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AppDialog(
          title: const Text('Daily report'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: FormGrid(children: [
                  DateField(label: 'Date', value: date, required: true, onChanged: (v) => set(() => date = v ?? date)),
                  const SizedBox.shrink(),
                  LabeledField(label: 'Employees worked', controller: workers, required: true, keyboardType: TextInputType.number, validator: intValidator),
                  LabeledField(
                    label: 'Working hours per day',
                    controller: hours,
                    required: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      return n == null || n < 0 || n > 24 ? 'Enter hours between 0 and 24' : null;
                    },
                  ),
                  FullWidth(LabeledField(label: 'Work done today', controller: work, required: true, maxLines: 4)),
                  FullWidth(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Overall progress: ${progress.round()}%'),
                    Slider(value: progress, max: 100, divisions: 20, onChanged: (v) => set(() => progress = v)),
                  ])),
                  FullWidth(LabeledField(label: 'Remarks', controller: remarks, maxLines: 2)),
                ]),
              ),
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
      await ref.read(apiProvider).post('/projects/${project.id}/daily-reports', {
        'reportDate': apiDate(date),
        'workDone': work.text.trim(),
        'employeesWorked': int.parse(workers.text),
        'workingHours': double.parse(hours.text),
        'progressPercent': progress.round(),
        'remarks': ?nullIfEmpty(remarks.text),
      });
      ref.invalidate(reportsProvider(project.id));
      ref.invalidate(dashboardProvider);
    }, success: 'Report saved. Expand it to add photos.');
  }
}

class _Purchases extends ConsumerWidget {
  const _Purchases({required this.project, required this.canWrite});
  final Project project;
  final bool canWrite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(purchasesProvider(project.id));
    final role = ref.watch(currentUserProvider).role;
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';
    return SectionCard(
      title: 'Purchased items',
      action: canWrite ? FilledButton.icon(onPressed: () => _add(context, ref, currency), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('Add purchase')) : null,
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(e),
        data: (list) {
          if (list.isEmpty) return const EmptyState('No purchases recorded');
          final total = list.fold<double>(0, (s, p) => s + p.amount);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Total ${fmtMoney(total, currency)}', style: Theme.of(context).textTheme.titleSmall),
            for (final p in list)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(p.item),
                subtitle: Text([fmtDate(p.purchaseDate), p.vendor, if (p.billNumber != null) 'Bill ${p.billNumber}'].whereType<String>().join(' · ')),
                trailing: Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  if (!p.delivered) const StatusBadge('Pending delivery', tone: BadgeTone.warning),
                  Text(fmtMoney(p.amount, currency)),
                  PopupMenuButton<String>(
                    itemBuilder: (_) => [
                      for (final a in p.attachments) PopupMenuItem(value: 'open:${a.id}', child: Text('Open ${a.fileName}')),
                      if (canWrite) const PopupMenuItem(value: 'bill', child: Text('Attach bill or photo')),
                      if (canWrite && !p.delivered) const PopupMenuItem(value: 'delivered', child: Text('Mark delivered')),
                      if (canWrite && role.canManageProjects) const PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                    onSelected: (v) async {
                      if (v.startsWith('open:')) {
                        await openAttachment(context, ref, p.attachments.firstWhere((a) => 'open:${a.id}' == v));
                      } else if (v == 'bill') {
                        if (await pickAndUpload(context, ref, projectId: project.id, category: AttachmentCategory.purchaseBill, purchaseId: p.id)) {
                          ref.invalidate(purchasesProvider(project.id));
                        }
                      } else if (v == 'delivered') {
                        await runAction(context, () async {
                          await ref.read(apiProvider).patch('/purchases/${p.id}', {'delivered': true});
                          ref.invalidate(purchasesProvider(project.id));
                        });
                      } else if (v == 'delete' && await confirm(context, 'Delete purchase', 'Delete "${p.item}"?', destructive: true, confirmLabel: 'Delete') && context.mounted) {
                        await runAction(context, () async {
                          await ref.read(apiProvider).delete('/purchases/${p.id}');
                          ref.invalidate(purchasesProvider(project.id));
                        });
                      }
                    },
                  ),
                ]),
              ),
          ]);
        },
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref, String currency) async {
    final item = TextEditingController(), vendor = TextEditingController(), bill = TextEditingController(), amount = TextEditingController(), remarks = TextEditingController();
    DateTime date = DateTime.now();
    bool delivered = true;
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AppDialog(
          title: const Text('Add purchase'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: FormGrid(children: [
                  FullWidth(LabeledField(label: 'Item', controller: item, required: true)),
                  LabeledField(label: 'Vendor', controller: vendor),
                  LabeledField(label: 'Bill number', controller: bill),
                  MoneyField(label: 'Amount', controller: amount, required: true, currency: currency),
                  DateField(label: 'Date', value: date, required: true, onChanged: (v) => set(() => date = v ?? date)),
                  FullWidth(CheckboxListTile(contentPadding: EdgeInsets.zero, value: delivered, onChanged: (v) => set(() => delivered = v ?? true), title: const Text('Delivered to site'))),
                  FullWidth(LabeledField(label: 'Remarks', controller: remarks)),
                ]),
              ),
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
      await ref.read(apiProvider).post('/projects/${project.id}/purchases', {
        'item': item.text.trim(),
        'vendor': ?nullIfEmpty(vendor.text),
        'billNumber': ?nullIfEmpty(bill.text),
        'amount': parseAmount(amount.text),
        'purchaseDate': apiDate(date),
        'delivered': delivered,
        'remarks': ?nullIfEmpty(remarks.text),
      });
      ref.invalidate(purchasesProvider(project.id));
    }, success: 'Purchase added. Use the menu to attach the bill.');
  }
}

class _Snags extends ConsumerWidget {
  const _Snags({required this.project, required this.canWrite});
  final Project project;
  final bool canWrite;

  void _refresh(WidgetRef ref) {
    ref.invalidate(snagsProvider(project.id));
    refreshProject(ref, project.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(snagsProvider(project.id));
    return SectionCard(
      title: 'Pending work / snag list',
      action: canWrite
          ? FilledButton.icon(
              onPressed: () async {
                final ctrl = TextEditingController();
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AppDialog(
                    title: const Text('Add snag'),
                    content: SizedBox(width: 420, child: LabeledField(label: 'Description', controller: ctrl, maxLines: 3)),
                    actions: [
                      OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                      FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim().length >= 2), child: const Text('Add')),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  await runAction(context, () async {
                    await ref.read(apiProvider).post('/projects/${project.id}/snags', {'description': ctrl.text.trim()});
                    _refresh(ref);
                  });
                }
              },
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('Add snag'),
            )
          : null,
      child: async.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(e),
        data: (list) => list.isEmpty
            ? const EmptyState('No snags', icon: LucideIcons.circleCheck)
            : Column(children: [
                for (final s in list)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: s.resolved,
                    activeColor: context.pal.brand,
                    title: Text(s.description, style: s.resolved ? TextStyle(decoration: TextDecoration.lineThrough, color: context.pal.muted) : null),
                    onChanged: !canWrite
                        ? null
                        : (v) => runAction(context, () async {
                              await ref.read(apiProvider).patch('/snags/${s.id}', {'status': v == true ? 'RESOLVED' : 'OPEN'});
                              _refresh(ref);
                            }),
                    secondary: canWrite
                        ? IconButton(
                            icon: const Icon(LucideIcons.trash2, size: 18),
                            onPressed: () => runAction(context, () async {
                              await ref.read(apiProvider).delete('/snags/${s.id}');
                              _refresh(ref);
                            }),
                          )
                        : null,
                  ),
              ]),
      ),
    );
  }
}
