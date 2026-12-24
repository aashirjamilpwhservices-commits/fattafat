import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import 'food_image.dart';

/// A shop's picture. With a photo it is the photo; without one it is a soft
/// color block with the shop's first letter at the bottom left and a large
/// faint symbol for its shop type at the bottom right. Never an empty box.
class ShopImage extends StatelessWidget {
  const ShopImage({
    super.key,
    required this.id,
    required this.name,
    required this.imageUrl,
    this.typeIcon,
    this.height,
    this.radius = 0,
    this.greyed = false,
    this.small = false,
  });

  final String id;
  final String name;
  final String? imageUrl;

  /// The shop type's icon name, such as `bakery_dining`.
  final String? typeIcon;

  /// Fixed size of the square; null fills the width it is given.
  final double? height;
  final double radius;
  final bool greyed;

  /// Smaller letter, for picks and search results.
  final bool small;

  /// The same shop always gets the same colors.
  static ({Color bg, Color fg}) pairFor(String id) {
    var h = 0;
    for (final c in id.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return AppColors.shopPairs[h % AppColors.shopPairs.length];
  }

  @override
  Widget build(BuildContext context) {
    if (height != null) return _build(height!);
    return AspectRatio(aspectRatio: 1, child: LayoutBuilder(builder: (context, c) => _build(c.maxWidth)));
  }

  Widget _build(double height) {
    final url = imageUrl;
    if (url != null && url.isNotEmpty) {
      // Always a square with the whole photo visible (section 18).
      return SizedBox.square(
        dimension: height,
        child: FoodImage.fill(url: url, semanticLabel: name, radius: radius, greyed: greyed, typeIcon: typeIcon),
      );
    }
    final pair = pairFor(id);
    final fg = greyed ? AppColors.textMuted : pair.fg;
    final bg = greyed ? AppColors.surfaceDim : pair.bg;
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    // Below 100 px the small letter keeps clear of the symbol.
    final small = this.small || height < Sizes.shopSmallBelow;
    // Thumbnails (My orders, search) scale letter and symbol with the square.
    final tiny = height < Sizes.shopTinyBelow;
    final pad = tiny ? Space.s : (small ? Space.m : Space.l);
    return Semantics(
      container: true,
      image: true,
      excludeSemantics: true,
      label: name,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          height: height,
          width: height,
          color: bg,
          padding: EdgeInsets.fromLTRB(pad, pad, pad, tiny ? Space.xs : (small ? Space.s : Space.m)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  letter,
                  style: AppText.display.copyWith(
                    fontSize: tiny ? height * 0.38 : (small ? Sizes.shopLetterSmall : Sizes.shopLetter),
                    height: 1,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
              Icon(
                AppIcons.shopType(typeIcon),
                fill: 1,
                size: tiny ? height * 0.38 : (height * 0.5).clamp(Sizes.icon, Sizes.iconLarge * 1.5),
                color: fg.withValues(alpha: 0.28),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
