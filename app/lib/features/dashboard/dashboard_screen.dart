import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
        OutlinedButton.icon(onPressed: () => context.go('/projects'), icon: const Icon(LucideIcons.folder, size: 18), label: const Text('All projects')),
        if (user.role.canManageProjects)
          FilledButton.icon(onPressed: () => context.go('/projects/new'), icon: const Icon(LucideIcons.plus, size: 18), label: const Text('New project')),
      ],
      children: [
        ResponsiveGrid(minItemWidth: 230, children: [
          StatTile(icon: LucideIcons.folderOpen, tone: BadgeTone.brand, label: 'Active projects', value: '${d.active}', footnote: '${d.work['pending']} planned · ${d.work['ongoing']} ongoing', onTap: () => context.go('/projects')),
          StatTile(icon: LucideIcons.hardHat, tone: BadgeTone.info, label: 'Ongoing on site', value: '${d.work['ongoing']}', footnote: 'Includes projects on hold', onTap: () => context.go('/projects?status=ONGOING')),
          StatTile(icon: LucideIcons.circleCheckBig, tone: BadgeTone.success, label: 'Completed', value: '${d.work['completed']}', footnote: 'Completed per month, last 6 months', spark: completedSpark, onTap: () => context.go('/projects?status=COMPLETED')),
          StatTile(icon: LucideIcons.triangleAlert, tone: d.overdue.isEmpty ? BadgeTone.neutral : BadgeTone.critical, label: 'Overdue', value: '${d.overdue.length}', color: d.overdue.isEmpty ? null : p.danger, footnote: d.overdue.isEmpty ? 'Everything is on schedule' : 'Past expected completion'),
        ]),
        if (f != null)
          ResponsiveGrid(minItemWidth: 230, children: [
            StatTile(icon: LucideIcons.receiptText, tone: BadgeTone.violet, label: 'Total invoiced', value: fmtMoney(f['totalInvoiced'] as num, currency), spark: d.series('invoiced'), footnote: 'Including VAT', onTap: () => context.go('/accounts')),
            StatTile(icon: LucideIcons.piggyBank, tone: BadgeTone.success, label: 'Received', value: fmtMoney(f['totalReceived'] as num, currency), spark: d.series('received'), footnote: 'Payments recorded', onTap: () => context.go('/accounts')),
            StatTile(icon: LucideIcons.hourglass, tone: BadgeTone.warning, label: 'Outstanding', value: fmtMoney(f['totalOutstanding'] as num, currency), footnote: 'Still to collect', onTap: () => context.go('/accounts')),
            StatTile(icon: LucideIcons.calendarX, tone: (f['overdueInvoices'] as num) > 0 ? BadgeTone.critical : BadgeTone.neutral, label: 'Overdue invoices', value: '${f['overdueInvoices']}', footnote: 'Past expected payment date', onTap: () => context.go('/accounts')),
          ]),
        LayoutBuilder(builder: (context, c) {
          final cashOrTasks = f != null
              ? SectionCard(
                  title: 'Cash flow',
                  subtitle: 'Invoiced vs received, last 6 months',
                  icon: LucideIcons.chartColumn,
                  fill: true,
                  child: BarChart(labels: d.monthLabels, series: [
                    BarSeries('Invoiced', p.brand, d.series('invoiced')),
                    BarSeries('Received', p.success, d.series('received')),
                  ]),
                )
              : _TasksCard(d);
          final status = SectionCard(
            title: 'Projects by status',
            icon: LucideIcons.chartPie,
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
            icon: LucideIcons.circleAlert,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: d.overdue.isEmpty
                ? const EmptyState('No project is past its deadline.', title: 'All on track', icon: LucideIcons.badgeCheck, tone: BadgeTone.success)
                : Column(children: [for (final x in d.overdue) _ProjectLine(x, overdue: true)]),
          ),
          SectionCard(
            title: 'Due this week',
            subtitle: 'Expected completion in the next 7 days',
            icon: LucideIcons.calendar,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: d.upcoming.isEmpty
                ? const EmptyState('Nothing is due in the next 7 days.', title: 'Clear week', icon: LucideIcons.calendarCheck)
                : Column(children: [for (final x in d.upcoming) _ProjectLine(x)]),
          ),
        ]),
        SectionCard(
          title: 'Recent site activity',
          subtitle: 'Latest supervisor daily reports',
          icon: LucideIcons.history,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: d.reports.isEmpty
              ? const EmptyState('Daily reports from supervisors will show up here.', title: 'No reports yet', icon: LucideIcons.notebookPen)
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
      icon: LucideIcons.listChecks,
      child: d.tasksTotal == 0
          ? const EmptyState('Break projects into tasks and milestones to track progress here.', title: 'No tasks yet', icon: LucideIcons.listChecks)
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
          IconBadge(overdue ? LucideIcons.clock : LucideIcons.calendar, tone: overdue ? BadgeTone.critical : BadgeTone.info, size: 34),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(x['name'], style: context.tt.titleSmall, overflow: TextOverflow.ellipsis),
              Text('${x['code']} · due ${fmtDate(due)}', style: context.tt.bodySmall),
            ]),
          ),
          if (overdue) Text('$days d late', style: context.tt.labelMedium?.copyWith(color: p.danger)) else StatusBadge.priority(Priority.parse(x['priority'])),
          const SizedBox(width: 6),
          Icon(LucideIcons.chevronRight, size: 18, color: p.faint),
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
                  _meta(context, LucideIcons.user, '${r['author']['name']}'),
                  _meta(context, LucideIcons.users, '${r['employeesWorked']} workers'),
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
        _HeroCard(d: d, firstName: user.name.split(' ').first, role: user.role.label),
        const SizedBox(height: 18),
        // Status pills
        SizedBox(
          height: 92,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            _Pill(icon: LucideIcons.calendarDays, tone: BadgeTone.info, value: '${d.work['pending']}', label: 'Planned', onTap: () => context.go('/projects?status=PLANNED')),
            _Pill(icon: LucideIcons.hardHat, tone: BadgeTone.brand, value: '${d.work['ongoing']}', label: 'Ongoing', onTap: () => context.go('/projects?status=ONGOING')),
            _Pill(icon: LucideIcons.circleCheckBig, tone: BadgeTone.success, value: '${d.work['completed']}', label: 'Completed', onTap: () => context.go('/projects?status=COMPLETED')),
            _Pill(icon: LucideIcons.triangleAlert, tone: d.overdue.isEmpty ? BadgeTone.neutral : BadgeTone.critical, value: '${d.overdue.length}', label: 'Overdue'),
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
                  child: const EmptyState('No overdue projects and nothing due this week.', title: 'All on track', icon: LucideIcons.badgeCheck, tone: BadgeTone.success),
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
              IconBadge(overdue ? LucideIcons.clock : LucideIcons.calendar, tone: overdue ? BadgeTone.critical : BadgeTone.info, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x['name'], style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(overdue ? 'Overdue since ${fmtDate(due)}' : 'Due ${fmtDate(due)}', style: context.tt.bodySmall?.copyWith(color: overdue ? p.danger : null)),
                ]),
              ),
              Icon(LucideIcons.chevronRight, color: p.faint),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Mobile dashboard hero: deep navy gradient with soft glows and a dot pattern,
