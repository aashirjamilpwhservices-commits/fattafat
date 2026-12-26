import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/feedback.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/logo.dart';
import '../core/formatters.dart';
import 'call_us.dart';
import 'cart_view.dart' show CartBar, refreshCart;
import 'order_alerts.dart';
import '../data/live.dart';
import 'site_footer.dart';

/// App bar with wordmark, Call and WhatsApp; bottom navigation on phones,
/// top bar links on wider screens.
class CustomerShell extends ConsumerWidget {
  const CustomerShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  int get _index {
    if (location == '/order') return 1;
    if (location == '/orders' || location.startsWith('/order/')) return 2;
    // Home and the shop pages under it; Privacy and unknown pages select none.
    if (location == '/' || location.startsWith('/r/')) return 0;
    return -1;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(contactNumberProvider);
    final count = ref.watch(cartProvider.select((c) => c.count));
    final active = (ref.watch(myOrdersProvider).value ?? const <Order>[]).where((o) => !o.status.isFinished).length;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
    final idx = _index;
    // After the frame, so it wins over the app's own title.
    final tab = customerTabTitle(location);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => SystemChrome.setApplicationSwitcherDescription(
        ApplicationSwitcherDescription(label: tab, primaryColor: AppColors.primary.toARGB32()),
      ),
    );
    // When a rider is back and something is in the cart, say it once (v1.5 section 3).
    ref.listen(orderingProvider, (before, now) {
      if (before == Ordering.noRider && now == Ordering.open && !ref.read(cartProvider).isEmpty) {
        AppSnackbar.show(context, S.riderBack);
      }
    });

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(Sizes.touch + Space.l + Sizes.border),
        child: Material(
          color: AppColors.surface,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, c) {
                    final insets = pageInsets(c.maxWidth, Sizes.customerMaxWidth, top: 0, bottom: 0);
                    return SizedBox(
                      height: Sizes.touch + Space.l,
                      child: Padding(
                        padding: EdgeInsets.only(left: insets.left, right: insets.right - Space.s),
                        child: Row(
                          children: [
                            Semantics(
                              link: true,
                              label: S.navHome,
                              child: InkWell(
                                borderRadius: Radii.inputAll,
                                onTap: () => context.go('/'),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: Space.s),
                                  child: Wordmark(),
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (wide) ...[
                              _TopLink(
                                label: S.navHome,
                                icon: AppIcons.home,
                                selected: idx == 0,
                                onTap: () => context.go('/'),
                              ),
                              _TopLink(
                                label: S.navOrders,
                                icon: AppIcons.orders,
                                selected: idx == 2,
                                badge: active,
                                onTap: () => context.go('/orders'),
                              ),
                              _TopLink(
                                label: S.navCart,
                                icon: AppIcons.cart,
                                selected: idx == 1,
                                badge: count,
                                onTap: () => context.go('/order'),
                              ),
                              // Computers show the number; phones have the floating Call button (v2.0).
                              if (phone.isNotEmpty)
                                _TopLink(
                                  label: displayPhone(phone),
                                  icon: AppIcons.call,
                                  selected: false,
                                  accent: true,
                                  semanticLabel: '${S.callUs} ${displayPhone(phone)}',
                                  onTap: () => callUs(context),
                                ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const Divider(),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final insets = pageInsets(c.maxWidth, Sizes.customerMaxWidth, top: 0, bottom: 0);
              // On Home, the floating order bar shows status changes instead.
              return CustomerLiveBars(
                padding: EdgeInsets.fromLTRB(insets.left, Space.s, insets.right, 0),
                showAlert: location != '/',
              );
            },
          ),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: FooterScope(
                    footer: location == '/order' ? null : const SiteFooter(),
                    child: CallButtonScope(
                      // Not on Your order or Rider bulao: they have "Need help? Call us" under their button.
                      button: wide || phone.isEmpty || location == '/order' || location.startsWith('/rider')
                          ? null
                          : const CallFab(),
                      child: _CartWatcher(child: child),
                    ),
                  ),
                ),
                const CustomerOfflineNotice(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // "2 items, Rs 1,350, View order" on every page but Your order (v2.0).
                if (count > 0 && idx != 1 && location != '/rider')
                  LayoutBuilder(
                    builder: (context, c) {
                      final insets = pageInsets(c.maxWidth, Sizes.readingMaxWidth, top: 0, bottom: 0);
                      return Padding(
                        padding: EdgeInsets.fromLTRB(insets.left, Space.s, insets.right, Space.s),
                        child: const CartBar(),
                      );
                    },
                  ),
                NavigationBar(
                  // Home and My orders, as in the picture; Your order opens from the bar above.
                  selectedIndex: idx == 2 ? 1 : 0,
                  indicatorColor: idx == 0 || idx == 2 ? null : AppColors.surface,
                  height: Sizes.touch + Space.xl,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  onDestinationSelected: (i) => context.go(i == 0 ? '/' : '/orders'),
                  destinations: [
                    const NavigationDestination(icon: Icon(AppIcons.home), label: S.navHome),
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: active > 0,
                        label: Text('$active'),
                        backgroundColor: AppColors.primary,
                        textColor: AppColors.onPrimary,
                        child: const Icon(AppIcons.orders),
                      ),
                      label: S.navOrders,
                      tooltip: S.ordersWithCount(active),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _TopLink extends StatelessWidget {
  const _TopLink({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.badge = 0,
    this.accent = false,
    this.semanticLabel,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final int badge;

  /// The phone number: red text, as in the picture.
  final bool accent;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: Space.xs),
    child: Semantics(
      selected: selected,
      label: semanticLabel != null
          ? semanticLabel!
          : label == S.navCart
          ? S.cartWithCount(badge)
          : label == S.navOrders
          ? S.ordersWithCount(badge)
          : null,
      child: TextButton.icon(
        onPressed: onTap,
        // 36 px pills, 14 px side padding, 20 px symbols. Only the current page has a fill.
        style: TextButton.styleFrom(
          backgroundColor: selected ? AppColors.primaryContainer : null,
          foregroundColor: selected
              ? AppColors.onPrimaryContainer
              : accent
              ? AppColors.primary
              : AppColors.text,
          minimumSize: const Size(Sizes.navPill, Sizes.navPill),
          maximumSize: const Size(double.infinity, Sizes.navPill),
          padding: const EdgeInsets.symmetric(horizontal: Sizes.navPillPad),
          textStyle: AppText.label,
          tapTargetSize: isTouchPlatform(context) ? MaterialTapTargetSize.padded : MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Badge(
          isLabelVisible: badge > 0,
          label: Text('$badge'),
          backgroundColor: AppColors.primary,
          textColor: AppColors.onPrimary,
          child: Icon(icon, size: Sizes.iconInButton, fill: selected ? 1 : 0),
        ),
        label: Text(label),
      ),
    ),
  );
}

/// Keeps the cart's prices and availability current on every page: when the
/// admin changes a price or marks an item sold out, the cart updates at once.
/// A cart whose shop was deleted is emptied, also one saved before a visit.
class _CartWatcher extends ConsumerStatefulWidget {
  const _CartWatcher({required this.child});
  final Widget child;

  @override
  ConsumerState<_CartWatcher> createState() => _CartWatcherState();
}

class _CartWatcherState extends ConsumerState<_CartWatcher> {
  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (ref.read(cartProvider).isEmpty) return;
    final gone = await refreshCart(ref, withCatalog: false).catchError((_) => false);
    if (gone && mounted) AppSnackbar.show(context, S.shopGone);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveCatalogProvider, (_, _) => _check());
    return widget.child;
  }
}

/// The browser tab title of a customer page (v2.0).
String customerTabTitle(String path) {
  if (path == '/' || path.startsWith('/item/')) return S.appName;
  if (path.startsWith('/items')) return S.tabTitle(S.allItemsTitle);
  if (path.startsWith('/r/')) return S.tabTitle(S.tabShop);
  if (path == '/order') return S.tabTitle(S.navCart);
  if (path.startsWith('/rider')) return S.tabTitle(S.riderTitle);
  if (path == '/orders') return S.tabTitle(S.navOrders);
  if (path.endsWith('/confirmed')) return S.tabTitle(S.orderPlaced);
  if (path.startsWith('/track/') || path.startsWith('/order/')) return S.tabTitle(S.tabTracking);
  if (path == '/privacy') return S.tabTitle(S.privacyTitle);
  return S.appName;
}
