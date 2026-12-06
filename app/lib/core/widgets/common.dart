import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../models.dart';
import '../theme.dart';
import 'charts.dart';
import 'modal.dart';

export 'modal.dart';

enum BadgeTone { success, info, warning, attention, critical, neutral, brand, violet }

(Color, Color) toneColors(BuildContext context, BadgeTone tone) {
  final p = context.pal;
  return switch (tone) {
    BadgeTone.success => (p.successSoft, p.success),
    BadgeTone.info => (p.infoSoft, p.info),
    BadgeTone.warning => (p.warningSoft, p.warning),
    BadgeTone.attention => (p.warningSoft, p.warning),
    BadgeTone.critical => (p.dangerSoft, p.danger),
    BadgeTone.neutral => (p.neutralSoft, p.muted),
    BadgeTone.brand => (p.brandSoft, p.brand),
    BadgeTone.violet => (p.violetSoft, p.violet),
  };
}

BadgeTone projectTone(ProjectStatus s) => switch (s) {
      ProjectStatus.planned => BadgeTone.info,
      ProjectStatus.ongoing => BadgeTone.brand,
      ProjectStatus.onHold => BadgeTone.warning,
      ProjectStatus.completed => BadgeTone.success,
      ProjectStatus.closed => BadgeTone.violet,
      ProjectStatus.archived => BadgeTone.neutral,
    };

/// Pill with a coloured dot, used for statuses everywhere.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, {super.key, this.tone = BadgeTone.neutral, this.dot = true});
  final String label;
  final BadgeTone tone;
  final bool dot;

  static StatusBadge project(ProjectStatus s) => StatusBadge(s.label, tone: projectTone(s));

  static StatusBadge priority(Priority p) => StatusBadge(p.label, dot: false, tone: switch (p) {
        Priority.high => BadgeTone.critical,
        Priority.medium => BadgeTone.warning,
        Priority.low => BadgeTone.neutral,
      });

  static StatusBadge task(TaskStatus s) => StatusBadge(s.label, tone: switch (s) {
        TaskStatus.pending => BadgeTone.neutral,
        TaskStatus.inProgress => BadgeTone.brand,
        TaskStatus.completed => BadgeTone.success,
      });

  static StatusBadge payment(PaymentStatus s) => StatusBadge(s.label, tone: switch (s) {
        PaymentStatus.notReceived => BadgeTone.critical,
        PaymentStatus.partial => BadgeTone.warning,
        PaymentStatus.received => BadgeTone.success,
      });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    final ink = context.isDark ? fg : Color.lerp(fg, Colors.black, 0.45)!;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ink, width: 1.5), color: tone == BadgeTone.success ? ink : null),
          ),
          const SizedBox(width: 5),
        ],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: ink, fontSize: 12, fontWeight: FontWeight.w500, height: 1.35))),
      ]),
    );
  }
}

/// Card with an optional header (title, subtitle, action) separated from the body.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.subtitle, this.action, required this.child, this.padding = const EdgeInsets.all(S.lg), this.icon, this.fill = false});
  /// Stretch the body to fill a fixed-height parent.
  final bool fill;
  final String? title;
  final String? subtitle;
  final Widget? action;
  final Widget child;
  final EdgeInsets padding;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(S.radius),
        boxShadow: [BoxShadow(color: p.shadow, blurRadius: 0, offset: const Offset(0, 1)), BoxShadow(color: p.shadow.withValues(alpha: 0.06), blurRadius: 3, offset: const Offset(0, 1))],
      ),
      child: Material(
      color: p.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radius), side: BorderSide(color: context.isDark ? p.border : const Color(0x0F000000))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(S.lg, 14, S.md, 0),
            child: Row(children: [
              if (icon != null) ...[Icon(icon, size: 16, color: p.muted), const SizedBox(width: 8)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title!, style: context.tt.titleSmall),
                  if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, style: context.tt.bodySmall)),
                ]),
              ),
              ?action,
            ]),
          ),
        ],
        if (fill) Expanded(child: Padding(padding: padding, child: child)) else Padding(padding: padding, child: child),
      ]),
      ),
    );
  }
}

