import 'package:fattafat/core/strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Add button names the shop type in the singular', () {
    expect(S.addOfType('Restaurants'), 'Add restaurant');
    expect(S.addOfType('Bakeries'), 'Add bakery');
    expect(S.addOfType('Supermarkets'), 'Add supermarket');
    expect(S.addOfType('Marts'), 'Add mart');
    expect(S.addOfType('Pharmacies'), 'Add pharmacy');
    expect(S.addOfType('Boutiques'), 'Add boutique');
    expect(S.addOfType('Watches'), 'Add watch');
    expect(S.addOfType('Grocery'), 'Add grocery shop');
  });

  test('Falls back to Add shop when the name has no clear singular', () {
    expect(S.addOfType('Crockery'), 'Add shop');
    expect(S.addOfType('Fruit & Veg'), 'Add shop');
    expect(S.addOfType('Glass'), 'Add shop');
    expect(S.addOfType(''), 'Add shop');
  });
}
