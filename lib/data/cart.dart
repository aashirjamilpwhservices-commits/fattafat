import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Most of one item per order. main() points it at the admin's setting.
final maxQuantityProvider = Provider<int>((ref) => StoreStatus.defaultMaxQuantity);

/// Set in main() before runApp.
late SharedPreferences prefs;

class CartLine {
  const CartLine({
    required this.menuItemId,
    required this.name,
    required this.price,
    required this.quantity,
    this.imageUrl,
    this.unitLabel,
    this.oldPrice,
    this.unavailable = false,
  });

  final String menuItemId;
  final String name;
  final num price;
  final int quantity;
  final String? imageUrl;

  /// Such as "1 kg" or "Set of 6".
  final String? unitLabel;

  /// Set when the price changed since the item was added.
  final num? oldPrice;

  /// Set when the item is no longer available.
  final bool unavailable;

  num get lineTotal => price * quantity;

  CartLine copyWith({
    int? quantity,
    num? price,
    num? oldPrice,
    bool clearOld = false,
    bool? unavailable,
    String? name,
    String? imageUrl,
    String? unitLabel,
  }) => CartLine(
    menuItemId: menuItemId,
    name: name ?? this.name,
    price: price ?? this.price,
    quantity: quantity ?? this.quantity,
    imageUrl: imageUrl ?? this.imageUrl,
    unitLabel: unitLabel ?? this.unitLabel,
    oldPrice: clearOld ? null : (oldPrice ?? this.oldPrice),
    unavailable: unavailable ?? this.unavailable,
  );

  Map<String, dynamic> toJson() => {
    'id': menuItemId,
    'name': name,
    'price': price,
    'qty': quantity,
    'img': imageUrl,
    'unit': unitLabel,
  };

  factory CartLine.fromJson(Map<String, dynamic> j) => CartLine(
    menuItemId: j['id'] as String,
    name: j['name'] as String,
    price: j['price'] as num,
    quantity: j['qty'] as int,
    imageUrl: j['img'] as String?,
    unitLabel: j['unit'] as String?,
  );
}

class Cart {
  const Cart({this.restaurantId, this.restaurantName, this.lines = const [], this.version = 0});

  final String? restaurantId;
  final String? restaurantName;
  final List<CartLine> lines;

  /// Changes whenever the contents change, so checkout knows to make a new client_ref.
  final int version;

  bool get isEmpty => lines.isEmpty;
  int get count => lines.fold(0, (a, l) => a + l.quantity);
  num get subtotal => lines.fold<num>(0, (a, l) => a + l.lineTotal);
  bool get hasProblems => lines.any((l) => l.unavailable);
  bool get hasChanges => lines.any((l) => l.unavailable || l.oldPrice != null);

  int quantityOf(String id) => lines.where((l) => l.menuItemId == id).fold(0, (a, l) => a + l.quantity);

  Map<String, dynamic> toJson() => {
    'restaurantId': restaurantId,
    'restaurantName': restaurantName,
    'lines': lines.map((l) => l.toJson()).toList(),
  };

  factory Cart.fromJson(Map<String, dynamic> j) => Cart(
    restaurantId: j['restaurantId'] as String?,
    restaurantName: j['restaurantName'] as String?,
    lines: ((j['lines'] as List?) ?? const []).map((e) => CartLine.fromJson(e as Map<String, dynamic>)).toList(),
  );
}

class CartNotifier extends Notifier<Cart> {
  static const _key = 'ff_cart';

  @override
  Cart build() {
    final raw = prefs.getString(_key);
    if (raw == null) return const Cart();
    try {
      return Cart.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const Cart();
    }
  }

  void _set(Cart c, {bool bump = true}) {
    state = Cart(
      restaurantId: c.lines.isEmpty ? null : c.restaurantId,
      restaurantName: c.lines.isEmpty ? null : c.restaurantName,
      lines: c.lines,
      version: bump ? state.version + 1 : state.version,
    );
    prefs.setString(_key, jsonEncode(state.toJson()));
  }

  /// True when adding from [restaurantId] would replace the current cart.
  bool conflictsWith(String restaurantId) =>
      !state.isEmpty && state.restaurantId != null && state.restaurantId != restaurantId;

  /// Most of one item per order, set by the admin.
  int get maxQuantity => ref.read(maxQuantityProvider);

