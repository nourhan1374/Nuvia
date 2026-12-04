import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Web: downloads [contents] as [fileName] (it lands in the browser's
/// Downloads folder). Returns true when the download was started.
Future<bool> saveTextFile(String fileName, String contents, {String mimeType = 'text/csv'}) =>
    _download(fileName, web.Blob(<JSAny>[contents.toJS].toJS, web.BlobPropertyBag(type: '$mimeType;charset=utf-8')));

/// Web: downloads [bytes] (a PDF, an image...) as [fileName].
Future<bool> saveBytesFile(String fileName, Uint8List bytes, {required String mimeType}) =>
    _download(fileName, web.Blob(<JSAny>[bytes.toJS].toJS, web.BlobPropertyBag(type: mimeType)));

Future<bool> _download(String fileName, web.Blob blob) async {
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
