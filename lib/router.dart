import 'core/admin_path.dart';

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'admin/admin.dart' deferred as admin;
import 'core/supa.dart';
import 'widgets/form_frame.dart';
import 'customer/order_page.dart' deferred as order;
import 'customer/rider_page.dart' deferred as rider;
import 'rider/rider_job_page.dart' deferred as riderjob;
import 'customer/confirmed_page.dart' deferred as confirmed;
import 'customer/customer_shell.dart';
import 'customer/home_page.dart';
import 'customer/item_sheet.dart';
import 'customer/items_page.dart';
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

/// The top navigator: the item sheet opens here, over the customer shell's bottom bar.
final _rootNavigator = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh();
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: _rootNavigator,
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
            routes: [
              // v2.0: the item sheet over the page it was opened from (Home after a refresh).
              GoRoute(
                path: 'item/:itemId',
                parentNavigatorKey: _rootNavigator,
                pageBuilder: (c, s) => ItemSheetPage<void>(key: s.pageKey, itemId: s.pathParameters['itemId']!),
              ),
            ],
          ),
          GoRoute(
            path: '/items',
            pageBuilder: (c, s) => _page(
              s,
              ItemsPage(
                section: s.uri.queryParameters['s'],
                type: s.uri.queryParameters['type'],
                query: s.uri.queryParameters['q'],
              ),
            ),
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
          // v2.0: cart and checkout are one page, Your order. Old links open it.
          GoRoute(path: '/cart', redirect: (c, s) => '/order'),
          GoRoute(path: '/checkout', redirect: (c, s) => '/order'),
          GoRoute(path: '/order', pageBuilder: (c, s) => _page(s, _later(order.loadLibrary, () => order.OrderPage()))),
          // v2.0 Rider bulao: Send a parcel and Buy for me.
          GoRoute(
            path: '/rider',
            pageBuilder: (c, s) =>
                _page(s, _later(rider.loadLibrary, () => rider.RiderPage(kind: s.uri.queryParameters['for']))),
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
      // v2.0 the rider's private link: no shell, no sign-in, no admin code.
      GoRoute(
        path: '/rider-job/:token',
        pageBuilder: (c, s) =>
            _page(s, _later(riderjob.loadLibrary, () => riderjob.RiderJobPage(token: s.pathParameters['token']!))),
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
            pageBuilder: (c, s) => _page(s, _admin(() => admin.ordersPage(null, s.uri.queryParameters))),
          ),
          GoRoute(
            path: '$adminRoot/orders/:id',
            pageBuilder: (c, s) =>
                _page(s, _admin(() => admin.ordersPage(s.pathParameters['id'], s.uri.queryParameters))),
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
            pageBuilder: (c, s) => _page(s, _admin(() => admin.itemsPage(s.uri.queryParameters))),
          ),
          GoRoute(path: '$adminRoot/shops', pageBuilder: (c, s) => _page(s, _admin(() => admin.shopsPage()))),
          GoRoute(
            path: '$adminRoot/shops/:type',
            pageBuilder: (c, s) => _page(s, _admin(() => admin.shopTypePage(s.pathParameters['type']!))),
          ),
          GoRoute(
            path: '$adminRoot/shops/:type/new',
            onExit: _askBeforeLeaving,
            pageBuilder: (c, s) => _page(s, _admin(() => admin.shopDetailPage(s.pathParameters['type']!, null))),
          ),
          GoRoute(
            path: '$adminRoot/shops/:type/:shop',
            onExit: _askBeforeLeaving,
            // v1.4: old "just saved" addresses must not open messages or dialogs again.
            redirect: (c, s) => s.uri.queryParameters.containsKey('saved') || s.uri.queryParameters.containsKey('add')
                ? Uri(
                    path: s.uri.path,
                    queryParameters: s.uri.queryParameters['tab'] == null
                        ? null
                        : {'tab': s.uri.queryParameters['tab']},
                  ).toString()
                : null,
            pageBuilder: (c, s) => _page(
              s,
              _admin(
                () => admin.shopDetailPage(
                  s.pathParameters['type']!,
                  s.pathParameters['shop'],
                  tab: s.uri.queryParameters['tab'],
                ),
              ),
            ),
          ),
          GoRoute(
            path: '$adminRoot/rates',
            onExit: _askBeforeLeaving,
            pageBuilder: (c, s) => _page(s, _admin(() => admin.ratesPage())),
          ),
          GoRoute(path: '$adminRoot/areas', redirect: (c, s) => '$adminRoot/delivery'),
          GoRoute(
            path: '$adminRoot/delivery',
            onExit: _askBeforeLeaving,
            pageBuilder: (c, s) => _page(s, _admin(() => admin.deliveryPage())),
          ),
          GoRoute(
            path: '$adminRoot/settings',
            onExit: _askBeforeLeaving,
            pageBuilder: (c, s) => _page(s, _admin(() => admin.settingsPage())),
          ),
          GoRoute(path: '$adminRoot/reviews', pageBuilder: (c, s) => _page(s, _admin(() => admin.reviewsPage()))),
          GoRoute(path: '$adminRoot/customers', pageBuilder: (c, s) => _page(s, _admin(() => admin.customersPage()))),
          GoRoute(path: '$adminRoot/reports', pageBuilder: (c, s) => _page(s, _admin(() => admin.reportsPage()))),
        ],
      ),
    ],
  );
});

/// Leaving a page whose form has unsaved changes asks first.
FutureOr<bool> _askBeforeLeaving(BuildContext context, GoRouterState state) => Unsaved.confirmLeave(context);
