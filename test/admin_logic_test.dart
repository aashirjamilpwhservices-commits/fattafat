import 'package:fattafat/admin/admin_logic.dart';
import 'package:fattafat/core/formatters.dart';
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
    const cart = Cart(
      lines: [
        CartLine(menuItemId: 'a', name: 'Karahi', price: 900, quantity: 2, shopId: 'r', shopName: 'Shop'),
        CartLine(menuItemId: 'b', name: 'Naan', price: 60, quantity: 3, shopId: 'r', shopName: 'Shop'),
      ],
    );
    expect(cart.count, 5);
    expect(cart.subtotal, 1980);
    expect(cart.quantityOf('b'), 3);
    expect(cart.hasProblems, isFalse);
  });

  test('Pakistan day starts at 19:00 UTC the day before', () {
    expect(pkDayStartUtc('2026-12-22'), DateTime.utc(2026, 12, 21, 19));
  });

  test('CSV has one row per order with rating, comment, distance and confirmation', () {
    final order = Order.fromJson({
      'id': 'o1',
      'order_number': 'FF-0042',
      'tracking_token': 't',
      'user_id': 'u',
      'restaurant_id': 'r',
      'restaurant_name': 'Shop',
      'eta_minutes': 40,
      'area_name': 'Main Bazaar',
      'status': 'delivered',
      'customer_name': 'Ali, Khan',
      'customer_phone': '03001234567',
      'address': 'x',
      'subtotal': 500,
      'delivery_fee': 100,
      'total': 600,
      'created_at': '2026-12-22T10:00:00Z',
      'distance_km': 1.8,
      'customer_received_at': '2026-12-22T10:40:00Z',
      'order_reviews': {'order_id': 'o1', 'rating': 5, 'comment': '=great', 'created_at': '2026-12-22T11:00:00Z'},
    });
    final d = ReportData(
      summary: const TestSummary(deliveredOrders: 0, customers: 0, repeatCustomers: 0, repeatRate: 0),
      days: const [],
      items: const [],
      areas: const [],
      orderRows: [order],
    );
    final row = buildCsv(d, 'All').split('\r\n').last;
    expect(row, contains('FF-0042'));
    expect(row, contains('"Ali, Khan"'));
    expect(row, contains(',1.80,'));
    expect(row, contains(',Yes,5,'));
    expect(row, endsWith("'=great"));
  });

  test('Dashboard compares with yesterday in words, never with arrows', () {
    expect(compareCount(5, 2), '3 more than yesterday');
    expect(compareCount(1, 3), '2 fewer than yesterday');
    expect(compareCount(4, 4), 'Same as yesterday');
    expect(compareMoney(1500, 1000), 'Rs 500 more than yesterday');
    expect(compareMoney(800, 1000), 'Rs 200 less than yesterday');
    expect(compareRating(4.5, 4), '0.5 higher than yesterday');
    expect(compareRating(3, 4.2), '1.2 lower than yesterday');
    expect(compareRating(null, 4), 'No reviews today');
    expect(compareRating(4, null), 'Nothing yesterday to compare');
  });

  test('Last 7 days fills days without orders with 0, oldest first', () {
    DailyReport day(String d, int n) => DailyReport.fromJson({
      'day': d,
      'orders': n,
      'delivered': n,
      'cancelled': 0,
      'sales': 0,
      'profit': 0,
      'missing_costs': 0,
    });
    final week = lastSevenDays([
      day('2026-12-22', 4),
      day('2026-12-19', 2),
      day('2026-12-10', 9),
    ], DateTime(2026, 12, 22));
    expect(week.length, 7);
    expect(isoDay(week.first.day), '2026-12-16');
    expect([for (final d in week) d.orders], [0, 0, 0, 2, 0, 0, 4]);
  });

  test('Average rating of one Pakistan day', () {
    OrderReview r(int stars, String at) => OrderReview(orderId: 'x', rating: stars, createdAt: DateTime.parse(at));
    // 20:00 UTC on the 21st is already the 22nd in Pakistan.
    final list = [r(5, '2026-12-21T20:00:00Z'), r(3, '2026-12-22T10:00:00Z'), r(1, '2026-12-21T10:00:00Z')];
    expect(averageOn(list, '2026-12-22'), 4);
    expect(averageOn(list, '2026-12-21'), 1);
    expect(averageOn(list, '2026-12-20'), isNull);
  });
}
