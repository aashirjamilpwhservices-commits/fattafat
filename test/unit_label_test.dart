import 'package:fattafat/core/formatters.dart';
import 'package:fattafat/core/strings.dart';
import 'package:fattafat/data/cart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('order lines show the unit label only when there is one', () {
    expect(S.qtyName(2, 'Mithai', '1 kg'), '2 × Mithai (1 kg)');
    expect(S.qtyName(1, 'Naan'), '1 × Naan');
    expect(S.qtyName(1, 'Naan', '  '), '1 × Naan');
  });

  test('a saved cart keeps the unit label', () {
    const line = CartLine(
      menuItemId: 'a',
      name: 'Rusk',
      price: 300,
      quantity: 2,
      unitLabel: 'Set of 6',
      shopId: 'r',
      shopName: 'Shop',
    );
    final back = CartLine.fromJson(line.toJson());
    expect(back.unitLabel, 'Set of 6');
    expect(back.lineTotal, 600);
  });

  test('a cart saved by v1.0, without a unit, still loads', () {
    final old = CartLine.fromJson({'id': 'a', 'name': 'Naan', 'price': 30, 'qty': 1, 'img': null});
    expect(old.unitLabel, isNull);
  });

  test('a size or pack that is only a number is not shown', () {
    for (final u in ['8', ' 12 ', '1.5', '6x2', '500']) {
      expect(isNumberOnlyUnit(u), isTrue, reason: u);
      expect(shownUnit(u), isNull, reason: u);
    }
    for (final u in ['8 pieces', '1 kg', '500 ml', 'Set of 6', 'Half']) {
      expect(isNumberOnlyUnit(u), isFalse, reason: u);
      expect(shownUnit(u), u);
    }
    expect(isNumberOnlyUnit(null), isFalse);
    expect(isNumberOnlyUnit(''), isFalse);
    expect(S.qtyName(2, 'Rusk', '8'), '2 × Rusk');
  });
}
