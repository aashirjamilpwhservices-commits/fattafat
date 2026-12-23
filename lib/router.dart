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
      if (path.startsWith('/admin') && path != '/admin/login') {
        if (!Env.isConfigured || !isAdminSession) {
          return Uri(path: '/admin/login', queryParameters: {'from': state.uri.toString()}).toString();
        }
      }
      if (path == '/admin/login' && Env.isConfigured && isAdminSession) {
        return state.uri.queryParameters['from'] ?? '/admin';
      }
      return null;
    },
    routes: [
      ShellRoute(
        builder: (context, state, child) => CustomerShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (c, s) => _page(s, HomePage(section: s.uri.queryParameters['s'])),
          ),
          GoRoute(
            path: '/privacy',
            pageBuilder: (c, s) => _page(s, _later(privacy.loadLibrary, () => privacy.PrivacyPage())),
          ),
          // v1.2: no customer accounts. Old links to My account open My orders.
          GoRoute(path: '/account', redirect: (c, s) => '/orders'),
          GoRoute(
            path: '/r/:restaurantId',
            pageBuilder: (c, s) => _page(s, MenuPage(restaurantId: s.pathParameters['restaurantId']!)),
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
        path: '/admin/login',
        pageBuilder: (c, s) => _page(s, _admin(() => admin.AdminLoginPage(from: s.uri.queryParameters['from']))),
      ),
      ShellRoute(
        builder: (context, state, child) => _admin(() => admin.AdminShell(location: state.uri.path, child: child)),
        routes: [
          GoRoute(path: '/admin', pageBuilder: (c, s) => _page(s, _admin(() => admin.dashboardPage()))),
          GoRoute(
            path: '/admin/orders',
            pageBuilder: (c, s) => _page(
              s,
              _admin(() => admin.ordersPage(null, missingCosts: s.uri.queryParameters['costs'] == 'missing')),
            ),
          ),
          GoRoute(
            path: '/admin/orders/:id',
            pageBuilder: (c, s) => _page(
              s,
              _admin(
                () =>
                    admin.ordersPage(s.pathParameters['id'], missingCosts: s.uri.queryParameters['costs'] == 'missing'),
              ),
            ),
          ),
          GoRoute(path: '/admin/restaurants', pageBuilder: (c, s) => _page(s, _admin(() => admin.restaurantsPage()))),
          GoRoute(
            path: '/admin/menu',
            pageBuilder: (c, s) => _page(s, _admin(() => admin.menuPage(s.uri.queryParameters['r']))),
          ),
          GoRoute(path: '/admin/areas', redirect: (c, s) => '/admin/delivery'),
          GoRoute(path: '/admin/delivery', pageBuilder: (c, s) => _page(s, _admin(() => admin.deliveryPage()))),
          GoRoute(path: '/admin/shop-types', pageBuilder: (c, s) => _page(s, _admin(() => admin.shopTypesPage()))),
          GoRoute(path: '/admin/settings', pageBuilder: (c, s) => _page(s, _admin(() => admin.settingsPage()))),
          GoRoute(path: '/admin/reviews', pageBuilder: (c, s) => _page(s, _admin(() => admin.reviewsPage()))),
          GoRoute(path: '/admin/customers', pageBuilder: (c, s) => _page(s, _admin(() => admin.customersPage()))),
          GoRoute(path: '/admin/reports', pageBuilder: (c, s) => _page(s, _admin(() => admin.reportsPage()))),
        ],
      ),
    ],
  );
});
