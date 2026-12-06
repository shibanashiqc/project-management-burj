import 'dart:async';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key, this.initialStatus, this.initialSearch});
  final String? initialStatus;
  final String? initialSearch;
  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  String? _status;
  String _search = '';
  Timer? _debounce;
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _status = widget.initialStatus;
    _search = widget.initialSearch?.trim() ?? '';
    _searchCtrl.text = _search;
  }

  @override
  void didUpdateWidget(covariant ProjectsScreen old) {
    super.didUpdateWidget(old);
    if (old.initialStatus != widget.initialStatus) _status = widget.initialStatus;
    if (old.initialSearch != widget.initialSearch) {
      _search = widget.initialSearch?.trim() ?? '';
      _searchCtrl.text = _search;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _search = v.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentUserProvider).role;
    final filter = (status: _status, search: _search.isEmpty ? null : _search, clientId: null);
    final async = ref.watch(projectsProvider(filter));
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final p = context.pal;

    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final s in <ProjectStatus?>[null, ...ProjectStatus.values])
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterPill(
              label: s?.label ?? 'All active',
              selected: _status == s?.api,
              onTap: () => setState(() => _status = s?.api),
            ),
          ),
      ]),
    );

    final search = TextField(
      controller: _searchCtrl,
      decoration: const InputDecoration(prefixIcon: Icon(LucideIcons.search, size: 16), hintText: 'Search by name, code, LPO or client', isDense: true),
      onChanged: _onSearch,
    );

    final statuses = <ProjectStatus?>[null, ...ProjectStatus.values];
    final tableHeader = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TableTabs(
        labels: [for (final s in statuses) s?.label ?? 'All active'],
        selected: statuses.indexWhere((s) => s?.api == _status),
        onSelect: (i) => setState(() => _status = statuses[i]?.api),
      ),
      Divider(height: 1, color: p.border),
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(child: search),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: () {
              _searchCtrl.clear();
              setState(() {
                _search = '';
                _status = null;
              });
            },
            icon: const Icon(LucideIcons.filterX, size: 17),
            label: const Text('Reset filters'),
          ),
        ]),
      ),
    ]);

    Widget results(List<Project> list) {
      if (list.isEmpty && wide) {
        return Material(
          color: p.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radius), side: BorderSide(color: p.border)),
          clipBehavior: Clip.antiAlias,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            tableHeader,
            Divider(height: 1, color: p.border),
            const EmptyState('Try a different search or status filter.', title: 'No projects found', icon: LucideIcons.briefcase, tone: BadgeTone.brand),
          ]),
        );
      }
      if (list.isEmpty) {
        return EmptyState(
          _search.isEmpty ? 'Projects you create or are assigned to will show up here.' : 'Try a different search or status filter.',
          title: 'No projects found',
          icon: LucideIcons.briefcase,
          tone: BadgeTone.brand,
          action: role.canManageProjects && _search.isEmpty
              ? FilledButton.icon(onPressed: () => context.go('/projects/new'), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('New project'))
              : null,
        );
      }
      return wide ? _ProjectsTable(list, header: tableHeader) : Column(children: [for (final x in list) ProjectTile(x)]);
    }

    final body = async.when(
      loading: () => const LoadingView(rows: 5),
      error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(projectsProvider(filter))),
      data: results,
    );

    return PageBody(
      title: wide ? 'Projects' : null,
      subtitle: wide ? 'Plan, assign and track every job from quotation to handover' : null,
      onRefresh: () async => ref.invalidate(projectsProvider(filter)),
      actions: [
        if (wide && async.hasValue)
          OutlinedButton.icon(
            onPressed: () => _exportCsv(context, async.value!),
            icon: const Icon(LucideIcons.download, size: 18),
            label: const Text('Export'),
          ),
        if (role.canManageProjects)
          FilledButton.icon(onPressed: () => context.go('/projects/new'), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('New project')),
      ],
      children: wide
          ? [
              if (async.value case final list? when list.isNotEmpty) _SummaryStrip(list),
              body,
            ]
          : [search, chips, body],
    );
  }
}

