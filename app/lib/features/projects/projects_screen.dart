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

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key, this.initialStatus});
  final String? initialStatus;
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
  }

  @override
  void didUpdateWidget(covariant ProjectsScreen old) {
    super.didUpdateWidget(old);
    if (old.initialStatus != widget.initialStatus) _status = widget.initialStatus;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentUserProvider).role;
    final filter = (status: _status, search: _search.isEmpty ? null : _search, clientId: null);
    final async = ref.watch(projectsProvider(filter));

    return PageBody(
      title: 'Projects',
      onRefresh: () async => ref.invalidate(projectsProvider(filter)),
      actions: [
        if (role.canManageProjects)
          FilledButton.icon(onPressed: () => context.go('/projects/new'), icon: const Icon(Icons.add, size: 18), label: const Text('New project')),
      ],
      children: [
        Card(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Row(children: [
                for (final s in <ProjectStatus?>[null, ...ProjectStatus.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(s?.label ?? 'All active'),
                      selected: _status == s?.api,
                      onSelected: (_) => setState(() => _status = s?.api),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Search by name, code, LPO or client'),
                onChanged: (v) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), () => setState(() => _search = v.trim()));
                },
              ),
            ),
            const Divider(height: 1),
            async.when(
              loading: () => const LoadingView(),
              error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(projectsProvider(filter))),
              data: (list) => list.isEmpty
                  ? const EmptyState('No projects found', icon: Icons.work_off_outlined)
                  : Column(children: [
                      for (final (i, p) in list.indexed) ...[if (i > 0) const Divider(height: 1), ProjectTile(p)],
                    ]),
            ),
          ]),
        ),
      ],
    );
  }
}

class ProjectTile extends StatelessWidget {
  const ProjectTile(this.p, {super.key});
  final Project p;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.go('/projects/${p.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${p.code}  ', style: Theme.of(context).textTheme.bodySmall),
                TextSpan(text: p.name, style: Theme.of(context).textTheme.titleSmall),
              ])),
            ),
            StatusBadge.project(p.status),
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _meta(context, Icons.business_outlined, p.clientName),
            if (p.supervisorName != null) _meta(context, Icons.engineering_outlined, p.supervisorName!),
            if (p.location != null) _meta(context, Icons.place_outlined, p.location!),
            _meta(context, Icons.event_outlined, 'Due ${fmtDate(p.expectedCompletionDate)}', color: p.isOverdue ? AppColors.critical : null),
            StatusBadge.priority(p.priority),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: LinearProgressIndicator(value: p.progress / 100, minHeight: 6, borderRadius: BorderRadius.circular(3), color: AppColors.accent, backgroundColor: AppColors.border)),
            const SizedBox(width: 8),
            Text('${p.progress}%', style: Theme.of(context).textTheme.bodySmall),
          ]),
        ]),
      ),
    );
  }

  Widget _meta(BuildContext context, IconData icon, String text, {Color? color}) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color ?? AppColors.subdued),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color)),
      ]);
}
