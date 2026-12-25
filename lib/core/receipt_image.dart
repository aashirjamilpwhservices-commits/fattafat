import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// The rider's receipt photo (v2.0 section 7): picked from the camera, made smaller and saved as
/// JPEG under 1 MB. Kept apart from the admin photo tools so the rider page loads none of them.
const receiptMaxBytes = 1000 * 1000;

/// Opens the camera (or the file picker on a computer). Null when cancelled.
Future<web.File?> pickReceiptPhoto() {
  final c = Completer<web.File?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*'
    ..setAttribute('capture', 'environment');
  input.onchange = (web.Event _) {
    final files = input.files;
    if (!c.isCompleted) c.complete(files != null && files.length > 0 ? files.item(0) : null);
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

/// The photo as JPEG under [receiptMaxBytes], at most 1600 px on its long side, smaller and
/// lower in quality until it fits.
Future<Uint8List> compressReceipt(web.File file) async {
  final url = web.URL.createObjectURL(file);
  try {
    final img = web.HTMLImageElement()..src = url;
    await img.decode().toDart;
    var long = 1600;
    for (var attempt = 0; attempt < 6; attempt++) {
      final w = img.naturalWidth, h = img.naturalHeight;
      final k = (w > h ? w : h) > long ? long / (w > h ? w : h) : 1.0;
      final canvas = web.HTMLCanvasElement()
        ..width = (w * k).round()
        ..height = (h * k).round();
      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
      ctx.fillStyle = '#ffffff'.toJS;
      ctx.fillRect(0, 0, canvas.width, canvas.height);
      ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
      for (final q in [0.8, 0.65, 0.5]) {
        final c = Completer<web.Blob?>();
        canvas.toBlob(((web.Blob? b) => c.complete(b)).toJS, 'image/jpeg', q.toJS);
        final blob = await c.future;
        if (blob != null && blob.size <= receiptMaxBytes) {
          return (await blob.arrayBuffer().toDart).toDart.asUint8List();
        }
      }
      long = (long * 0.75).round();
    }
    throw StateError('too big');
  } finally {
    web.URL.revokeObjectURL(url);
  }
}
