import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

class PreparedImage {
  const PreparedImage(this.bytes, this.contentType, this.ext);
  final Uint8List bytes;
  final String contentType;
  final String ext;
}

/// Opens the browser file picker for one image. Returns null if cancelled.
Future<web.File?> pickImageFile() {
  final c = Completer<web.File?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/jpeg,image/png,image/webp';
  input.onchange = (web.Event _) {
    final files = input.files;
    c.complete(files != null && files.length > 0 ? files.item(0) : null);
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

const maxSide = 1200;
const maxBytes = 300 * 1024;

/// The file's bytes and its size in pixels, for the square crop.
Future<({Uint8List bytes, int width, int height})> readImage(web.File file) async {
  final buf = await file.arrayBuffer().toDart;
  final url = web.URL.createObjectURL(file);
  try {
    final img = web.HTMLImageElement()..src = url;
    await img.decode().toDart;
    return (bytes: buf.toDart.asUint8List(), width: img.naturalWidth, height: img.naturalHeight);
  } finally {
    web.URL.revokeObjectURL(url);
  }
}

/// Resizes to at most 1200 px on the long side and compresses to WebP
/// (or JPEG where WebP isn't supported) under 300 KB. With [crop] (in the
/// photo's pixels) only that part is kept.
Future<PreparedImage> prepareImage(web.File file, {({double x, double y, double w, double h})? crop}) async {
  final url = web.URL.createObjectURL(file);
  try {
    final img = web.HTMLImageElement()..src = url;
    await img.decode().toDart;
    final sx = crop?.x ?? 0.0, sy = crop?.y ?? 0.0;
    final sw = crop?.w ?? img.naturalWidth.toDouble(), sh = crop?.h ?? img.naturalHeight.toDouble();
    final w = sw.round(), h = sh.round();
    final scale = (w > h ? w : h) > maxSide ? maxSide / (w > h ? w : h) : 1.0;
    var tw = (w * scale).round(), th = (h * scale).round();

    for (var attempt = 0; attempt < 6; attempt++) {
      final canvas = web.HTMLCanvasElement()
        ..width = tw
        ..height = th;
      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
      ctx.fillStyle = '#FFFFFF'.toJS;
      ctx.fillRect(0, 0, tw, th);
      ctx.drawImage(img, sx, sy, sw, sh, 0, 0, tw, th);

      for (final q in [0.82, 0.72, 0.6, 0.5]) {
        for (final type in ['image/webp', 'image/jpeg']) {
          final blob = await _toBlob(canvas, type, q);
          if (blob == null || blob.type != type) continue; // WebP not supported here
          if (blob.size <= maxBytes) {
            final buf = await blob.arrayBuffer().toDart;
            return PreparedImage(buf.toDart.asUint8List(), type, type == 'image/webp' ? 'webp' : 'jpg');
          }
          break; // try a lower quality with the same type
        }
      }
      tw = (tw * 0.8).round();
      th = (th * 0.8).round();
    }
    throw StateError('too big');
  } finally {
    web.URL.revokeObjectURL(url);
  }
}

Future<web.Blob?> _toBlob(web.HTMLCanvasElement canvas, String type, double quality) {
  final c = Completer<web.Blob?>();
  canvas.toBlob(((web.Blob? b) => c.complete(b)).toJS, type, quality.toJS);
  return c.future;
}
