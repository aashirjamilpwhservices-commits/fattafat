import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import 'app_button.dart';

/// Minus, number, plus. Minus at 1 calls [onRemove] (the caller removes the
/// item and offers Undo). Tapping the number calls [onEdit], so a large
/// quantity can be typed. Plus at [max] calls [onLimit].
class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    this.onRemove,
    required this.itemName,
    this.max = 100,
    this.onEdit,
    this.onLimit,
    this.enabled = true,
  });

  final int quantity;
  final ValueChanged<int> onChanged;

  /// Null keeps at least one: minus is off at 1 (the item sheet).
  final VoidCallback? onRemove;
  final String itemName;
  final int max;
  final VoidCallback? onEdit;
  final VoidCallback? onLimit;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final atMax = quantity >= max;
    // 36 px pill, like a Small button. Touch screens get a 48 px touch area
    // around it, so it lines up with an Add button in the same row.
    final touch = isTouchPlatform(context);
    final h = touch ? Sizes.touch : Sizes.buttonSmall;
    final iconStyle = IconButton.styleFrom(
      fixedSize: Size(Sizes.buttonSmall, h),
      minimumSize: Size(Sizes.buttonSmall, h),
      padding: EdgeInsets.zero,
      shape: const CircleBorder(),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    final number = ConstrainedBox(
      constraints: BoxConstraints(minWidth: Space.xl, minHeight: h),
      child: Center(
        child: Text(
          '$quantity',
          textAlign: TextAlign.center,
          style: AppText.tabular(AppText.itemTitle).copyWith(
            color: AppColors.onPrimaryContainer,
            decoration: onEdit != null && enabled ? TextDecoration.underline : null,
            decorationStyle: TextDecorationStyle.dotted,
          ),
        ),
      ),
    );
    return Semantics(
      label: itemName,
      value: '$quantity',
      child: SizedBox(
        height: h,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              top: (h - Sizes.buttonSmall) / 2,
              bottom: (h - Sizes.buttonSmall) / 2,
              child: const DecoratedBox(
                decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: Radii.pillAll),
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    quantity <= 1 && onRemove != null ? AppIcons.delete : AppIcons.remove,
                    size: Sizes.iconInButton,
                    color: AppColors.onPrimaryContainer,
                  ),
                  tooltip: quantity <= 1 && onRemove != null ? S.delete : S.decrease,
                  style: iconStyle,
                  onPressed: !enabled || (quantity <= 1 && onRemove == null)
                      ? null
                      : () => quantity <= 1 ? onRemove!() : onChanged(quantity - 1),
                ),
                if (onEdit != null && enabled)
                  Semantics(
                    container: true,
                    button: true,
                    label: '${S.quantityFor}, $quantity. ${S.howMany}',
                    child: InkWell(
                      onTap: onEdit,
                      borderRadius: Radii.pillAll,
                      child: ExcludeSemantics(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Space.xs),
                          child: number,
                        ),
                      ),
                    ),
                  )
                else
                  number,
                IconButton(
                  icon: const Icon(AppIcons.add, size: Sizes.iconInButton, color: AppColors.onPrimaryContainer),
                  tooltip: S.increase,
                  style: iconStyle,
                  onPressed: !enabled || (atMax && onLimit == null)
                      ? null
                      : () => atMax ? onLimit!() : onChanged(quantity + 1),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
