import '../widgets/status_chip.dart';

num _n(Object? v) => v is num ? v : num.parse('$v');
num? _nn(Object? v) => v == null ? null : _n(v);
double _d(Object? v) => v is num ? v.toDouble() : double.parse('$v');
DateTime? _dt(Object? v) => v == null ? null : DateTime.parse('$v');

/// Whether customers can order now. Closed wins over no rider.
enum Ordering {
  open,

  /// The Store open switch is on, but it is outside the hours.
  closedByHours,

  /// The admin switched the store off. Nobody knows when it opens again.
  closedByHand,

  /// Open, but no rider: customers can look and fill the cart, not check out.
  noRider;

  bool get canOrder => this == open;
  bool get closed => this == closedByHours || this == closedByHand;
}

class StoreStatus {
  const StoreStatus({
    required this.isOpen,
    required this.opensAt,
    required this.closesAt,
    required this.minOrder,
    required this.contactNumber,
    required this.openNow,
    this.hubLat = defaultHubLat,
    this.hubLng = defaultHubLng,
    this.radiusKm = 5,
    this.riderAvailable = true,
    this.riderOffMessage = '',
    this.maxQuantity = defaultMaxQuantity,
    this.hasMaxQuantity = false,
    this.rates = Rates.defaults,
  });

  /// What customers pay and the limits, set on the admin Rates page (v2.0).
  final Rates rates;

  /// Most of one item per order, until the admin sets another number.
  static const defaultMaxQuantity = 100;

  /// Most of one item per order (`settings.max_quantity`).
  final int maxQuantity;

  /// False before the v1.2 database update adds the setting.
  final bool hasMaxQuantity;

  /// Talagang center, the default hub.
  static const defaultHubLat = 32.9277, defaultHubLng = 72.4156;

  final double hubLat;
  final double hubLng;
  final num radiusKm;
  final bool riderAvailable;
  final String riderOffMessage;
  final bool isOpen;
  final String opensAt;
  final String closesAt;
  final num minOrder;
  final String contactNumber;
  final bool openNow;

  /// The one rule every page uses to say whether customers can order now.
  Ordering get ordering => !isOpen
      ? Ordering.closedByHand
      : !openNow
      ? Ordering.closedByHours
      : !riderAvailable
      ? Ordering.noRider
      : Ordering.open;

  /// Fields the Settings screen edits.
  List<Object?> get settingsFields => [
    opensAt.substring(0, 5),
    closesAt.substring(0, 5),
    minOrder,
    contactNumber,
    maxQuantity,
  ];

  /// Fields the Delivery area screen edits.
  List<Object?> get areaFields => [radiusKm, hubLat, hubLng, riderOffMessage];

  factory StoreStatus.fromJson(Map<String, dynamic> j) => StoreStatus(
    isOpen: j['is_open'] as bool,
    opensAt: j['opens_at'] as String,
    closesAt: j['closes_at'] as String,
    minOrder: _n(j['min_order']),
    contactNumber: j['contact_number'] as String,
    // settings.closed_message stays in the database, unused (v1.5).
    openNow: (j['open_now'] as bool?) ?? false,
    hubLat: j['hub_lat'] == null ? defaultHubLat : _d(j['hub_lat']),
    hubLng: j['hub_lng'] == null ? defaultHubLng : _d(j['hub_lng']),
    radiusKm: j['delivery_radius_km'] == null ? 5 : _n(j['delivery_radius_km']),
    riderAvailable: (j['rider_available'] as bool?) ?? true,
    riderOffMessage: (j['rider_off_message'] as String?) ?? '',
    maxQuantity: (j['max_quantity'] as num?)?.toInt() ?? defaultMaxQuantity,
    hasMaxQuantity: j.containsKey('max_quantity'),
    rates: Rates.fromJson(j),
  );

  /// Used only until settings load. No number here: contactNumberProvider remembers the last one.
  static const fallback = StoreStatus(
    isOpen: false,
    opensAt: '18:00:00',
    closesAt: '22:00:00',
    minOrder: 0,
    contactNumber: '',
    openNow: false,
  );
}

/// Customer rates and limits from `settings` (v2.0). Before the v2.0 database update
/// they are missing, and the database defaults are used.
class Rates {
  const Rates({
    this.roadFactor = 1.3,
    this.feeBase = 80,
    this.feePerKm = 25,
    this.extraShopFee = 60,
    this.maxShops = 2,
    this.maxShopGapKm = 2,
    this.parcelOn = true,
    this.parcelBase = 80,
    this.parcelPerKm = 25,
    this.errandOn = true,
    this.errandBase = 80,
    this.errandPerKm = 25,
    this.errandServiceFee = 30,
    this.errandMax = 3000,
    this.errandAdvanceOver = 1000,
    this.loaded = false,
  });
  static const defaults = Rates();

  final num roadFactor, feeBase, feePerKm, extraShopFee, maxShopGapKm;
  final int maxShops;
  final bool parcelOn, errandOn;
  final num parcelBase, parcelPerKm, errandBase, errandPerKm, errandServiceFee, errandMax, errandAdvanceOver;

  /// False until the v2.0 database update adds the columns.
  final bool loaded;

  factory Rates.fromJson(Map<String, dynamic> j) {
    if (!j.containsKey('fee_base')) return defaults;
    return Rates(
      roadFactor: _n(j['road_factor']),
      feeBase: _n(j['fee_base']),
      feePerKm: _n(j['fee_per_km']),
      extraShopFee: _n(j['extra_shop_fee']),
      maxShops: (j['max_shops'] as num).toInt(),
      maxShopGapKm: _n(j['max_shop_gap_km']),
      parcelOn: j['parcel_on'] as bool,
      parcelBase: _n(j['parcel_base']),
      parcelPerKm: _n(j['parcel_per_km']),
      errandOn: j['errand_on'] as bool,
      errandBase: _n(j['errand_base']),
      errandPerKm: _n(j['errand_per_km']),
      errandServiceFee: _n(j['errand_service_fee']),
      errandMax: _n(j['errand_max']),
      errandAdvanceOver: _n(j['errand_advance_over']),
      loaded: true,
    );
  }