/// greeting with date and role, the active-project count, a gradient task ring,
/// and quick stat chips for what needs attention.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.d, required this.firstName, required this.role});
  final _Dash d;
  final String firstName, role;

  @override
  Widget build(BuildContext context) {
    final white = Colors.white;
    final soft = white.withValues(alpha: 0.72);
    final openTasks = (d.tasks['PENDING'] as int) + (d.tasks['IN_PROGRESS'] as int);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B1E4F).withValues(alpha: context.isDark ? 0.5 : 0.28),
            blurRadius: 28,
            offset: const Offset(0, 14),
            spreadRadius: -6,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF070A14), Color(0xFF0C1A3D), Color(0xFF15367F)], stops: [0, 0.55, 1]),
                ),
              ),
            ),
            const Positioned(top: -70, right: -50, child: _Glow(size: 220, color: Color(0xFF3B82F6), alpha: 0.45)),
            const Positioned(bottom: -90, left: -60, child: _Glow(size: 220, color: Color(0xFF8B5CF6), alpha: 0.28)),
            const Positioned.fill(child: CustomPaint(painter: _DotsPainter())),
            // Fine highlight along the top edge.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: white.withValues(alpha: 0.09)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: _GlassChip(icon: LucideIcons.calendarDays, label: DateFormat('EEE, d MMM').format(DateTime.now()))),
                      const SizedBox(width: 8),
                      const Spacer(),
                      Flexible(child: _GlassChip(icon: LucideIcons.shieldCheck, label: role)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    '${_greeting()},',
                    style: TextStyle(color: soft, fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    firstName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: white, fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.6, height: 1.15),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '${d.active}',
                                  style: TextStyle(color: white, fontSize: 44, fontWeight: FontWeight.w700, height: 1, letterSpacing: -1.5),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'active\nprojects',
                                    style: TextStyle(color: soft, fontSize: 12.5, height: 1.25, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text('${d.work['ongoing']} ongoing · ${d.work['pending']} planned', style: TextStyle(color: white.withValues(alpha: 0.6), fontSize: 12)),
                          ],
                        ),
                      ),
                      _GradientRing(percent: d.taskPct, size: 92, stroke: 9),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(height: 1, color: white.withValues(alpha: 0.1)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroStat(value: '${d.overdue.length}', label: 'Overdue', dot: const Color(0xFFF87171), onTap: () => context.go('/projects?status=ONGOING')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _HeroStat(value: '${d.upcoming.length}', label: 'Due soon', dot: const Color(0xFFFBBF24), onTap: () => context.go('/projects')),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _HeroStat(value: '$openTasks', label: 'Open tasks', dot: const Color(0xFF34D399), onTap: () => context.go('/projects')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color, required this.alpha});
  final double size, alpha;
  final Color color;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: alpha),
            color.withValues(alpha: 0),
          ],
        ),
      ),
    ),
  );
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter();
  @override
  void paint(Canvas canvas, Size size) {
    const gap = 16.0;
    for (double y = gap / 2; y < size.height; y += gap) {
      for (double x = gap / 2; x < size.width; x += gap) {
        // Fade the pattern in towards the top-right corner.
        final t = ((x / size.width) * 0.7 + (1 - y / size.height) * 0.3).clamp(0.0, 1.0);
        final paint = Paint()..color = Colors.white.withValues(alpha: 0.075 * t * t);
        canvas.drawCircle(Offset(x, y), 0.9, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(99),
      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.8)),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w500, height: 1.2),
          ),
        ),
      ],
    ),
  );
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label, required this.dot, this.onTap});
  final String value, label;
  final Color dot;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.07),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700, height: 1.1),
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: dot,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: dot.withValues(alpha: 0.6), blurRadius: 6)],
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.72), fontSize: 11.5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Progress ring with a translucent track and a blue → violet → green sweep.
class _GradientRing extends StatelessWidget {
  const _GradientRing({required this.percent, this.size = 88, this.stroke = 9});
  final int percent;
  final double size, stroke;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: percent.clamp(0, 100) / 100),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => CustomPaint(
        painter: _RingPainter(v, stroke),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${(v * 100).round()}%',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 19, height: 1.1, letterSpacing: -0.4),
              ),
              Text('tasks done', style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 9.5, height: 1.3)),
            ],
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.stroke);
  final double value, stroke;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2);
    canvas.drawArc(
      arcRect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = Colors.white.withValues(alpha: 0.12),
    );
    if (value <= 0) return;
    final sweep = math.pi * 2 * value;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        colors: [Color(0xFF60A5FA), Color(0xFFA78BFA), Color(0xFF34D399), Color(0xFF60A5FA)],
        stops: [0, 0.45, 0.85, 1],
        transform: GradientRotation(-math.pi / 2),
      ).createShader(rect);
    // Soft glow under the arc.
    canvas.drawArc(
      arcRect,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawArc(arcRect, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.value != value || old.stroke != stroke;
}
