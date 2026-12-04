// Saves a text file for the user. On web it downloads the file through the
// browser; on phones and desktop (no file picker package yet) it copies the
// contents to the clipboard instead.
export 'file_download_stub.dart' if (dart.library.js_interop) 'file_download_web.dart';