  Map<String, Object?> toJson() => {
    'road_factor': roadFactor,
    'fee_base': feeBase,
    'fee_per_km': feePerKm,
    'extra_shop_fee': extraShopFee,
    'max_shops': maxShops,
    'max_shop_gap_km': maxShopGapKm,
    'parcel_on': parcelOn,
    'parcel_base': parcelBase,
    'parcel_per_km': parcelPerKm,
    'errand_on': errandOn,
    'errand_base': errandBase,
    'errand_per_km': errandPerKm,
    'errand_service_fee': errandServiceFee,
    'errand_max': errandMax,
    'errand_advance_over': errandAdvanceOver,
  };
}

/// What the rider earns (`rider_rates`, admin only).
class RiderRates {
  const RiderRates({this.perOrder = 40, this.perKm = 15, this.extraShop = 20});
  final num perOrder, perKm, extraShop;

  factory RiderRates.fromJson(Map<String, dynamic> j) =>
      RiderRates(perOrder: _n(j['per_order']), perKm: _n(j['per_km']), extraShop: _n(j['extra_shop']));

  Map<String, Object?> toJson() => {'per_order': perOrder, 'per_km': perKm, 'extra_shop': extraShop};
}

/// One example on the Rates page: what the customer pays, what the rider gets, what is left.
class RatePreview {
  const RatePreview({required this.fee, required this.rider});
  final num fee;
  final num rider;
  num get left => fee - rider;
  factory RatePreview.fromJson(Map<String, dynamic> j) => RatePreview(fee: _n(j['fee']), rider: _n(j['rider']));
}

/// `location_check`: inside the city circle or not, and the straight distance from the office.
class LocationCheck {
  const LocationCheck({required this.ok, this.distanceKm, this.radiusKm, this.reason});
  final bool ok;
  final num? distanceKm;
  final num? radiusKm;
  final String? reason;
  factory LocationCheck.fromJson(Map<String, dynamic> j) => LocationCheck(
    ok: j['ok'] == true,
    distanceKm: _nn(j['distance_km']),
    radiusKm: _nn(j['radius_km']),
    reason: j['reason'] as String?,
  );
}

class Area {
  const Area({
    required this.id,
    required this.name,
    required this.deliveryFee,
    this.isActive = true,
    this.sortOrder = 0,
  });
  final String id;
  final String name;
  final num deliveryFee;
  final bool isActive;
  final int sortOrder;

  factory Area.fromJson(Map<String, dynamic> j) => Area(
    id: j['id'] as String,
    name: j['name'] as String,
    deliveryFee: _n(j['delivery_fee']),
    isActive: (j['is_active'] as bool?) ?? true,
    sortOrder: (j['sort_order'] as int?) ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'delivery_fee': deliveryFee,
    'is_active': isActive,
    'sort_order': sortOrder,
  };
}

/// A restaurant as customers see it (restaurant_list view).
class RestaurantSummary {
  const RestaurantSummary({
    required this.id,
    required this.name,
    required this.imageUrl,
    required this.opensAt,
    required this.closesAt,
    required this.etaMinutes,
    required this.sortOrder,
    required this.openNow,
    this.storeTypeId,
    this.storeType,
    this.storeTypeIcon,
  });
  final String? storeTypeId;
  final String? storeType;
  final String? storeTypeIcon;
  final String id;
  final String name;
  final String? imageUrl;
  final String opensAt;
  final String closesAt;
  final int etaMinutes;
  final int sortOrder;
  final bool openNow;

  factory RestaurantSummary.fromJson(Map<String, dynamic> j) => RestaurantSummary(
    id: j['id'] as String,
    name: j['name'] as String,
    imageUrl: j['image_url'] as String?,
    opensAt: j['opens_at'] as String,
    closesAt: j['closes_at'] as String,
    etaMinutes: j['eta_minutes'] as int,
    sortOrder: (j['sort_order'] as int?) ?? 0,
    openNow: (j['open_now'] as bool?) ?? false,
    storeTypeId: j['store_type_id'] as String?,
    storeType: j['store_type'] as String?,
    storeTypeIcon: j['store_type_icon'] as String?,
  );
}

/// Full restaurant row (admin).
class Restaurant {
  const Restaurant({
    required this.id,
    required this.name,
    this.phone,
    this.imageUrl,
    required this.opensAt,
    required this.closesAt,
    required this.etaMinutes,
    required this.isOpen,
    required this.isActive,
    required this.sortOrder,
    this.storeTypeId,
    this.lat,
    this.lng,
    this.radiusKm,
    this.extraFee = 0,
  });
  final String? storeTypeId;

  /// The shop's pin (v2.0). Null: the office location is used.
  final double? lat;
  final double? lng;

  /// How far it delivers. Null: the city radius.
  final num? radiusKm;

  /// Added to its delivery fee, for shops far from the office.
  final num extraFee;
  bool get hasPin => lat != null && lng != null;
  final String id;
  final String name;
  final String? phone;
  final String? imageUrl;
  final String opensAt;
  final String closesAt;
  final int etaMinutes;
  final bool isOpen;
  final bool isActive;
  final int sortOrder;

  /// Fields the shop form edits.
  List<Object?> get editFields => [
    name,
    storeTypeId,
    phone,
    imageUrl,
    opensAt,
    closesAt,
    etaMinutes,
    isOpen,
    isActive,
    sortOrder,
    lat,
    lng,
    radiusKm,
    extraFee,
  ];

  factory Restaurant.fromJson(Map<String, dynamic> j) => Restaurant(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String?,
    imageUrl: j['image_url'] as String?,
    opensAt: j['opens_at'] as String,
    closesAt: j['closes_at'] as String,
    etaMinutes: j['eta_minutes'] as int,
    isOpen: j['is_open'] as bool,
    isActive: j['is_active'] as bool,
    sortOrder: (j['sort_order'] as int?) ?? 0,
    storeTypeId: j['store_type_id'] as String?,
    lat: j['lat'] == null ? null : _d(j['lat']),
    lng: j['lng'] == null ? null : _d(j['lng']),
    radiusKm: _nn(j['radius_km']),
    extraFee: _nn(j['extra_fee']) ?? 0,
  );
}

