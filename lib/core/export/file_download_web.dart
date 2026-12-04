import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Web: downloads [contents] as [fileName] (it lands in the browser's
/// Downloads folder). Returns true when the download was started.
Future<bool> saveTextFile(String fileName, String contents, {String mimeType = 'text/csv'}) async {
  final blob = web.Blob(<JSAny>[contents.toJS].toJS, web.BlobPropertyBag(type: '$mimeType;charset=utf-8'));
  final url = web.URL.createObjectURL(blob);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName
    ..style.display = 'none';
  web.document.body?.append(link);
  link.click();
  link.remove();
  // Give the browser a moment to start the download before freeing the file.
  await Future<void>.delayed(const Duration(seconds: 1));
  web.URL.revokeObjectURL(url);
  return true;
}
