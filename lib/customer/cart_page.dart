import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../widgets/feedback.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import 'cart_view.dart';
import 'crumbs.dart';

/// Reloads prices and availability for the saved cart.
/// Checks the cart's items against the menu. [withCatalog] also reloads
/// settings and shops; a live update has already done that.
/// Returns true when the cart's shop is gone (none of its items exist any
/// more): the cart is then emptied.
Future<bool> refreshCart(WidgetRef ref, {bool withCatalog = true}) async {
  final cart = ref.read(cartProvider);
  if (cart.isEmpty) return false;
  if (withCatalog) {
    ref.invalidate(storeStatusProvider);
    ref.invalidate(restaurantsProvider);
    ref.invalidate(deliveryBandsProvider);
  }
  final fresh = await ref.read(catalogRepoProvider).itemsById(cart.lines.map((l) => l.menuItemId).toList());
  if (fresh.isEmpty) {
    ref.read(cartProvider.notifier).clear();
    return true;
  }
  ref.read(cartProvider.notifier).applyFresh(fresh);
  return false;
}

class CartPage extends ConsumerStatefulWidget {
  const CartPage({super.key});

  @override
  ConsumerState<CartPage> createState() => _CartPageState();
}

class _CartPageState extends ConsumerState<CartPage> {
  late Future<void> _refresh = refreshCart(ref).then((gone) {
    if (gone && mounted) AppSnackbar.show(context, S.shopGone);
  });

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    if (cart.isEmpty) {
      return PageScaffold(
        breadcrumbs: Crumbs.cart(),
        title: S.cartTitle,
        children: [
          EmptyState(
            icon: AppIcons.cart,
            message: S.cartEmpty,
            actionLabel: S.cartEmptyAction,
            actionIcon: AppIcons.store,
            onAction: () => context.go('/'),
          ),
        ],
      );
    }
    return FutureBuilder(
      future: _refresh,
      builder: (context, snap) => PageScaffold(
        breadcrumbs: Crumbs.cart(shopId: cart.restaurantId, shopName: cart.restaurantName),
        title: S.cartTitle,
        maxWidth: Sizes.readingMaxWidth + Space.xxxl,
        onRefresh: () => _refresh = refreshCart(ref),
        children: [
          if (snap.hasError) ...[
            InfoBanner.error(
              text: S.loadError,
              icon: AppIcons.wifiOff,
              action: AppButton.tonal(label: S.tryAgain, onPressed: () => setState(() => _refresh = refreshCart(ref))),
            ),
            const SizedBox(height: Space.l),
          ],
          const AppCard(child: CartContents()),
        ],
      ),
    );
  }
}