class Category {
  const Category({required this.id, required this.restaurantId, required this.name, required this.sortOrder});
  final String id;
  final String restaurantId;
  final String name;
  final int sortOrder;

  factory Category.fromJson(Map<String, dynamic> j) => Category(
    id: j['id'] as String,
    restaurantId: j['restaurant_id'] as String,
    name: j['name'] as String,
    sortOrder: (j['sort_order'] as int?) ?? 0,
  );
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.categoryId,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    required this.isAvailable,
    required this.sortOrder,
    this.unitLabel,
    this.isFeatured = false,
    this.oldPrice,
    this.isDraft = false,
  });
  final String? unitLabel;
  final bool isFeatured;

  /// Shown crossed out while it is above [price] (v2.0 deals).
  final num? oldPrice;

  /// Drafts are never shown to customers (the database hides them too).
  final bool isDraft;

  num? get dealPrice => oldPrice != null && oldPrice! > price ? oldPrice : null;
  final String id;
  final String categoryId;
  final String name;
  final String? description;
  final num price;
  final String? imageUrl;
  final bool isAvailable;
  final int sortOrder;

  /// Fields the item form edits.
  List<Object?> get editFields => [
    name,
    price,
    description,
    imageUrl,
    isAvailable,
    unitLabel,
    isFeatured,
    categoryId,
    oldPrice,
    isDraft,
  ];

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
    id: j['id'] as String,
    categoryId: j['category_id'] as String,
    name: j['name'] as String,
    description: j['description'] as String?,
    price: _n(j['price']),
    imageUrl: j['image_url'] as String?,
    isAvailable: j['is_available'] as bool,
    sortOrder: (j['sort_order'] as int?) ?? 0,
    unitLabel: j['unit_label'] as String?,
    isFeatured: (j['is_featured'] as bool?) ?? false,
    oldPrice: _nn(j['old_price']),
    isDraft: (j['is_draft'] as bool?) ?? false,
  );
}

/// One row of `find_items`: an item with its shop, for Home, the items page and search.
class FoundItem {
  const FoundItem({
    required this.id,
    required this.name,
    this.description,
    required this.price,
    this.oldPrice,
    this.unitLabel,
    this.imageUrl,
    required this.category,
    required this.shopId,
    required this.shopName,
    this.storeTypeId,
    this.storeTypeIcon,
    required this.shopOpen,
  });
  final String id;
  final String name;
  final String? description;
  final num price;
  final num? oldPrice;
  final String? unitLabel;
  final String? imageUrl;
  final String category;
  final String shopId;
  final String shopName;
  final String? storeTypeId;
  final String? storeTypeIcon;
  final bool shopOpen;

  factory FoundItem.fromJson(Map<String, dynamic> j) => FoundItem(
    id: j['id'] as String,
    name: j['name'] as String,
    description: j['description'] as String?,
    price: _n(j['price']),
    oldPrice: _nn(j['old_price']),
    unitLabel: j['unit_label'] as String?,
    imageUrl: j['image_url'] as String?,
    category: (j['category'] as String?) ?? '',
    shopId: j['shop_id'] as String,
    shopName: (j['shop_name'] as String?) ?? '',
    storeTypeId: j['store_type_id'] as String?,
    storeTypeIcon: j['store_type_icon'] as String?,
    shopOpen: (j['shop_open'] as bool?) ?? false,
  );

  /// For the cart, which keeps what the customer saw.
  MenuItem get asMenuItem => MenuItem(
    id: id,
    categoryId: '',
    name: name,
    description: description,
    price: price,
    imageUrl: imageUrl,
    isAvailable: true,
    sortOrder: 0,
    unitLabel: unitLabel,
    oldPrice: oldPrice,
  );
}

/// One row of `nearby_shops`: a shop that delivers to the saved location, with its own fee.
class NearbyShop {
  const NearbyShop({required this.id, this.distanceKm, this.fee});
  final String id;
  final num? distanceKm;

  /// Null without a location.
  final num? fee;

  factory NearbyShop.fromJson(Map<String, dynamic> j) =>
      NearbyShop(id: j['id'] as String, distanceKm: _nn(j['distance_km']), fee: _nn(j['fee']));
}

/// The item sheet: one item with its shop.
class ItemWithShop {
  const ItemWithShop({required this.item, required this.shop});
  final MenuItem item;
  final RestaurantSummary shop;
}

/// One shop of an order (v2.0: an order can have items from two shops).
class OrderStore {
  const OrderStore({
    required this.id,
    required this.name,
    this.restaurantId,
    this.position = 1,
    this.subtotal = 0,
    this.cancelled = false,
    this.cancelReason,
    this.pickedAt,
  });
  final String id;
  final String name;

  /// Empty once the shop was deleted.
  final String? restaurantId;

  /// Pickup order for the rider.
  final int position;
  final num subtotal;

  /// This shop couldn't deliver: its items are crossed out, the rest of the order goes on.
  final bool cancelled;
  final String? cancelReason;
  final DateTime? pickedAt;
  bool get picked => pickedAt != null;

  /// From order_stores rows, or from track_order (picked is a yes or no there).
  factory OrderStore.fromJson(Map<String, dynamic> j) => OrderStore(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    restaurantId: j['restaurant_id'] as String?,
    position: (j['position'] as num?)?.toInt() ?? 1,
    subtotal: _nn(j['subtotal']) ?? 0,
    cancelled: j['status'] == 'cancelled',
    cancelReason: j['cancel_reason'] as String?,
    pickedAt: j['picked'] == true ? DateTime.fromMillisecondsSinceEpoch(0) : _dt(j['picked_at']),
  );
}

