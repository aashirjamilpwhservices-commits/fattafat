import 'package:fattafat/data/cart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CartLine line(String id, String shop, num price, int qty) =>
      CartLine(menuItemId: id, name: id, price: price, quantity: qty, shopId: shop, shopName: 'Shop $shop');

  test('a cart groups its lines by shop, in the order the shops were added', () {
    final cart = Cart(lines: [line('a', 'B', 500, 1), line('b', 'K', 1400, 1), line('c', 'B', 120, 2)]);
    expect(cart.shopIds, ['B', 'K']);
    expect(cart.linesOf('B').map((l) => l.menuItemId), ['a', 'c']);
    expect(cart.subtotalOf('B'), 740);
    expect(cart.subtotalOf('K'), 1400);
    expect(cart.subtotal, 2140);
    expect(cart.count, 4);
  });

  test('a saved two-shop cart comes back the same', () {
    final cart = Cart(lines: [line('a', 'B', 500, 1), line('b', 'K', 1400, 3)]);
    final back = Cart.fromJson(cart.toJson());
    expect(back.shopIds, ['B', 'K']);
    expect(back.linesOf('K').single.quantity, 3);
    expect(back.shops.last.name, 'Shop K');
  });

  test('a cart saved by v1.5, with the shop on the cart, opens correctly', () {
    final back = Cart.fromJson({
      'restaurantId': 'R1',
      'restaurantName': 'Burger Point',
      'lines': [
        {'id': 'a', 'name': 'Zinger', 'price': 550, 'qty': 2, 'img': null},
        {'id': 'b', 'name': 'Cola', 'price': 120, 'qty': 1, 'img': null},
      ],
    });
    expect(back.shopIds, ['R1']);
    expect(back.shops.single.name, 'Burger Point');
    expect(back.subtotal, 1220);
  });
}
