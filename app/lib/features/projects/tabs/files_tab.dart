import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/data.dart';
import '../../../core/files.dart';
import '../../../core/format.dart';
import '../../../core/models.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/common.dart';
import '../project_detail_screen.dart';

/// All project attachments grouped by category (LPO, drawings, photos, certificate…).
class FilesTab extends ConsumerWidget {
  const FilesTab({super.key, required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final async = ref.watch(attachmentsProvider(project.id));
    final isOwnSupervisor = user.role == Role.supervisor && project.supervisorId == user.id;
    final uploadable = user.role == Role.supervisor && !isOwnSupervisor ? <AttachmentCategory>[] : AttachmentCategory.uploadableBy(user.role);

    Future<void> upload(AttachmentCategory cat) async {
      if (await pickAndUpload(context, ref, projectId: project.id, category: cat)) {
        ref.invalidate(attachmentsProvider(project.id));
        if (cat == AttachmentCategory.completionCertificate) refreshProject(ref, project.id);
      }
    }

    return PageBody(
      onRefresh: () async => ref.invalidate(attachmentsProvider(project.id)),
      children: [
        if (uploadable.isNotEmpty)
          SectionCard(
            title: 'Upload',
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in uploadable) OutlinedButton.icon(onPressed: () => upload(c), icon: const Icon(LucideIcons.fileUp, size: 16), label: Text(c.label)),
            ]),
          ),
        async.when(
          loading: () => const LoadingView(),
          error: (e, _) => ErrorView(e, onRetry: () => ref.invalidate(attachmentsProvider(project.id))),
          data: (files) {
            if (files.isEmpty) return const SectionCard(child: EmptyState('No files yet', icon: LucideIcons.folderOpen));
            final groups = <AttachmentCategory, List<Attachment>>{};
            for (final f in files) {
              groups.putIfAbsent(f.category, () => []).add(f);
            }
            return Column(children: [
              for (final cat in AttachmentCategory.values)
                if (groups[cat] != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: SectionCard(
                      title: '${cat.label} (${groups[cat]!.length})',
                      child: Column(children: [
                        for (final f in groups[cat]!)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(f.isImage ? LucideIcons.image : f.mimeType == 'application/pdf' ? LucideIcons.fileText : LucideIcons.fileText),
                            title: Text(f.fileName, overflow: TextOverflow.ellipsis),
                            subtitle: Text('${fmtSize(f.size)} · ${fmtDateTime(f.createdAt)}${f.uploadedByName == null ? '' : ' · ${f.uploadedByName}'}'),
                            onTap: () => openAttachment(context, ref, f),
                            trailing: (user.role.canManageProjects || f.uploadedById == user.id)
                                ? IconButton(
                                    tooltip: 'Delete',
                                    icon: const Icon(LucideIcons.trash2, size: 18),
                                    onPressed: () async {
                                      if (await confirm(context, 'Delete file', 'Delete ${f.fileName}?', destructive: true, confirmLabel: 'Delete') && context.mounted) {
                                        await runAction(context, () async {
                                          await ref.read(apiProvider).delete('/attachments/${f.id}');
                                          ref.invalidate(attachmentsProvider(project.id));
                                          refreshProject(ref, project.id);
                                        });
                                      }
                                    },
                                  )
                                : null,
                          ),
                      ]),
                    ),
                  ),
            ]);
          },
        ),
      ],
    );
  }
}
