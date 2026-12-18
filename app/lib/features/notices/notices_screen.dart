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
import '../../core/widgets/form_fields.dart';

BadgeTone noticeTone(NoticeCategory c) => switch (c) {
      NoticeCategory.general => BadgeTone.info,
      NoticeCategory.leave => BadgeTone.violet,
      NoticeCategory.holiday => BadgeTone.success,
      NoticeCategory.urgent => BadgeTone.critical,
    };

IconData noticeIcon(NoticeCategory c) => switch (c) {
      NoticeCategory.general => LucideIcons.megaphone,
      NoticeCategory.leave => LucideIcons.calendarOff,
      NoticeCategory.holiday => LucideIcons.palmtree,
      NoticeCategory.urgent => LucideIcons.siren,
    };

/// Roles a notice can be addressed to.
const noticeAudienceRoles = [Role.manager, Role.supervisor, Role.accounts];

void refreshNotices(WidgetRef ref) {
  ref.invalidate(noticesProvider);
  ref.invalidate(unreadNoticesProvider);
  ref.invalidate(notificationsProvider);
  ref.invalidate(unreadCountProvider);
}

/// Notice board: announcements from the Main Admin (leave, holidays, news).
class NoticesScreen extends ConsumerStatefulWidget {
  const NoticesScreen({super.key});
  @override
  ConsumerState<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends ConsumerState<NoticesScreen> {
  bool _showExpired = false;

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(currentUserProvider).role == Role.admin;
    final async = ref.watch(noticesProvider(isAdmin && _showExpired));
    return PageBody(
      title: 'Notice board',
      subtitle: isAdmin ? 'Announcements reach everyone instantly, with a phone alert' : 'Announcements from the Main Admin',
      onRefresh: () async => refreshNotices(ref),
      actions: [
        if (isAdmin) ...[
          FilterPill(label: _showExpired ? 'Showing expired' : 'Show expired', selected: _showExpired, onTap: () => setState(() => _showExpired = !_showExpired)),
          FilledButton.icon(onPressed: () => editNotice(context, ref), icon: const Icon(LucideIcons.send, size: 18), label: const Text('Post notice')),
        ],
      ],
      children: [
        async.when(
          loading: () => const LoadingView(rows: 4),
          error: (e, _) => ErrorView(e, onRetry: () => refreshNotices(ref)),
          data: (list) {
            if (list.isEmpty) {
              return EmptyState(
                isAdmin ? 'Post leave dates, holidays or any update. Everyone gets it at once on their phone and PC.' : 'Leave announcements, holidays and other news from the Main Admin will show up here.',
                title: 'No notices yet',
                icon: LucideIcons.megaphone,
                tone: BadgeTone.info,
              );
            }
            return Column(children: [
              for (final (i, n) in list.indexed) ...[
                if (i > 0) const SizedBox(height: 12),
                NoticeCard(notice: n, isAdmin: isAdmin),
              ],
            ]);
          },
        ),
      ],
    );
  }
}

