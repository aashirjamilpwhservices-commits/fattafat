// Admin panel. Loaded through a deferred import so customers don't download it.
import 'package:material_ui/material_ui.dart';

import 'areas_page.dart';
import 'menu_page.dart';
import 'restaurants_page.dart';
import 'settings_page.dart';
import 'admin_widgets.dart';

export 'login_page.dart' show AdminLoginPage;
export 'shell.dart' show AdminShell;

Widget dashboardPage() => const AdminPage(title: 'Dashboard');
Widget ordersPage(String? id) => const AdminPage(title: 'Orders');
Widget restaurantsPage() => const RestaurantsPage();
Widget menuPage(String? restaurantId) => MenuAdminPage(restaurantId: restaurantId);
Widget areasPage() => const AreasPage();
Widget settingsPage() => const SettingsPage();
Widget customersPage() => const AdminPage(title: 'Customers');
Widget reportsPage() => const AdminPage(title: 'Reports');
