// Admin panel. Loaded through a deferred import so customers don't download it.
import 'package:material_ui/material_ui.dart';

import 'customers_page.dart';
import 'reports_page.dart';
import 'reviews_page.dart';
import 'dashboard_page.dart';
import 'delivery_page.dart';
import 'shop_types_page.dart';
import 'orders_page.dart';
import 'menu_page.dart';
import 'restaurants_page.dart';
import 'settings_page.dart';

export 'login_page.dart' show AdminLoginPage;
export 'shell.dart' show AdminShell;

Widget dashboardPage() => const DashboardPage();
Widget ordersPage(String? id, {bool missingCosts = false}) => OrdersPage(orderId: id, missingCosts: missingCosts);
Widget restaurantsPage() => const RestaurantsPage();
Widget menuPage(String? restaurantId) => MenuAdminPage(restaurantId: restaurantId);
Widget deliveryPage() => const DeliveryPage();
Widget shopTypesPage() => const ShopTypesPage();
Widget settingsPage() => const SettingsPage();
Widget customersPage() => const CustomersPage();
Widget reportsPage() => const ReportsPage();
Widget reviewsPage() => const ReviewsPage();
