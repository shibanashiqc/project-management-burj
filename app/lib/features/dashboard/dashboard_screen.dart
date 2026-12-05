import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../shell/app_shell.dart';

String _greeting() {
  final h = DateTime.now().hour;
  return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
}

/// Parsed dashboard payload shared by the desktop and phone layouts.
class _Dash {
  _Dash(Map<String, dynamic> d)
      : projects = (d['projects'] as Map).cast<String, dynamic>(),
        work = (d['work'] as Map).cast<String, dynamic>(),
        tasks = (d['tasks'] as Map).cast<String, dynamic>(),
        finance = (d['finance'] as Map?)?.cast<String, dynamic>(),
        overdue = (d['overdueProjects'] as List).cast<Map<String, dynamic>>(),
        upcoming = (d['upcomingDeadlines'] as List).cast<Map<String, dynamic>>(),
        reports = (d['recentReports'] as List).cast<Map<String, dynamic>>(),
        trend = ((d['trend'] as List?) ?? const []).cast<Map<String, dynamic>>();
  final Map<String, dynamic> projects, work, tasks;
  final Map<String, dynamic>? finance;
  final List<Map<String, dynamic>> overdue, upcoming, reports, trend;

  int get active => (work['pending'] as int) + (work['ongoing'] as int);
  int get tasksTotal => (tasks['PENDING'] as int) + (tasks['IN_PROGRESS'] as int) + (tasks['COMPLETED'] as int);
  int get taskPct => tasksTotal == 0 ? 0 : ((tasks['COMPLETED'] as int) * 100 / tasksTotal).round();
  List<String> get monthLabels => [for (final t in trend) DateFormat('MMM').format(DateTime.parse('${t['month']}-01'))];
  List<double> series(String key) => [for (final t in trend) (t[key] as num).toDouble()];
}

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(dashboardProvider);
    return async.when(
      loading: () => const LoadingView(rows: 5),
      error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(dashboardProvider)),
      data: (d) => isDesktopLayout(context) ? _DesktopDashboard(_Dash(d)) : _MobileDashboard(_Dash(d)),
    );
  }
}

List<ChartSlice> _statusSlices(BuildContext context, _Dash d) {
  final p = context.pal;
  return [
    ChartSlice('Planned', (d.projects['PLANNED'] as int).toDouble(), p.info),
    ChartSlice('Ongoing', (d.projects['ONGOING'] as int).toDouble(), p.brand),
    ChartSlice('On hold', (d.projects['ON_HOLD'] as int).toDouble(), p.warning),
    ChartSlice('Completed', (d.projects['COMPLETED'] as int).toDouble(), p.success),
    ChartSlice('Closed', (d.projects['CLOSED'] as int).toDouble(), p.violet),
  ];
}

// ---------------------------------------------------------------- Desktop

class _DesktopDashboard extends ConsumerWidget {
  const _DesktopDashboard(this.d);
  final _Dash d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final user = ref.watch(currentUserProvider);
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';
    final f = d.finance;
    final completedSpark = d.series('completedProjects');

