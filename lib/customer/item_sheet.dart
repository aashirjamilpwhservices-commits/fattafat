import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/find_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/qty_stepper.dart';
import '../widgets/shop_image.dart';
import '../widgets/states.dart';
import 'add_to_cart.dart';
import 'home_page.dart' show shopOpen, shopStatusLabel;
import 'item_card.dart' show OldPrice;
import 'location_bar.dart' show openLocationPicker;
import 'quantity.dart' show showQuantityLimit;

/// The item sheet's page: a bottom sheet on phones, a dialog on computers (v2.0 section 2).
/// It has its own address, so Back closes it, a refresh keeps it and the link can be shared.
class ItemSheetPage<T> extends Page<T> {
  const ItemSheetPage({super.key, required this.itemId});
  final String itemId;

  @override
  Route<T> createRoute(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
    if (wide) {
      return DialogRoute<T>(
        context: context,
        settings: this,
        barrierLabel: S.close,
        builder: (_) => Dialog(
          insetPadding: const EdgeInsets.all(Space.xl),
          shape: const RoundedRectangleBorder(borderRadius: Radii.dialogAll),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth, maxHeight: 760),
            child: ItemSheet(itemId: itemId),
          ),
        ),
      );
    }
    return ModalBottomSheetRoute<T>(
      settings: this,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      barrierLabel: S.close,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.dialog))),
      clipBehavior: Clip.antiAlias,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
      builder: (_) => ItemSheet(itemId: itemId),
    );
  }
}

/// Photo, name, price, old price, unit, description, the shop with its status and fee,
/// See full menu, quantity, Add and Order now.
class ItemSheet extends ConsumerStatefulWidget {
  const ItemSheet({super.key, required this.itemId});
  final String itemId;

  @override
  ConsumerState<ItemSheet> createState() => _ItemSheetState();
}

