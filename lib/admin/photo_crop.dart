import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';

/// Shows the photo in a square frame to move and zoom. Returns the chosen
/// square in the photo's own pixels, or null when cancelled.
Future<Rect?> chooseSquare(BuildContext context, Uint8List bytes, int width, int height) => AppDialog.show<Rect>(
  context,
  title: S.photoSquareTitle,
  builder: (_) => _SquareCrop(bytes: bytes, width: width, height: height),
);

class _SquareCrop extends StatefulWidget {
  const _SquareCrop({required this.bytes, required this.width, required this.height});
  final Uint8List bytes;
  final int width;
  final int height;

  @override
  State<_SquareCrop> createState() => _SquareCropState();
}

class _SquareCropState extends State<_SquareCrop> {
  static const _maxZoom = 4.0;
  final _t = TransformationController();
  double _box = 0;

  /// Scale at which the photo's short side fills the frame.
  double get _base => _box / math.min(widget.width, widget.height);

  double get _zoom => _t.value.getMaxScaleOnAxis();

  @override
  void initState() {
    super.initState();
    _t.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  /// Centres the photo in a new frame size.
  void _reset(double box) {
    _box = box;
    final cw = widget.width * _base, ch = widget.height * _base;
    _t.value = Matrix4.identity()..translateByDouble(-(cw - box) / 2, -(ch - box) / 2, 0, 1);
  }

  /// Zooms about the middle of the frame.
  void _setZoom(double z) {
    z = z.clamp(1.0, _maxZoom);
    final m = _t.value;
    final s = _zoom, tx = m.getTranslation().x, ty = m.getTranslation().y;
    final c = _box / 2;
    // The photo point under the middle stays under the middle.
    final px = (c - tx) / s, py = (c - ty) / s;
    final cw = widget.width * _base * z, ch = widget.height * _base * z;
    final nx = (c - px * z).clamp(_box - cw, 0.0), ny = (c - py * z).clamp(_box - ch, 0.0);
    _t.value = Matrix4.identity()
      ..translateByDouble(nx, ny, 0, 1)
      ..scaleByDouble(z, z, 1, 1);
  }

  Rect _chosen() {
    final s = _zoom * _base;
    final t = _t.value.getTranslation();
    final side = _box / s;
    final x = (-t.x / s).clamp(0.0, widget.width - side);
    final y = (-t.y / s).clamp(0.0, widget.height - side);
    return Rect.fromLTWH(x, y, side, side);
  }

  @override
  Widget build(BuildContext context) {
    // The chosen square, in the photo's own pixels, shrinks as you zoom in.
    final small = math.min(widget.width, widget.height) / _zoom < 800;
    return LayoutBuilder(
      builder: (context, c) {
        final box = math.min(c.maxWidth, 360.0);
        if (box != _box) _reset(box);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(S.photoSquareHelp, style: AppText.bodySmall),
            const SizedBox(height: Space.l),
            Center(
              child: SizedBox.square(
                dimension: box,
                child: ClipRRect(
                  borderRadius: Radii.inputAll,
                  child: ColoredBox(
                    color: AppColors.surfaceDim,
                    child: InteractiveViewer(
                      transformationController: _t,
                      constrained: false,
                      minScale: 1,
                      maxScale: _maxZoom,
                      boundaryMargin: EdgeInsets.zero,
                      child: SizedBox(
                        width: widget.width * _base,
                        height: widget.height * _base,
                        child: Image.memory(widget.bytes, fit: BoxFit.fill, gaplessPlayback: true),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.m),
            Row(
              children: [
                AppIconButton(icon: AppIcons.remove, label: S.zoomOut, onPressed: () => _setZoom(_zoom - 0.25)),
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
                AppIconButton(icon: AppIcons.add, label: S.zoomIn, onPressed: () => _setZoom(_zoom + 0.25)),
              ],
            ),
            if (small) ...[
              const SizedBox(height: Space.s),
              const InfoBanner.warning(text: S.photoSmall, icon: AppIcons.warning),
            ],
            const SizedBox(height: Space.l),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: Space.m,
              children: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(S.cancel)),
                AppButton(label: S.usePhoto, onPressed: () => Navigator.of(context).pop(_chosen())),
              ],
            ),
          ],
        );
      },
    );
  }
}
