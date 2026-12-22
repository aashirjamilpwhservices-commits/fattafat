import 'package:material_ui/material_ui.dart';

import '../widgets/layout.dart';

class MenuPage extends StatelessWidget {
  const MenuPage({super.key, required this.restaurantId});
  final String restaurantId;
  @override
  Widget build(BuildContext context) => const PageScaffold(title: 'Menu');
}
