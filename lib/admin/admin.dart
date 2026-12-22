// Admin panel. Loaded through a deferred import so customers don't download it.
import 'package:material_ui/material_ui.dart';

import '../widgets/layout.dart';

class AdminLoginPage extends StatelessWidget {
  const AdminLoginPage({super.key, this.from});
  final String? from;
  @override
  Widget build(BuildContext context) => const Scaffold(body: PageScaffold(title: 'Admin login'));
}

class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(body: child);
}

Widget dashboardPage() => const PageScaffold(title: 'Dashboard');
Widget ordersPage(String? id) => const PageScaffold(title: 'Orders');
Widget restaurantsPage() => const PageScaffold(title: 'Restaurants');
Widget menuPage(String? r) => const PageScaffold(title: 'Menu');
Widget areasPage() => const PageScaffold(title: 'Areas');
Widget settingsPage() => const PageScaffold(title: 'Settings');
Widget customersPage() => const PageScaffold(title: 'Customers');
Widget reportsPage() => const PageScaffold(title: 'Reports');
