import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/charts.dart';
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
            _DetailHeader(p, canEdit: role.canManageProjects && p.status != ProjectStatus.archived),
            Material(
              color: context.pal.bg,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width >= 700 ? 22 : 4),
                  child: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [for (final t in tabs) Tab(text: t.$1)]),
                ),
                Divider(height: 1, color: context.pal.border),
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
          StatTile(label: 'Progress', value: '${p.progress}%', icon: LucideIcons.chartPie, tone: BadgeTone.brand),
          StatTile(label: 'Tasks done', value: '${ts['completed'] ?? 0} / ${ts['total'] ?? 0}', icon: LucideIcons.circleCheckBig, tone: BadgeTone.success),
          StatTile(label: 'Open snags', value: '${p.openSnags}', icon: LucideIcons.bug, tone: p.openSnags > 0 ? BadgeTone.warning : BadgeTone.neutral),
          StatTile(label: 'Due', value: fmtDate(p.expectedCompletionDate), icon: LucideIcons.calendar, tone: p.isOverdue ? BadgeTone.critical : BadgeTone.info, footnote: p.isOverdue ? 'Overdue' : null),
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
              InfoRow('Location', p.location, trailing: p.mapsLink == null ? null : IconButton(tooltip: 'Open map', icon: const Icon(LucideIcons.map, size: 18), onPressed: () => launchUrl(Uri.parse(p.mapsLink!), mode: LaunchMode.externalApplication))),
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
      : IconButton(tooltip: 'Call', icon: const Icon(LucideIcons.phone, size: 18), onPressed: () => launchUrl(Uri(scheme: 'tel', path: number)));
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
        builder: (c, set) => AppDialog(
          title: Text(label),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (askDate) ...[DateField(label: 'Date', value: date, required: true, onChanged: (v) => set(() => date = v ?? date)), const SizedBox(height: 12)],
              LabeledField(label: 'Remarks', controller: remarks, maxLines: 3),
            ]),
          ),
          actions: [
            OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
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
      if (canSite && p.status == ProjectStatus.planned) FilledButton.icon(onPressed: () => _status(context, ref, ProjectStatus.ongoing, 'Start work', askDate: true), icon: const Icon(LucideIcons.play, size: 18), label: const Text('Start work')),
      if (canSite && p.status == ProjectStatus.ongoing) FilledButton.icon(onPressed: () => _status(context, ref, ProjectStatus.completed, 'Mark completed', askDate: true), icon: const Icon(LucideIcons.check, size: 18), label: const Text('Mark completed')),
      if (canSite && (p.status == ProjectStatus.planned || p.status == ProjectStatus.ongoing)) OutlinedButton(onPressed: () => _status(context, ref, ProjectStatus.onHold, 'Put on hold'), child: const Text('Put on hold')),
      if (canSite && p.status == ProjectStatus.onHold) FilledButton(onPressed: () => _status(context, ref, ProjectStatus.ongoing, 'Resume work'), child: const Text('Resume work')),
      if (canSite && p.status == ProjectStatus.completed) OutlinedButton(onPressed: () => _status(context, ref, ProjectStatus.ongoing, 'Reopen work'), child: const Text('Reopen work')),
    ];

    return SectionCard(
      title: 'Stage',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          for (final (i, s) in steps.indexed) ...[
            if (i > 0) Expanded(child: Container(height: 2, color: i <= current ? context.pal.brand : context.pal.border)),
            Column(children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: i <= current ? context.pal.brand : context.pal.border,
                child: i < current ? const Icon(LucideIcons.check, size: 14, color: Colors.white) : Text('${i + 1}', style: TextStyle(fontSize: 11, color: i <= current ? Colors.white : context.pal.muted)),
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


class _DetailHeader extends StatelessWidget {
  const _DetailHeader(this.p, {required this.canEdit});
  final Project p;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final badges = Wrap(spacing: 6, runSpacing: 6, children: [
      StatusBadge.project(p.status),
      StatusBadge.priority(p.priority),
      if (p.workCategory != null) StatusBadge(p.workCategory!.label, dot: false, tone: BadgeTone.neutral),
      if (p.isOverdue) const StatusBadge('Overdue', tone: BadgeTone.critical),
    ]);
    final edit = canEdit
        ? OutlinedButton.icon(onPressed: () => context.go('/projects/${p.id}/edit'), icon: const Icon(LucideIcons.pencil, size: 16), label: const Text('Edit'))
        : null;

    if (!wide) {
      return Container(
        color: pal.bg,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text('${p.code} · ${p.clientName}',
                      style: context.tt.labelSmall?.copyWith(color: pal.brand), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                if (canEdit)
                  InkWell(
                    onTap: () => context.go('/projects/${p.id}/edit'),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), child: Icon(LucideIcons.pencil, size: 14, color: pal.muted)),
                  ),
              ]),
              const SizedBox(height: 4),
              Text(p.name, style: context.tt.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 8),
              badges,
            ]),
          ),
          const SizedBox(width: 12),
          ProgressRing(p.progress, size: 56, stroke: 5),
        ]),
      );
    }

    return Container(
      color: pal.bg,
      padding: const EdgeInsets.fromLTRB(28, 20, 28, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Tooltip(
                message: 'Back to projects',
                child: InkWell(
                  onTap: () => context.go('/projects'),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                    child: Icon(LucideIcons.arrowLeft, size: 18, color: pal.text),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(child: Text(p.name, style: context.tt.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 10),
              badges,
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const SizedBox(width: 36),
              Text(p.code, style: context.tt.bodySmall),
              const SizedBox(width: 14),
              Icon(LucideIcons.building2, size: 15, color: pal.muted),
              const SizedBox(width: 5),
              Flexible(child: Text(p.clientName, style: context.tt.bodySmall, overflow: TextOverflow.ellipsis)),
              if (p.supervisorName != null) ...[
                const SizedBox(width: 14),
                AppAvatar(p.supervisorName!, size: 20),
                const SizedBox(width: 6),
                Text(p.supervisorName!, style: context.tt.bodySmall),
              ],
            ]),
          ]),
        ),
        const SizedBox(width: 24),
        Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Due ${fmtDate(p.expectedCompletionDate)}', style: context.tt.titleSmall?.copyWith(color: p.isOverdue ? pal.danger : null)),
            Text('${p.openSnags} open snags', style: context.tt.bodySmall),
          ]),
          const SizedBox(width: 16),
          ProgressRing(p.progress, size: 60, stroke: 6),
          if (edit != null) ...[const SizedBox(width: 20), edit],
        ]),
      ]),
    );
  }
}