/// The shops of an order in pickup order.
List<OrderStore> _stores(Object? raw) =>
    ((raw as List?) ?? const []).map((e) => OrderStore.fromJson(Map<String, dynamic>.from(e as Map))).toList()
      ..sort((a, b) => a.position.compareTo(b.position));

class OrderItem {
  const OrderItem({
    required this.name,
    required this.price,
    required this.quantity,
    this.menuItemId,
    this.unitLabel,
    this.storeId,
  });

  /// The order_stores row this item belongs to; empty for orders before v2.0 part 2.
  final String? storeId;
  final String? unitLabel;
  final String? menuItemId;
  final String name;
  final num price;
  final int quantity;

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
    menuItemId: j['menu_item_id'] as String?,
    name: j['name'] as String,
    price: _n(j['price']),
    quantity: j['quantity'] as int,
    unitLabel: j['unit_label'] as String?,
    storeId: (j['order_store_id'] ?? j['store_id']) as String?,
  );
}

/// A parcel or an errand as the order pages show it (v2.0 section 6), for orders and tracked
/// orders alike. Shop orders keep the defaults.
class RunInfo {
  const RunInfo({
    this.kind = 'shop',
    this.what,
    this.goodsLimit,
    this.goodsActual,
    this.receiptUrl,
    this.advanceRequired = false,
    this.advanceAmount = 0,
    this.advancePaid = false,
    this.pickedAt,
  });

  /// shop, parcel or errand.
  final String kind;

  /// What to carry, or what to buy.
  final String? what;

  /// Errand: the most to spend, and what the receipt said.
  final num? goodsLimit;
  final num? goodsActual;
  final String? receiptUrl;

  /// Errand: the customer pays for the items first.
  final bool advanceRequired;
  final num advanceAmount;
  final bool advancePaid;

  /// The parcel was picked up, or the items were bought.
  final DateTime? pickedAt;

  bool get isParcel => kind == 'parcel';
  bool get isErrand => kind == 'errand';
  bool get isShop => kind == 'shop';

  /// Payment first was asked and hasn't arrived yet.
  bool get waitingForPayment => isErrand && advanceRequired && !advancePaid;

  static const shop = RunInfo();

  factory RunInfo.fromJson(Map<String, dynamic> j) => RunInfo(
    kind: (j['kind'] as String?) ?? 'shop',
    what: j['what'] as String?,
    goodsLimit: _nn(j['goods_limit']),
    goodsActual: _nn(j['goods_actual']),
    receiptUrl: j['receipt_url'] as String?,
    advanceRequired: j['advance_required'] == true,
    advanceAmount: _nn(j['advance_amount']) ?? 0,
    advancePaid: j['advance_paid'] == true || j['advance_paid_at'] != null,
    pickedAt: _dt(j['picked_at']),
  );
}

/// What the order pages need to know about shops, for orders and tracked orders alike.
mixin OrderShops {
  List<OrderStore> get stores;
  List<OrderItem> get items;

  /// More than one shop: items are shown under each shop's name.
  bool get manyShops => stores.length > 1;

  List<OrderItem> itemsOf(OrderStore s) => [
    for (final i in items)
      if (i.storeId == s.id) i,
  ];

  /// The shop of an item, when known.
  OrderStore? storeOf(OrderItem i) => stores.where((s) => s.id == i.storeId).firstOrNull;
}

class Order with OrderShops {
  const Order({
    required this.id,
    required this.orderNumber,
    required this.trackingToken,
    required this.userId,
    required this.restaurantId,
    required this.restaurantName,
    required this.etaMinutes,
    required this.areaName,
    required this.status,
    required this.customerName,
    required this.customerPhone,
    required this.address,
    this.landmark,
    this.lat,
    this.lng,
    this.note,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    this.cancelReason,
    this.confirmedAt,
    this.outAt,
    this.deliveredAt,
    this.cancelledAt,
    required this.createdAt,
    this.items = const [],
    this.admin,
    this.distanceKm,
    this.customerReceivedAt,
    this.review,
    this.accountEmail,
    this.notReceivedAt,
    this.notReceivedNote,
    this.receiverName,
    this.receiverPhone,
    this.cancelledBy,
    this.stores = const [],
    this.kind = 'shop',
    this.source = 'app',
    this.tripKm,
    this.officeKm,
    this.feeParts = const {},
    this.run = RunInfo.shop,
    this.pickupLat,
    this.pickupLng,
    this.pickupAddress,
    this.pickupName,
    this.pickupPhone,
    this.payer,
    this.advancePaidAt,
  });

  /// Parcel and errand details; shop orders keep the defaults.
  final RunInfo run;

  /// Parcel: where it is picked up. Errand: the shop chosen on the map, if any.
  final double? pickupLat;
  final double? pickupLng;
  final String? pickupAddress;
  final String? pickupName;
  final String? pickupPhone;

  /// Parcel: sender (pays at pickup) or receiver (pays at delivery).
  final String? payer;
  final DateTime? advancePaidAt;

  /// shop, parcel or errand (v2.0).
  final String kind;

  /// app, or phone when the admin typed it in.
  final String source;
  bool get byPhone => source == 'phone';

  /// Road distances: what the customer pays for, and from the office to the first stop.
  final num? tripKm;
  final num? officeKm;

  /// The rates used when the order was placed: base, per_km, km, shop_extra, extra_shops,
  /// extra_shop_fee, set_by_hand. New rates never change an old order.
  final Map<String, dynamic> feeParts;

  @override
  final List<OrderStore> stores;

  /// Ordering for someone else: who receives and pays. The person who
  /// ordered stays the customer (calls, tracking link, Find my order).
  final String? receiverName;
  final String? receiverPhone;
  bool get forSomeoneElse => receiverName != null && receiverPhone != null;

  /// 'customer' or 'admin' once cancelled.
  final String? cancelledBy;
  bool get cancelledByCustomer => status == OrderStatus.cancelled && cancelledBy == 'customer';

  /// Set when the customer says a delivered order didn't arrive, until solved.
  final DateTime? notReceivedAt;
  final String? notReceivedNote;
  bool get reportedNotReceived => notReceivedAt != null;