    return PageBody(
      title: '${_greeting()}, ${user.name.split(' ').first}',
      subtitle: "${DateFormat('EEEE, d MMMM').format(DateTime.now())} · here's what's happening across your projects",
      onRefresh: () async => ref.invalidate(dashboardProvider),
      actions: [
        OutlinedButton.icon(onPressed: () => context.go('/projects'), icon: const Icon(Icons.folder_outlined, size: 18), label: const Text('All projects')),
        if (user.role.canManageProjects)
          FilledButton.icon(onPressed: () => context.go('/projects/new'), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('New project')),
      ],
      children: [
        ResponsiveGrid(minItemWidth: 230, children: [
          StatTile(icon: Icons.folder_open_rounded, tone: BadgeTone.brand, label: 'Active projects', value: '${d.active}', footnote: '${d.work['pending']} planned · ${d.work['ongoing']} ongoing', onTap: () => context.go('/projects')),
          StatTile(icon: Icons.construction_rounded, tone: BadgeTone.info, label: 'Ongoing on site', value: '${d.work['ongoing']}', footnote: 'Includes projects on hold', onTap: () => context.go('/projects?status=ONGOING')),
          StatTile(icon: Icons.task_alt_rounded, tone: BadgeTone.success, label: 'Completed', value: '${d.work['completed']}', footnote: 'Completed per month, last 6 months', spark: completedSpark, onTap: () => context.go('/projects?status=COMPLETED')),
          StatTile(icon: Icons.warning_amber_rounded, tone: d.overdue.isEmpty ? BadgeTone.neutral : BadgeTone.critical, label: 'Overdue', value: '${d.overdue.length}', color: d.overdue.isEmpty ? null : p.danger, footnote: d.overdue.isEmpty ? 'Everything is on schedule' : 'Past expected completion'),
        ]),
        if (f != null)
          ResponsiveGrid(minItemWidth: 230, children: [
            StatTile(icon: Icons.receipt_long_rounded, tone: BadgeTone.violet, label: 'Total invoiced', value: fmtMoney(f['totalInvoiced'] as num, currency), spark: d.series('invoiced'), footnote: 'Including VAT', onTap: () => context.go('/accounts')),
            StatTile(icon: Icons.savings_outlined, tone: BadgeTone.success, label: 'Received', value: fmtMoney(f['totalReceived'] as num, currency), spark: d.series('received'), footnote: 'Payments recorded', onTap: () => context.go('/accounts')),
            StatTile(icon: Icons.hourglass_bottom_rounded, tone: BadgeTone.warning, label: 'Outstanding', value: fmtMoney(f['totalOutstanding'] as num, currency), footnote: 'Still to collect', onTap: () => context.go('/accounts')),
            StatTile(icon: Icons.event_busy_rounded, tone: (f['overdueInvoices'] as num) > 0 ? BadgeTone.critical : BadgeTone.neutral, label: 'Overdue invoices', value: '${f['overdueInvoices']}', footnote: 'Past expected payment date', onTap: () => context.go('/accounts')),
          ]),
        LayoutBuilder(builder: (context, c) {
          final cashOrTasks = f != null
              ? SectionCard(
                  title: 'Cash flow',
                  subtitle: 'Invoiced vs received, last 6 months',
                  icon: Icons.bar_chart_rounded,
                  fill: true,
                  child: BarChart(labels: d.monthLabels, series: [
                    BarSeries('Invoiced', p.brand, d.series('invoiced')),
                    BarSeries('Received', p.success, d.series('received')),
                  ]),
                )
              : _TasksCard(d);
          final status = SectionCard(
            title: 'Projects by status',
            icon: Icons.donut_large_rounded,
            fill: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: DonutChart(slices: _statusSlices(context, d), centerValue: '${d.projects.values.fold<int>(0, (a, b) => a + (b as int))}', centerLabel: 'projects'),
            ),
          );
          if (c.maxWidth < 1000) return Column(children: [cashOrTasks, const SizedBox(height: 20), status]);
          return SizedBox(
            height: 400,
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(flex: 3, child: cashOrTasks),
              const SizedBox(width: 20),
              Expanded(flex: 2, child: status),
            ]),
          );
        }),
        if (f != null) _TasksCard(d),
        ResponsiveGrid(minItemWidth: 460, spacing: 20, children: [
          SectionCard(
            title: 'Needs attention',
            subtitle: 'Overdue projects',
            icon: Icons.priority_high_rounded,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: d.overdue.isEmpty
                ? const EmptyState('No project is past its deadline.', title: 'All on track', icon: Icons.verified_outlined, tone: BadgeTone.success)
                : Column(children: [for (final x in d.overdue) _ProjectLine(x, overdue: true)]),
          ),
          SectionCard(
            title: 'Due this week',
            subtitle: 'Expected completion in the next 7 days',
            icon: Icons.event_outlined,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: d.upcoming.isEmpty
                ? const EmptyState('Nothing is due in the next 7 days.', title: 'Clear week', icon: Icons.event_available_outlined)
                : Column(children: [for (final x in d.upcoming) _ProjectLine(x)]),
          ),
        ]),
        SectionCard(
          title: 'Recent site activity',
          subtitle: 'Latest supervisor daily reports',
          icon: Icons.history_rounded,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: d.reports.isEmpty
              ? const EmptyState('Daily reports from supervisors will show up here.', title: 'No reports yet', icon: Icons.edit_note_rounded)
              : Column(children: [for (final (i, r) in d.reports.indexed) _ReportItem(r, last: i == d.reports.length - 1)]),
        ),
      ],
    );
  }
}

