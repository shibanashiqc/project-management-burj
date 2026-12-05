import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets/common.dart';

IconData _icon(String type) => switch (type) {
      'PROJECT_STARTING_SOON' => Icons.rocket_launch_outlined,
      'DEADLINE_APPROACHING' => Icons.timer_outlined,
      'PROJECT_OVERDUE' => Icons.warning_amber_rounded,
      'MATERIALS_PENDING' => Icons.inventory_2_outlined,
      'COMPLETION_CERTIFICATE_PENDING' => Icons.verified_outlined,
      'INVOICE_SUBMISSION_PENDING' => Icons.receipt_long_outlined,
      'PAYMENT_DUE' => Icons.payments_outlined,
      'PAYMENT_OVERDUE' => Icons.money_off_outlined,
      'RETENTION_DUE' => Icons.savings_outlined,
      'PROJECT_ARCHIVED' => Icons.archive_outlined,
      _ => Icons.notifications_outlined,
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
          OutlinedButton(
            onPressed: () => runAction(context, () async {
              final r = await ref.read(apiProvider).post<Map<String, dynamic>>('/notifications/run-checks');
              refresh();
              if (context.mounted) showSnack(context, '${r['created']} new alert(s)');
            }),
            child: const Text('Run checks now'),
          ),
        OutlinedButton(
          onPressed: () => runAction(context, () async {
            await ref.read(apiProvider).post('/notifications/read-all');
            refresh();
          }),
          child: const Text('Mark all read'),
        ),
      ],
      children: [
        async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(e, onRetry: refresh),
          data: (list) => SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: list.isEmpty
                ? const EmptyState('You are all caught up', icon: Icons.notifications_none)
                : Column(children: [
                    for (final n in list)
                      ListTile(
                        leading: Icon(_icon(n.type), color: n.read ? AppColors.subdued : AppColors.accent),
                        title: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w400 : FontWeight.w600)),
                        subtitle: Text('${n.body}\n${fmtDateTime(n.createdAt)}'),
                        isThreeLine: true,
                        onTap: () async {
                          if (!n.read) {
                            await ref.read(apiProvider).post('/notifications/${n.id}/read');
                            refresh();
                          }
                          if (n.projectId != null && context.mounted) context.go('/projects/${n.projectId}');
                        },
                      ),
                  ]),
          ),
        ),
      ],
    );
  }
}
