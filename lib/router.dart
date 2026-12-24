import 'core/admin_path.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'admin/admin.dart' deferred as admin;
import 'core/supa.dart';
import 'customer/cart_page.dart';
import 'customer/checkout_page.dart' deferred as checkout;
import 'customer/confirmed_page.dart' deferred as confirmed;
import 'customer/customer_shell.dart';
import 'customer/home_page.dart';
import 'customer/menu_page.dart';
import 'customer/my_orders_page.dart';
import 'customer/tracking_page.dart' deferred as tracking;
import 'widgets/deferred.dart';
import 'customer/privacy_page.dart' deferred as privacy;

/// Rebuilds routes when the sign-in state changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh() {
    if (Env.isConfigured) {
      _sub = supa.auth.onAuthStateChange.listen((_) => notifyListeners());
    }
  }
  StreamSubscription<Object?>? _sub;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

Widget _admin(Widget Function() build) => DeferredWidget(load: admin.loadLibrary, builder: build);

/// Customer pages that aren't needed to open the site load when first opened.
Widget _later(Future<void> Function() load, Widget Function() build) => DeferredWidget(load: load, builder: build);

NoTransitionPage<void> _page(GoRouterState s, Widget child) => NoTransitionPage(key: s.pageKey, child: child);

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh();
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    errorPageBuilder: (c, s) => _page(s, CustomerShell(location: s.uri.path, child: const NotFoundPage())),
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      // Convenience only. Database rules are the real protection.
      if (isAdminPath(path) && path != '$adminRoot/login') {
        if (!Env.isConfigured || !isAdminSession) {
          return Uri(path: '$adminRoot/login', queryParameters: {'from': state.uri.toString()}).toString();
        }
      }
      if (path == '$adminRoot/login' && Env.isConfigured && isAdminSession) {
        return state.uri.queryParameters['from'] ?? adminRoot;
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) => CustomerShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (c, s) =>
                _page(s, HomePage(section: s.uri.queryParameters['s'], type: s.uri.queryParameters['type'])),
          ),
          GoRoute(
            path: '/privacy',
            pageBuilder: (c, s) => _page(s, _later(privacy.loadLibrary, () => privacy.PrivacyPage())),
          ),
          // v1.2: no customer accounts. Old links to My account open My orders.
          GoRoute(path: '/account', redirect: (c, s) => '/orders'),
          GoRoute(
            path: '/r/:restaurantId',
            pageBuilder: (c, s) => _page(
              s,
              MenuPage(restaurantId: s.pathParameters['restaurantId']!, category: s.uri.queryParameters['c']),
            ),
          ),
          GoRoute(path: '/cart', pageBuilder: (c, s) => _page(s, const CartPage())),
          GoRoute(
            path: '/checkout',
            pageBuilder: (c, s) => _page(s, _later(checkout.loadLibrary, () => checkout.CheckoutPage())),
          ),
          GoRoute(
            path: '/order/:orderId/confirmed',
            pageBuilder: (c, s) => _page(
              s,
              _later(confirmed.loadLibrary, () => confirmed.ConfirmedPage(orderId: s.pathParameters['orderId']!)),
            ),
          ),
          GoRoute(
            path: '/order/:orderId',
            pageBuilder: (c, s) => _page(
              s,
              _later(tracking.loadLibrary, () => tracking.OwnOrderPage(orderId: s.pathParameters['orderId']!)),
            ),
          ),
          GoRoute(path: '/orders', pageBuilder: (c, s) => _page(s, const MyOrdersPage())),
          GoRoute(
            path: '/track/:token',
            pageBuilder: (c, s) => _page(
              s,
              _later(tracking.loadLibrary, () => tracking.PublicTrackingPage(token: s.pathParameters['token']!)),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '$adminRoot/login',
        pageBuilder: (c, s) => _page(s, _admin(() => admin.AdminLoginPage(from: s.uri.queryParameters['from']))),
      ),
      ShellRoute(
        builder: (context, state, child) => _admin(() => admin.AdminShell(location: state.uri.path, child: child)),
        routes: [
          GoRoute(path: adminRoot, pageBuilder: (c, s) => _page(s, _admin(() => admin.dashboardPage()))),
          GoRoute(
            path: '$adminRoot/orders',
            pageBuilder: (c, s) => _page(
              s,
              _admin(() => admin.ordersPage(null, missingCosts: s.uri.queryParameters['costs'] == 'missing')),
            ),
          ),
          GoRoute(
            path: '$adminRoot/orders/:id',
            pageBuilder: (c, s) => _page(
              s,
              _admin(
                () =>
                    admin.ordersPage(s.pathParameters['id'], missingCosts: s.uri.queryParameters['costs'] == 'missing'),
              ),
            ),
          ),
          // v1.2: one Shops section. Old addresses still work.
          GoRoute(path: '$adminRoot/restaurants', redirect: (c, s) => '$adminRoot/shops'),
          GoRoute(path: '$adminRoot/shop-types', redirect: (c, s) => '$adminRoot/shops'),
          GoRoute(
            path: '$adminRoot/menu',
            redirect: (c, s) => Uri(
              path: '$adminRoot/items',
              queryParameters: s.uri.queryParameters.isEmpty ? null : s.uri.queryParameters,
            ).toString(),
          ),
          GoRoute(
            path: '$adminRoot/items',
            pageBuilder: (c, s) => _page(s, _admin(() => admin.menuPage(s.uri.queryParameters['r']))),
          ),
          GoRoute(path: '$adminRoot/shops', pageBuilder: (c, s) => _page(s, _admin(() => admin.shopsPage()))),
          GoRoute(
            path: '$adminRoot/shops/:type',
            pageBuilder: (c, s) => _page(s, _admin(() => admin.shopTypePage(s.pathParameters['type']!))),
          ),
          GoRoute(
            path: '$adminRoot/shops/:type/new',
            pageBuilder: (c, s) => _page(s, _admin(() => admin.shopDetailPage(s.pathParameters['type']!, null))),
          ),
          GoRoute(
            path: '$adminRoot/shops/:type/:shop',
            pageBuilder: (c, s) => _page(
              s,
              _admin(
                () => admin.shopDetailPage(
                  s.pathParameters['type']!,
                  s.pathParameters['shop'],
                  tab: s.uri.queryParameters['tab'],
                  saved: s.uri.queryParameters['saved'] == '1',
                  add: s.uri.queryParameters['add'] == '1',
                ),
              ),
            ),
          ),
          GoRoute(path: '$adminRoot/areas', redirect: (c, s) => '$adminRoot/delivery'),
          GoRoute(path: '$adminRoot/delivery', pageBuilder: (c, s) => _page(s, _admin(() => admin.deliveryPage()))),
          GoRoute(path: '$adminRoot/settings', pageBuilder: (c, s) => _page(s, _admin(() => admin.settingsPage()))),
          GoRoute(path: '$adminRoot/reviews', pageBuilder: (c, s) => _page(s, _admin(() => admin.reviewsPage()))),
          GoRoute(path: '$adminRoot/customers', pageBuilder: (c, s) => _page(s, _admin(() => admin.customersPage()))),
          GoRoute(path: '$adminRoot/reports', pageBuilder: (c, s) => _page(s, _admin(() => admin.reportsPage()))),
        ],
      ),
    ],
  );
});
