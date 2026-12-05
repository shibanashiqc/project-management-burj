import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final async = ref.watch(dashboardProvider);
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';

    return async.when(
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(dashboardProvider)),
      data: (d) {
        final work = d['work'] as Map<String, dynamic>;
        final tasks = d['tasks'] as Map<String, dynamic>;
        final finance = d['finance'] as Map<String, dynamic>?;
        final overdue = (d['overdueProjects'] as List).cast<Map<String, dynamic>>();
        final upcoming = (d['upcomingDeadlines'] as List).cast<Map<String, dynamic>>();
        final reports = (d['recentReports'] as List).cast<Map<String, dynamic>>();

        return PageBody(
          title: 'Hello, ${user.name.split(' ').first}',
          subtitle: user.role.label,
          onRefresh: () async => ref.invalidate(dashboardProvider),
          actions: [
            if (user.role.canManageProjects)
              FilledButton.icon(onPressed: () => context.go('/projects/new'), icon: const Icon(Icons.add, size: 18), label: const Text('New project')),
          ],
          children: [
            ResponsiveGrid(minItemWidth: 180, children: [
              StatTile(label: 'Pending (planned)', value: '${work['pending']}', color: AppColors.infoFg, onTap: () => context.go('/projects?status=PLANNED')),
              StatTile(label: 'Ongoing', value: '${work['ongoing']}', color: AppColors.attentionFg, onTap: () => context.go('/projects?status=ONGOING')),
              StatTile(label: 'Completed', value: '${work['completed']}', color: AppColors.successFg, onTap: () => context.go('/projects?status=COMPLETED')),
              StatTile(label: 'Overdue', value: '${overdue.length}', color: overdue.isEmpty ? null : AppColors.critical),
            ]),
            SectionCard(
              title: 'Tasks',
              child: _TaskBar(pending: tasks['PENDING'] as int, inProgress: tasks['IN_PROGRESS'] as int, completed: tasks['COMPLETED'] as int),
            ),
            if (finance != null)
              ResponsiveGrid(minItemWidth: 200, children: [
                StatTile(label: 'Total invoiced', value: fmtMoney(finance['totalInvoiced'] as num, currency), onTap: () => context.go('/accounts')),
                StatTile(label: 'Received', value: fmtMoney(finance['totalReceived'] as num, currency), color: AppColors.successFg, onTap: () => context.go('/accounts')),
                StatTile(label: 'Outstanding', value: fmtMoney(finance['totalOutstanding'] as num, currency), color: AppColors.warningFg, onTap: () => context.go('/accounts')),
                StatTile(label: 'Overdue invoices', value: '${finance['overdueInvoices']}', color: (finance['overdueInvoices'] as num) > 0 ? AppColors.critical : null, onTap: () => context.go('/accounts')),
              ]),
            ResponsiveGrid(minItemWidth: 420, children: [
              SectionCard(
                title: 'Overdue projects',
                child: overdue.isEmpty
                    ? const EmptyState('Nothing overdue', icon: Icons.check_circle_outline)
                    : Column(children: [for (final p in overdue) _ProjectRow(p, critical: true)]),
              ),
              SectionCard(
                title: 'Due in the next 7 days',
                child: upcoming.isEmpty
                    ? const EmptyState('No deadlines this week', icon: Icons.event_available_outlined)
                    : Column(children: [for (final p in upcoming) _ProjectRow(p)]),
              ),
            ]),
            SectionCard(
              title: 'Latest daily reports',
              child: reports.isEmpty
                  ? const EmptyState('No reports yet')
                  : Column(children: [
                      for (final r in reports)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${r['project']['code']} · ${r['project']['name']}'),
                          subtitle: Text('${fmtDate(DateTime.parse(r['reportDate']))} · ${r['author']['name']} · ${r['employeesWorked']} workers\n${r['workDone']}', maxLines: 3, overflow: TextOverflow.ellipsis),
                          isThreeLine: true,
                          onTap: () => context.go('/projects/${r['project']['id']}'),
                        ),
                    ]),
            ),
          ],
        );
      },
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow(this.p, {this.critical = false});
  final Map<String, dynamic> p;
  final bool critical;
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('${p['code']} · ${p['name']}', overflow: TextOverflow.ellipsis),
        subtitle: Text('Due ${fmtDate(DateTime.parse(p['expectedCompletionDate']).toLocal())}', style: TextStyle(color: critical ? AppColors.critical : null)),
        trailing: StatusBadge.priority(Priority.parse(p['priority'])),
        onTap: () => context.go('/projects/${p['id']}'),
      );
}

class _TaskBar extends StatelessWidget {
  const _TaskBar({required this.pending, required this.inProgress, required this.completed});
  final int pending, inProgress, completed;
  @override
  Widget build(BuildContext context) {
    final total = pending + inProgress + completed;
    if (total == 0) return const EmptyState('No tasks planned yet');
    Widget seg(int n, Color c) => n == 0 ? const SizedBox.shrink() : Expanded(flex: n, child: Container(height: 10, color: c));
    Widget legend(String l, int n, Color c) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 6),
          Text('$l $n'),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: Row(children: [seg(completed, AppColors.accent), seg(inProgress, const Color(0xFFE8C600)), seg(pending, AppColors.border)]),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 16, runSpacing: 6, children: [
        legend('Completed', completed, AppColors.accent),
        legend('In progress', inProgress, const Color(0xFFE8C600)),
        legend('Pending', pending, AppColors.border),
      ]),
    ]);
  }
}