class NoticeCard extends StatelessWidget {
  const NoticeCard({super.key, required this.notice, required this.isAdmin, this.compact = false});
  final Notice notice;
  final bool isAdmin;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final n = notice;
    final meta = [
      n.authorName,
      fmtDateTime(n.createdAt),
      if (isAdmin) 'To: ${n.audienceLabel}',
      if (n.expiresAt != null) n.expired ? 'Expired ${fmtDate(n.expiresAt)}' : 'Until ${fmtDate(n.expiresAt)}',
    ].join(' · ');
    return Material(
      color: n.read ? p.surface : Color.alphaBlend(p.brandSoft.withValues(alpha: context.isDark ? 0.22 : 0.3), p.surface),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(S.radius),
        side: BorderSide(color: n.category == NoticeCategory.urgent && !n.read ? p.danger.withValues(alpha: 0.5) : p.border),
      ),
      child: InkWell(
        onTap: () => context.go('/notices/${n.id}'),
        child: Opacity(
          opacity: n.expired ? 0.6 : 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              IconBadge(noticeIcon(n.category), tone: noticeTone(n.category), size: 40),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    StatusBadge(n.category.label, tone: noticeTone(n.category), dot: false),
                    if (n.pinned)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(LucideIcons.pin, size: 13, color: p.muted),
                        const SizedBox(width: 3),
                        Text('Pinned', style: context.tt.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                      ]),
                    if (!n.read) StatusBadge('New', tone: BadgeTone.brand),
                  ]),
                  const SizedBox(height: 8),
                  Text(n.title, style: context.tt.titleMedium?.copyWith(fontWeight: n.read ? FontWeight.w600 : FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(n.body, maxLines: compact ? 2 : 3, overflow: TextOverflow.ellipsis, style: context.tt.bodyMedium?.copyWith(color: p.muted, height: 1.45)),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: Text(meta, style: context.tt.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
                    if (isAdmin && n.readCount != null) ...[
                      const SizedBox(width: 8),
                      Icon(LucideIcons.eye, size: 14, color: p.muted),
                      const SizedBox(width: 4),
                      Text('Seen by ${n.readCount}', style: context.tt.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
                    ],
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Full notice. Opening it marks it as read; the Main Admin also sees who has read it.
class NoticeDetailScreen extends ConsumerStatefulWidget {
  const NoticeDetailScreen({super.key, required this.noticeId});
  final String noticeId;
  @override
  ConsumerState<NoticeDetailScreen> createState() => _NoticeDetailScreenState();
}

class _NoticeDetailScreenState extends ConsumerState<NoticeDetailScreen> {
  bool _marked = false;

  void _markRead(Notice n) {
    if (_marked || n.read) return;
    _marked = true;
    Future.microtask(() async {
      try {
        await ref.read(apiProvider).post('/notices/${n.id}/read');
        ref.invalidate(unreadNoticesProvider);
        ref.invalidate(noticesProvider);
        ref.invalidate(notificationsProvider);
        ref.invalidate(unreadCountProvider);
      } catch (_) {
        _marked = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(currentUserProvider).role == Role.admin;
    final async = ref.watch(noticeProvider(widget.noticeId));
    final p = context.pal;
    return async.when(
      loading: () => const PageBody(children: [LoadingView(rows: 3)]),
      error: (e, _) => PageBody(children: [ErrorView(e, onRetry: () => ref.invalidate(noticeProvider(widget.noticeId)))]),
      data: (n) {
        _markRead(n);
        return PageBody(
          title: n.title,
          leading: IconButton(
            tooltip: 'Back to notice board',
            onPressed: () => context.go('/notices'),
            icon: const Icon(LucideIcons.arrowLeft, size: 20),
          ),
          actions: [
            if (isAdmin) ...[
              OutlinedButton.icon(
                onPressed: () => runAction(context, () async {
                  await ref.read(apiProvider).patch('/notices/${n.id}', {'pinned': !n.pinned});
                  ref.invalidate(noticeProvider(n.id));
                  ref.invalidate(noticesProvider);
                }, success: n.pinned ? 'Unpinned' : 'Pinned to the top'),
                icon: Icon(n.pinned ? LucideIcons.pinOff : LucideIcons.pin, size: 18),
                label: Text(n.pinned ? 'Unpin' : 'Pin'),
              ),
              OutlinedButton.icon(onPressed: () => editNotice(context, ref, n), icon: const Icon(LucideIcons.pencil, size: 18), label: const Text('Edit')),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: p.danger),
                onPressed: () async {
                  if (!await confirm(context, 'Delete notice', 'It will be removed from everyone\'s notice board.', confirmLabel: 'Delete', destructive: true)) return;
                  if (!context.mounted) return;
                  final ok = await runAction(context, () async {
                    await ref.read(apiProvider).delete('/notices/${n.id}');
                    refreshNotices(ref);
                  }, success: 'Notice deleted');
                  if (ok && context.mounted) context.go('/notices');
                },
                icon: const Icon(LucideIcons.trash2, size: 18),
                label: const Text('Delete'),
              ),
            ],
          ],
          children: [
            SectionCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  IconBadge(noticeIcon(n.category), tone: noticeTone(n.category), size: 44),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (MediaQuery.sizeOf(context).width < 700) ...[Text(n.title, style: context.tt.titleLarge), const SizedBox(height: 4)],
                      Wrap(spacing: 8, runSpacing: 6, children: [
                        StatusBadge('${n.category.label} notice', tone: noticeTone(n.category), dot: false),
                        if (n.pinned) const StatusBadge('Pinned', dot: false),
                        if (n.expired) const StatusBadge('Expired', tone: BadgeTone.warning),
                      ]),
                    ]),
                  ),
                ]),
                const SizedBox(height: 18),
                SelectableText(n.body, style: context.tt.bodyLarge?.copyWith(height: 1.55)),
                const SizedBox(height: 18),
                Divider(height: 1, color: p.border),
                const SizedBox(height: 12),
                InfoRow('Posted by', '${n.authorName} · ${fmtDateTime(n.createdAt)}'),
                InfoRow('Sent to', n.audienceLabel),
                if (n.expiresAt != null) InfoRow(n.expired ? 'Expired on' : 'Shown until', fmtDate(n.expiresAt)),
              ]),
            ),
            if (isAdmin) _Readers(noticeId: n.id),
          ],
        );
      },
    );
  }
}

