import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/strings.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/feedback.dart';

/// "Second shop adds Rs 60 to delivery" is said once per device.
const _secondShopToldKey = 'ff_second_shop_told';

/// Checks a new shop against the cart (v2.0 section 5). True when it is fine to add.
/// - The shop is already in the cart, or there is room: fine.
/// - One shop too many: asks to remove the shop added first.
/// - With a location, shops too far from each other for one order: says so.
Future<bool> okToAddFrom(BuildContext context, WidgetRef ref, String shopId) async {
  final notifier = ref.read(cartProvider.notifier);
  if (!notifier.isNewShop(shopId)) return true;
  final rates = (ref.read(storeStatusProvider).value ?? StoreStatus.fallback).rates;
  var shops = ref.read(cartProvider).shops;
  if (shops.isNotEmpty && shops.length >= rates.maxShops) {
    final first = shops.first;
    final remove = await AppDialog.confirm(
      context,
      title: S.tooManyShopsTitle,
      body: S.maxShopsAdd(rates.maxShops, first.name),
      confirmLabel: S.remove,
      cancelLabel: S.keep,
    );
    if (!remove || !context.mounted) return false;
    final gone = notifier.removeShop(first.id);
    AppSnackbar.show(
      context,
      S.itemsRemoved(first.name),
      actionLabel: S.undo,
      onAction: () => notifier.restoreAll(gone),
    );
    shops = ref.read(cartProvider).shops;
  }
  if (shops.isEmpty) return true;
  // Too far apart can only be checked against a location; without one, Your order says it.
  final loc = ref.read(deliveryLocationProvider);
  if (loc != null) {
    try {
      final q = await ref.read(locationRepoProvider).shopQuote([...shops.map((s) => s.id), shopId], loc.lat, loc.lng);
      if (!context.mounted) return false;
      if (q.reason == 'SHOPS_TOO_FAR') {
        AppSnackbar.show(context, S.shopsTooFar);
        return false;
      }
    } catch (_) {
      // No signal: add it; the order page checks again before ordering.
    }
  }
  if (!context.mounted) return false;
  if (!(prefs.getBool(_secondShopToldKey) ?? false) && rates.extraShopFee > 0) {
    prefs.setBool(_secondShopToldKey, true);
    AppSnackbar.show(context, S.secondShopAdds(formatPrice(rates.extraShopFee)));
  }
  return true;
}

/// Adds [quantity] of [item] to the cart after the shop checks above.
/// False when the item wasn't added.
Future<bool> addToCart(
  BuildContext context,
  WidgetRef ref,
  MenuItem item, {
  required String restaurantId,
  required String restaurantName,
  int quantity = 1,
}) async {
  if (!await okToAddFrom(context, ref, restaurantId)) return false;
  final n = ref.read(cartProvider.notifier)..add(item, shopId: restaurantId, shopName: restaurantName);
  if (quantity > 1) n.setQuantity(item.id, ref.read(cartProvider).quantityOf(item.id) + quantity - 1);
  return true;
}

/// Puts the available items of a past order back in the cart, from every shop of it,
/// then opens Your order. Says how many came back and which are gone.
Future<void> orderAgain(BuildContext context, WidgetRef ref, Order o) async {
  final ids = [for (final i in o.items) ?i.menuItemId];
  final fresh = await ref.read(catalogRepoProvider).itemsById(ids);
  if (!context.mounted) return;
  final shops = ref.read(restaurantsProvider).value ?? const <RestaurantSummary>[];
  final byId = {for (final m in fresh) m.id: m};
  // Items of a cancelled shop were never delivered; they come back like the rest.
  final ok = <(MenuItem, int, String, String)>[];
  var gone = 0;
  for (final i in o.items) {
    final m = byId[i.menuItemId];
    final shopId = o.storeOf(i)?.restaurantId ?? o.restaurantId;
    final shop = shops.where((s) => s.id == shopId).firstOrNull;
    if (m == null || !m.isAvailable || shop == null) {
      gone++;
      continue;
    }
    ok.add((m, i.quantity, shop.id, shop.name));
  }
  if (ok.isEmpty) {
    AppSnackbar.show(context, S.orderAgainNone);
    return;
  }
  final n = ref.read(cartProvider.notifier);
  // The past order replaces the cart: one order, as it was.
  n.clear();
  for (final (item, qty, shopId, shopName) in ok) {
    n.add(item, shopId: shopId, shopName: shopName);
    n.setQuantity(item.id, ref.read(cartProvider).quantityOf(item.id) - 1 + qty);
  }
  if (!context.mounted) return;
  AppSnackbar.show(context, gone == 0 ? S.orderAgainDone(ok.length) : S.orderAgainSome(ok.length, gone));
  context.go('/order');
}
