import 'package:intl/intl.dart';

import 'strings.dart';

final _money = NumberFormat('#,##0', 'en_US');
final _money2 = NumberFormat('#,##0.00', 'en_US');

/// `Rs 1,250`. No decimals unless the price has them.
String formatPrice(num value) {
  final hasFraction = value != value.roundToDouble();
  return 'Rs ${hasFraction ? _money2.format(value) : _money.format(value)}';
}

/// Same rules as the database: keep digits, turn 92 / 0092 into 0.
String normalizePhone(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  return digits.replaceFirst(RegExp(r'^(0092|92)'), '0');
}

bool isValidPhone(String input) => RegExp(r'^03[0-9]{9}$').hasMatch(normalizePhone(input));

/// What a phone field keeps of typed, pasted or autofilled text: digits only,
/// `+92 300 1234567` and `0092300…` become `0300…`, at most 11 digits.
String phoneDigits(String input) {
  var d = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('0092')) {
    d = '0${d.substring(4)}';
  } else if (d.startsWith('92') && (input.trimLeft().startsWith('+') || d.length > 11)) {
    d = '0${d.substring(2)}';
  }
  return d.length > 11 ? d.substring(0, 11) : d;
}

/// The message for a phone number, or null when it is right (or empty and optional).
String? phoneError(String input, {bool optional = false}) {
  final d = phoneDigits(input);
  if (d.isEmpty && optional) return null;
  if (d.length < 11) return S.phoneAll11;
  if (!d.startsWith('03')) return S.phoneStart03;
  return null;
}

/// `03085162578` → `0308 5162578`.
String displayPhone(String phone) {
  final p = normalizePhone(phone);
  if (p.length != 11) return phone;
  return '${p.substring(0, 4)} ${p.substring(4)}';
}

/// `03085162578` → `+923085162578`.
String internationalPhone(String phone) => '+92${normalizePhone(phone).substring(1)}';

/// `03085162578` → `923085162578` for wa.me links.
String waPhone(String phone) => '92${normalizePhone(phone).substring(1)}';

/// Parses a database `time` value such as `18:00:00`.
({int h, int m}) parseTime(String t) {
  final parts = t.split(':');
  return (h: int.parse(parts[0]), m: int.parse(parts[1]));
}

/// `18:00:00` → `6:00 PM`.
String formatTimeOfDay(String t) {
  final p = parseTime(t);
  final h12 = p.h % 12 == 0 ? 12 : p.h % 12;
  final suffix = p.h < 12 ? 'AM' : 'PM';
  return '$h12:${p.m.toString().padLeft(2, '0')} $suffix';
}

/// The opening time in the hero line, in Roman Urdu: "Subah 9 baje",
/// "Dopahar 12 baje", "Shaam 5:30 baje", "Raat 12 baje" (v1.5 section 1).
String urduOpensAt(String t) {
  final p = parseTime(t);
  final word = p.h >= 4 && p.h < 12
      ? 'Subah'
      : p.h >= 12 && p.h < 16
      ? 'Dopahar'
      : p.h >= 16 && p.h < 19
      ? 'Shaam'
      : 'Raat';
  final h12 = p.h % 12 == 0 ? 12 : p.h % 12;
  final time = p.m == 0 ? '$h12' : '$h12:${p.m.toString().padLeft(2, '0')}';
  return '$word $time baje';
}

/// Seconds until the next opening or closing time, Pakistan time, so open
/// pages can ask for the store's state again when the hour is reached.
Duration untilNextChange(String opensAt, String closesAt, DateTime nowPk) {
  final secs = nowPk.hour * 3600 + nowPk.minute * 60 + nowPk.second;
  int at(String t) {
    final p = parseTime(t);
    return p.h * 3600 + p.m * 60;
  }

  final waits = [at(opensAt), at(closesAt)].map((b) => (b - secs) % 86400).map((d) => d == 0 ? 86400 : d);
  return Duration(seconds: waits.reduce((a, b) => a < b ? a : b));
}

/// Pakistan time (UTC+5, no daylight saving).
DateTime toPk(DateTime t) => t.toUtc().add(const Duration(hours: 5));

DateTime pkNow() => toPk(DateTime.now());

String formatClock(DateTime t) => DateFormat('h:mm a').format(toPk(t));

String formatDate(DateTime t) => DateFormat('d MMM yyyy').format(toPk(t));

String formatDateTime(DateTime t) => DateFormat('d MMM, h:mm a').format(toPk(t));

/// "Today, 1:40 PM" for today, else "23 Dec, 9:07 PM".
String formatWhen(DateTime t) {
  final pk = toPk(t), now = pkNow();
  final today = pk.year == now.year && pk.month == now.month && pk.day == now.day;
  return today ? 'Today, ${formatClock(t)}' : formatDateTime(t);
}

String formatDay(DateTime d) => DateFormat('EEE d MMM').format(d);

String isoDay(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// `3m 05s` or `1h 4m`.
String formatWait(Duration d) {
  if (d.inHours > 0) return '${d.inHours}h ${d.inMinutes % 60}m';
  return '${d.inMinutes}m ${(d.inSeconds % 60).toString().padLeft(2, '0')}s';
}

/// 3 -> "3", 2.5 -> "2.5", 2.456 -> "2.5".
/// A rating with at most one decimal: 4, 4.5.
String formatRating(num r) => formatKm(r);

String formatKm(num km) {
  final r = (km * 10).round() / 10;
  return r == r.roundToDouble() ? r.toInt().toString() : r.toStringAsFixed(1);
}

/// How far away a place outside the delivery area is. When the usual rounding
/// isn't larger than [limitKm] ("You are 5 km away" with a 5 km limit), one
/// more decimal, rounded up: "5.1".
String formatKmAway(num km, num limitKm) {
  final s = formatKm(km);
  if (double.parse(s) > limitKm) return s;
  final decimals = (s.contains('.') ? 1 : 0) + 1;
  final f = decimals == 1 ? 10 : 100;
  final up = (km * f).ceil() / f;
  return up.toStringAsFixed(decimals);
}

/// True for a size or pack that is only a number, such as "8": customers
/// can't tell what it means, so it is not shown and admin marks it.
bool isNumberOnlyUnit(String? unit) =>
    RegExp(r'^[\s\d.,/x×*+-]+$').hasMatch(unit ?? '') && RegExp(r'\d').hasMatch(unit!);

/// The size or pack to show customers: nothing when empty or only a number.
String? shownUnit(String? unit) {
  final u = unit?.trim() ?? '';
  return u.isEmpty || isNumberOnlyUnit(u) ? null : u;
}

/// Two names count as the same when they match without capitals and spaces:
/// "Zaiqa", "zaiqa " and "ZAI QA".
bool sameName(String a, String b) {
  String n(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  return n(a).isNotEmpty && n(a) == n(b);
}
