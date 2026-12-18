import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/providers.dart';
import '../../../core/theme.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/form_fields.dart';
import '../project_detail_screen.dart';

/// Steps 7 and 8: verify completion, close, then record the final report and improvements.
class ReviewTab extends ConsumerStatefulWidget {
  const ReviewTab({super.key, required this.project});
  final Project project;
  @override
  ConsumerState<ReviewTab> createState() => _ReviewTabState();
}

class _ReviewTabState extends ConsumerState<ReviewTab> {
  late final _report = TextEditingController(text: widget.project.finalReport);
  late final _improvements = TextEditingController(text: widget.project.improvements);

  @override
  void dispose() {
    _report.dispose();
    _improvements.dispose();
    super.dispose();
  }

  Project get p => widget.project;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentUserProvider).role;
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';
    final closedOrArchived = p.status == ProjectStatus.closed || p.status == ProjectStatus.archived;
    final report = closedOrArchived || p.status == ProjectStatus.completed ? ref.watch(projectReportProvider(p.id)) : null;

    Widget check(bool ok, String label) => ListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: Icon(ok ? LucideIcons.circleCheck : LucideIcons.circle, color: ok ? context.pal.brand : context.pal.muted),
          title: Text(label),
        );

    return PageBody(
      children: [
        SectionCard(
          title: 'Close project',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            check(p.status.index >= ProjectStatus.completed.index, 'Work marked completed'),
            check(p.openSnags == 0, p.openSnags == 0 ? 'Snag list cleared' : '${p.openSnags} snag item(s) still open'),
            check(p.hasCompletionCertificate, 'Signed completion certificate uploaded'),
            check(p.completionVerified, 'Completion verified by project manager'),
            const SizedBox(height: 8),
            if (closedOrArchived)
              Text('Closed on ${fmtDate(DateTime.tryParse(p.json['closedAt'] ?? '')?.toLocal())} by ${p.json['approvedBy']?['name'] ?? '—'}${p.closingRemarks == null ? '' : '\n${p.closingRemarks}'}')
            else if (role.canManageProjects)
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (p.status == ProjectStatus.completed && !p.completionVerified)
                  OutlinedButton.icon(
                    onPressed: () => runAction(context, () async {
                      await ref.read(apiProvider).patch('/projects/${p.id}', {'completionVerified': true});
                      refreshProject(ref, p.id);
                    }, success: 'Completion verified'),
                    icon: const Icon(LucideIcons.badgeCheck, size: 18),
                    label: const Text('Verify completion'),
                  ),
                FilledButton.icon(
                  onPressed: p.closeBlockers.isEmpty ? _close : null,
                  icon: const Icon(LucideIcons.lock, size: 18),
                  label: const Text('Close project'),
                ),
              ]),
            if (p.status == ProjectStatus.closed && role.canManageProjects) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: () async {
                    if (await confirm(context, 'Archive project', 'Archived projects are hidden from the active list. Continue?', confirmLabel: 'Archive') && context.mounted) {
                      await runAction(context, () async {
                        await ref.read(apiProvider).post('/projects/${p.id}/archive');
                        refreshProject(ref, p.id);
                      }, success: 'Project archived');
                    }
                  },
                  child: const Text('Archive now'),
                ),
              ),
            ],
          ]),
        ),
        if (report != null)
          report.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(e),
            data: (r) {
              final labour = r['labour'] as Map<String, dynamic>;
              final schedule = r['schedule'] as Map<String, dynamic>;
              final finance = r['finance'] as Map<String, dynamic>?;
              final delay = schedule['delayDays'] as int?;
              return SectionCard(
                title: 'Final report',
                child: Column(children: [
                  InfoRow('Planned duration', schedule['plannedDays'] == null ? null : '${schedule['plannedDays']} days'),
                  InfoRow('Actual duration', schedule['actualDays'] == null ? null : '${schedule['actualDays']} days'),
                  InfoRow('Schedule', delay == null ? null : delay > 0 ? '$delay days late' : delay < 0 ? '${-delay} days early' : 'On time'),
                  InfoRow('Labour', '${labour['reportDays']} report days · ${labour['manDays']} man-days · ${(labour['manHours'] as num).toStringAsFixed(0)} man-hours'),
                  InfoRow('Tasks', '${(r['tasks'] as List).where((t) => t['status'] == 'COMPLETED').length} of ${(r['tasks'] as List).length} completed'),
                  if (finance != null) ...[
                    InfoRow('Total cost', fmtMoney(finance['totalCost'] as num, currency)),
                    InfoRow('Invoiced', fmtMoney(finance['totalInvoiced'] as num, currency)),
                    InfoRow('Outstanding', fmtMoney(finance['outstandingAmount'] as num, currency)),
                    InfoRow('Profit', '${fmtMoney(finance['actualProfit'] as num, currency)} (${finance['profitMargin']}%)'),
                  ],
                ]),
              );
            },
          ),
        SectionCard(
          title: 'Review',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!closedOrArchived) Text('The review can be written after the project is closed.', style: Theme.of(context).textTheme.bodySmall),
            LabeledField(label: 'Final report summary', controller: _report, maxLines: 5, enabled: closedOrArchived && role.canManageProjects),
            const SizedBox(height: 12),
            LabeledField(label: 'Improvements for next time', controller: _improvements, maxLines: 5, enabled: closedOrArchived && role.canManageProjects),
            if (closedOrArchived && role.canManageProjects) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => runAction(context, () async {
                    await ref.read(apiProvider).post('/projects/${p.id}/review', {'finalReport': _report.text.trim(), 'improvements': _improvements.text.trim()});
                    refreshProject(ref, p.id);
                  }, success: 'Review saved'),
                  child: const Text('Save review'),
                ),
              ),
            ],
          ]),
        ),
      ],
    );
  }

  Future<void> _close() async {
    final remarks = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AppDialog(
        title: const Text('Close project'),
        content: SizedBox(width: 420, child: LabeledField(label: 'Closing remarks (approvals, costs)', controller: remarks, maxLines: 3)),
        actions: [
          OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Close project')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await runAction(context, () async {
      await ref.read(apiProvider).post('/projects/${p.id}/close', {'closingRemarks': ?nullIfEmpty(remarks.text)});
      refreshProject(ref, p.id);
      ref.invalidate(projectReportProvider(p.id));
    }, success: 'Project closed');
  }
}
