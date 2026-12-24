import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import 'shimmer.dart';

/// A photo, always in a square with the whole photo visible (section 18).
/// New uploads are already square; older photos of another shape are shown
/// whole on surfaceDim, never cut or stretched. While loading it shows the
/// shimmer, then fades in. Without a photo it shows the shop type's symbol.
class FoodImage extends StatelessWidget {
  const FoodImage({
    super.key,
    required this.url,
    required this.semanticLabel,
    this.size,
    this.radius = Radii.smallImage,
    this.greyed = false,
    this.typeIcon,
  });

  /// Square image of [size], such as the 96 px item photo.
  const FoodImage.square({
    super.key,
    required this.url,
    required this.semanticLabel,
    double this.size = Sizes.menuItemImage,
    this.radius = Radii.smallImage,
    this.greyed = false,
    this.typeIcon,
  });

  /// Fills the square its parent gives it, such as a shop card.
  const FoodImage.fill({
    super.key,
    required this.url,
    required this.semanticLabel,
    this.radius = Radii.smallImage,
    this.greyed = false,
    this.typeIcon,
  }) : size = null;

  final String? url;
  final String semanticLabel;
  final double? size;
  final double radius;
  final bool greyed;

  /// The shop type's icon name, such as `bakery_dining`, shown without a photo.
  final String? typeIcon;

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: AppColors.surfaceDim,
      child: Center(
        child: Icon(
          AppIcons.shopType(typeIcon),
          color: AppColors.outline,
          size: size == null || size! >= Sizes.menuItemImage ? Sizes.iconLarge : Sizes.icon,
        ),
      ),
    );

    Widget img = url == null || url!.isEmpty
        ? placeholder
        : ColoredBox(
            color: AppColors.surfaceDim,
            child: Image.network(
              url!,
              fit: BoxFit.contain,
              width: double.infinity,
              height: double.infinity,
              gaplessPlayback: true,
              cacheWidth: size == null ? null : (size! * 2).round(),
              frameBuilder: (context, child, frame, sync) {
                if (sync) return child;
                if (frame == null) return const ShimmerBox(radius: 0);
                return TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Motion.of(context, Motion.normal),
                  builder: (_, o, c) => Opacity(opacity: o, child: c),
                  child: child,
                );
              },
              errorBuilder: (_, _, _) => placeholder,
            ),
          );

    if (greyed) {
      img = ColorFiltered(colorFilter: const ColorFilter.matrix(_grey), child: img);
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
    return AspectRatio(aspectRatio: 1, child: clipped);
  }
}

const _grey = <double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 0.6, 0,
];
