import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';

/// The chosen square in the photo's own pixels. It may reach past the photo's
/// edges: there the fill colour shows.
typedef PhotoFrame = ({double x, double y, double side});

/// Shows the photo in a square frame, the whole photo fitted inside. The admin
/// can zoom and move it to fill the square, and Show whole photo goes back.
/// Returns the chosen square, or null when cancelled.
Future<PhotoFrame?> chooseSquare(BuildContext context, Uint8List bytes, int width, int height, int fill) =>
    AppDialog.show<PhotoFrame>(
      context,
      title: S.photoSquareTitle,
      builder: (_) => _SquareCrop(bytes: bytes, width: width, height: height, fill: Color(fill)),
    );

class _SquareCrop extends StatefulWidget {
  const _SquareCrop({required this.bytes, required this.width, required this.height, required this.fill});
  final Uint8List bytes;
  final int width;
  final int height;
  final Color fill;

  @override
  State<_SquareCrop> createState() => _SquareCropState();
}

class _SquareCropState extends State<_SquareCrop> {
  double _box = 0;

  /// 1 shows the whole photo; [_fillZoom] fills the square.
  double _zoom = 1;

  /// The photo point at the middle of the frame.
  late Offset _centre = Offset(widget.width / 2, widget.height / 2);

  double _startZoom = 1;

  double get _w => widget.width.toDouble();
  double get _h => widget.height.toDouble();
  double get _fillZoom => math.max(_w, _h) / math.min(_w, _h);
  double get _maxZoom => _fillZoom * 4;

  /// Screen pixels per photo pixel.
  double get _scale => _box / math.max(_w, _h) * _zoom;

  /// Side of the frame in photo pixels.
  double get _side => _box / _scale;

  /// Keeps the photo covering the frame on each side where it is big enough,
  /// and centred where it isn't.
  Offset _clamp(Offset c) {
    final half = _side / 2;
    double axis(double v, double len) => len >= _side ? v.clamp(half, len - half) : len / 2;
    return Offset(axis(c.dx, _w), axis(c.dy, _h));
  }

  void _setZoom(double z) => setState(() {
    _zoom = z.clamp(1.0, _maxZoom);
    _centre = _clamp(_centre);
  });

  void _wholePhoto() => setState(() {
    _zoom = 1;
    _centre = Offset(_w / 2, _h / 2);
  });

