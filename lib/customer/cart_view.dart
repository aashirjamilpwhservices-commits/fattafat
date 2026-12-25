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
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import '../widgets/store_banner.dart';
import 'location_text.dart';
import 'quantity.dart';

/// Reloads prices and availability for the saved cart. [withCatalog] also reloads settings
/// and shops; a live update has already done that. Returns true when none of the cart's items
/// exist any more: the cart is then emptied.
Future<bool> refreshCart(WidgetRef ref, {bool withCatalog = true}) async {
  final cart = ref.read(cartProvider);
  if (cart.isEmpty) return false;
  if (withCatalog) {
    ref.invalidate(storeStatusProvider);
    ref.invalidate(restaurantsProvider);
  }
  final fresh = await ref.read(catalogRepoProvider).itemsById(cart.lines.map((l) => l.menuItemId).toList());
  if (fresh.isEmpty) {
    ref.read(cartProvider.notifier).clear();
    return true;
  }
  ref.read(cartProvider.notifier).applyFresh(fresh);
  return false;
}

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

/// Removes every item of one shop and offers Undo.
void removeShopWithUndo(BuildContext context, WidgetRef ref, String shopId) {
  final n = ref.read(cartProvider.notifier);
  final gone = n.removeShop(shopId);
  if (gone.isEmpty) return;
  AppSnackbar.show(
    context,
    S.itemsRemoved(gone.first.shopName),
    actionLabel: S.undo,
    onAction: () => n.restoreAll(gone),
  );
}

/// The shop in the cart that a quote refusal is about, by name.
String shopNameIn(Cart cart, String? id) =>
    cart.shops.where((s) => s.id == id).firstOrNull?.name ?? cart.shops.lastOrNull?.name ?? '';

/// What a refused quote means for this cart, in one sentence.
String quoteRefusal(ShopQuote q, Cart cart, StoreStatus s) => switch (q.reason) {
  'SHOP_OUT_OF_RANGE' => S.shopDoesntDeliver(shopNameIn(cart, q.shopId)),
  'SHOPS_TOO_FAR' => S.shopsTooFar,
  'TOO_MANY_SHOPS' => S.maxShopsCart(q.maxShops ?? s.rates.maxShops),
  'RESTAURANT_CLOSED' => S.errRestaurantClosed,
  'RIDER_UNAVAILABLE' => S.feeWhenRider,
  'EMPTY_CART' => S.cartEmpty,
  _ => quoteMessage(DeliveryQuote(ok: false, reason: q.reason), s),
};

/// One cart line with its stepper.
class CartLineTile extends ConsumerWidget {
  const CartLineTile({super.key, required this.line, this.compact = false});
  final CartLine line;

  /// Your order: a smaller photo, price and unit on one line, the stepper on the right.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Items without a photo show the symbol of the shop's type.
    final typeIcon = ref.watch(restaurantsProvider).value?.where((r) => r.id == line.shopId).firstOrNull?.storeTypeIcon;
    final muted = line.unavailable;
    final price = Wrap(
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
    );
    final action = muted
        ? AppButton.outlined(
            label: S.delete,
            icon: AppIcons.delete,
            onPressed: () => removeWithUndo(context, ref, line.menuItemId),
          )
        : CartStepper(id: line.menuItemId, name: line.name, quantity: line.quantity);
    return Row(
      crossAxisAlignment: compact ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        FoodImage.square(
          url: line.imageUrl,
          typeIcon: typeIcon,
          semanticLabel: line.name,
          size: compact ? Sizes.touch : Sizes.touch + Space.l,
          greyed: muted,
        ),
        const SizedBox(width: Space.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                style: AppText.itemTitle.copyWith(color: muted ? AppColors.textMuted : AppColors.text),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              price,
              if (muted) ...[const SizedBox(height: Space.xs), const Text(S.nowUnavailable, style: AppText.bodySmall)],
              if (!compact) ...[const SizedBox(height: Space.s), action],
            ],
          ),
        ),
        const SizedBox(width: Space.m),
        if (compact) action else PriceText(line.lineTotal),
      ],
    );
  }
}

/// The items of one shop under its name, with what stops that shop from being ordered.
class ShopGroup extends ConsumerWidget {
  const ShopGroup({
    super.key,
    required this.shopId,
    required this.shopName,
    this.problem,
    this.onChangeLocation,
    this.compact = false,
  });
  final String shopId;
  final String shopName;

  /// Why this shop's items can't be ordered now; shown with Remove its items.
  final String? problem;

