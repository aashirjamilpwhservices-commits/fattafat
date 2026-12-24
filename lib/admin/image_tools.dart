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

const maxBytes = 300 * 1024;

/// The file's bytes, its size in pixels, and the colour that fills the empty
/// space when the whole photo is fitted into a square: the average colour of
/// the photo's edge, or white when the edge is transparent (a logo).
Future<({Uint8List bytes, int width, int height, int fill})> readImage(web.File file) async {
  final buf = await file.arrayBuffer().toDart;
  final url = web.URL.createObjectURL(file);
  try {
    final img = web.HTMLImageElement()..src = url;
    await img.decode().toDart;
    return (
      bytes: buf.toDart.asUint8List(),
      width: img.naturalWidth,
      height: img.naturalHeight,
      fill: _edgeColour(img),
    );
  } finally {
    web.URL.revokeObjectURL(url);
  }
}

/// Average colour of the outer ring of pixels, as 0xAARRGGBB.
int _edgeColour(web.HTMLImageElement img) {
  const n = 48;
  final canvas = web.HTMLCanvasElement()
    ..width = n
    ..height = n;
  final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
  ctx.drawImage(img, 0, 0, n, n);
  final data = ctx.getImageData(0, 0, n, n).data.toDart;
  var r = 0, g = 0, b = 0, a = 0, count = 0;
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (x > 1 && x < n - 2 && y > 1 && y < n - 2) continue;
      final i = (y * n + x) * 4;
      r += data[i];
      g += data[i + 1];
      b += data[i + 2];
      a += data[i + 3];
      count++;
    }
  }
  if (count == 0 || a / count < 200) return 0xFFFFFFFF;
  return 0xFF000000 | ((r ~/ count) << 16) | ((g ~/ count) << 8) | (b ~/ count);
}

/// Side of every saved photo: a 1200 × 1200 square.
const savedSide = 1200;

/// Draws the chosen square of the photo onto a 1200 × 1200 canvas filled with
/// [fill], and compresses it to WebP (or JPEG where WebP isn't supported)
/// under 300 KB. [frame] is in the photo's pixels and may reach past its
/// edges, where the fill colour shows.
Future<PreparedImage> prepareImage(
  web.File file, {
  required ({double x, double y, double side}) frame,
  required int fill,
}) async {
  final url = web.URL.createObjectURL(file);
  try {
    final img = web.HTMLImageElement()..src = url;
    await img.decode().toDart;
    var side = savedSide;
    final hex = '#${(fill & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

    for (var attempt = 0; attempt < 6; attempt++) {
      final canvas = web.HTMLCanvasElement()
        ..width = side
        ..height = side;
      final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
      ctx.fillStyle = hex.toJS;
      ctx.fillRect(0, 0, side, side);
      final k = side / frame.side;
      ctx.imageSmoothingQuality = 'high';
      ctx.drawImage(img, -frame.x * k, -frame.y * k, img.naturalWidth * k, img.naturalHeight * k);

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
      side = (side * 0.8).round();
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
