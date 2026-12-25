import 'dart:convert';
import 'dart:typed_data';

import 'package:fattafat/core/csv_read.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _u(String s) => Uint8List.fromList(utf8.encode(s));

void main() {
  test('the sample has a BOM, the five headings and three rows', () {
    final s = csvSample();
    expect(s.startsWith('\uFEFFcategory,name,price,unit,description'), isTrue);
    final rows = readItemsCsv(_u(s));
    expect(rows.length, 3);
    expect(rows[2].values['description'], 'Fresh, every morning');
  });

  test('commas, semicolons and tabs', () {
    for (final sep in [',', ';', '\t']) {
      final rows = readItemsCsv(_u('category${sep}name${sep}price\nFries${sep}Masala Fries${sep}250\n'));
      expect(rows.single.values, {'category': 'Fries', 'name': 'Masala Fries', 'price': '250'}, reason: sep);
    }
  });

  test('quotes, a quote inside, and a line break inside quotes', () {
    final rows = readItemsCsv(
      _u('name,category,price,description\r\n"Big ""Family"" Pizza",Pizza,"1,350","Two\nlines"\r\n'),
    );
    expect(rows.single.values['name'], 'Big "Family" Pizza');
    expect(rows.single.values['price'], '1,350');
    expect(rows.single.values['description'], 'Two\nlines');
  });

  test('headings in any case and order, empty lines skipped, row numbers kept', () {
    final rows = readItemsCsv(_u(' PRICE , Name ,Category\n\n200,Cola,Drinks\n,,\n250,Fries,Sides\n'));
    expect(rows.length, 2);
    expect(rows.first.row, 3);
    expect(rows.last.row, 5);
    expect(rows.last.values['name'], 'Fries');
    expect(rows.last.values.containsKey('unit'), isFalse);
  });

  test('a missing heading is named', () {
    expect(
      () => readItemsCsv(_u('category,name\nA,B\n')),
      throwsA(isA<CsvReadException>().having((e) => e.heading, 'heading', 'price')),
    );
  });

  test('Windows-1252 is read when the file is not UTF-8', () {
    final bytes = Uint8List.fromList([
      ...latin1.encode('category,name,price\nCaf'),
      0xE9,
      ...latin1.encode(',Tea,90\n'),
    ]);
    expect(readItemsCsv(bytes).single.values['category'], 'Café');
    expect(decodeCsvBytes(Uint8List.fromList([0x80])), '€');
  });

  test('UTF-8 Urdu with a BOM', () {
    final rows = readItemsCsv(_u('\uFEFFcategory,name,price\nمٹھائی,گلاب جامن,300\n'));
    expect(rows.single.values['name'], 'گلاب جامن');
  });

  test('more than 1,000 rows, more than 2 MB, Excel and empty files are refused', () {
    final many = StringBuffer('category,name,price\n');
    for (var i = 0; i < 1001; i++) {
      many.write('A,Item $i,10\n');
    }
    expect(
      () => readItemsCsv(_u(many.toString())),
      throwsA(isA<CsvReadException>().having((e) => e.problem, 'p', CsvProblem.tooManyRows)),
    );
    expect(
      () => readItemsCsv(Uint8List(csvMaxBytes + 1)),
      throwsA(isA<CsvReadException>().having((e) => e.problem, 'p', CsvProblem.tooBig)),
    );
    expect(
      () => readItemsCsv(Uint8List.fromList([0x50, 0x4B, 3, 4]), fileName: 'items.xlsx'),
      throwsA(isA<CsvReadException>().having((e) => e.problem, 'p', CsvProblem.excel)),
    );
    expect(
      () => readItemsCsv(_u('category,name,price\n')),
      throwsA(isA<CsvReadException>().having((e) => e.problem, 'p', CsvProblem.empty)),
    );
  });

  test('writeCsv quotes what needs it', () {
    expect(
      writeCsv([
        ['a', 'b,c', 'say "hi"'],
      ]),
      'a,"b,c","say ""hi"""\r\n',
    );
  });
}