/// Page body: max width, padding and a header with actions.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.title, this.subtitle, this.actions = const [], this.onRefresh, this.leading});
  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final wide = w >= 700;
    final list = ListView(
      padding: EdgeInsets.fromLTRB(wide ? 28 : 16, wide ? 24 : 16, wide ? 28 : 16, w < 900 ? 120 : 40),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null) ...[
                  if (wide)
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.end,
                      runSpacing: 12,
                      spacing: 12,
                      children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          if (leading != null) ...[leading!, const SizedBox(width: 12)],
                          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(title!, style: context.tt.headlineSmall),
                            if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle!, style: context.tt.bodyMedium?.copyWith(color: context.pal.muted))),
                          ]),
                        ]),
                        if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: actions),
                      ],
                    )
                  else
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        if (leading != null) ...[leading!, const SizedBox(width: 12)],
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            // The phone header already shows the page title.
                            if (subtitle != null) Text(subtitle!, style: context.tt.bodyMedium?.copyWith(color: context.pal.muted)),
                          ]),
                        ),
                      ]),
                      if (actions.isNotEmpty) ...[const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: actions)],
                    ]),
                  SizedBox(height: wide ? 24 : 16),
                ],
                for (final (i, c) in children.indexed) ...[if (i > 0) SizedBox(height: wide ? 20 : 14), c],
              ],
            ),
          ),
        ),
      ],
    );
    return onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

/// Shimmering placeholder blocks shown while data loads.
class LoadingView extends StatefulWidget {
  const LoadingView({super.key, this.rows = 3});
  final int rows;
  @override
  State<LoadingView> createState() => _LoadingViewState();
}

class _LoadingViewState extends State<LoadingView> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.all(S.lg),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final color = Color.lerp(p.neutralSoft, p.border, _c.value)!;
          Widget bar(double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)));
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < widget.rows; i++) ...[
              Row(children: [
                bar(36, 36),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [bar(double.infinity, 12), const SizedBox(height: 8), bar(160, 10)])),
              ]),
              if (i < widget.rows - 1) const SizedBox(height: 18),
            ],
          ]);
        },
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => EmptyState(
        ApiException.from(error).message,
        title: 'Something went wrong',
        icon: LucideIcons.cloudOff,
        tone: BadgeTone.critical,
        action: onRetry == null ? null : OutlinedButton.icon(onPressed: onRetry, icon: const Icon(LucideIcons.refreshCw, size: 16), label: const Text('Try again')),
      );
}

/// Compact empty state with an icon badge, an optional title and an action.
class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.icon = LucideIcons.inbox, this.title, this.action, this.tone = BadgeTone.neutral});
  final String message;
  final String? title;
  final IconData icon;
  final Widget? action;
  final BadgeTone tone;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: fg, size: 22),
        ),
        const SizedBox(height: 10),
        if (title != null) Padding(padding: const EdgeInsets.only(bottom: 2), child: Text(title!, style: context.tt.titleSmall, textAlign: TextAlign.center)),
        Text(message, style: context.tt.bodySmall, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: 12), action!],
      ]),
    );
  }
}

/// Label and value pair used in detail cards.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.trailing});
  final String label;
  final String? value;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(width: 150, child: Text(label, style: context.tt.bodySmall)),
          Expanded(child: SelectableText(value == null || value!.isEmpty ? '—' : value!, style: context.tt.bodyMedium?.copyWith(fontWeight: FontWeight.w500))),
          ?trailing,
        ]),
      );
}

