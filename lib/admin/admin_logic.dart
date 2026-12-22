// Plain logic used by admin pages. No browser APIs, so it can be unit tested.
import '../core/formatters.dart';
import '../core/strings.dart';
import '../data/models.dart';

/// Matches a phone typed any way (0300-..., +92 300 ...) or part of a name.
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
  const ReportData({required this.summary, required this.days, required this.items, required this.areas});
  final TestSummary summary;
  final List<DailyReport> days;
  final List<({String restaurant, String item, int quantity, num sales})> items;
  final List<({String area, int orders, num sales})> areas;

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
  ];
  return rows.map((r) => r.map(csvCell).join(',')).join('\r\n');
}
