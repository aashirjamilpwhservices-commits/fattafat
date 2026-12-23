import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';

/// Minus, number, plus. Minus at 1 calls [onRemove] (the caller removes the
/// item and offers Undo). Tapping the number calls [onEdit], so a large
/// quantity can be typed. Plus at [max] calls [onLimit].
class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    required this.onRemove,
    required this.itemName,
    this.max = 100,
    this.onEdit,
    this.onLimit,
    this.enabled = true,
  });

  final int quantity;
  final ValueChanged<int> onChanged;
  final VoidCallback onRemove;
  final String itemName;
  final int max;
  final VoidCallback? onEdit;
  final VoidCallback? onLimit;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final atMax = quantity >= max;
    final number = ConstrainedBox(
      constraints: const BoxConstraints(minWidth: Space.xl, minHeight: Sizes.touch),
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
      child: DecoratedBox(
        decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: Radii.pillAll),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(
                quantity <= 1 ? AppIcons.delete : AppIcons.remove,
                size: Sizes.iconInButton,
                color: AppColors.onPrimaryContainer,
              ),
              tooltip: quantity <= 1 ? S.delete : S.decrease,
              onPressed: !enabled ? null : () => quantity <= 1 ? onRemove() : onChanged(quantity - 1),
            ),
            if (onEdit != null && enabled)
              Semantics(
                container: true,
                button: true,
                label: '${S.quantityFor}, $quantity. ${S.howMany}',
                excludeSemantics: true,
                onTap: onEdit,
                child: InkWell(
                  onTap: onEdit,
                  borderRadius: Radii.pillAll,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.xs),
                    child: number,
                  ),
                ),
              )
            else
              number,
            IconButton(
              icon: const Icon(AppIcons.add, size: Sizes.iconInButton, color: AppColors.onPrimaryContainer),
              tooltip: S.increase,
              onPressed: !enabled || (atMax && onLimit == null)
                  ? null
                  : () => atMax ? onLimit!() : onChanged(quantity + 1),
            ),
          ],
        ),
      ),
    );
  }
}
