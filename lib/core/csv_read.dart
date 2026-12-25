import 'dart:convert';
import 'dart:typed_data';

/// Reading an items file for import_items (v2.0 section 9). Plain Dart, so it is tested without a browser.

/// The most rows and bytes one file may have.
const csvMaxRows = 1000;
const csvMaxBytes = 2 * 1024 * 1024;

/// The headings import_items reads. The first three must be there.
const csvRequired = ['category', 'name', 'price'];
const csvOptional = ['unit', 'description'];

/// Why a file can't be read at all.
enum CsvProblem { empty, tooBig, tooManyRows, excel, missingHeading, notText }

class CsvReadException implements Exception {
  const CsvReadException(this.problem, [this.heading]);
  final CsvProblem problem;

  /// The missing heading, for [CsvProblem.missingHeading].
  final String? heading;

  @override
  String toString() => 'CsvReadException($problem${heading == null ? '' : ', $heading'})';
}

/// One row as import_items takes it, with its line number in the file (the heading is row 1).
typedef CsvRow = ({int row, Map<String, String> values});

/// The sample file: UTF-8 with BOM so Excel shows Urdu names correctly.
String csvSample() =>
    '\uFEFFcategory,name,price,unit,description\r\n'
    'Burgers,Zinger Burger,450,,Crispy chicken with lettuce\r\n'
    'Drinks,Cola,120,1.5 L,\r\n'
    'Bakery,Cake Rusk,220,1 packet,"Fresh, every morning"\r\n';

/// Reads a file's bytes into rows, or throws [CsvReadException].
List<CsvRow> readItemsCsv(Uint8List bytes, {String fileName = ''}) {
  final lower = fileName.toLowerCase();
  // An Excel file is a zip ("PK") or an old .xls ("D0 CF 11 E0").
  final zip = bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4B;
  final ole = bytes.length >= 4 && bytes[0] == 0xD0 && bytes[1] == 0xCF && bytes[2] == 0x11 && bytes[3] == 0xE0;
  if (lower.endsWith('.xlsx') || lower.endsWith('.xls') || zip || ole) throw const CsvReadException(CsvProblem.excel);
  if (bytes.length > csvMaxBytes) throw const CsvReadException(CsvProblem.tooBig);
  final text = decodeCsvBytes(bytes);
  if (text.contains('\u0000')) throw const CsvReadException(CsvProblem.notText);
  final table = parseCsv(text);
  if (table.isEmpty) throw const CsvReadException(CsvProblem.empty);

  // Headings in any letter case and order, with spaces or a BOM around them.
  final head = [for (final h in table.first) h.replaceAll('\uFEFF', '').trim().toLowerCase()];
  for (final r in csvRequired) {
    if (!head.contains(r)) throw CsvReadException(CsvProblem.missingHeading, r);
  }
  final index = {
    for (final h in [...csvRequired, ...csvOptional])
      if (head.contains(h)) h: head.indexOf(h),
  };
  final rows = <CsvRow>[];
  for (var i = 1; i < table.length; i++) {
    final cells = table[i];
    if (cells.every((c) => c.trim().isEmpty)) continue;
    rows.add((
      row: i + 1,
      values: {for (final e in index.entries) e.key: e.value < cells.length ? cells[e.value].trim() : ''},
    ));
  }
  if (rows.isEmpty) throw const CsvReadException(CsvProblem.empty);
  if (rows.length > csvMaxRows) throw const CsvReadException(CsvProblem.tooManyRows);
  return rows;
}

/// UTF-8 (with or without BOM) when the bytes are valid UTF-8, otherwise Windows-1252,
/// which Excel uses when it saves "CSV" on most Windows computers.
String decodeCsvBytes(Uint8List bytes) {
  var b = bytes;
  if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) b = Uint8List.sublistView(b, 3);
  try {
    return utf8.decode(b);
  } on FormatException {
    return String.fromCharCodes([for (final c in b) _cp1252(c)]);
  }
}

const _cp1252High = <int>[
  0x20AC, 0x81, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021, 0x02C6, 0x2030, 0x0160, 0x2039, 0x0152, 0x8D, //
  0x017D, 0x8F, 0x90, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014, 0x02DC, 0x2122, 0x0161, 0x203A,
  0x0153, 0x9D, 0x017E, 0x0178,
];

int _cp1252(int c) => c >= 0x80 && c <= 0x9F ? _cp1252High[c - 0x80] : c;

/// The separator of the first line that has one, outside quotes: comma, semicolon or tab.
String detectSeparator(String text) {
  var inQuotes = false;
  final counts = {',': 0, ';': 0, '\t': 0};
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (ch == '"') inQuotes = !inQuotes;
    if (inQuotes) continue;
    if (ch == '\n') {
      if (counts.values.any((n) => n > 0)) break;
      continue;
    }
    if (counts.containsKey(ch)) counts[ch] = counts[ch]! + 1;
  }
  var best = ',';
  for (final e in counts.entries) {
    if (e.value > counts[best]!) best = e.key;
  }
  return best;
}

/// Splits CSV text into rows of cells: quoted cells may hold the separator, "" for a quote,
/// and line breaks. Line ends may be \r\n, \n or \r.
List<List<String>> parseCsv(String text, {String? separator}) {
  final sep = separator ?? detectSeparator(text);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  var i = 0;
  void endCell() {
    row.add(cell.toString());
    cell.clear();
  }

  void endRow() {
    endCell();
    rows.add(row);
    row = <String>[];
  }

  while (i < text.length) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i += 2;
          continue;
        }
        inQuotes = false;
      } else {
        cell.write(ch);
      }
    } else if (ch == '"' && cell.toString().trim().isEmpty) {
      cell.clear();
      inQuotes = true;
    } else if (ch == sep) {
      endCell();
    } else if (ch == '\r' || ch == '\n') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      endRow();
    } else {
      cell.write(ch);
    }
    i++;
  }
  if (cell.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

/// Writes rows back as CSV, quoting where needed (for "Download mistakes").
String writeCsv(List<List<String>> rows) {
  String q(String v) =>
      v.contains(',') || v.contains('"') || v.contains('\n') || v.contains('\r') ? '"${v.replaceAll('"', '""')}"' : v;
  return '${rows.map((r) => r.map(q).join(',')).join('\r\n')}\r\n';
}
