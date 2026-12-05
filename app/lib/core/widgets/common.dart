import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../models.dart';
import '../theme.dart';

enum BadgeTone { success, info, warning, attention, critical, neutral }

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, {super.key, this.tone = BadgeTone.neutral});
  final String label;
  final BadgeTone tone;

  static StatusBadge project(ProjectStatus s) => StatusBadge(s.label, tone: switch (s) {
        ProjectStatus.planned => BadgeTone.info,
        ProjectStatus.ongoing => BadgeTone.attention,
        ProjectStatus.onHold => BadgeTone.warning,
        ProjectStatus.completed => BadgeTone.success,
        ProjectStatus.closed => BadgeTone.neutral,
        ProjectStatus.archived => BadgeTone.neutral,
      });

  static StatusBadge priority(Priority p) => StatusBadge(p.label, tone: switch (p) {
        Priority.high => BadgeTone.critical,
        Priority.medium => BadgeTone.warning,
        Priority.low => BadgeTone.neutral,
      });

  static StatusBadge task(TaskStatus s) => StatusBadge(s.label, tone: switch (s) {
        TaskStatus.pending => BadgeTone.neutral,
        TaskStatus.inProgress => BadgeTone.attention,
        TaskStatus.completed => BadgeTone.success,
      });

  static StatusBadge payment(PaymentStatus s) => StatusBadge(s.label, tone: switch (s) {
        PaymentStatus.notReceived => BadgeTone.critical,
        PaymentStatus.partial => BadgeTone.warning,
        PaymentStatus.received => BadgeTone.success,
      });

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      BadgeTone.success => (AppColors.successBg, AppColors.successFg),
      BadgeTone.info => (AppColors.infoBg, AppColors.infoFg),
      BadgeTone.warning => (AppColors.warningBg, AppColors.warningFg),
      BadgeTone.attention => (AppColors.attentionBg, AppColors.attentionFg),
      BadgeTone.critical => (AppColors.criticalBg, AppColors.criticalFg),
      BadgeTone.neutral => (AppColors.neutralBg, AppColors.neutralFg),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w500)),
    );
  }
}

/// White rounded card with optional title row, like a Polaris card.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, this.action, required this.child, this.padding = const EdgeInsets.all(16)});
  final String? title;
  final Widget? action;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Row(children: [
                Expanded(child: Text(title!, style: Theme.of(context).textTheme.titleMedium)),
                ?action,
              ]),
              const SizedBox(height: 12),
            ],
            child,
          ],
        ),
      ),
    );
  }
}

/// Page scaffold body: max width, padding and a header with actions.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.title, this.subtitle, this.actions = const [], this.onRefresh});
  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final list = ListView(
      padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 12, vertical: wide ? 20 : 12),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null) ...[
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 8,
                    spacing: 8,
                    children: [
                      Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(title!, style: Theme.of(context).textTheme.headlineSmall),
                        if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, style: Theme.of(context).textTheme.bodySmall)),
                      ]),
                      if (actions.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: actions),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(height: 16), c],
              ],
            ),
          ),
        ),
      ],
    );
    return onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, child: list);
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) => const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
}

class ErrorView extends StatelessWidget {
  const ErrorView(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline, color: AppColors.critical, size: 36),
            const SizedBox(height: 8),
            Text(ApiException.from(error).message, textAlign: TextAlign.center),
            if (onRetry != null) ...[const SizedBox(height: 12), OutlinedButton(onPressed: onRetry, child: const Text('Try again'))],
          ]),
        ),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.icon = Icons.inbox_outlined});
  final String message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(children: [
          Icon(icon, color: AppColors.subdued, size: 32),
          const SizedBox(height: 8),
          Text(message, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
        ]),
      );
}

/// Label and value pair used in detail cards.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.trailing});
  final String label;
  final String? value;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 160, child: Text(label, style: Theme.of(context).textTheme.bodySmall)),
          Expanded(child: SelectableText(value == null || value!.isEmpty ? '—' : value!)),
          ?trailing,
        ]),
      );
}

/// Small metric tile for dashboards.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.color, this.onTap});
  final String label;
  final String value;
  final Color? color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 6),
              Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color ?? AppColors.text)),
            ]),
          ),
        ),
      );
}

/// Responsive grid: places children in as many columns as fit.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({super.key, required this.children, this.minItemWidth = 220, this.spacing = 12});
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

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), backgroundColor: error ? AppColors.critical : null, behavior: SnackBarBehavior.floating));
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
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: destructive ? FilledButton.styleFrom(backgroundColor: AppColors.critical) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r ?? false;
}
