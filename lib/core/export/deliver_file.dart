import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'file_download.dart';

/// Hands a finished file to the user: a straight download on the web, the
/// system share sheet (Files, Drive, WhatsApp, email...) on phones. Returns a
/// short line saying what happened, for the screen to show. Throws if neither
/// worked.
Future<String> deliverFile(
  BuildContext context, {
  required String fileName,
  required Uint8List bytes,
  required String mimeType,
}) async {
  final box = context.findRenderObject() as RenderBox?; // where the share sheet points from on tablets
  if (await saveBytesFile(fileName, bytes, mimeType: mimeType)) return 'Saved to your Downloads as $fileName';
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, mimeType: mimeType, name: fileName)],
    fileNameOverrides: [fileName],
    sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
  ));
  return 'Ready to share: $fileName';
}

/// A file name like `nuvia-sleep-7-days-2026-12-04.pdf`.
String datedFileName(String what, String extension) {
  final d = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return 'nuvia-$what-${d.year}-${two(d.month)}-${two(d.day)}.$extension';
}
