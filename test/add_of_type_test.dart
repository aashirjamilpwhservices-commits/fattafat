import 'package:fattafat/core/strings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Section 1 of v1.4: decided by the last word; places get their singular,
  // every other name gets "{name} shop" in small letters.
  const places = {
    'Restaurants': 'Add restaurant',
    'Restaurant': 'Add restaurant',
    'Hotel': 'Add hotel',
    'Hotels': 'Add hotel',
    'Bakeries': 'Add bakery',
    'Bakery': 'Add bakery',
    'Supermarkets': 'Add supermarket',
    'Super stores': 'Add super store',
    'Pharmacies': 'Add pharmacy',
    'Pharmacy': 'Add pharmacy',
    'Cafes': 'Add cafe',
    'Cafe': 'Add cafe',
    'General stores': 'Add general store',
    'Stores': 'Add store',
    'Shops': 'Add shop',
    'Marts': 'Add mart',
    'Dhabas': 'Add dhaba',
    'Salons': 'Add salon',
    'Medical stores': 'Add medical store',
  };
  const goods = {
    'Garments': 'Add garments shop',
    'Grocery': 'Add grocery shop',
    'Crockery': 'Add crockery shop',
    'Shoes': 'Add shoes shop',
    'Fruit & Veg': 'Add fruit & veg shop',
  };

  test('places get their singular, in capital and small letters', () {
    places.forEach((name, want) {
      expect(S.addOfType(name), want, reason: name);
      expect(S.addOfType(name.toLowerCase()), want, reason: name.toLowerCase());
      expect(S.addOfType('  $name  '), want, reason: 'spaces around $name');
    });
    expect(S.addOfType('RESTAURANTS'), 'Add restaurant');
    expect(S.addOfType('Super  Stores'), 'Add super store');
  });

  test('other names: "{name} shop" in small letters', () {
    goods.forEach((name, want) {
      expect(S.addOfType(name), want, reason: name);
      expect(S.addOfType(name.toLowerCase()), want, reason: name.toLowerCase());
    });
  });

  test('a name in capitals stays', () {
    expect(S.addOfType('ABC'), 'Add ABC shop');
    expect(S.addOfType('ABC Marts'), 'Add ABC mart');
  });

  test('empty name', () => expect(S.addOfType(''), 'Add shop'));

  test('empty state and the message after adding a category use the same words', () {
    expect(S.noShopsInType('Garments'), 'No garments shops yet');
    expect(S.noShopsInType('Restaurants'), 'No restaurants yet');
    expect(S.noShopsInType('Bakery'), 'No bakeries yet');
    expect(S.noShopsInType('Super stores'), 'No super stores yet');
    expect(S.shopTypeAdded('Garments'), 'Garments was added. Now add the first garments shop.');
    expect(S.shopTypeAdded('Restaurants'), 'Restaurants was added. Now add the first restaurant.');
  });
}
