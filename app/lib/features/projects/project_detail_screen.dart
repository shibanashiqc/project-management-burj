import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/form_fields.dart';
import 'tabs/files_tab.dart';
import 'tabs/finance_tab.dart';
import 'tabs/review_tab.dart';
import 'tabs/site_tab.dart';
import 'tabs/tasks_tab.dart';

/// Refreshes everything shown for a project after a change.
void refreshProject(WidgetRef ref, String id) {
  ref.invalidate(projectProvider(id));
  ref.invalidate(projectsProvider);
  ref.invalidate(dashboardProvider);
}

class ProjectDetailScreen extends ConsumerWidget {
  const ProjectDetailScreen({super.key, required this.projectId});
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentUserProvider).role;
    final async = ref.watch(projectProvider(projectId));
    return async.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(projectProvider(projectId))),
      data: (p) {
        final tabs = <(String, Widget)>[
          ('Overview', _Overview(p)),
          ('Tasks', TasksTab(project: p)),
          ('Site work', SiteTab(project: p)),
          ('Files', FilesTab(project: p)),
          if (role.seesFinance) ('Finance', FinanceTab(project: p)),
          ('Close & review', ReviewTab(project: p)),
        ];
        return DefaultTabController(
          length: tabs.length,
          child: Column(children: [
            Material(
              color: AppColors.surface,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(children: [
                    IconButton(onPressed: () => context.go('/projects'), icon: const Icon(Icons.arrow_back), tooltip: 'Projects'),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.code, style: Theme.of(context).textTheme.bodySmall),
                        Text(p.name, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                      ]),
                    ),
                    StatusBadge.project(p.status),
                    if (role.canManageProjects && p.status != ProjectStatus.archived)
                      IconButton(tooltip: 'Edit project', onPressed: () => context.go('/projects/${p.id}/edit'), icon: const Icon(Icons.edit_outlined)),
                  ]),
                ),
                TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final t in tabs) Tab(text: t.$1)]),
                const Divider(height: 1),
              ]),
            ),
            Expanded(child: TabBarView(children: [for (final t in tabs) t.$2])),
          ]),
        );
      },
    );
  }
}

class _Overview extends ConsumerWidget {
  const _Overview(this.p);
  final Project p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentUserProvider).role;
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';
    final ts = p.taskSummary;

    return PageBody(
      onRefresh: () async => refreshProject(ref, p.id),
      children: [
        _LifecycleCard(p),
        ResponsiveGrid(minItemWidth: 160, children: [
          StatTile(label: 'Progress', value: '${p.progress}%'),
          StatTile(label: 'Tasks done', value: '${ts['completed'] ?? 0} / ${ts['total'] ?? 0}'),
          StatTile(label: 'Open snags', value: '${p.openSnags}', color: p.openSnags > 0 ? AppColors.warningFg : null),
          StatTile(label: 'Due', value: fmtDate(p.expectedCompletionDate), color: p.isOverdue ? AppColors.critical : null),
        ]),
        ResponsiveGrid(minItemWidth: 420, children: [
          SectionCard(
            title: 'Client',
            child: Column(children: [
              InfoRow('Company', p.json['client']?['companyName']),
              InfoRow('TRN', p.json['client']?['trn']),
              InfoRow('PEPPOL endpoint ID', p.json['client']?['peppolId']),
              InfoRow('Contact person', p.json['client']?['contactPerson']),
              InfoRow('Contact number', p.json['client']?['contactNumber'], trailing: _callButton(p.json['client']?['contactNumber'])),
              InfoRow('Email', p.json['client']?['email']),
            ]),
          ),
          SectionCard(
            title: 'Project',
            child: Column(children: [
              InfoRow('LPO / contract', p.lpoNumber),
              InfoRow('LPO date', fmtDate(p.lpoDate)),
              InfoRow('Quotation', p.quotationNumber),
              InfoRow('Location', p.location, trailing: p.mapsLink == null ? null : IconButton(tooltip: 'Open map', icon: const Icon(Icons.map_outlined, size: 18), onPressed: () => launchUrl(Uri.parse(p.mapsLink!), mode: LaunchMode.externalApplication))),
              InfoRow('Site contact', [p.siteContactPerson, p.siteContactNumber].whereType<String>().join(' · '), trailing: _callButton(p.siteContactNumber)),
              if (role.seesFinance) ...[
                InfoRow('Contract value', fmtMoney(p.contractValue, currency)),
                InfoRow('Advance', p.advanceReceived ? '${fmtMoney(p.advanceAmount, currency)} · ${p.advancePaymentMode ?? ''} · ${fmtDate(p.advanceReceivedDate)}' : 'Not received'),
                if (p.retentionAmount != null) InfoRow('Retention', '${fmtMoney(p.retentionAmount, currency)} due ${fmtDate(p.retentionDueDate)}'),
              ],
            ]),
          ),
          SectionCard(
            title: 'Scope',
            child: Column(children: [
              InfoRow('Category', [p.workCategory?.label, p.workSubCategory].whereType<String>().join(' · ')),
              InfoRow('Objectives', p.objectives),
              InfoRow('Scope of work', p.scopeOfWork),
              InfoRow('Remarks', p.remarks),
            ]),
          ),
          SectionCard(
            title: 'Team and schedule',
            child: Column(children: [
              InfoRow('Supervisor', p.supervisorName),
              InfoRow('Priority', p.priority.label),
              InfoRow('Planned', '${fmtDate(p.startDate)} → ${fmtDate(p.expectedCompletionDate)}'),
              InfoRow('Actual', '${fmtDate(p.workStartDate)} → ${fmtDate(p.completionDate)}'),
              InfoRow('Employees', p.members.map((m) => m.name).join(', ')),
              InfoRow('Assignment remarks', p.assignmentRemarks),
            ]),
          ),
        ]),
      ],
    );
  }

  Widget? _callButton(String? number) => number == null || number.isEmpty
      ? null
      : IconButton(tooltip: 'Call', icon: const Icon(Icons.call_outlined, size: 18), onPressed: () => launchUrl(Uri(scheme: 'tel', path: number)));
}

