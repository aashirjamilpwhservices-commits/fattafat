import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';

/// A rating shown as one filled star with the number beside it, such as
/// "★ 4.5" or "★ 4.5 (12)". Read as "4.5 out of 5".
class StarScore extends StatelessWidget {
  const StarScore(this.value, {super.key, this.count, this.style = AppText.body});
  final num value;
  final int? count;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final label = count == null ? S.ratingOutOf5(formatRating(value)) : S.ratingWithCount(formatRating(value), count!);
    return Semantics(
      container: true,
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(AppIcons.star, fill: 1, color: AppColors.star, size: Sizes.iconSmall),
          const SizedBox(width: Space.xs),
          Text(formatRating(value), style: AppText.tabular(style)),
          if (count != null) Text(' ($count)', style: AppText.tabular(style).copyWith(color: AppColors.textMuted)),
        ],
      ),
    );
  }
}

/// Five stars, filled up to [value], with "4 of 5" beside them. Without
/// [onChanged] it only shows the rating. Each star is a button with a label
/// ("4 stars") that works with the keyboard.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.value, this.onChanged, this.size = Sizes.touch});
  final int value;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) {
    final stars = [
      for (var i = 1; i <= 5; i++)
        if (onChanged == null)
          Icon(AppIcons.star, fill: i <= value ? 1 : 0, color: i <= value ? AppColors.star : AppColors.textMuted)
        else
          // The button's own semantics (label from the tooltip, selected
          // state, keyboard focus) so Tab and Enter work with screen readers.
          IconButton(
            tooltip: S.starsLabel(i),
            isSelected: i == value,
            constraints: BoxConstraints.tightFor(width: size, height: size),
            padding: EdgeInsets.zero,
            icon: Icon(
              AppIcons.star,
              fill: i <= value ? 1 : 0,
              size: size * 0.66,
              color: i <= value ? AppColors.star : AppColors.textMuted,
            ),
            onPressed: () => onChanged!(i),
          ),
    ];
    final number = Text(
      value == 0 ? S.tapAStar : S.ofFive(value),
      style: AppText.tabular(AppText.bodySmall).copyWith(color: AppColors.textMuted),
    );
    if (onChanged == null) {
      return Semantics(
        container: true,
        label: S.ratingOutOf5('$value'),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...stars,
            const SizedBox(width: Space.s),
            number,
          ],
        ),
      );
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.s,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: stars),
        // Flutter web does not announce a star button's selected state, so
        // the "4 of 5" text is read, and announced again when it changes.
        Semantics(container: true, liveRegion: true, child: number),
      ],
    );
  }
}
