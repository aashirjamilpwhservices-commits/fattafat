import 'package:material_ui/material_ui.dart';

import '../widgets/layout.dart';

class OwnOrderPage extends StatelessWidget {
  const OwnOrderPage({super.key, required this.orderId});
  final String orderId;
  @override
  Widget build(BuildContext context) => const PageScaffold(title: 'Order');
}

class PublicTrackingPage extends StatelessWidget {
  const PublicTrackingPage({super.key, required this.token});
  final String token;
  @override
  Widget build(BuildContext context) => const PageScaffold(title: 'Order');
}