/// Shows the current stage and the actions allowed for this role.
class _LifecycleCard extends ConsumerWidget {
  const _LifecycleCard(this.p);
  final Project p;

  Future<void> _status(BuildContext context, WidgetRef ref, ProjectStatus to, String label, {bool askDate = false}) async {
    DateTime date = DateTime.now();
    final remarks = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(label),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (askDate) ...[DateField(label: 'Date', value: date, required: true, onChanged: (v) => set(() => date = v ?? date)), const SizedBox(height: 12)],
              LabeledField(label: 'Remarks', controller: remarks, maxLines: 3),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(label)),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await runAction(context, () async {
      await ref.read(apiProvider).post('/projects/${p.id}/status', {'status': to.api, 'date': apiDate(date), 'remarks': ?nullIfEmpty(remarks.text)});
      refreshProject(ref, p.id);
    }, success: 'Project updated');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final role = user.role;
    final canSite = role.canManageProjects || (role == Role.supervisor && p.supervisorId == user.id);
    final steps = ['Planned', 'Ongoing', 'Completed', 'Closed', 'Archived'];
    final current = switch (p.status) {
      ProjectStatus.planned || ProjectStatus.onHold => 0,
      ProjectStatus.ongoing => 1,
      ProjectStatus.completed => 2,
      ProjectStatus.closed => 3,
      ProjectStatus.archived => 4,
    };

    final actions = <Widget>[
      if (canSite && p.status == ProjectStatus.planned) FilledButton.icon(onPressed: () => _status(context, ref, ProjectStatus.ongoing, 'Start work', askDate: true), icon: const Icon(Icons.play_arrow, size: 18), label: const Text('Start work')),
      if (canSite && p.status == ProjectStatus.ongoing) FilledButton.icon(onPressed: () => _status(context, ref, ProjectStatus.completed, 'Mark completed', askDate: true), icon: const Icon(Icons.check, size: 18), label: const Text('Mark completed')),
      if (canSite && (p.status == ProjectStatus.planned || p.status == ProjectStatus.ongoing)) OutlinedButton(onPressed: () => _status(context, ref, ProjectStatus.onHold, 'Put on hold'), child: const Text('Put on hold')),
      if (canSite && p.status == ProjectStatus.onHold) FilledButton(onPressed: () => _status(context, ref, ProjectStatus.ongoing, 'Resume work'), child: const Text('Resume work')),
      if (canSite && p.status == ProjectStatus.completed) OutlinedButton(onPressed: () => _status(context, ref, ProjectStatus.ongoing, 'Reopen work'), child: const Text('Reopen work')),
    ];

    return SectionCard(
      title: 'Stage',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          for (final (i, s) in steps.indexed) ...[
            if (i > 0) Expanded(child: Container(height: 2, color: i <= current ? AppColors.accent : AppColors.border)),
            Column(children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: i <= current ? AppColors.accent : AppColors.border,
                child: i < current ? const Icon(Icons.check, size: 14, color: Colors.white) : Text('${i + 1}', style: TextStyle(fontSize: 11, color: i <= current ? Colors.white : AppColors.subdued)),
              ),
              const SizedBox(height: 4),
              Text(s, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ],
        ]),
        if (p.status == ProjectStatus.onHold) const Padding(padding: EdgeInsets.only(top: 10), child: StatusBadge('On hold', tone: BadgeTone.warning)),
        if (canSite && (p.status == ProjectStatus.ongoing || p.status == ProjectStatus.planned)) ...[
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Materials pending'),
            subtitle: const Text('Sends a weekly reminder until switched off'),
            value: p.materialsPending,
            onChanged: (v) => runAction(context, () async {
              await ref.read(apiProvider).patch('/projects/${p.id}', {'materialsPending': v});
              refreshProject(ref, p.id);
            }),
          ),
        ],
        if (actions.isNotEmpty) ...[const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: actions)],
      ]),
    );
  }
}