/// KPI card: tinted icon, label, big value, optional footnote and sparkline.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.color, this.onTap, this.icon, this.tone = BadgeTone.brand, this.footnote, this.spark});
  final String label;
  final String value;
  final Color? color;
  final VoidCallback? onTap;
  final IconData? icon;
  final BadgeTone tone;
  final String? footnote;
  final List<double>? spark;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (bg, fg) = toneColors(context, tone);
    return Material(
      color: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radius), side: BorderSide(color: p.border)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(S.lg),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (icon != null) ...[
                Container(width: 34, height: 34, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)), child: Icon(icon, size: 18, color: fg)),
                const SizedBox(width: 10),
              ],
              Expanded(child: Text(label, style: context.tt.labelMedium, overflow: TextOverflow.ellipsis)),
              if (onTap != null) Icon(LucideIcons.arrowUpRight, size: 15, color: p.faint),
            ]),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: context.tt.headlineMedium?.copyWith(color: color, fontSize: 26)),
                ),
              ),
              if (spark != null && spark!.length > 1) ...[const SizedBox(width: 12), SizedBox(width: 64, height: 28, child: Sparkline(spark!, color: fg))],
            ]),
            // Always reserve the footnote line so tiles in a row line up.
            const SizedBox(height: 6),
            Text(footnote ?? '', style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ),
    );
  }
}

/// Responsive grid: places children in as many columns as fit.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.children, this.minItemWidth = 220, this.spacing = 16});
  final List<Widget> children;
  final double minItemWidth;
  final double spacing;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final cols = (c.maxWidth / minItemWidth).floor().clamp(1, children.isEmpty ? 1 : children.length);
        final w = (c.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(spacing: spacing, runSpacing: spacing, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
      });
}

/// Circle with initials, coloured from the name.
class AppAvatar extends StatelessWidget {
  const AppAvatar(this.name, {super.key, this.size = 32});
  final String name;
  final double size;
  static const _colors = [Color(0xFF005BD3), Color(0xFF0E9384), Color(0xFFDD2590), Color(0xFFDC6803), Color(0xFF1570EF), Color(0xFF7A5AF8), Color(0xFF079455)];
  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    final initials = parts.isEmpty ? '?' : (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
    final color = _colors[name.codeUnits.fold<int>(0, (a, b) => a + b) % _colors.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), shape: BoxShape.circle),
      child: Text(initials, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: size * 0.38)),
    );
  }
}

/// Thin rounded progress bar with an optional percentage label.
class ProgressBar extends StatelessWidget {
  const ProgressBar(this.percent, {super.key, this.showLabel = true, this.color, this.height = 6});
  final int percent;
  final bool showLabel;
  final Color? color;
  final double height;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final c = color ?? (percent >= 100 ? p.success : p.brand);
    return Row(children: [
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: percent.clamp(0, 100) / 100),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: height, color: c, backgroundColor: p.neutralSoft),
          ),
        ),
      ),
      if (showLabel) ...[const SizedBox(width: 10), SizedBox(width: 36, child: Text('$percent%', textAlign: TextAlign.right, style: context.tt.labelMedium))],
    ]);
  }
}

/// Column definition for [DataTableCard].
class TableCol {
  const TableCol(this.label, {this.flex = 1, this.align = TextAlign.left, this.minWidth});
  final String label;
  final int flex;
  final TextAlign align;
  final double? minWidth;
}

/// Clean data table with a header row and hoverable, tappable rows.
class DataTableCard extends StatefulWidget {
  const DataTableCard({
    super.key,
    required this.columns,
    required this.rows,
    this.onRowTap,
    this.header,
    this.empty,
    this.selectable = false,
    this.bulkActions,
    this.pageSize = 10,
    this.itemLabel = 'items',
  });
  final List<TableCol> columns;
  final List<List<Widget>> rows;
  final void Function(int index)? onRowTap;
  final Widget? header;
  final Widget? empty;

  /// Shows a checkbox column; [bulkActions] builds the toolbar for the selection.
  final bool selectable;
  final List<Widget> Function(Set<int> selected, VoidCallback clear)? bulkActions;
  final int pageSize;
  final String itemLabel;

  @override
  State<DataTableCard> createState() => _DataTableCardState();
}

class _DataTableCardState extends State<DataTableCard> {
  final _selected = <int>{};
  int _page = 0;

