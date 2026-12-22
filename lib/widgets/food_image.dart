import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/tokens.dart';

/// Fixed aspect ratio, lazy loading, surfaceDim placeholder with a
/// restaurant symbol when there is no photo.
class FoodImage extends StatelessWidget {
  const FoodImage({
    super.key,
    required this.url,
    required this.semanticLabel,
    this.aspectRatio = Sizes.bannerImageAspect,
    this.size,
    this.radius = Radii.smallImage,
    this.greyed = false,
  });

  /// Square image of [size], such as the 96 px menu photo.
  const FoodImage.square({
    super.key,
    required this.url,
    required this.semanticLabel,
    double this.size = Sizes.menuItemImage,
    this.radius = Radii.smallImage,
    this.greyed = false,
  }) : aspectRatio = 1;

  /// Fills the box its parent gives it, such as a fixed-height shop card image.
  const FoodImage.fill({
    super.key,
    required this.url,
    required this.semanticLabel,
    this.radius = Radii.smallImage,
    this.greyed = false,
  }) : aspectRatio = null,
       size = null;

  final String? url;
  final String semanticLabel;
  final double? aspectRatio;
  final double? size;
  final double radius;
  final bool greyed;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.surfaceDim,
      child: Center(
        child: Icon(AppIcons.restaurant, color: AppColors.outline, size: size == null ? Sizes.iconLarge : Sizes.icon),
      ),
    );

    Widget img = url == null || url!.isEmpty
        ? placeholder
        : Image.network(
            url!,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            cacheWidth: size == null ? null : (size! * 2).round(),
            frameBuilder: (context, child, frame, sync) => sync || frame != null
                ? AnimatedOpacity(opacity: 1, duration: Motion.of(context, Motion.normal), child: child)
                : placeholder,
            errorBuilder: (_, _, _) => placeholder,
          );

    if (greyed) {
      img = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0,
          0,
          0,
          0.6,
          0,
        ]),
        child: img,
      );
    }

    // Its own node: without `container` the image role and label would merge
    // into the card around it, and the whole card would be read as one image.
    final clipped = Semantics(
      container: true,
      image: true,
      excludeSemantics: true,
      label: semanticLabel,
      child: ClipRRect(borderRadius: BorderRadius.circular(radius), child: img),
    );
    if (size != null) return SizedBox.square(dimension: size, child: clipped);
    if (aspectRatio == null) return SizedBox.expand(child: clipped);
    return AspectRatio(aspectRatio: aspectRatio!, child: clipped);
  }
}