  PhotoFrame get _frame => (x: _centre.dx - _side / 2, y: _centre.dy - _side / 2, side: _side);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        _box = math.min(c.maxWidth, Sizes.cropFrame);
        _centre = _clamp(_centre);
        final s = _scale;
        final frame = _frame;
        final small = frame.side < Sizes.photoMin;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(S.photoHelp, style: AppText.bodySmall),
            const SizedBox(height: Space.l),
            Center(
              child: SizedBox.square(
                dimension: _box,
                child: Listener(
                  onPointerSignal: (e) {
                    if (e is PointerScrollEvent) _setZoom(_zoom * (e.scrollDelta.dy > 0 ? 0.9 : 1.1));
                  },
                  child: GestureDetector(
                    onScaleStart: (_) => _startZoom = _zoom,
                    onScaleUpdate: (d) => setState(() {
                      _zoom = (_startZoom * d.scale).clamp(1.0, _maxZoom);
                      _centre = _clamp(_centre - d.focalPointDelta / _scale);
                    }),
                    child: ClipRRect(
                      borderRadius: Radii.inputAll,
                      child: Stack(
                        children: [
                          Positioned.fill(child: ColoredBox(color: widget.fill)),
                          Positioned(
                            left: _box / 2 - _centre.dx * s,
                            top: _box / 2 - _centre.dy * s,
                            width: _w * s,
                            height: _h * s,
                            child: Image.memory(widget.bytes, fit: BoxFit.fill, gaplessPlayback: true),
                          ),
                          // The safe area: the middle 80 %.
                          const Positioned.fill(
                            child: IgnorePointer(child: CustomPaint(painter: _SafeArea())),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.s),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(AppIcons.info, size: Sizes.iconSmall, color: AppColors.textMuted),
                SizedBox(width: Space.xs),
                Flexible(child: Text(S.photoSafeArea, style: AppText.bodySmall)),
              ],
            ),
            const SizedBox(height: Space.s),
            Row(
              children: [
                AppIconButton(icon: AppIcons.remove, label: S.zoomOut, onPressed: () => _setZoom(_zoom / 1.2)),
                Expanded(
                  child: Slider(
                    value: _zoom.clamp(1.0, _maxZoom),
                    min: 1,
                    max: _maxZoom,
                    label: S.zoom,
                    semanticFormatterCallback: (v) => '${S.zoom} ${v.toStringAsFixed(1)}×',
                    onChanged: _setZoom,
                  ),
                ),
                AppIconButton(icon: AppIcons.add, label: S.zoomIn, onPressed: () => _setZoom(_zoom * 1.2)),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton.text(
                label: S.showWholePhoto,
                icon: AppIcons.fitScreen,
                onPressed: _zoom == 1 ? null : _wholePhoto,
              ),
            ),
            if (small) ...[
              const SizedBox(height: Space.s),
              const InfoBanner.warning(text: S.photoSmall, icon: AppIcons.warning),
            ],
            const SizedBox(height: Space.l),
            Text(S.photoPreview, style: AppText.label),
            const SizedBox(height: Space.s),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _Preview(crop: this, size: Sizes.cropPreviewCard, caption: S.photoPreviewCard),
                const SizedBox(width: Space.l),
                _Preview(crop: this, size: Sizes.cropPreviewItem, caption: S.photoPreviewItem),
              ],
            ),
            const SizedBox(height: Space.l),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: Space.m,
              runSpacing: Space.s,
              children: [
                AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).pop()),
                AppButton(label: S.usePhoto, onPressed: () => Navigator.of(context).pop(_frame)),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The finished square, as it will look on a shop card or as an item photo.
class _Preview extends StatelessWidget {
  const _Preview({required this.crop, required this.size, required this.caption});
  final _SquareCropState crop;
  final double size;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final f = crop._frame;
    final k = size / f.side;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(size > Sizes.cropPreviewItem ? Radii.card : Radii.smallImage),
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: crop.widget.fill)),
                Positioned(
                  left: -f.x * k,
                  top: -f.y * k,
                  width: crop._w * k,
                  height: crop._h * k,
                  child: Image.memory(crop.widget.bytes, fit: BoxFit.fill, gaplessPlayback: true),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.xs),
        Text(caption, style: AppText.caption),
      ],
    );
  }
}

/// A dashed square around the middle 80 % of the frame.
class _SafeArea extends CustomPainter {
  const _SafeArea();

  @override
  void paint(Canvas canvas, Size size) {
    final inset = size.width * 0.1;
    final r = Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2);
    final dark = Paint()
      ..color = AppColors.text
      ..strokeWidth = Sizes.border * 2;
    final light = Paint()
      ..color = AppColors.surface
      ..strokeWidth = Sizes.border * 2;
    const dash = 8.0, gap = 6.0;
    void line(Offset a, Offset b) {
      final len = (b - a).distance;
      final dir = (b - a) / len;
      for (var d = 0.0; d < len; d += dash + gap) {
        final p = a + dir * d, q = a + dir * math.min(d + dash, len);
        // Light under dark, so the line shows on any photo.
        canvas.drawLine(p + const Offset(1, 1), q + const Offset(1, 1), light);
        canvas.drawLine(p, q, dark);
      }
    }

    line(r.topLeft, r.topRight);
    line(r.topRight, r.bottomRight);
    line(r.bottomRight, r.bottomLeft);
    line(r.bottomLeft, r.topLeft);
  }

  @override
  bool shouldRepaint(_SafeArea old) => false;
}
