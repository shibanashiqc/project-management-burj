import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
      decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Search by name, code, LPO or client', isDense: true),
      onChanged: _onSearch,
    );

    Widget results(List<Project> list) {
      if (list.isEmpty) {
        return EmptyState(
          _search.isEmpty ? 'Projects you create or are assigned to will show up here.' : 'Try a different search or status filter.',
          title: 'No projects found',
          icon: Icons.work_outline,
          tone: BadgeTone.brand,
          action: role.canManageProjects && _search.isEmpty
              ? FilledButton.icon(onPressed: () => context.go('/projects/new'), icon: const Icon(Icons.add, size: 18), label: const Text('New project'))
              : null,
        );
      }
      return wide ? _ProjectsTable(list) : Column(children: [for (final x in list) ProjectTile(x)]);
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
        if (role.canManageProjects)
          FilledButton.icon(onPressed: () => context.go('/projects/new'), icon: const Icon(Icons.add, size: 18), label: const Text('New project')),
      ],
      children: wide
          ? [
              Container(
                decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(S.radius), border: Border.all(color: p.border)),
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Expanded(child: chips),
                  const SizedBox(width: 12),
                  SizedBox(width: 320, child: search),
                ]),
              ),
              body,
            ]
          : [search, chips, body],
    );
  }
}

class _ProjectsTable extends StatelessWidget {
  const _ProjectsTable(this.list);
  final List<Project> list;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return DataTableCard(
      columns: const [
        TableCol('Project', flex: 4),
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
      WorkCategory.grp => Icons.layers_outlined,
      WorkCategory.fabrication => Icons.construction_outlined,
      WorkCategory.fencing => Icons.fence_outlined,
      null => Icons.work_outline,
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
                  Icon(Icons.event_outlined, size: 15, color: p.isOverdue ? pal.danger : pal.muted),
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