  /// For a shop that doesn't deliver to the location: Change location next to Remove its items.
  final VoidCallback? onChangeLocation;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(cartProvider.select((c) => c.linesOf(shopId)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(shopName, style: AppText.label.copyWith(color: AppColors.textMuted)),
        ),
        const SizedBox(height: Space.s),
        for (final (i, l) in lines.indexed) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Space.m),
              child: Divider(),
            ),
          CartLineTile(line: l, compact: compact),
        ],
        if (problem != null) ...[
          const SizedBox(height: Space.m),
          InfoBanner.warning(
            text: problem!,
            icon: AppIcons.warning,
            action: Wrap(
              spacing: Space.s,
              children: [
                if (onChangeLocation != null) AppButton.text(label: S.changeLocation, onPressed: onChangeLocation),
                AppButton.text(label: S.removeItsItems, onPressed: () => removeShopWithUndo(context, ref, shopId)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Items, delivery with its distance, each extra shop and the total, all from `shop_quote`.
/// While the fee is being worked out its line shimmers.
class CartBill extends StatelessWidget {
  const CartBill({
    super.key,
    required this.subtotal,
    required this.quote,
    required this.loading,
    this.feeText,
    this.showCash = false,
  });
  final num subtotal;
  final ShopQuote? quote;
  final bool loading;

  /// Said instead of the fee when it isn't known (no location, a refusal).
  final String? feeText;
  final bool showCash;

  @override
  Widget build(BuildContext context) {
    final q = quote != null && quote!.ok ? quote : null;
    final muted = AppText.body.copyWith(color: AppColors.textMuted);
    Widget row(String label, Widget value) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: muted)),
        const SizedBox(width: Space.l),
        Flexible(
          child: Align(alignment: AlignmentDirectional.centerEnd, child: value),
        ),
      ],
    );
    Widget money(num v) => Text(formatPrice(v), style: AppText.tabular(AppText.body));
    return Spaced(
      gap: Space.s,
      children: [
        row(S.itemsLabel, money(subtotal)),
        if (loading && q == null)
          row(S.delivery, const Skeleton(width: Sizes.touch + Space.l))
        else if (q != null) ...[
          row(q.tripKm == null ? S.delivery : S.deliveryKm(formatKm(q.tripKm!)), money(q.tripFee ?? 0)),
          if (q.extraShops > 0) row(S.extraShops(q.extraShops), money(q.extraShopsFee)),
        ] else
          row(
            S.delivery,
            Text(feeText ?? S.setLocationForFee, style: AppText.tabular(AppText.body), textAlign: TextAlign.end),
          ),
        const Divider(),
        Semantics(
          liveRegion: true,
          child: q == null && loading
              ? row(S.total, const Skeleton(width: Sizes.touch + Space.xl))
              : KeyValueRow(label: S.total, value: formatPrice(subtotal + (q?.fee ?? 0)), strong: true),
        ),
        if (showCash) const IconText(icon: AppIcons.cash, text: S.payCashAtDoor),
      ],
    );
  }
}

/// The cart panel beside the menu on computers: the items by shop, the bill and View order.
class CartContents extends ConsumerWidget {
  const CartContents({super.key, this.header});

  /// Shown above the lines (the panel's title).
  final List<Widget>? header;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final status = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
    final quoteAsync = ref.watch(cartQuoteProvider);
    final q = quoteAsync.value;
    final groups = <Widget>[
      for (final (i, s) in cart.shops.indexed) ...[
        if (i > 0) const SizedBox(height: Space.xl),
        ShopGroup(shopId: s.id, shopName: s.name),
      ],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...?header,
        if (cart.hasChanges) ...[
          const InfoBanner.warning(text: S.cartChanged, icon: AppIcons.warning),
          const SizedBox(height: Space.l),
        ],
        Flexible(child: _ScrollingLines(children: groups)),
        const SizedBox(height: Space.l),
        CartBill(
          subtotal: cart.subtotal,
          quote: q,
          loading: quoteAsync.isLoading,
          feeText: q == null ? null : quoteRefusal(q, cart, status),
        ),
        const SizedBox(height: Space.l),
        if (status.ordering.closed) ...[OrderingBanner(status: status, cart: true), const SizedBox(height: Space.l)],
        AppButton(
          label: S.viewCart,
          icon: AppIcons.forward,
          large: true,
          expand: true,
          onPressed: () => context.go('/order'),
        ),
      ],
    );
  }
}

/// The item list in the cart panel, with its own scroll bar.
class _ScrollingLines extends StatefulWidget {
  const _ScrollingLines({required this.children});
  final List<Widget> children;

  @override
  State<_ScrollingLines> createState() => _ScrollingLinesState();
}

class _ScrollingLinesState extends State<_ScrollingLines> {
  final _c = ScrollController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: _c,
    child: SingleChildScrollView(
      controller: _c,
      padding: const EdgeInsets.only(right: Space.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
    ),
  );
}

/// "2 items, Rs 1,350" with View order, floating at the bottom of the customer pages
/// on phones (v2.0 section 3). Your order itself doesn't show it.
class CartBar extends ConsumerWidget {
  const CartBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(cartProvider.select((c) => c.count));
    final subtotal = ref.watch(cartProvider.select((c) => c.subtotal));
    return Semantics(
      container: true,
      label: S.itemsAndTotal(count, formatPrice(subtotal)),
      child: Material(
        color: AppColors.text,
        elevation: 6,
        shadowColor: AppColors.shadow,
        borderRadius: Radii.cardAll,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
          child: Row(
            children: [
              Expanded(
                child: ExcludeSemantics(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        count == 1 ? S.oneItem : S.nItems(count),
                        style: AppText.bodySmall.copyWith(color: AppColors.footerLink),
                      ),
                      Text(
                        formatPrice(subtotal),
                        style: AppText.tabular(AppText.label).copyWith(color: AppColors.onFooter),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: Space.m),
              AppButton(label: S.viewCart, onPressed: () => context.go('/order')),
            ],
          ),
        ),
      ),
    );
  }
}