class _ItemSheetState extends ConsumerState<ItemSheet> {
  int _qty = 1;
  bool _busy = false;

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  Future<void> _add(ItemWithShop x, {required bool orderNow}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await addToCart(
      context,
      ref,
      x.item,
      restaurantId: x.shop.id,
      restaurantName: x.shop.name,
      quantity: _qty,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (orderNow) {
      context.go('/order');
    } else {
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(itemSheetProvider(widget.itemId));
    // Positioned, so the sheet is only as tall as its content.
    final close = Positioned(
      top: 0,
      right: 0,
      child: Padding(
        padding: const EdgeInsets.all(Space.s),
        child: IconButton.filledTonal(
          onPressed: _close,
          tooltip: S.close,
          style: IconButton.styleFrom(backgroundColor: AppColors.surface),
          icon: const Icon(AppIcons.close),
        ),
      ),
    );
    final Widget body;
    if (async.hasError && !async.hasValue) {
      body = Padding(
        padding: const EdgeInsets.all(Space.xl),
        child: ErrorState(onRetry: () => ref.invalidate(itemSheetProvider(widget.itemId))),
      );
    } else if (!async.hasValue) {
      body = const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Skeleton.box(height: Sizes.itemSheetImage),
          Padding(padding: EdgeInsets.all(Space.xl), child: SkeletonLines(lines: 4)),
        ],
      );
    } else if (async.requireValue == null || !async.requireValue!.item.isAvailable) {
      final shop = async.value?.shop;
      body = Padding(
        padding: const EdgeInsets.fromLTRB(Space.xl, Space.xxxl, Space.xl, Space.xl),
        child: EmptyState(
          icon: AppIcons.search,
          message: S.itemGone,
          helper: S.itemGoneHelp,
          actionLabel: shop == null ? S.goHome : S.openTheShop,
          actionIcon: shop == null ? AppIcons.home : AppIcons.store,
          onAction: () => context.go(shop == null ? '/' : '/r/${shop.id}'),
        ),
      );
    } else {
      body = _Body(
        x: async.requireValue!,
        qty: _qty,
        busy: _busy,
        onQty: (q) => setState(() => _qty = q),
        onAdd: (x) => _add(x, orderNow: false),
        onOrderNow: (x) => _add(x, orderNow: true),
      );
    }
    return Stack(children: [body, close]);
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.x,
    required this.qty,
    required this.busy,
    required this.onQty,
    required this.onAdd,
    required this.onOrderNow,
  });
  final ItemWithShop x;
  final int qty;
  final bool busy;
  final ValueChanged<int> onQty;
  final ValueChanged<ItemWithShop> onAdd;
  final ValueChanged<ItemWithShop> onOrderNow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = x.item;
    final shop = x.shop;
    final store = ref.watch(storeStatusProvider).value;
    final loc = ref.watch(deliveryLocationProvider);
    final near = ref.watch(nearbyShopsProvider).value;
    final outOfRange = loc != null && near != null && !near.containsKey(shop.id);
    final fee = near?[shop.id]?.fee;
    final open = shopOpen(shop, store) || (store?.ordering == Ordering.noRider && shop.openNow);
    final canAdd = shop.openNow && !(store?.ordering.closed ?? false) && !outOfRange;
    final max = ref.read(cartProvider.notifier).maxQuantity;
    final desc = m.description?.trim() ?? '';
    final old = m.dealPrice;
    final status = shopStatusLabel(shop, store);

    final shopCard = AppCard(
      padding: const EdgeInsets.all(Space.m),
      child: Row(
        children: [
          ShopImage(
            id: shop.id,
            name: shop.name,
            imageUrl: shop.imageUrl,
            typeIcon: shop.storeTypeIcon,
            height: Sizes.touch,
            radius: Radii.smallImage,
            small: true,
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(shop.name, style: AppText.label, maxLines: 2, overflow: TextOverflow.ellipsis),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: status,
                        style: TextStyle(
                          color: open ? AppColors.deliveredFg : AppColors.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (fee != null && !outOfRange) TextSpan(text: ' · ${S.itemShopFee(formatPrice(fee))}'),
                    ],
                  ),
                  style: AppText.caption,
                ),
              ],
            ),
          ),
          AppButton.text(label: S.seeFullMenu, onPressed: () => context.go('/r/${shop.id}')),
        ],
      ),
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: Sizes.itemSheetImage,
            child: (m.imageUrl ?? '').isNotEmpty
                ? FoodImage.fill(url: m.imageUrl, semanticLabel: m.name, radius: 0)
                : ShopImage(
                    id: m.id,
                    name: m.name,
                    imageUrl: null,
                    typeIcon: shop.storeTypeIcon,
                    height: Sizes.itemSheetImage,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(header: true, container: true, child: Text(m.name, style: AppText.title)),
                const SizedBox(height: Space.xs),
                Wrap(
                  spacing: Space.s,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PriceText(m.price, unit: m.unitLabel),
                    if (old != null) OldPrice(old),
                  ],
                ),
                if (desc.isNotEmpty) ...[
                  const SizedBox(height: Space.s),
                  Text(desc, style: AppText.body.copyWith(color: AppColors.textMuted)),
                ],
                const SizedBox(height: Space.l),
                shopCard,
                if (outOfRange) ...[
                  const SizedBox(height: Space.m),
                  InfoBanner.warning(
                    text: S.shopNoDeliver,
                    icon: AppIcons.locationOn,
                    action: AppButton.text(label: S.changeLocation, onPressed: () => openLocationPicker(context, ref)),
                  ),
                ] else if (!canAdd) ...[
                  const SizedBox(height: Space.m),
                  const InfoBanner(text: S.closedBrowseOnly, icon: AppIcons.schedule),
                ],
                const SizedBox(height: Space.l),
                Row(
                  children: [
                    const Expanded(child: Text(S.quantityLabel, style: AppText.label)),
                    QtyStepper(
                      quantity: qty,
                      itemName: m.name,
                      enabled: canAdd,
                      max: max,
                      onChanged: onQty,
                      onLimit: () => showQuantityLimit(context, ref),
                    ),
                  ],
                ),
                const SizedBox(height: Space.l),
                Row(
                  children: [
                    Expanded(
                      child: AppButton.outlined(
                        label: S.add,
                        icon: AppIcons.cart,
                        large: true,
                        expand: true,
                        onPressed: canAdd && !busy ? () => onAdd(x) : null,
                      ),
                    ),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: AppButton(
                        label: S.orderNow,
                        large: true,
                        expand: true,
                        loading: busy,
                        onPressed: canAdd ? () => onOrderNow(x) : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
