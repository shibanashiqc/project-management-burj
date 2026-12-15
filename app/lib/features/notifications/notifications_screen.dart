import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

BadgeTone _tone(String type) => switch (type) {
      'PROJECT_OVERDUE' || 'PAYMENT_OVERDUE' => BadgeTone.critical,
      'DEADLINE_APPROACHING' || 'MATERIALS_PENDING' || 'PAYMENT_DUE' || 'RETENTION_DUE' => BadgeTone.warning,
      'PROJECT_STARTING_SOON' || 'NOTICE' => BadgeTone.info,
      'COMPLETION_CERTIFICATE_PENDING' || 'INVOICE_SUBMISSION_PENDING' => BadgeTone.violet,
      _ => BadgeTone.neutral,
    };

IconData _icon(String type) => switch (type) {
      'PROJECT_STARTING_SOON' => LucideIcons.rocket,
      'DEADLINE_APPROACHING' => LucideIcons.timer,
      'PROJECT_OVERDUE' => LucideIcons.triangleAlert,
      'MATERIALS_PENDING' => LucideIcons.package,
      'COMPLETION_CERTIFICATE_PENDING' => LucideIcons.badgeCheck,
      'INVOICE_SUBMISSION_PENDING' => LucideIcons.receiptText,
      'PAYMENT_DUE' => LucideIcons.banknote,
      'PAYMENT_OVERDUE' => LucideIcons.banknote,
      'RETENTION_DUE' => LucideIcons.piggyBank,
      'PROJECT_ARCHIVED' => LucideIcons.archive,
      'NOTICE' => LucideIcons.megaphone,
      _ => LucideIcons.bell,
    };

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(notificationsProvider);
    final isAdmin = ref.watch(currentUserProvider).role == Role.admin;
    void refresh() {
      ref.invalidate(notificationsProvider);
      ref.invalidate(unreadCountProvider);
    }

    return PageBody(
      title: 'Alerts',
      subtitle: 'Checked automatically every morning at 7:00',
      onRefresh: () async => refresh(),
      actions: [
        if (isAdmin)
          OutlinedButton.icon(
            icon: const Icon(LucideIcons.play, size: 18),
            onPressed: () => runAction(context, () async {
              final r = await ref.read(apiProvider).post<Map<String, dynamic>>('/notifications/run-checks');
              refresh();
              if (context.mounted) showSnack(context, '${r['created']} new alert(s)');
            }),
            label: const Text('Run checks now'),
          ),
        OutlinedButton.icon(
          icon: const Icon(LucideIcons.checkCheck, size: 18),
          onPressed: () => runAction(context, () async {
            await ref.read(apiProvider).post('/notifications/read-all');
            refresh();
          }),
          label: const Text('Mark all read'),
        ),
      ],
      children: [
        async.when(
          loading: () => const LoadingView(rows: 5),
          error: (e, _) => ErrorView(e, onRetry: refresh),
          data: (list) {
            if (list.isEmpty) {
              return const EmptyState('We will let you know when a deadline, payment or certificate needs attention.',
                  title: 'You are all caught up', icon: LucideIcons.bell, tone: BadgeTone.success);
            }
            final p = context.pal;
            return Material(
              color: p.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(S.radius), side: BorderSide(color: p.border)),
              child: Column(children: [
                for (final (i, n) in list.indexed) ...[
                  if (i > 0) Divider(height: 1, color: p.border),
                  InkWell(
                    onTap: () async {
                      if (!n.read) {
                        await ref.read(apiProvider).post('/notifications/${n.id}/read');
                        refresh();
                      }
                      if (!context.mounted) return;
                      if (n.noticeId != null) {
                        context.go('/notices/${n.noticeId}');
                      } else if (n.projectId != null) {
                        context.go('/projects/${n.projectId}');
                      }
                    },
                    child: Container(
                      color: n.read ? null : p.brandSoft.withValues(alpha: context.isDark ? 0.25 : 0.35),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        IconBadge(_icon(n.type), tone: _tone(n.type), size: 38),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(n.title, style: context.tt.titleSmall?.copyWith(fontWeight: n.read ? FontWeight.w500 : FontWeight.w700))),
                              Text(fmtDateTime(n.createdAt), style: context.tt.bodySmall),
                            ]),
                            const SizedBox(height: 3),
                            Text(n.body, style: context.tt.bodyMedium?.copyWith(color: p.muted)),
                          ]),
                        ),
                        if (!n.read) ...[
                          const SizedBox(width: 10),
                          Container(margin: const EdgeInsets.only(top: 6), width: 8, height: 8, decoration: BoxDecoration(color: p.brand, shape: BoxShape.circle)),
                        ],
                      ]),
                    ),
                  ),
                ],
              ]),
            );
          },
        ),
      ],
    );
  }
}