  final num? distanceKm;
  final DateTime? customerReceivedAt;
  final String? accountEmail;

  final String id;
  final String orderNumber;
  final String trackingToken;
  final String userId;

  /// Empty once the shop was deleted. The order keeps the shop's name.
  final String? restaurantId;
  final String restaurantName;
  final int etaMinutes;
  final String areaName;
  final OrderStatus status;
  final String customerName;
  final String customerPhone;
  final String address;
  final String? landmark;
  final double? lat;
  final double? lng;
  final String? note;
  final num subtotal;
  final num deliveryFee;
  final num total;
  final String? cancelReason;
  final DateTime? confirmedAt;
  final DateTime? outAt;
  final DateTime? deliveredAt;
  final DateTime? cancelledAt;
  final DateTime createdAt;
  @override
  final List<OrderItem> items;
  final OrderAdmin? admin;

  /// Over Rs 10,000, or more than 20 of one item: confirm carefully by phone.
  bool get isLarge => total > 10000 || items.any((i) => i.quantity > 20);

  /// The customer's review of FattaFat, if they left one.
  final OrderReview? review;

  bool get confirmedByCustomer => customerReceivedAt != null;

  int get itemCount => items.fold(0, (a, b) => a + b.quantity);

  Map<OrderStatus, DateTime?> get times => {
    OrderStatus.placed: createdAt,
    OrderStatus.confirmed: confirmedAt,
    OrderStatus.outForDelivery: outAt,
    OrderStatus.delivered: deliveredAt,
  };

  factory Order.fromJson(Map<String, dynamic> j) {
    final adminRaw = j['order_admin'];
    final adminJson = adminRaw is List ? (adminRaw.isEmpty ? null : adminRaw.first) : adminRaw;
    final reviewRaw = j['order_reviews'];
    final reviewJson = reviewRaw is List ? (reviewRaw.isEmpty ? null : reviewRaw.first) : reviewRaw;
    return Order(
      id: j['id'] as String,
      orderNumber: j['order_number'] as String,
      trackingToken: j['tracking_token'] as String,
      userId: j['user_id'] as String,
      restaurantId: j['restaurant_id'] as String?,
      restaurantName: j['restaurant_name'] as String,
      etaMinutes: j['eta_minutes'] as int,
      areaName: j['area_name'] as String,
      status: OrderStatus.parse(j['status'] as String),
      customerName: j['customer_name'] as String,
      customerPhone: j['customer_phone'] as String,
      address: j['address'] as String,
      landmark: j['landmark'] as String?,
      lat: (j['lat'] as num?)?.toDouble(),
      lng: (j['lng'] as num?)?.toDouble(),
      note: j['note'] as String?,
      subtotal: _n(j['subtotal']),
      deliveryFee: _n(j['delivery_fee']),
      total: _n(j['total']),
      cancelReason: j['cancel_reason'] as String?,
      confirmedAt: _dt(j['confirmed_at']),
      outAt: _dt(j['out_at']),
      deliveredAt: _dt(j['delivered_at']),
      cancelledAt: _dt(j['cancelled_at']),
      createdAt: DateTime.parse(j['created_at'] as String),
      items: ((j['order_items'] as List?) ?? const [])
          .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      admin: adminJson == null ? null : OrderAdmin.fromJson(adminJson as Map<String, dynamic>),
      review: reviewJson == null ? null : OrderReview.fromJson(reviewJson as Map<String, dynamic>),
      distanceKm: _nn(j['distance_km']),
      customerReceivedAt: _dt(j['customer_received_at']),
      accountEmail: j['account_email'] as String?,
      notReceivedAt: _dt(j['not_received_at']),
      notReceivedNote: j['not_received_note'] as String?,
      receiverName: j['receiver_name'] as String?,
      receiverPhone: j['receiver_phone'] as String?,
      cancelledBy: j['cancelled_by'] as String?,
      stores: _stores(j['order_stores']),
      kind: (j['kind'] as String?) ?? 'shop',
      source: (j['source'] as String?) ?? 'app',
      tripKm: _nn(j['trip_km']),
      officeKm: _nn(j['office_km']),
      feeParts: j['fee_parts'] is Map ? Map<String, dynamic>.from(j['fee_parts'] as Map) : const {},
      run: RunInfo.fromJson(j),
      pickupLat: (j['pickup_lat'] as num?)?.toDouble(),
      pickupLng: (j['pickup_lng'] as num?)?.toDouble(),
      pickupAddress: j['pickup_address'] as String?,
      pickupName: j['pickup_name'] as String?,
      pickupPhone: j['pickup_phone'] as String?,
      payer: j['parcel_payer'] as String?,
      advancePaidAt: _dt(j['advance_paid_at']),
    );
  }
}

/// A customer's review of FattaFat for one order. Seen only by the admin and that customer.
class OrderReview {
  const OrderReview({required this.orderId, required this.rating, this.comment, required this.createdAt});
  final String orderId;
  final int rating;
  final String? comment;
  final DateTime createdAt;

  factory OrderReview.fromJson(Map<String, dynamic> j) => OrderReview(
    orderId: j['order_id'] as String,
    rating: j['rating'] as int,
    comment: j['comment'] as String?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );
}

/// A review on the admin Reviews screen, with its order.
class ReviewRow {
  const ReviewRow({required this.review, required this.orderNumber, required this.customerName, required this.phone});
  final OrderReview review;
  final String orderNumber;
  final String customerName;
  final String phone;

  factory ReviewRow.fromJson(Map<String, dynamic> j) {
    final o = (j['orders'] as Map?) ?? const {};
    return ReviewRow(
      review: OrderReview.fromJson(j),
      orderNumber: (o['order_number'] as String?) ?? '',
      customerName: (o['customer_name'] as String?) ?? '',
      phone: (o['customer_phone'] as String?) ?? '',
    );
  }
}

class ReviewSummary {
  const ReviewSummary({required this.reviews, this.average});
  final int reviews;
  final num? average;
  static const empty = ReviewSummary(reviews: 0);