  void add(MenuItem item, {required String restaurantId, required String restaurantName}) {
    final base = conflictsWith(restaurantId) ? const Cart() : state;
    final lines = [...base.lines];
    final i = lines.indexWhere((l) => l.menuItemId == item.id);
    if (i >= 0) {
      if (lines[i].quantity >= maxQuantity) return;
      lines[i] = lines[i].copyWith(quantity: lines[i].quantity + 1);
    } else {
      lines.add(
        CartLine(
          menuItemId: item.id,
          name: item.name,
          price: item.price,
          quantity: 1,
          imageUrl: item.imageUrl,
          unitLabel: item.unitLabel,
        ),
      );
    }
    _set(Cart(restaurantId: restaurantId, restaurantName: restaurantName, lines: lines));
  }

  void setQuantity(String id, int qty) {
    final lines = [
      for (final l in state.lines)
        if (l.menuItemId == id) l.copyWith(quantity: qty.clamp(1, maxQuantity)) else l,
    ];
    _set(Cart(restaurantId: state.restaurantId, restaurantName: state.restaurantName, lines: lines));
  }

  /// Removes a line and returns it with its position, for Undo.
  (CartLine, int)? remove(String id) {
    final i = state.lines.indexWhere((l) => l.menuItemId == id);
    if (i < 0) return null;
    final removed = state.lines[i];
    final lines = [...state.lines]..removeAt(i);
    final keepName = state.restaurantName;
    final keepId = state.restaurantId;
    _set(Cart(restaurantId: keepId, restaurantName: keepName, lines: lines));
    _lastRestaurant = (keepId, keepName);
    return (removed, i);
  }

  (String?, String?) _lastRestaurant = (null, null);

  void restore(CartLine line, int index) {
    final lines = [...state.lines];
    lines.insert(index.clamp(0, lines.length), line);
    _set(
      Cart(
        restaurantId: state.restaurantId ?? _lastRestaurant.$1,
        restaurantName: state.restaurantName ?? _lastRestaurant.$2,
        lines: lines,
      ),
    );
  }

  void clear() => _set(const Cart());

  /// Reloads prices and availability. Marks what changed.
  void applyFresh(List<MenuItem> fresh) {
    final byId = {for (final m in fresh) m.id: m};
    var changed = false;
    final lines = <CartLine>[];
    for (final l in state.lines) {
      final m = byId[l.menuItemId];
      if (m == null || !m.isAvailable) {
        if (!l.unavailable) changed = true;
        lines.add(l.copyWith(unavailable: true));
      } else if (m.price != l.price) {
        changed = true;
        lines.add(
          l.copyWith(
            price: m.price,
            oldPrice: l.price,
            unavailable: false,
            name: m.name,
            imageUrl: m.imageUrl,
            unitLabel: m.unitLabel,
          ),
        );
      } else {
        lines.add(l.copyWith(unavailable: false, name: m.name, imageUrl: m.imageUrl, unitLabel: m.unitLabel));
      }
    }
    _set(
      Cart(restaurantId: state.restaurantId, restaurantName: state.restaurantName, lines: lines),
      bump: changed,
    );
  }
}

final cartProvider = NotifierProvider<CartNotifier, Cart>(CartNotifier.new);

/// Checkout details remembered in the browser.
class SavedDetails {
  const SavedDetails({this.name = '', this.phone = '', this.areaId, this.address = '', this.landmark = ''});
  final String name;
  final String phone;
  final String? areaId;
  final String address;
  final String landmark;

  static const key = 'ff_details';

  static SavedDetails load() {
    final raw = prefs.getString(key);
    if (raw == null) return const SavedDetails();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return SavedDetails(
        name: (j['name'] as String?) ?? '',
        phone: (j['phone'] as String?) ?? '',
        areaId: j['areaId'] as String?,
        address: (j['address'] as String?) ?? '',
        landmark: (j['landmark'] as String?) ?? '',
      );
    } catch (_) {
      return const SavedDetails();
    }
  }

  Future<void> save() => prefs.setString(
    key,
    jsonEncode({'name': name, 'phone': phone, 'areaId': areaId, 'address': address, 'landmark': landmark}),
  );
}

/// Ordering for someone else: kept only in memory for the order being placed,
/// so leaving checkout and coming back keeps it, and the next order starts
/// without it.
class ReceiverDraft {
  const ReceiverDraft({this.on = false, this.name = '', this.phone = ''});
  final bool on;
  final String name;
  final String phone;
}

class ReceiverDraftNotifier extends Notifier<ReceiverDraft> {
  @override
  ReceiverDraft build() => const ReceiverDraft();

  void set(ReceiverDraft d) => state = d;
  void clear() => state = const ReceiverDraft();
}

final receiverDraftProvider = NotifierProvider<ReceiverDraftNotifier, ReceiverDraft>(ReceiverDraftNotifier.new);
