import 'package:fattafat/core/theme.dart';
import 'package:fattafat/widgets/money.dart';
import 'package:fattafat/widgets/status_chip.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: buildTheme(),
  home: Scaffold(body: child),
);

void main() {
  testWidgets('bill shows subtotal, fee and total', (tester) async {
    await tester.pumpWidget(_wrap(const BillSummary(subtotal: 1140, deliveryFee: 100)));
    expect(find.text('Rs 1,140'), findsOneWidget);
    expect(find.text('Rs 100'), findsOneWidget);
    expect(find.text('Rs 1,240'), findsOneWidget);
  });

  testWidgets('unknown fee shows a "From" total', (tester) async {
    await tester.pumpWidget(_wrap(const BillSummary(subtotal: 60, deliveryFee: null, minDeliveryFee: 100)));
    expect(find.text('From Rs 160'), findsOneWidget);
  });

  testWidgets('status chip shows text, not only color', (tester) async {
    await tester.pumpWidget(_wrap(const StatusChip(status: OrderStatus.outForDelivery)));
    expect(find.text('Out for delivery'), findsOneWidget);
  });

  test('statuses move one step at a time', () {
    expect(OrderStatus.placed.next, OrderStatus.confirmed);
    expect(OrderStatus.outForDelivery.previous, OrderStatus.confirmed);
    expect(OrderStatus.delivered.next, isNull);
    expect(OrderStatus.parse('out_for_delivery'), OrderStatus.outForDelivery);
  });
}