  factory ReviewSummary.fromJson(Map<String, dynamic> j) =>
      ReviewSummary(reviews: (j['reviews'] as num?)?.toInt() ?? 0, average: _nn(j['average']));
}

class OrderAdmin {
  const OrderAdmin({
    this.costPaid,
    this.riderCost,
    this.whyUs,
    this.adminNote,
    this.customerRating,
    this.customerReview,
    this.trackingSentAt,
    this.cashGiven,
    this.cashReturnedAt,
    this.advanceReturnedAt,
    this.loss,
  });

  /// Errand: office cash the rider took, and when what was left came back.
  final num? cashGiven;
  final DateTime? cashReturnedAt;

  /// A cancelled errand's advance, given back to the customer.
  final DateTime? advanceReturnedAt;

  /// Items nobody paid for (v2.0): counts against profit.
  final num? loss;

  /// When the admin sent the tracking link. Until then: "Tracking link not sent".
  final DateTime? trackingSentAt;
  final int? customerRating;
  final String? customerReview;
  final num? costPaid;
  final num? riderCost;
  final String? whyUs;
  final String? adminNote;

  factory OrderAdmin.fromJson(Map<String, dynamic> j) => OrderAdmin(
    costPaid: _nn(j['cost_paid']),
    riderCost: _nn(j['rider_cost']),
    whyUs: j['why_us'] as String?,
    adminNote: j['admin_note'] as String?,
    customerRating: j['customer_rating'] as int?,
    customerReview: j['customer_review'] as String?,
    trackingSentAt: _dt(j['tracking_sent_at']),
    cashGiven: _nn(j['cash_given']),
    cashReturnedAt: _dt(j['cash_returned_at']),
    advanceReturnedAt: _dt(j['advance_returned_at']),
    loss: _nn(j['loss']),
  );
}

/// What the public tracking link returns. No personal details.
class TrackedOrder with OrderShops {
  const TrackedOrder({
    required this.orderNumber,
    required this.status,
    required this.restaurantName,
    required this.etaMinutes,
    required this.subtotal,
    required this.deliveryFee,
    required this.total,
    required this.createdAt,
    this.confirmedAt,
    this.outAt,
    this.deliveredAt,
    this.cancelledAt,
    required this.items,
    this.stores = const [],
    this.kind = 'shop',
    this.run = RunInfo.shop,
  });

  @override
  final List<OrderStore> stores;
  final String kind;
  final RunInfo run;
  final String orderNumber;
  final OrderStatus status;
  final String restaurantName;
  final int etaMinutes;
  final num subtotal;
  final num deliveryFee;
  final num total;
  final DateTime createdAt;
  final DateTime? confirmedAt;
  final DateTime? outAt;
  final DateTime? deliveredAt;
  final DateTime? cancelledAt;
  @override
  final List<OrderItem> items;

  Map<OrderStatus, DateTime?> get times => {
    OrderStatus.placed: createdAt,
    OrderStatus.confirmed: confirmedAt,
    OrderStatus.outForDelivery: outAt,
    OrderStatus.delivered: deliveredAt,
  };

  factory TrackedOrder.fromJson(Map<String, dynamic> j) => TrackedOrder(
    orderNumber: j['order_number'] as String,
    status: OrderStatus.parse(j['status'] as String),
    restaurantName: j['restaurant_name'] as String,
    etaMinutes: j['eta_minutes'] as int,
    subtotal: _n(j['subtotal']),
    deliveryFee: _n(j['delivery_fee']),
    total: _n(j['total']),
    createdAt: DateTime.parse(j['created_at'] as String),
    confirmedAt: _dt(j['confirmed_at']),
    outAt: _dt(j['out_at']),
    deliveredAt: _dt(j['delivered_at']),
    cancelledAt: _dt(j['cancelled_at']),
    items: ((j['items'] as List?) ?? const []).map((e) => OrderItem.fromJson(e as Map<String, dynamic>)).toList(),
    stores: _stores(j['stores']),
    kind: (j['kind'] as String?) ?? 'shop',
    run: RunInfo.fromJson(j),
  );

  factory TrackedOrder.fromOrder(Order o) => TrackedOrder(
    orderNumber: o.orderNumber,
    status: o.status,
    restaurantName: o.restaurantName,
    etaMinutes: o.etaMinutes,
    subtotal: o.subtotal,
    deliveryFee: o.deliveryFee,
    total: o.total,
    createdAt: o.createdAt,
    confirmedAt: o.confirmedAt,
    outAt: o.outAt,
    deliveredAt: o.deliveredAt,
    cancelledAt: o.cancelledAt,
    items: o.items,
    stores: o.stores,
    kind: o.kind,
    run: o.run,
  );
}

class PlacedOrder {
  const PlacedOrder({required this.id, required this.orderNumber, required this.total, required this.trackingToken});
  final String id;
  final String orderNumber;
  final num total;
  final String trackingToken;

  factory PlacedOrder.fromJson(Map<String, dynamic> j) => PlacedOrder(
    id: j['id'] as String,
    orderNumber: j['order_number'] as String,
    total: _n(j['total']),
    trackingToken: j['tracking_token'] as String,
  );
}

class CustomerStat {
  const CustomerStat({
    required this.phone,
    required this.name,
    required this.orders,
    required this.deliveredOrders,
    required this.lastOrder,
    required this.isRepeat,
    this.staffRating,
    this.cancelledOrders = 0,
  });
  final String phone;
  final String name;
  final int orders;
  final int deliveredOrders;
  final DateTime lastOrder;
  final bool isRepeat;

  /// Average of the staff's private ratings of this customer.
  final num? staffRating;
  final int cancelledOrders;

  factory CustomerStat.fromJson(Map<String, dynamic> j) => CustomerStat(
    phone: j['customer_phone'] as String,
    name: j['name'] as String,
    orders: j['orders'] as int,
    deliveredOrders: j['delivered_orders'] as int,
    lastOrder: DateTime.parse(j['last_order'] as String),
    isRepeat: j['is_repeat'] as bool,
    staffRating: _nn(j['staff_rating']),
    cancelledOrders: (j['cancelled_orders'] as num?)?.toInt() ?? 0,
  );
}

