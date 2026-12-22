// Plain logic used by admin pages. No browser APIs, so it can be unit tested.
import '../core/formatters.dart';
import '../core/strings.dart';
import '../data/models.dart';

/// Matches a phone typed any way (0300-..., +92 300 ...) or part of a name.
/// "3 more than yesterday", "2 fewer than yesterday", "Same as yesterday".
String compareCount(int today, int? yesterday) {
  if (yesterday == null) return S.noneYesterday;
  final d = today - yesterday;
  if (d == 0) return S.sameAsYesterday;
  return d > 0 ? S.moreThanYesterday(d) : S.fewerThanYesterday(-d);
}

/// "Rs 500 more than yesterday", "Rs 200 less than yesterday".
String compareMoney(num today, num? yesterday) {
  if (yesterday == null) return S.noneYesterday;
  final d = today - yesterday;
  if (d == 0) return S.sameAsYesterday;
  return d > 0 ? S.moneyMoreThanYesterday(formatPrice(d)) : S.moneyLessThanYesterday(formatPrice(-d));
}

/// "0.5 higher than yesterday". Null today means no reviews today.
String compareRating(num? today, num? yesterday) {
  if (today == null) return S.noReviewsToday;
  if (yesterday == null) return S.noneYesterday;
  final d = ((today - yesterday) * 10).round() / 10;
  if (d == 0) return S.sameAsYesterday;
  return d > 0 ? S.higherThanYesterday(formatRating(d)) : S.lowerThanYesterday(formatRating(-d));
}

/// The last 7 Pakistan days ending [today], oldest first, with the order count
/// of each; days without orders are 0.
List<({DateTime day, int orders})> lastSevenDays(List<DailyReport> rows, DateTime today) {
  final byDay = {for (final r in rows) isoDay(r.day): r.orders};
  return [
    for (var i = 6; i >= 0; i--)
      (day: today.subtract(Duration(days: i)), orders: byDay[isoDay(today.subtract(Duration(days: i)))] ?? 0),
  ];
}

/// Average rating of the reviews written on one Pakistan day (yyyy-MM-dd), or null.
num? averageOn(List<OrderReview> reviews, String day) {
  final r = [
    for (final x in reviews)
      if (isoDay(toPk(x.createdAt)) == day) x.rating,
  ];
  if (r.isEmpty) return null;
  return r.reduce((a, b) => a + b) / r.length;
}

/// The first moment of a Pakistan day ("2026-12-22"), in UTC.
DateTime pkDayStartUtc(String day) {
  final p = day.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]).subtract(const Duration(hours: 5));
}

bool customerMatches(CustomerStat c, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  if (c.name.toLowerCase().contains(q)) return true;
  var digits = q.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return false;
  if (digits.startsWith('92')) digits = '0${digits.substring(2)}';
  final phone = c.phone.replaceAll(RegExp(r'\D'), '');
  return phone.contains(digits) || phone.contains(digits.replaceFirst(RegExp('^0'), ''));
}

class ReportData {
  const ReportData({
    required this.summary,
    required this.days,
    required this.items,
    required this.areas,
    this.orderRows = const [],
  });
  final TestSummary summary;
  final List<DailyReport> days;
  final List<({String restaurant, String item, int quantity, num sales})> items;
  final List<({String area, int orders, num sales})> areas;

  /// Every order in the range, for the per-order rows of the CSV.
  final List<Order> orderRows;

  int get orders => days.fold(0, (a, d) => a + d.orders);
  int get delivered => days.fold(0, (a, d) => a + d.delivered);
  int get cancelled => days.fold(0, (a, d) => a + d.cancelled);
  num get sales => days.fold<num>(0, (a, d) => a + d.sales);
  num get profit => days.fold<num>(0, (a, d) => a + d.profit);
  int get missingCosts => days.fold(0, (a, d) => a + d.missingCosts);
}

/// One CSV cell. Text starting with = + - @ gets a leading apostrophe so a
/// spreadsheet doesn't run it as a formula.
String csvCell(Object? v) {
  if (v == null) return '';
  if (v is num) return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
  var s = v.toString();
  if (s.isNotEmpty && '=+-@\t\r'.contains(s[0])) s = "'$s";
  if (s.contains(RegExp('[",\n\r]'))) s = '"${s.replaceAll('"', '""')}"';
  return s;
}

String buildCsv(ReportData d, String rangeLabel) {
  final rows = <List<Object?>>[
    [S.reportsTitle, rangeLabel],
    [],
    [S.day, S.orders, S.deliveredShort, S.cancelledShort, S.sales, S.profit, S.missingCostsShort],
    for (final r in d.days) [isoDay(r.day), r.orders, r.delivered, r.cancelled, r.sales, r.profit, r.missingCosts],
    [S.total, d.orders, d.delivered, d.cancelled, d.sales, d.profit, d.missingCosts],
    [],
    [S.topItems],
    [S.restaurant, S.item, S.quantity, S.sales],
    for (final i in d.items) [i.restaurant, i.item, i.quantity, i.sales],
    [],
    [S.topAreas],
    [S.area, S.orders, S.sales],
    for (final a in d.areas) [a.area, a.orders, a.sales],
    [],
    [S.csvOrders],
    [
      S.csvOrder,
      S.csvPlaced,
      S.customer,
      S.csvStatus,
      S.total,
      S.csvDistance,
      S.confirmedByCustomer,
      S.csvCustomerRating,
      S.csvCustomerComment,
    ],
    for (final o in d.orderRows)
      [
        o.orderNumber,
        formatDateTime(o.createdAt),
        o.customerName,
        o.status.label,
        o.total,
        o.distanceKm,
        o.confirmedByCustomer ? S.yes : S.no,
        o.review?.rating,
        o.review?.comment,
      ],
  ];
  return rows.map((r) => r.map(csvCell).join(',')).join('\r\n');
}