void _exportCsv(BuildContext context, List<Project> list) {
  String q(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
  final lines = [
    ['Code', 'Project', 'Client', 'Supervisor', 'Status', 'Priority', 'Progress %', 'Due'].map(q).join(','),
    for (final x in list)
      [x.code, x.name, x.clientName, x.supervisorName, x.status.label, x.priority.label, x.progress, x.expectedCompletionDate == null ? null : apiDate(x.expectedCompletionDate!)].map(q).join(','),
  ];
  Clipboard.setData(ClipboardData(text: lines.join('\n')));
  showSnack(context, '${list.length} projects copied as CSV. Paste into Excel.');
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip(this.list);
  final List<Project> list;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final overdue = list.where((x) => x.isOverdue).length;
    final ongoing = list.where((x) => x.status == ProjectStatus.ongoing).length;
    final avg = list.isEmpty ? 0 : (list.fold<int>(0, (a, x) => a + x.progress) / list.length).round();
    Widget item(String label, String value, IconData icon, BadgeTone tone, {bool last = false}) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(border: last ? null : Border(right: BorderSide(color: p.border))),
            child: Row(children: [
              IconBadge(icon, tone: tone, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(value, style: context.tt.titleLarge),
                ]),
              ),
            ]),
          ),
        );
    return Container(
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(S.radius), border: Border.all(color: p.border)),
      child: Row(children: [
        item('Projects in view', '${list.length}', LucideIcons.folder, BadgeTone.brand),
        item('Ongoing', '$ongoing', LucideIcons.hardHat, BadgeTone.info),
        item('Overdue', '$overdue', LucideIcons.triangleAlert, overdue > 0 ? BadgeTone.critical : BadgeTone.neutral),
        item('Average progress', '$avg%', LucideIcons.chartPie, BadgeTone.success, last: true),
      ]),
    );
  }
}

class _ProjectsTable extends StatelessWidget {
  const _ProjectsTable(this.list, {this.header});
  final List<Project> list;
  final Widget? header;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return DataTableCard(
      header: header,
      selectable: true,
      itemLabel: 'projects',
      bulkActions: (sel, clear) => [
        OutlinedButton.icon(
          onPressed: () {
            _exportCsv(context, [for (final i in sel) list[i]]);
            clear();
          },
          icon: const Icon(LucideIcons.download, size: 17),
          label: const Text('Export selected'),
        ),
      ],
      columns: const [
        TableCol('Project', flex: 5),
        TableCol('Client', flex: 3),
        TableCol('Supervisor', flex: 3),
        TableCol('Status', flex: 2),
        TableCol('Priority', flex: 2),
        TableCol('Progress', flex: 3),
        TableCol('Due', flex: 2, align: TextAlign.right),
      ],
      onRowTap: (i) => context.go('/projects/${list[i].id}'),
      rows: [
        for (final x in list)
          [
            Padding(padding: const EdgeInsets.only(right: 16), child: Row(children: [
              IconBadge(_categoryIcon(x.workCategory), tone: projectTone(x.status), size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(TextSpan(text: x.name), style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(x.code, style: context.tt.bodySmall),
                ]),
              ),
            ])),
            Text(x.clientName, maxLines: 1, overflow: TextOverflow.ellipsis),
            x.supervisorName == null
                ? Text('Unassigned', style: TextStyle(color: p.faint))
                : Row(children: [
                    AppAvatar(x.supervisorName!, size: 24),
                    const SizedBox(width: 8),
                    Expanded(child: Text(x.supervisorName!, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  ]),
            StatusBadge.project(x.status),
            StatusBadge.priority(x.priority),
            Padding(padding: const EdgeInsets.only(right: 24), child: ProgressBar(x.progress)),
            Text(fmtDate(x.expectedCompletionDate),
                style: TextStyle(color: x.isOverdue ? p.danger : null, fontWeight: x.isOverdue ? FontWeight.w600 : null)),
          ],
      ],
    );
  }
}

IconData _categoryIcon(WorkCategory? c) => switch (c) {
      WorkCategory.grp => LucideIcons.layers,
      WorkCategory.fabrication => LucideIcons.hardHat,
      WorkCategory.fencing => LucideIcons.fence,
      null => LucideIcons.briefcase,
    };

/// Mobile project card: big tap target, progress ring, key facts.
class ProjectTile extends StatelessWidget {
  const ProjectTile(this.p, {super.key});
  final Project p;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: pal.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: p.isOverdue ? pal.danger.withValues(alpha: 0.35) : pal.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => context.go('/projects/${p.id}'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(p.code, style: context.tt.labelSmall?.copyWith(color: pal.brand)),
                      const SizedBox(width: 8),
                      StatusBadge.project(p.status),
                    ]),
                    const SizedBox(height: 8),
                    Text.rich(TextSpan(text: p.name), style: context.tt.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text(p.clientName, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                const SizedBox(width: 12),
                ProgressRing(p.progress, size: 52, stroke: 5),
              ]),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: pal.surfaceAlt, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  Icon(LucideIcons.calendar, size: 15, color: p.isOverdue ? pal.danger : pal.muted),
                  const SizedBox(width: 6),
                  Text(p.isOverdue ? 'Overdue · ${fmtDate(p.expectedCompletionDate)}' : 'Due ${fmtDate(p.expectedCompletionDate)}',
                      style: context.tt.bodySmall?.copyWith(color: p.isOverdue ? pal.danger : pal.text, fontWeight: FontWeight.w600)),
                  const Spacer(),
                  if (p.supervisorName != null) ...[
                    AppAvatar(p.supervisorName!, size: 22),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 110),
                      child: Text(p.supervisorName!, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ] else
                    StatusBadge.priority(p.priority),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
