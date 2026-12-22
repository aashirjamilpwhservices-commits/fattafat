import 'package:fattafat/admin/admin_logic.dart';
import 'package:fattafat/data/cart.dart';
import 'package:fattafat/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CSV', () {
    test('cells that a spreadsheet would run as formulas are escaped', () {
      expect(csvCell('=SUM(A1)'), "'=SUM(A1)");
      expect(csvCell('+923001234567'), "'+923001234567");
      expect(csvCell('-5'), "'-5");
      expect(csvCell('@cmd'), "'@cmd");
    });

    test('commas, quotes and line breaks are quoted', () {
      expect(csvCell('Naan, Roti'), '"Naan, Roti"');
      expect(csvCell('Say "hi"'), '"Say ""hi"""');
      expect(csvCell('a\nb'), '"a\nb"');
    });

    test('numbers stay numbers', () {
      expect(csvCell(1240), '1240');
      expect(csvCell(-50), '-50');
      expect(csvCell(12.5), '12.50');
      expect(csvCell(null), '');
    });
  });

  group('customer search', () {
    final c = CustomerStat(
      phone: '03001112223',
      name: 'Test Customer',
      orders: 2,
      deliveredOrders: 2,
      lastOrder: DateTime.utc(2026, 12, 22),
      isRepeat: true,
    );

    test('finds a phone typed any way', () {
      for (final q in ['0300-111-2223', '+92 300 1112223', '1112223', '3001112']) {
        expect(customerMatches(c, q), isTrue, reason: q);
      }
    });

    test('finds part of a name, any case', () {
      expect(customerMatches(c, 'test'), isTrue);
      expect(customerMatches(c, 'CUSTOMER'), isTrue);
    });

    test('no false matches', () {
      expect(customerMatches(c, '0399'), isFalse);
      expect(customerMatches(c, 'Ali'), isFalse);
    });
  });

  test('report totals add up across days', () {
    DailyReport day(int orders, int delivered, num sales, num profit, int missing) => DailyReport(
          day: DateTime.utc(2026, 12, 22),
          orders: orders,
          delivered: delivered,
          cancelled: orders - delivered,
          sales: sales,
          profit: profit,
          missingCosts: missing,
        );
    final d = ReportData(
      summary: const TestSummary(deliveredOrders: 3, customers: 2, repeatCustomers: 1, repeatRate: 50),
      days: [day(3, 2, 2120, 210, 1), day(1, 1, 500, 100, 0)],
      items: const [],
      areas: const [],
    );
    expect(d.orders, 4);
    expect(d.delivered, 3);
    expect(d.sales, 2620);
    expect(d.profit, 310);
    expect(d.missingCosts, 1);
    final csv = buildCsv(d, 'Last 7 days');
    expect(csv, contains('Total,4,3,1,2620,310,1'));
  });

  test('cart totals', () {
    const cart = Cart(restaurantId: 'r', lines: [
      CartLine(menuItemId: 'a', name: 'Karahi', price: 900, quantity: 2),
      CartLine(menuItemId: 'b', name: 'Naan', price: 60, quantity: 3),
    ]);
    expect(cart.count, 5);
    expect(cart.subtotal, 1980);
    expect(cart.quantityOf('b'), 3);
    expect(cart.hasProblems, isFalse);
  });
}