class _TasksCard extends StatelessWidget {
  const _TasksCard(this.d);
  final _Dash d;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final done = d.tasks['COMPLETED'] as int, prog = d.tasks['IN_PROGRESS'] as int, pend = d.tasks['PENDING'] as int;
    Widget seg(int n, Color c) => n == 0 ? const SizedBox.shrink() : Expanded(flex: n, child: Container(height: 12, color: c));
    Widget stat(String l, int n, Color c) => Expanded(
          child: Row(children: [
            Container(width: 4, height: 34, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(4))),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$n', style: context.tt.titleLarge),
              Text(l, style: context.tt.bodySmall),
            ]),
          ]),
        );
    return SectionCard(
      title: 'Task progress',
      subtitle: '${d.taskPct}% of ${d.tasksTotal} tasks completed',
      icon: Icons.checklist_rounded,
      child: d.tasksTotal == 0
          ? const EmptyState('Break projects into tasks and milestones to track progress here.', title: 'No tasks yet', icon: Icons.checklist_rounded)
          : Column(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Row(children: [seg(done, p.success), seg(prog, p.brand), seg(pend, p.neutralSoft)]),
              ),
              const SizedBox(height: 16),
              Row(children: [stat('Completed', done, p.success), stat('In progress', prog, p.brand), stat('Pending', pend, p.borderStrong)]),
            ]),
    );
  }
}

class _ProjectLine extends StatelessWidget {
  const _ProjectLine(this.x, {this.overdue = false});
  final Map<String, dynamic> x;
  final bool overdue;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final due = DateTime.parse(x['expectedCompletionDate']).toLocal();
    final days = DateTime.now().difference(due).inDays;
    return InkWell(
      onTap: () => context.go('/projects/${x['id']}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          IconBadge(overdue ? Icons.schedule_rounded : Icons.event_outlined, tone: overdue ? BadgeTone.critical : BadgeTone.info, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x['name'], style: context.tt.titleSmall, overflow: TextOverflow.ellipsis),
              Text('${x['code']} · due ${fmtDate(due)}', style: context.tt.bodySmall),
            ]),
          ),
          if (overdue) Text('$days d late', style: context.tt.labelMedium?.copyWith(color: p.danger)) else StatusBadge.priority(Priority.parse(x['priority'])),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right_rounded, size: 18, color: p.faint),
        ]),
      ),
    );
  }
}

class _ReportItem extends StatelessWidget {
  const _ReportItem(this.r, {this.last = false});
  final Map<String, dynamic> r;
  final bool last;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return InkWell(
      onTap: () => context.go('/projects/${r['project']['id']}'),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Column(children: [
            const SizedBox(height: 14),
            Container(width: 10, height: 10, decoration: BoxDecoration(color: p.brand, shape: BoxShape.circle, border: Border.all(color: p.brandSoft, width: 3))),
            if (!last) Expanded(child: Container(width: 2, color: p.border)),
          ]),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('${r['project']['name']}', style: context.tt.titleSmall, overflow: TextOverflow.ellipsis)),
                  Text(fmtDate(DateTime.parse(r['reportDate'])), style: context.tt.bodySmall),
                ]),
                const SizedBox(height: 2),
                Text('${r['workDone']}', style: context.tt.bodyMedium?.copyWith(color: p.muted), maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 6),
                Wrap(spacing: 12, children: [
                  _meta(context, Icons.person_outline_rounded, '${r['author']['name']}'),
                  _meta(context, Icons.groups_2_outlined, '${r['employeesWorked']} workers'),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _meta(BuildContext context, IconData i, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 14, color: context.pal.faint),
        const SizedBox(width: 4),
        Text(t, style: context.tt.bodySmall),
      ]);
}

// ---------------------------------------------------------------- Phone

