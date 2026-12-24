import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../core/tokens.dart';

/// One clock for every grey loading shape in the app, so all shapes on a
/// page shine together. It ticks only while at least one shape is on screen.
class _ShimmerClock {
  _ShimmerClock._();
  static final instance = _ShimmerClock._();

  /// 0 to 1, once per [Motion.shimmer].
  final phase = ValueNotifier<double>(0);
  Ticker? _ticker;
  int _users = 0;

  void attach() {
    _users++;
    if (_ticker != null) return;
    _ticker = Ticker((elapsed) {
      final period = Motion.shimmer.inMicroseconds;
      phase.value = (elapsed.inMicroseconds % period) / period;
    })..start();
  }

  void detach() {
    _users--;
    if (_users > 0) return;
    _ticker?.dispose();
    _ticker = null;
  }
}

/// A grey shape that shows the size and place of what is loading. A light band
/// moves across it from left to right every 1.4 seconds. Nothing shows for the
/// first 200 ms, so fast answers don't flash. With reduce motion it stands still.
class ShimmerBox extends StatefulWidget {
  const ShimmerBox({super.key, this.width, this.height, this.radius = Space.xs, this.delay = Motion.loadingDelay});

  final double? width;
  final double? height;
  final double radius;

  /// How long to wait before showing anything.
  final Duration delay;

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> {
  bool _visible = false;
  bool _attached = false;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _visible = true;
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (!still && !_attached) {
      _ShimmerClock.instance.attach();
      _attached = true;
    } else if (still && _attached) {
      _ShimmerClock.instance.detach();
      _attached = false;
    }
  }

  @override
  void dispose() {
    if (_attached) _ShimmerClock.instance.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    height: widget.height,
    child: _visible ? _ShimmerPaint(radius: widget.radius, moving: _attached) : const SizedBox.expand(),
  );
}

class _ShimmerPaint extends LeafRenderObjectWidget {
  const _ShimmerPaint({required this.radius, required this.moving});
  final double radius;
  final bool moving;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShimmer(radius, moving);

  @override
  void updateRenderObject(BuildContext context, _RenderShimmer r) => r
    ..radius = radius
    ..moving = moving;
}

class _RenderShimmer extends RenderBox {
  _RenderShimmer(this._radius, this._moving);

  double _radius;
  set radius(double v) {
    if (v == _radius) return;
    _radius = v;
    markNeedsPaint();
  }

  bool _moving;
  set moving(bool v) {
    if (v == _moving) return;
    _moving = v;
    markNeedsPaint();
  }

  final _phase = _ShimmerClock.instance.phase;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _phase.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _phase.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest.isFinite
      ? constraints.biggest
      : constraints.constrain(Size(constraints.maxWidth.isFinite ? constraints.maxWidth : 0, Sizes.skeletonLine));

  @override
  bool get isRepaintBoundary => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final rect = offset & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(_radius));
    final paint = Paint()..color = AppColors.surfaceDim;
    if (_moving) {
      // The band's place depends on the screen, not on this shape, so every
      // shape on the page shows the same band at the same moment.
      final screen = owner?.rootNode is RenderView ? (owner!.rootNode! as RenderView).size.width : 1600.0;
      final globalLeft = localToGlobal(Offset.zero).dx;
      final band = screen * 0.4;
      final centre = -band + (screen + band * 2) * _phase.value;
      final local = centre - globalLeft + offset.dx;
      paint.shader = LinearGradient(
        colors: const [AppColors.surfaceDim, AppColors.shimmerLight, AppColors.surfaceDim],
        stops: const [0, 0.5, 1],
      ).createShader(Rect.fromLTWH(local - band / 2, rect.top, band, rect.height));
    }
    context.canvas.drawRRect(rrect, paint);
  }
}
