import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/strings.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/feedback.dart';

/// Asks before replacing a cart from another shop. True when it is fine to add.
Future<bool> okToAddFrom(BuildContext context, WidgetRef ref, String restaurantId) async {
  if (!ref.read(cartProvider.notifier).conflictsWith(restaurantId)) return true;
  final other = ref.read(cartProvider).restaurantName ?? '';
  return AppDialog.confirm(
    context,
    title: S.startNewCartTitle,
    body: S.startNewCartBody(other),
    confirmLabel: S.startNewCart,
    cancelLabel: S.keepCart,
  );
}

/// Adds [quantity] of [item] to the cart, after asking if the cart holds another shop.
/// False when the customer kept the cart as it was.
Future<bool> addToCart(
  BuildContext context,
  WidgetRef ref,
  MenuItem item, {
  required String restaurantId,
  required String restaurantName,
  int quantity = 1,
}) async {
  if (!await okToAddFrom(context, ref, restaurantId)) return false;
  final n = ref.read(cartProvider.notifier)..add(item, restaurantId: restaurantId, restaurantName: restaurantName);
  if (quantity > 1) n.setQuantity(item.id, ref.read(cartProvider).quantityOf(item.id) + quantity - 1);
  return true;
}

/// Puts the available items of a past order back in the cart, then opens it.
Future<void> orderAgain(BuildContext context, WidgetRef ref, Order o) async {
  final shopId = o.restaurantId;
  if (shopId == null) {
    AppSnackbar.show(context, S.shopGone);
    return;
  }
  final ids = [for (final i in o.items) ?i.menuItemId];
  final fresh = await ref.read(catalogRepoProvider).itemsById(ids);
  if (!context.mounted) return;
  final byId = {for (final m in fresh) m.id: m};
  final ok = [
    for (final i in o.items)
      if (byId[i.menuItemId] case final m? when m.isAvailable) (item: m, qty: i.quantity),
  ];
  if (ok.isEmpty) {
    AppSnackbar.show(context, S.orderAgainNone);
    return;
  }
  if (!await okToAddFrom(context, ref, shopId)) return;
  final n = ref.read(cartProvider.notifier);
  if (ref.read(cartProvider).restaurantId != shopId) n.clear();
  for (final (:item, :qty) in ok) {
    n.add(item, restaurantId: shopId, restaurantName: o.restaurantName);
    n.setQuantity(item.id, ref.read(cartProvider).quantityOf(item.id) - 1 + qty);
  }
  if (!context.mounted) return;
  AppSnackbar.show(context, S.orderAgainDone(ok.length));
  context.go('/cart');
}
