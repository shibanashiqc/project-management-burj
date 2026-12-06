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

/// Plan work: activities and milestones, assignment and progress.
class TasksTab extends ConsumerWidget {
  const TasksTab({super.key, required this.project});
  final Project project;

  bool _canEdit(AppUser u) => u.role.canManageProjects || (u.role == Role.supervisor && project.supervisorId == u.id);

  void _refresh(WidgetRef ref) {
    ref.invalidate(tasksProvider(project.id));
    refreshProject(ref, project.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final canEdit = _canEdit(user) && project.status != ProjectStatus.closed && project.status != ProjectStatus.archived;
    final async = ref.watch(tasksProvider(project.id));

    return PageBody(
      onRefresh: () async => ref.invalidate(tasksProvider(project.id)),
      children: [
        SectionCard(
          title: 'Activities and milestones',
          action: canEdit ? FilledButton.icon(onPressed: () => _edit(context, ref, null), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('Add')) : null,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: async.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(tasksProvider(project.id))),
            data: (tasks) => tasks.isEmpty
                ? const EmptyState('No tasks yet. Break the project into activities and milestones.')
                : Column(children: [
                    for (final (i, t) in tasks.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(t.isMilestone ? LucideIcons.flag : LucideIcons.circleCheckBig, color: t.status == TaskStatus.completed ? context.pal.brand : context.pal.muted),
                        title: Text(t.title, style: t.status == TaskStatus.completed ? const TextStyle(decoration: TextDecoration.lineThrough) : null),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text([
                            if (t.assigneeName != null) t.assigneeName!,
                            if (t.dueDate != null) 'Due ${fmtDate(t.dueDate)}',
                          ].join(' · ')),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(value: t.progress / 100, minHeight: 4, borderRadius: BorderRadius.circular(2), color: context.pal.brand, backgroundColor: context.pal.border),
                        ]),
                        trailing: Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          StatusBadge.task(t.status),
                          if (canEdit)
                            PopupMenuButton<String>(
                              onSelected: (v) async {
                                if (v == 'progress') _progress(context, ref, t);
                                if (v == 'edit') _edit(context, ref, t);
                                if (v == 'delete' && await confirm(context, 'Delete task', 'Delete "${t.title}"?', confirmLabel: 'Delete', destructive: true) && context.mounted) {
                                  await runAction(context, () async {
                                    await ref.read(apiProvider).delete('/tasks/${t.id}');
                                    _refresh(ref);
                                  });
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'progress', child: Text('Update progress')),
                                PopupMenuItem(value: 'edit', child: Text('Edit')),
                                PopupMenuItem(value: 'delete', child: Text('Delete')),
                              ],
                            ),
                        ]),
                        onTap: canEdit ? () => _progress(context, ref, t) : null,
                      ),
                    ],
                  ]),
          ),
        ),
      ],
    );
  }

  Future<void> _progress(BuildContext context, WidgetRef ref, TaskItem t) async {
    double value = t.progress.toDouble();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AppDialog(
          title: Text(t.title),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${value.round()}%', style: Theme.of(c).textTheme.headlineSmall),
              Slider(value: value, max: 100, divisions: 20, label: '${value.round()}%', onChanged: (v) => set(() => value = v)),
            ]),
          ),
          actions: [
            OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    await runAction(context, () async {
      await ref.read(apiProvider).patch('/tasks/${t.id}', {'progress': value.round()});
      _refresh(ref);
    });
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, TaskItem? t) async {
    final title = TextEditingController(text: t?.title);
    final desc = TextEditingController(text: t?.description);
    bool milestone = t?.isMilestone ?? false;
    String? assignee = t?.assigneeId;
    Priority priority = t?.priority ?? Priority.medium;
    DateTime? start = t?.startDate, due = t?.dueDate;
    final form = GlobalKey<FormState>();
    final people = <AppUser>[
      if (project.supervisorId != null) AppUser(id: project.supervisorId!, name: '${project.supervisorName ?? 'Supervisor'} (supervisor)', role: Role.supervisor),
      ...project.members.where((m) => m.id != project.supervisorId),
    ];

    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AppDialog(
          title: Text(t == null ? 'Add task' : 'Edit task'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: FormGrid(children: [
                  FullWidth(LabeledField(label: 'Title', controller: title, required: true)),
                  FullWidth(LabeledField(label: 'Description', controller: desc, maxLines: 3)),
                  DropdownField<String>(
                    label: 'Assign to',
                    value: people.any((p) => p.id == assignee) ? assignee : null,
                    items: people.map((p) => p.id).toList(),
                    itemLabel: (id) => people.firstWhere((p) => p.id == id).name,
                    onChanged: (v) => set(() => assignee = v),
                  ),
                  DropdownField<Priority>(label: 'Priority', value: priority, items: Priority.values, itemLabel: (p) => p.label, onChanged: (v) => set(() => priority = v ?? priority)),
                  DateField(label: 'Start date', value: start, onChanged: (v) => set(() => start = v)),
                  DateField(label: 'Due date', value: due, onChanged: (v) => set(() => due = v)),
                  FullWidth(CheckboxListTile(contentPadding: EdgeInsets.zero, value: milestone, onChanged: (v) => set(() => milestone = v ?? false), title: const Text('This is a milestone'))),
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
    final body = {
      'title': title.text.trim(),
      'description': nullIfEmpty(desc.text),
      'isMilestone': milestone,
      'assigneeId': assignee,
      'priority': priority.api,
      'startDate': start == null ? null : apiDate(start!),
      'dueDate': due == null ? null : apiDate(due!),
    };
    await runAction(context, () async {
      final api = ref.read(apiProvider);
      if (t == null) {
        await api.post('/projects/${project.id}/tasks', body..removeWhere((k, v) => v == null));
      } else {
        await api.patch('/tasks/${t.id}', body);
      }
      _refresh(ref);
    });
  }
}
