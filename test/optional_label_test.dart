import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A field with `optional: true` adds "(optional)" itself, so its label must not say it again.
void main() {
  test('no optional field label contains "(optional)"', () {
    final strings = File('lib/core/strings.dart').readAsStringSync();
    String? valueOf(String name) {
      final m = RegExp('static const $name\\s*=\\s*([\'"])(.*?)\\1;', dotAll: true).firstMatch(strings);
      return m?.group(2);
    }

    final problems = <String>[];
    var checked = 0;
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      // Every field call with optional: true, up to its closing bracket.
      for (final m in RegExp(r'(AppTextField|PhoneField)\(').allMatches(src)) {
        var depth = 0, i = m.end - 1;
        for (; i < src.length; i++) {
          if (src[i] == '(') depth++;
          if (src[i] == ')' && --depth == 0) break;
        }
        final call = src.substring(m.start, i);
        if (!RegExp(r'optional:\s*true').hasMatch(call)) continue;
        checked++;
        final label = RegExp(r'label:\s*S\.(\w+)').firstMatch(call)?.group(1);
        final literal = RegExp(r'''label:\s*(['"])(.*?)\1''').firstMatch(call)?.group(2);
        final text = label != null ? valueOf(label) : literal;
        if (text != null && text.toLowerCase().contains('optional')) problems.add('${f.path}: $text');
      }
    }
    expect(checked, greaterThan(3));
    expect(problems, isEmpty);
  });
}
