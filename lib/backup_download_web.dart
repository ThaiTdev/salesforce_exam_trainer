import 'dart:js_interop';

import 'package:web/web.dart' as web;

Future<void> downloadBackup(String content, String fileName) async {
  final blob = web.Blob(
    <JSAny>[content.toJS].toJS,
    web.BlobPropertyBag(type: 'application/json'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;

  try {
    final body = web.document.body;
    if (body == null) {
      throw StateError('Le document du navigateur ne contient pas de body.');
    }
    body.appendChild(anchor);
    anchor.click();
  } finally {
    anchor.remove();
    await Future<void>.delayed(const Duration(seconds: 1));
    web.URL.revokeObjectURL(url);
  }
}