  @override
  void didUpdateWidget(covariant DataTableCard old) {
    super.didUpdateWidget(old);
    if (old.rows.length != widget.rows.length) {
      _selected.removeWhere((i) => i >= widget.rows.length);
      if (_page * widget.pageSize >= widget.rows.length) _page = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final cols = widget.columns;
    final total = widget.rows.length;
    final pages = (total / widget.pageSize).ceil().clamp(1, 1 << 30);
    final start = _page * widget.pageSize;
    final end = (start + widget.pageSize).clamp(0, total);
    final pageIdx = [for (var i = start; i < end; i++) i];
    final allOnPage = pageIdx.isNotEmpty && pageIdx.every(_selected.contains);

    Widget cell(TableCol c, Widget child) => Expanded(
          flex: c.flex,
          child: Align(alignment: c.align == TextAlign.right ? Alignment.centerRight : Alignment.centerLeft, child: child),
        );
    Widget check(bool? v, ValueChanged<bool?> onChanged) => SizedBox(
          width: 36,
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(width: 20, height: 20, child: Checkbox(value: v, tristate: v == null, onChanged: onChanged, visualDensity: VisualDensity.compact)),
          ),
        );

    final headerRow = _selected.isNotEmpty && widget.bulkActions != null
        ? Container(
            key: const ValueKey('bulk'),
            color: p.surfaceAlt,
            padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: 4),
            child: Row(children: [
              check(allOnPage ? true : null, (_) => setState(_selected.clear)),
              Text('${_selected.length} selected', style: context.tt.titleSmall),
              const SizedBox(width: 16),
              ...widget.bulkActions!(Set.of(_selected), () => setState(_selected.clear)),
              const Spacer(),
              TextButton(onPressed: () => setState(_selected.clear), child: const Text('Clear selection')),
            ]),
          )
        : Container(
            key: const ValueKey('head'),
            color: p.surfaceAlt,
            padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: 8),
            child: Row(children: [
              if (widget.selectable)
                check(allOnPage, (v) => setState(() => v == true ? _selected.addAll(pageIdx) : _selected.removeAll(pageIdx))),
              for (final c in cols) cell(c, Text(c.label, style: context.tt.labelSmall?.copyWith(fontWeight: FontWeight.w600))),
            ]),
          );

    return Material(
      color: p.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radius), side: BorderSide(color: p.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.header != null) ...[widget.header!, Divider(height: 1, color: p.border)],
        AnimatedSwitcher(duration: const Duration(milliseconds: 150), child: headerRow),
        Divider(height: 1, color: p.border),
        if (total == 0) widget.empty ?? const EmptyState('Nothing to show yet'),
        for (final (k, i) in pageIdx.indexed) ...[
          if (k > 0) Divider(height: 1, color: p.border),
          Material(
            color: _selected.contains(i) ? p.surfaceAlt : Colors.transparent,
            child: InkWell(
              onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(i),
              hoverColor: p.surfaceAlt,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: 8),
                child: Row(children: [
                  if (widget.selectable) check(_selected.contains(i), (v) => setState(() => v == true ? _selected.add(i) : _selected.remove(i))),
                  for (final (j, c) in cols.indexed) cell(c, widget.rows[i][j]),
                ]),
              ),
            ),
          ),
        ],
        if (total > 0) ...[
          Divider(height: 1, color: p.border),
          Container(
            color: p.surfaceAlt,
            padding: const EdgeInsets.symmetric(horizontal: S.lg, vertical: 8),
            child: Row(children: [
              Text('Showing ${start + 1}–$end of $total ${widget.itemLabel}', style: context.tt.bodySmall),
              const Spacer(),
              _PageButton(icon: LucideIcons.chevronLeft, onTap: _page > 0 ? () => setState(() => _page--) : null),
              for (var n = 0; n < pages; n++)
                if (pages <= 7 || n == 0 || n == pages - 1 || (n - _page).abs() <= 1)
                  _PageButton(label: '${n + 1}', active: n == _page, onTap: () => setState(() => _page = n)),
              _PageButton(icon: LucideIcons.chevronRight, onTap: _page < pages - 1 ? () => setState(() => _page++) : null),
            ]),
          ),
        ],
      ]),
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({this.icon, this.label, this.active = false, this.onTap});
  final IconData? icon;
  final String? label;
  final bool active;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Material(
        color: active ? p.neutralSoft : p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: BorderSide(color: active ? p.neutralSoft : p.border)),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox(
            width: 30,
            height: 28,
            child: Center(
              child: icon != null
                  ? Icon(icon, size: 18, color: onTap == null ? p.faint : p.text)
                  : Text(label!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.text)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Underlined tabs used at the top of a table card (classic admin style).
class TableTabs extends StatelessWidget {
  const TableTabs({super.key, required this.labels, required this.selected, required this.onSelect, this.counts});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  final List<int?>? counts;
  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      child: Row(children: [
        for (final (i, l) in labels.indexed)
          Padding(padding: const EdgeInsets.only(right: 2), child: FilterPill(label: l, selected: i == selected, onTap: () => onSelect(i))),
      ]),
    );
  }
}

