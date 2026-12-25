import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Saves [text] as a CSV download. A BOM goes first so Excel reads UTF-8 (Urdu) names correctly.
void downloadText(String fileName, String text) {
  final bytes = utf8.encode(text.startsWith('\uFEFF') ? text : '\uFEFF$text');
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'text/csv;charset=utf-8'));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.append(a);
  a.click();
  a.remove();
  web.URL.revokeObjectURL(url);
}

/// A file the admin picked: its name, size and, unless it is too big, its bytes.
typedef PickedFile = ({String name, int size, Uint8List? bytes});

/// Opens the file picker. Files over [maxBytes] come back without bytes, so they are never read.
/// Null when cancelled.
Future<PickedFile?> pickFile({required String accept, required int maxBytes}) {
  final c = Completer<PickedFile?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept;
  input.onchange = (web.Event _) {
    final files = input.files;
    final f = files != null && files.length > 0 ? files.item(0) : null;
    if (f == null) {
      if (!c.isCompleted) c.complete(null);
      return;
    }
    if (f.size > maxBytes) {
      if (!c.isCompleted) c.complete((name: f.name, size: f.size, bytes: null));
      return;
    }
    f.arrayBuffer().toDart.then(
      (b) {
        if (!c.isCompleted) c.complete((name: f.name, size: f.size, bytes: b.toDart.asUint8List()));
      },
      onError: (Object e) {
        if (!c.isCompleted) c.completeError(e);
      },
    );
  }.toJS;
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!c.isCompleted) c.complete(null);
    }).toJS,
  );
  input.click();
  return c.future;
}