class DailyReport {
  const DailyReport({
    required this.day,
    required this.orders,
    required this.delivered,
    required this.cancelled,
    required this.sales,
    required this.profit,
    required this.missingCosts,
    this.losses = 0,
  });

  /// Money lost on errands the customer didn't take (v2.0); already taken off [profit].
  final num losses;
  final DateTime day;
  final int orders;
  final int delivered;
  final int cancelled;
  final num sales;
  final num profit;
  final int missingCosts;

  factory DailyReport.fromJson(Map<String, dynamic> j) => DailyReport(
    day: DateTime.parse(j['day'] as String),
    orders: j['orders'] as int,
    delivered: j['delivered'] as int,
    cancelled: j['cancelled'] as int,
    sales: _n(j['sales']),
    profit: _n(j['profit']),
    missingCosts: j['missing_costs'] as int,
    losses: _nn(j['losses']) ?? 0,
  );
}

class ItemSale {
  const ItemSale({
    required this.day,
    required this.restaurantName,
    required this.itemName,
    required this.quantity,
    required this.sales,
  });
  final DateTime day;
  final String restaurantName;
  final String itemName;
  final int quantity;
  final num sales;

  factory ItemSale.fromJson(Map<String, dynamic> j) => ItemSale(
    day: DateTime.parse(j['day'] as String),
    restaurantName: j['restaurant_name'] as String,
    itemName: j['item_name'] as String,
    quantity: (j['quantity'] as num).toInt(),
    sales: _n(j['sales']),
  );
}

class AreaSale {
  const AreaSale({required this.day, required this.areaName, required this.orders, required this.sales});
  final DateTime day;
  final String areaName;
  final int orders;
  final num sales;

  factory AreaSale.fromJson(Map<String, dynamic> j) => AreaSale(
    day: DateTime.parse(j['day'] as String),
    areaName: j['area_name'] as String,
    orders: j['orders'] as int,
    sales: _n(j['sales']),
  );
}

class TestSummary {
  const TestSummary({
    required this.deliveredOrders,
    required this.customers,
    required this.repeatCustomers,
    required this.repeatRate,
  });
  final int deliveredOrders;
  final int customers;
  final int repeatCustomers;
  final num repeatRate;

  factory TestSummary.fromJson(Map<String, dynamic> j) => TestSummary(
    deliveredOrders: (j['delivered_orders'] as num).toInt(),
    customers: j['customers'] as int,
    repeatCustomers: j['repeat_customers'] as int,
    repeatRate: _n(j['repeat_rate']),
  );
}

/// What delivery_quote returns. [reason] is LOCATION_REQUIRED, OUT_OF_RANGE or RIDER_UNAVAILABLE.
class DeliveryQuote {
  const DeliveryQuote({required this.ok, this.reason, this.distanceKm, this.fee, this.radiusKm, this.riderOff = false});
  final bool ok;

  /// The location is inside the delivery area, but no rider is available now.
  final bool riderOff;
  final String? reason;
  final num? distanceKm;
  final num? fee;
  final num? radiusKm;

  factory DeliveryQuote.fromJson(Map<String, dynamic> j) => DeliveryQuote(
    ok: j['ok'] as bool,
    reason: j['reason'] as String?,
    distanceKm: _nn(j['distance_km']),
    fee: _nn(j['fee']),
    radiusKm: _nn(j['radius_km']),
  );
}

/// The delivery fee for the shops in the cart to one point, from `shop_quote` (v2.0).
/// The app shows these numbers; it never works a fee out itself.
/// What point_quote returns for Send a parcel and Buy for me (v2.0 section 6). Customers never
/// see what the rider earns.
class PointQuote {
  const PointQuote({required this.ok, this.reason, this.fee, this.tripKm, this.serviceFee = 0});
  final bool ok;

  /// SERVICE_OFF, PICKUP_REQUIRED, PICKUP_OUT_OF_RANGE, LOCATION_REQUIRED, OUT_OF_RANGE, RIDER_UNAVAILABLE.
  final String? reason;
  final num? fee;
  final num? tripKm;
  final num serviceFee;

  factory PointQuote.fromJson(Map<String, dynamic> j) {
    final parts = j['parts'] is Map ? Map<String, dynamic>.from(j['parts'] as Map) : const <String, dynamic>{};
    return PointQuote(
      ok: j['ok'] == true,
      reason: j['reason'] as String?,
      fee: _nn(j['fee']),
      tripKm: _nn(j['trip_km']),
      serviceFee: _nn(parts['service_fee']) ?? 0,
    );
  }
}

class ShopQuote {
  const ShopQuote({
    required this.ok,
    this.reason,
    this.fee,
    this.tripKm,
    this.base,
    this.perKm,
    this.shopExtra,
    this.extraShops = 0,
    this.extraShopFee,
    this.shopId,
    this.maxShops,
    this.maxGapKm,
  });
  final bool ok;

  /// Why not, such as SHOP_OUT_OF_RANGE, SHOPS_TOO_FAR, OUT_OF_RANGE, RIDER_UNAVAILABLE.
  final String? reason;
  final num? fee;

  /// Road distance the customer pays for.
  final num? tripKm;
  final num? base;
  final num? perKm;

  /// The shops' own extra delivery fees together.
  final num? shopExtra;

  /// How many shops beyond the first, and what each of them adds.
  final int extraShops;
  final num? extraShopFee;

  /// The shop that doesn't deliver to this point (SHOP_OUT_OF_RANGE).
  final String? shopId;
  final int? maxShops;
  final num? maxGapKm;

  /// The extra shops' part of [fee], straight from the rates the database used.
  num get extraShopsFee => (extraShopFee ?? 0) * extraShops;

  /// [fee] without the extra shops' part: what the trip costs.
  num? get tripFee => fee == null ? null : fee! - extraShopsFee;

