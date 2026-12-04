import 'package:flutter/services.dart';

/// Phones and desktop: copies [contents] to the clipboard.
/// Returns false because no file was saved.
Future<bool> saveTextFile(String fileName, String contents, {String mimeType = 'text/csv'}) async {
  await Clipboard.setData(ClipboardData(text: contents));
  return false;
}
