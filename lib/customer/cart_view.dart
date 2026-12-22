import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/qty_stepper.dart';
import '../widgets/status_chip.dart';
import 'location_bar.dart';
import 'location_text.dart';

/// Removes a line and offers Undo.
void removeWithUndo(BuildContext context, WidgetRef ref, String id) {
  final n = ref.read(cartProvider.notifier);
  final removed = n.remove(id);
  if (removed == null) return;
  AppSnackbar.show(
    context,
    S.removed(removed.$1.name),
    actionLabel: S.undo,
    onAction: () => n.restore(removed.$1, removed.$2),
  );
}

/// Delivery fee shown in the cart: the quote for the saved location, the
/// reason we can't deliver there, or "From Rs 100" until a location is set.
({num? fee, String? text, num? min}) cartFee(WidgetRef ref) {
  final loc = ref.watch(deliveryLocationProvider);
  final min = ref.watch(minDeliveryFeeProvider);
  if (loc != null) {
    final q = ref.watch(deliveryQuoteProvider).value;
    if (q != null && q.ok) return (fee: q.fee, text: null, min: null);
    if (q != null) {
      final s = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
      return (fee: null, text: quoteMessage(q, s), min: null);
    }
  }
  if (min == null) return (fee: null, text: S.setLocationForFee, min: null);
  return (fee: null, text: S.fromPrice(formatPrice(min)), min: min);
}

/// One cart line with stepper.
class CartLineTile extends ConsumerWidget {
  const CartLineTile({super.key, required this.line});
  final CartLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(cartProvider.notifier);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FoodImage.square(
          url: line.imageUrl,
          semanticLabel: line.name,
          size: Sizes.touch + Space.l,
          greyed: line.unavailable,
        ),
        const SizedBox(width: Space.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                style: AppText.itemTitle.copyWith(color: line.unavailable ? AppColors.textMuted : AppColors.text),
              ),
              Wrap(
                spacing: Space.s,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  PriceText(line.price, style: AppText.bodySmall, color: AppColors.textMuted, unit: line.unitLabel),
                  if (line.oldPrice != null) ...[
                    Text(
                      formatPrice(line.oldPrice!),
                      style: AppText.tabular(AppText.caption).copyWith(decoration: TextDecoration.lineThrough),
                    ),
                    const AppBadge(label: S.priceChangedMark, icon: AppIcons.info, accent: true),
                  ],
                ],
              ),
              if (line.unavailable) ...[
                const SizedBox(height: Space.xs),
                const Text(S.nowUnavailable, style: AppText.bodySmall),
              ],
              const SizedBox(height: Space.s),
              Wrap(
                spacing: Space.m,
                runSpacing: Space.s,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (line.unavailable)
                    AppButton.outlined(
                      label: S.delete,
                      icon: AppIcons.delete,
                      onPressed: () => removeWithUndo(context, ref, line.menuItemId),
                    )
                  else
                    QtyStepper(
                      quantity: line.quantity,
                      itemName: line.name,
                      onChanged: (q) => n.setQuantity(line.menuItemId, q),
                      onRemove: () => removeWithUndo(context, ref, line.menuItemId),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: Space.m),
        PriceText(line.lineTotal),
      ],
    );
  }
}

/// Lines, bill and the checkout button. Used by the cart page and the
/// cart panel beside the menu on wide screens.
class CartContents extends ConsumerWidget {
  const CartContents({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final status = ref.watch(storeStatusProvider).value;
    final fee = cartFee(ref);
    final min = status?.minOrder ?? 0;
    final short = min - cart.subtotal;
    final restaurants = ref.watch(restaurantsProvider).value;
    final r = restaurants?.where((x) => x.id == cart.restaurantId).firstOrNull;
    final storeClosed = status != null && !status.openNow;
    final restaurantClosed = restaurants != null && (r == null || !r.openNow);
    final blocked = cart.hasProblems || short > 0 || storeClosed || restaurantClosed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cart.restaurantName != null) ...[
          IconText(icon: AppIcons.restaurant, text: S.fromRestaurant(cart.restaurantName!)),
          const SizedBox(height: Space.l),
        ],
        if (cart.hasChanges) ...[
          const InfoBanner.warning(text: S.cartChanged, icon: AppIcons.warning),
          const SizedBox(height: Space.l),
        ],
        for (var i = 0; i < cart.lines.length; i++) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Space.m),
              child: Divider(),
            ),
          CartLineTile(line: cart.lines[i]),
        ],
        const SizedBox(height: Space.xl),
        const LocationBar(),
        const SizedBox(height: Space.l),
        BillSummary(subtotal: cart.subtotal, deliveryFee: fee.fee, deliveryFeeText: fee.text, minDeliveryFee: fee.min),
        const SizedBox(height: Space.l),
        if (storeClosed) ...[
          InfoBanner(
            text: S.errStoreClosed(formatTimeOfDay(status.opensAt), formatTimeOfDay(status.closesAt)),
            icon: AppIcons.schedule,
          ),
          const SizedBox(height: Space.l),
        ] else if (restaurantClosed) ...[
          const InfoBanner(text: S.restaurantClosedCart, icon: AppIcons.schedule),
          const SizedBox(height: Space.l),
        ],
        if (short > 0) ...[
          InfoBanner(text: S.addMore(formatPrice(short)), icon: AppIcons.info),
          const SizedBox(height: Space.l),
        ],
        AppButton(
          label: S.checkout,
          icon: AppIcons.forward,
          large: true,
          expand: true,
          onPressed: blocked ? null : () => context.go('/checkout'),
        ),
      ],
    );
  }
}
