import 'package:material_ui/material_ui.dart';

import '../widgets/layout.dart';

class ConfirmedPage extends StatelessWidget {
  const ConfirmedPage({super.key, required this.orderId});
  final String orderId;
  @override
  Widget build(BuildContext context) => const PageScaffold(title: 'Confirmed');
}