/// Small rounded icon used as a leading visual in lists.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.tone = BadgeTone.neutral, this.size = 36});
  final IconData icon;
  final BadgeTone tone;
  final double size;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(context, tone);
    return Container(width: size, height: size, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size * 0.28)), child: Icon(icon, size: size * 0.5, color: fg));
  }
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final p = context.pal;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(error ? LucideIcons.circleAlert : LucideIcons.circleCheck, color: error ? p.danger : p.success, size: 18),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ]),
      width: MediaQuery.sizeOf(context).width > 700 ? 420 : null,
    ));
}

/// Runs an API action and shows the result or error as a snack bar. Returns true on success.
Future<bool> runAction(BuildContext context, Future<void> Function() action, {String? success}) async {
  try {
    await action();
    if (context.mounted && success != null) showSnack(context, success);
    return true;
  } catch (e) {
    if (context.mounted) {
      final ex = ApiException.from(e);
      showSnack(context, [ex.message, ...ex.details].join('\n'), error: true);
    }
    return false;
  }
}

Future<bool> confirm(BuildContext context, String title, String message, {String confirmLabel = 'Confirm', bool destructive = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AppDialog(
      maxWidth: 480,
      icon: destructive ? const IconBadge(LucideIcons.triangleAlert, tone: BadgeTone.critical, size: 32) : null,
      title: Text(title),
      content: Text(message, style: c.tt.bodyMedium?.copyWith(color: c.pal.muted, height: 1.5)),
      actions: [
        OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundBuilder: (context, states, child) => DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(S.radiusSm),
                      border: Border.all(color: const Color(0xFF8E0B21)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: states.contains(WidgetState.pressed) ? const [Color(0xFFA50D25), Color(0xFFB80F2A)] : const [Color(0xFFE5485D), Color(0xFFC70A24), Color(0xFFB00820)],
                      ),
                    ),
                    child: child,
                  ),
                )
              : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Gradient app mark used in the sidebar, mobile header and login.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 32});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.28),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2F80ED), Color(0xFF0B4FB3)]),
          boxShadow: [BoxShadow(color: const Color(0xFF0B4FB3).withValues(alpha: 0.25), blurRadius: 4, offset: const Offset(0, 1))],
        ),
        child: Icon(LucideIcons.building2, color: Colors.white, size: size * 0.58),
      );
}


/// Rounded filter pill: dark when selected, outlined otherwise.
class FilterPill extends StatefulWidget {
  const FilterPill({super.key, required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  State<FilterPill> createState() => _FilterPillState();
}

class _FilterPillState extends State<FilterPill> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final sel = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: sel ? p.neutralSoft : (_hover ? p.surfaceAlt : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(widget.label, style: TextStyle(fontSize: 13, fontWeight: sel ? FontWeight.w600 : FontWeight.w500, color: sel ? p.text : p.muted)),
        ),
      ),
    );
  }
}
