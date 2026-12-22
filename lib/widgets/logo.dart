import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/strings.dart';
import '../core/tokens.dart';

/// The FattaFat app icon, drawn from the same shapes as assets/brand/icon.svg.
class LogoIcon extends StatelessWidget {
  const LogoIcon({super.key, this.size = Sizes.logoInWordmark});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: S.appName,
    image: true,
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _LogoPainter()),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    canvas.scale(s);
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 512, 512), const Radius.circular(116)),
      Paint()..color = AppColors.primary,
    );
    // translate(66 0) skewX(-12)
    final k = math.tan(-12 * math.pi / 180);
    canvas.transform(Float64List.fromList([1, 0, 0, 0, k, 1, 0, 0, 0, 0, 1, 0, 66, 0, 0, 1]));

    const r = Radius.circular(10);
    final f = Path()
      ..moveTo(196, 116)
      ..lineTo(410, 116)
      ..arcToPoint(const Offset(420, 126), radius: r)
      ..lineTo(420, 174)
      ..arcToPoint(const Offset(410, 184), radius: r)
      ..lineTo(264, 184)
      ..lineTo(264, 234)
      ..lineTo(376, 234)
      ..arcToPoint(const Offset(386, 244), radius: r)
      ..lineTo(386, 288)
      ..arcToPoint(const Offset(376, 298), radius: r)
      ..lineTo(264, 298)
      ..lineTo(264, 386)
      ..arcToPoint(const Offset(254, 396), radius: r)
      ..lineTo(196, 396)
      ..arcToPoint(const Offset(186, 386), radius: r)
      ..lineTo(186, 126)
      ..arcToPoint(const Offset(196, 116), radius: r)
      ..close();
    canvas.drawPath(f, Paint()..color = AppColors.onPrimary);

    final accent = Paint()..color = AppColors.accent;
    for (final rect in const [
      Rect.fromLTWH(96, 234, 66, 28),
      Rect.fromLTWH(60, 290, 102, 28),
      Rect.fromLTWH(112, 346, 50, 28),
    ]) {
      canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(14)), accent);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Icon at 32 px, an 8 px gap, then "FattaFat".
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.onDark = false});

  /// White text, for the dark footer.
  final bool onDark;

  @override
  Widget build(BuildContext context) => Semantics(
    label: S.appName,
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const LogoIcon(),
        const SizedBox(width: Space.s),
        Text(S.appName, style: onDark ? AppText.wordmark.copyWith(color: AppColors.onFooter) : AppText.wordmark),
      ],
    ),
  );
}