class _MobileDashboard extends ConsumerWidget {
  const _MobileDashboard(this.d);
  final _Dash d;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final user = ref.watch(currentUserProvider);
    final currency = ref.watch(settingsProvider).value?.currency ?? 'AED';
    final f = d.finance;

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(dashboardProvider),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 110), children: [
        // Hero card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)]),
            boxShadow: [BoxShadow(color: const Color(0xFF4F46E5).withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${_greeting()},', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 14)),
            Text(user.name.split(' ').first, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
            const SizedBox(height: 18),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${d.active}', style: const TextStyle(color: Colors.white, fontSize: 40, fontWeight: FontWeight.w700, height: 1)),
                  const SizedBox(height: 4),
                  Text('active projects', style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13)),
                ]),
              ),
              SizedBox(
                width: 76,
                height: 76,
                child: Stack(fit: StackFit.expand, children: [
                  CircularProgressIndicator(value: 1, strokeWidth: 7, color: Colors.white.withValues(alpha: 0.2)),
                  CircularProgressIndicator(value: d.taskPct / 100, strokeWidth: 7, color: Colors.white, strokeCap: StrokeCap.round),
                  Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${d.taskPct}%', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                      Text('tasks', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 10)),
                    ]),
                  ),
                ]),
              ),
            ]),
          ]),
        ),
        const SizedBox(height: 18),
        // Status pills
        SizedBox(
          height: 92,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            _Pill(icon: Icons.event_note_rounded, tone: BadgeTone.info, value: '${d.work['pending']}', label: 'Planned', onTap: () => context.go('/projects?status=PLANNED')),
            _Pill(icon: Icons.construction_rounded, tone: BadgeTone.brand, value: '${d.work['ongoing']}', label: 'Ongoing', onTap: () => context.go('/projects?status=ONGOING')),
            _Pill(icon: Icons.task_alt_rounded, tone: BadgeTone.success, value: '${d.work['completed']}', label: 'Completed', onTap: () => context.go('/projects?status=COMPLETED')),
            _Pill(icon: Icons.warning_amber_rounded, tone: d.overdue.isEmpty ? BadgeTone.neutral : BadgeTone.critical, value: '${d.overdue.length}', label: 'Overdue'),
          ]),
        ),
        if (f != null) ...[
          const SizedBox(height: 18),
          _MobileSection(
            title: 'Money',
            action: TextButton(onPressed: () => context.go('/accounts'), child: const Text('Accounts')),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.border)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Outstanding', style: context.tt.bodySmall),
                Text(fmtMoney(f['totalOutstanding'] as num, currency), style: context.tt.headlineMedium),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _MiniStat('Invoiced', fmtMoney(f['totalInvoiced'] as num, currency), p.brand)),
                  Expanded(child: _MiniStat('Received', fmtMoney(f['totalReceived'] as num, currency), p.success)),
                ]),
                const SizedBox(height: 14),
                BarChart(height: 130, labels: d.monthLabels, series: [BarSeries('Invoiced', p.brand, d.series('invoiced')), BarSeries('Received', p.success, d.series('received'))]),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 18),
        _MobileSection(
          title: 'Needs attention',
          child: d.overdue.isEmpty && d.upcoming.isEmpty
              ? Container(
                  decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.border)),
                  child: const EmptyState('No overdue projects and nothing due this week.', title: 'All on track', icon: Icons.verified_outlined, tone: BadgeTone.success),
                )
              : Column(children: [
                  for (final x in d.overdue) _MobileProjectCard(x, overdue: true),
                  for (final x in d.upcoming) _MobileProjectCard(x),
                ]),
        ),
        if (d.reports.isNotEmpty) ...[
          const SizedBox(height: 18),
          _MobileSection(
            title: 'Recent site activity',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: p.border)),
              child: Column(children: [for (final (i, r) in d.reports.indexed) _ReportItem(r, last: i == d.reports.length - 1)]),
            ),
          ),
        ],
      ]),
    );
  }
}

class _MobileSection extends StatelessWidget {
  const _MobileSection({required this.title, required this.child, this.action});
  final String title;
  final Widget child;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Row(children: [Expanded(child: Text(title, style: context.tt.titleLarge)), ?action]),
        ),
        child,
      ]);
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.tone, required this.value, required this.label, this.onTap});
  final IconData icon;
  final BadgeTone tone;
  final String value, label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: p.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            width: 118,
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconBadge(icon, tone: tone, size: 30),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(value, style: context.tt.headlineSmall),
                const SizedBox(width: 6),
                Flexible(child: Padding(padding: const EdgeInsets.only(bottom: 3), child: Text(label, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis))),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value, this.color);
  final String label, value;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: context.tt.bodySmall),
            Text(value, style: context.tt.titleSmall, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]);
}

class _MobileProjectCard extends StatelessWidget {
  const _MobileProjectCard(this.x, {this.overdue = false});
  final Map<String, dynamic> x;
  final bool overdue;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final due = DateTime.parse(x['expectedCompletionDate']).toLocal();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: overdue ? p.danger.withValues(alpha: 0.35) : p.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => context.go('/projects/${x['id']}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              IconBadge(overdue ? Icons.schedule_rounded : Icons.event_outlined, tone: overdue ? BadgeTone.critical : BadgeTone.info, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x['name'], style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(overdue ? 'Overdue since ${fmtDate(due)}' : 'Due ${fmtDate(due)}', style: context.tt.bodySmall?.copyWith(color: overdue ? p.danger : null)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, color: p.faint),
            ]),
          ),
        ),
      ),
    );
  }
}