  factory ShopQuote.fromJson(Map<String, dynamic> j) {
    final parts = j['parts'] is Map ? Map<String, dynamic>.from(j['parts'] as Map) : const <String, dynamic>{};
    return ShopQuote(
      ok: j['ok'] == true,
      reason: j['reason'] as String?,
      fee: _nn(j['fee']),
      tripKm: _nn(j['trip_km']),
      base: _nn(parts['base']),
      perKm: _nn(parts['per_km']),
      shopExtra: _nn(parts['shop_extra']),
      extraShops: (_nn(parts['extra_shops']) ?? 0).toInt(),
      extraShopFee: _nn(parts['extra_shop_fee']),
      shopId: j['shop_id'] as String?,
      maxShops: _nn(j['max_shops'])?.toInt(),
      maxGapKm: _nn(j['max_gap_km']),
    );
  }
}

/// Where the customer wants delivery, chosen on the map.
class DeliveryLocation {
  const DeliveryLocation({required this.lat, required this.lng, this.areaName = '', this.line = ''});
  final double lat;
  final double lng;

  /// Neighbourhood from the address lookup, or empty.
  final String areaName;

  /// Street or place name from the lookup, used to fill the address.
  final String line;

  Map<String, dynamic> toJson() => {'lat': lat, 'lng': lng, 'area': areaName, 'line': line};

  factory DeliveryLocation.fromJson(Map<String, dynamic> j) => DeliveryLocation(
    lat: _d(j['lat']),
    lng: _d(j['lng']),
    areaName: (j['area'] as String?) ?? '',
    line: (j['line'] as String?) ?? '',
  );
}

/// A shop type such as Restaurants or Bakeries.
class StoreType {
  const StoreType({required this.id, required this.name, required this.icon, this.isActive = true, this.sortOrder = 0});
  final String id;
  final String name;
  final String icon;
  final bool isActive;
  final int sortOrder;

  /// Fields the shop type form edits.
  List<Object?> get editFields => [name, icon, isActive];

  factory StoreType.fromJson(Map<String, dynamic> j) => StoreType(
    id: j['id'] as String,
    name: j['name'] as String,
    icon: (j['icon'] as String?) ?? 'storefront',
    isActive: (j['is_active'] as bool?) ?? true,
    sortOrder: (j['sort_order'] as int?) ?? 0,
  );
}

/// An item with the shop it belongs to (Home search and picks).
/// Answers for the admin setup checklist.
class SetupState {
  const SetupState({
    required this.fees,
    required this.shop,
    required this.item,
    required this.photos,
    required this.hadOrder,
  });
  final bool fees;
  final bool shop;
  final bool item;
  final bool photos;
  final bool hadOrder;
}

/// The rider's private link for one order (v2.0 section 7). Admin only.
class RiderLink {
  const RiderLink({required this.token, required this.riderName, required this.riderPhone});
  final String token;
  final String riderName;
  final String riderPhone;

  factory RiderLink.fromJson(Map<String, dynamic> j) => RiderLink(
    token: j['token'] as String,
    riderName: j['rider_name'] as String,
    riderPhone: j['rider_phone'] as String,
  );
}

/// One row of import_items' answer (v2.0 section 9).
class ImportRow {
  const ImportRow({
    required this.index,
    required this.category,
    required this.name,
    this.price,
    this.oldPrice,
    required this.action,
    this.error,
  });

  /// Place in the list sent (from 1).
  final int index;
  final String category;
  final String name;
  final num? price;

  /// The price today, for an item that is already there.
  final num? oldPrice;

  /// new, price, same or error.
  final String action;
  final String? error;

  bool get isError => action == 'error';

  factory ImportRow.fromJson(Map<String, dynamic> j) => ImportRow(
    index: (j['row'] as num).toInt(),
    category: (j['category'] as String?) ?? '',
    name: (j['name'] as String?) ?? '',
    price: _nn(j['price']),
    oldPrice: _nn(j['old_price']),
    action: (j['action'] as String?) ?? 'error',
    error: j['error'] as String?,
  );
}

class ImportResult {
  const ImportResult({
    required this.rows,
    required this.newIds,
    required this.added,
    required this.priced,
    required this.same,
    required this.errors,
  });
  final List<ImportRow> rows;

  /// The drafts just made, for Publish all.
  final List<String> newIds;
  final int added, priced, same, errors;

  factory ImportResult.fromJson(Map<String, dynamic> j) => ImportResult(
    rows: [for (final r in (j['rows'] as List? ?? const [])) ImportRow.fromJson(Map<String, dynamic>.from(r as Map))],
    newIds: [for (final id in (j['new_ids'] as List? ?? const [])) id as String],
    added: (j['new'] as num?)?.toInt() ?? 0,
    priced: (j['price'] as num?)?.toInt() ?? 0,
    same: (j['same'] as num?)?.toInt() ?? 0,
    errors: (j['errors'] as num?)?.toInt() ?? 0,
  );
}

/// One row of kind_report: orders by kind (shop, parcel, errand) and source (app, phone).
class KindReport {
  const KindReport({
    required this.day,
    required this.kind,
    required this.source,
    required this.orders,
    required this.delivered,
    required this.sales,
  });
  final DateTime day;
  final String kind, source;
  final int orders, delivered;
  final num sales;

  factory KindReport.fromJson(Map<String, dynamic> j) => KindReport(
    day: DateTime.parse(j['day'] as String),
    kind: j['kind'] as String,
    source: j['source'] as String,
    orders: (j['orders'] as num).toInt(),
    delivered: (j['delivered'] as num).toInt(),
    sales: _n(j['sales']),
  );
}

/// Call and WhatsApp taps of one day and screen. Taps, not real calls.
class CallTaps {
  const CallTaps({required this.day, required this.screen, required this.way, required this.taps});
  final DateTime day;
  final String screen, way;
  final int taps;

  factory CallTaps.fromJson(Map<String, dynamic> j) => CallTaps(
    day: DateTime.parse(j['day'] as String),
    screen: j['screen'] as String,
    way: j['way'] as String,
    taps: (j['taps'] as num).toInt(),
  );
}
