// Admin panel. Loaded through a deferred import so customers don't download it.
import 'package:material_ui/material_ui.dart';

import 'customers_page.dart';
import 'reports_page.dart';
import 'reviews_page.dart';
import 'dashboard_page.dart';
import 'delivery_page.dart';
import 'rates_page.dart';
import 'orders_page.dart';
import 'items_page.dart';
import 'shops_page.dart';
import 'settings_page.dart';

export 'login_page.dart' show AdminLoginPage;
export 'shell.dart' show AdminShell;

Widget dashboardPage() => const DashboardPage();
Widget ordersPage(String? id, Map<String, String> query) => OrdersPage(orderId: id, query: OrdersQuery.fromUri(query));
Widget shopsPage() => const ShopsPage();
Widget shopTypePage(String typeId) => ShopTypePage(typeId: typeId);
Widget shopDetailPage(String typeId, String? shopId, {String? tab}) =>
    ShopDetailPage(typeId: typeId, shopId: shopId, tab: tab);
Widget itemsPage(Map<String, String> query) =>
    ItemsPage(query: ItemsQuery.fromUri({...query, if (query['r'] != null) 'shop': query['r']!}));
Widget deliveryPage() => const DeliveryPage();
Widget ratesPage() => const RatesPage();
Widget settingsPage() => const SettingsPage();
Widget customersPage() => const CustomersPage();
Widget reportsPage() => const ReportsPage();
Widget reviewsPage() => const ReviewsPage();
