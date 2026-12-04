// Saves a file for the user. On web it downloads the file through the
// browser; on phones and desktop, text is copied to the clipboard and other
// files go through the share sheet (see deliverFile).
export 'file_download_stub.dart' if (dart.library.js_interop) 'file_download_web.dart';
