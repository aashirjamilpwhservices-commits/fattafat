import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';

/// Minus, number, plus. Range 1 to 20. Minus at 1 calls [onRemove]
/// (the caller removes the item and offers Undo).
class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.quantity,
    required this.onChanged,
    required this.onRemove,
    required this.itemName,
    this.max = 20,
    this.enabled = true,
  });

  final int quantity;
  final ValueChanged<int> onChanged;
  final VoidCallback onRemove;
  final String itemName;
  final int max;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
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
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: Space.xl),
              child: Text(
                '$quantity',
                textAlign: TextAlign.center,
                style: AppText.tabular(AppText.itemTitle).copyWith(color: AppColors.onPrimaryContainer),
              ),
            ),
            IconButton(
              icon: const Icon(AppIcons.add, size: Sizes.iconInButton, color: AppColors.onPrimaryContainer),
              tooltip: S.increase,
              onPressed: !enabled || quantity >= max ? null : () => onChanged(quantity + 1),
            ),
          ],
        ),
      ),
    );
  }
}
