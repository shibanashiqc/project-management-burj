import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'providers.dart';
import 'widgets/common.dart';

const _mimeByExt = {
  'jpg': 'image/jpeg', 'jpeg': 'image/jpeg', 'png': 'image/png', 'webp': 'image/webp', 'heic': 'image/heic', 'heif': 'image/heif',
  'pdf': 'application/pdf',
  'doc': 'application/msword', 'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'xls': 'application/vnd.ms-excel', 'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'dwg': 'image/vnd.dwg', 'dxf': 'application/dxf',
};

String mimeFor(String fileName) {
  final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  return _mimeByExt[ext] ?? 'application/octet-stream';
}

enum _Source { camera, gallery, files }

/// Lets the user pick a file (or take a photo on phones) and uploads it to the project.
/// Returns true when at least one file was uploaded.
Future<bool> pickAndUpload(
  BuildContext context,
  WidgetRef ref, {
  required String projectId,
  required AttachmentCategory category,
  String? dailyReportId,
  String? purchaseId,
  String? invoiceId,
}) async {
  final isPhone = Platform.isAndroid || Platform.isIOS;
  _Source? source = _Source.files;
  if (isPhone) {
    source = await showAppSheet<_Source>(
      context,
      title: 'Add attachment',
      subtitle: 'Photos and documents up to 25 MB each',
      builder: (c) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetOption(icon: LucideIcons.camera, title: 'Take photo', description: 'Use the camera', onTap: () => Navigator.pop(c, _Source.camera)),
          SheetOption(icon: LucideIcons.images, title: 'Choose photos', description: 'Pick one or more from the gallery', onTap: () => Navigator.pop(c, _Source.gallery)),
          SheetOption(icon: LucideIcons.paperclip, title: 'Choose file', description: 'PDF, Excel, Word or images', onTap: () => Navigator.pop(c, _Source.files)),
        ],
      ),
    );
  }
  if (source == null) return false;

  final files = <({String name, List<int> bytes})>[];
  if (source == _Source.camera) {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 80, maxWidth: 2400);
    if (x != null) files.add((name: x.name, bytes: await x.readAsBytes()));
  } else if (source == _Source.gallery) {
    for (final x in await ImagePicker().pickMultiImage(imageQuality: 80, maxWidth: 2400)) {
      files.add((name: x.name, bytes: await x.readAsBytes()));
    }
  } else {
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: _mimeByExt.keys.toList());
    for (final f in picked) {
      files.add((name: f.name, bytes: await f.readAsBytes()));
    }
  }
  if (files.isEmpty || !context.mounted) return false;

  final api = ref.read(apiProvider);
  final ok = await runAction(context, () async {
    for (final f in files) {
      if (f.bytes.length > 25 * 1024 * 1024) throw Exception('${f.name} is larger than 25 MB');
      await api.upload('/projects/$projectId/attachments',
          fileName: f.name,
          bytes: Uint8List.fromList(f.bytes),
          mimeType: mimeFor(f.name),
          fields: {
            'category': category.api,
            'dailyReportId': ?dailyReportId,
            'purchaseId': ?purchaseId,
            'invoiceId': ?invoiceId,
          });
    }
  }, success: files.length == 1 ? 'File uploaded' : '${files.length} files uploaded');
  return ok;
}

/// Downloads an attachment to a temporary folder and opens it with the system viewer.
Future<void> openAttachment(BuildContext context, WidgetRef ref, Attachment a) async {
  await runAction(context, () async {
    final bytes = await ref.read(apiProvider).download('/attachments/${a.id}/download');
    final dir = await getTemporaryDirectory();
    final safe = a.fileName.replaceAll(RegExp(r'[^\w.\- ]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}${a.id.substring(0, 8)}_$safe');
    await file.writeAsBytes(bytes, flush: true);
    final r = await OpenFilex.open(file.path);
    if (r.type != ResultType.done) throw Exception('No app found to open ${a.fileName}');
  });
}