class _Readers extends ConsumerWidget {
  const _Readers({required this.noticeId});
  final String noticeId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(noticeReadersProvider(noticeId));
    final p = context.pal;
    return async.when(
      loading: () => const LoadingView(rows: 2),
      error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(noticeReadersProvider(noticeId))),
      data: (r) {
        final people = (r['people'] as List).cast<Map<String, dynamic>>();
        return SectionCard(
          title: 'Seen by ${r['read']} of ${r['total']}',
          icon: LucideIcons.eye,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: people.isEmpty
              ? const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Nobody else is in this audience yet.'))
              : Column(children: [
                  for (final u in people)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: AppAvatar(u['name'] as String, size: 34),
                      title: Text(u['name'] as String, style: context.tt.titleSmall),
                      subtitle: Text(Role.parse(u['role'] as String).label),
                      trailing: u['readAt'] != null
                          ? Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(LucideIcons.checkCheck, size: 16, color: p.success),
                              const SizedBox(width: 6),
                              Text(fmtDateTime(DateTime.parse(u['readAt'] as String).toLocal()), style: context.tt.bodySmall),
                            ])
                          : Text('Not seen yet', style: context.tt.bodySmall?.copyWith(color: p.warning)),
                    ),
                ]),
        );
      },
    );
  }
}

/// Post a new notice, or edit one, as the Main Admin.
Future<void> editNotice(BuildContext context, WidgetRef ref, [Notice? existing]) async {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(text: existing?.title);
  final body = TextEditingController(text: existing?.body);
  var category = existing?.category ?? NoticeCategory.general;
  final audience = {...?existing?.audience};
  var pinned = existing?.pinned ?? false;
  DateTime? expires = existing?.expiresAt;

  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) {
        final p = c.pal;
        Widget label(String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: c.tt.labelLarge));
        return AppDialog(
          title: Text(existing == null ? 'Post a notice' : 'Edit notice'),
          subtitle: Text(existing == null ? 'Everyone in the audience gets it straight away, with a phone alert.' : 'Changes show on the notice board. No new alert is sent.'),
          content: SizedBox(
            width: 560,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  label('Type'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final cat in NoticeCategory.values) FilterPill(label: cat.label, selected: category == cat, onTap: () => set(() => category = cat)),
                  ]),
                  const SizedBox(height: 16),
                  LabeledField(label: 'Title', controller: title, required: true, hint: 'e.g. Office closed for Eid'),
                  const SizedBox(height: 12),
                  LabeledField(label: 'Message', controller: body, required: true, maxLines: 6, hint: 'Dates, who it applies to, and anything people need to do'),
                  const SizedBox(height: 16),
                  label('Send to'),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    FilterPill(label: 'Everyone', selected: audience.isEmpty, onTap: () => set(audience.clear)),
                    for (final r in noticeAudienceRoles)
                      FilterPill(
                        label: r.label,
                        selected: audience.contains(r),
                        onTap: () => set(() => audience.contains(r) ? audience.remove(r) : audience.add(r)),
                      ),
                  ]),
                  const SizedBox(height: 16),
                  DateField(label: 'Remove from the board after (optional)', value: expires, onChanged: (d) => set(() => expires = d)),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: pinned,
                    onChanged: (v) => set(() => pinned = v),
                    title: Text('Pin to the top', style: c.tt.titleSmall),
                    subtitle: Text('Keeps it above newer notices', style: c.tt.bodySmall?.copyWith(color: p.muted)),
                  ),
                ]),
              ),
            ),
          ),
          actions: [
            OutlinedButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton.icon(
              onPressed: () => form.currentState!.validate() ? Navigator.pop(c, true) : null,
              icon: Icon(existing == null ? LucideIcons.send : LucideIcons.check, size: 18),
              label: Text(existing == null ? 'Send notice' : 'Save'),
            ),
          ],
        );
      },
    ),
  );
  if (ok != true || !context.mounted) return;
  // The notice stays up until the end of the chosen day.
  final until = expires == null ? null : DateTime(expires!.year, expires!.month, expires!.day, 23, 59, 59);
  final data = {
    'title': title.text.trim(),
    'body': body.text.trim(),
    'category': category.api,
    'pinned': pinned,
    'audience': audience.map((r) => r.api).toList(),
    'expiresAt': until?.toUtc().toIso8601String(),
  };
  var sentTo = 0;
  final saved = await runAction(context, () async {
    final api = ref.read(apiProvider);
    if (existing == null) {
      final res = await api.post<Map<String, dynamic>>('/notices', data..removeWhere((k, v) => v == null));
      sentTo = (res['sentTo'] as int?) ?? 0;
    } else {
      await api.patch('/notices/${existing.id}', data);
      ref.invalidate(noticeProvider(existing.id));
    }
    refreshNotices(ref);
  });
  if (saved && context.mounted) showSnack(context, existing == null ? 'Notice sent to $sentTo ${sentTo == 1 ? 'person' : 'people'}' : 'Notice updated');
}
