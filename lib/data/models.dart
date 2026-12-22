import '../widgets/status_chip.dart';

num _n(Object? v) => v is num ? v : num.parse('$v');
num? _nn(Object? v) => v == null ? null : _n(v);
DateTime? _dt(Object? v) => v == null ? null : DateTime.parse('$v');

class StoreStatus {
  const StoreStatus({
    required this.isOpen,
    required this.opensAt,
    required this.closesAt,
    required this.minOrder,
    required this.contactNumber,
    required this.closedMessage,
    required this.openNow,
  });

  final bool isOpen;
  final String opensAt;
  final String closesAt;
  final num minOrder;
  final String contactNumber;
  final String closedMessage;
  final bool openNow;

  factory StoreStatus.fromJson(Map<String, dynamic> j) => StoreStatus(
        isOpen: j['is_open'] as bool,
        opensAt: j['opens_at'] as String,
        closesAt: j['closes_at'] as String,
        minOrder: _n(j['min_order']),
        contactNumber: j['contact_number'] as String,
        closedMessage: j['closed_message'] as String,
        openNow: (j['open_now'] as bool?) ?? false,
      );

  /// Used only until settings load, so contact buttons always work.
  static const fallback = StoreStatus(
    isOpen: false, opensAt: '18:00:00', closesAt: '22:00:00', minOrder: 0,
    contactNumber: '03085162578', closedMessage: '', openNow: false,
  );
}

class Area {
  const Area({
    required this.id, required this.name, required this.deliveryFee,
    this.isActive = true, this.sortOrder = 0,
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
        'name': name, 'delivery_fee': deliveryFee, 'is_active': isActive, 'sort_order': sortOrder,
      };
}

/// A restaurant as customers see it (restaurant_list view).
class RestaurantSummary {
  const RestaurantSummary({
    required this.id, required this.name, required this.imageUrl, required this.opensAt,
    required this.closesAt, required this.etaMinutes, required this.sortOrder, required this.openNow,
  });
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
      );
}

/// Full restaurant row (admin).
class Restaurant {
  const Restaurant({
    required this.id, required this.name, this.phone, this.imageUrl,
    required this.opensAt, required this.closesAt, required this.etaMinutes,
    required this.isOpen, required this.isActive, required this.sortOrder,
  });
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
    required this.id, required this.categoryId, required this.name, this.description,
    required this.price, this.imageUrl, required this.isAvailable, required this.sortOrder,
  });
  final String id;
  final String categoryId;
  final String name;
  final String? description;
  final num price;
  final String? imageUrl;
  final bool isAvailable;
  final int sortOrder;

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: j['id'] as String,
        categoryId: j['category_id'] as String,
        name: j['name'] as String,
        description: j['description'] as String?,
        price: _n(j['price']),
        imageUrl: j['image_url'] as String?,
        isAvailable: j['is_available'] as bool,
        sortOrder: (j['sort_order'] as int?) ?? 0,
      );
}

class OrderItem {
  const OrderItem({required this.name, required this.price, required this.quantity, this.menuItemId});
  final String? menuItemId;
  final String name;
  final num price;
  final int quantity;

  factory OrderItem.fromJson(Map<String, dynamic> j) => OrderItem(
        menuItemId: j['menu_item_id'] as String?,
        name: j['name'] as String,
        price: _n(j['price']),
        quantity: j['quantity'] as int,
      );
}

class Order {
  const Order({
    required this.id, required this.orderNumber, required this.trackingToken, required this.userId,
    required this.restaurantId, required this.restaurantName, required this.etaMinutes,
    required this.areaName, required this.status, required this.customerName,
    required this.customerPhone, required this.address, this.landmark, this.lat, this.lng,
    this.note, required this.subtotal, required this.deliveryFee, required this.total,
    this.cancelReason, this.confirmedAt, this.outAt, this.deliveredAt, this.cancelledAt,
    required this.createdAt, this.items = const [], this.admin,
  });

  final String id;
  final String orderNumber;
  final String trackingToken;
  final String userId;
  final String restaurantId;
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
  final List<OrderItem> items;
  final OrderAdmin? admin;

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
    return Order(
      id: j['id'] as String,
      orderNumber: j['order_number'] as String,
      trackingToken: j['tracking_token'] as String,
      userId: j['user_id'] as String,
      restaurantId: j['restaurant_id'] as String,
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
    );
  }
}

class OrderAdmin {
  const OrderAdmin({this.costPaid, this.riderCost, this.whyUs, this.adminNote});
  final num? costPaid;
  final num? riderCost;
  final String? whyUs;
  final String? adminNote;

  factory OrderAdmin.fromJson(Map<String, dynamic> j) => OrderAdmin(
        costPaid: _nn(j['cost_paid']),
        riderCost: _nn(j['rider_cost']),
        whyUs: j['why_us'] as String?,
        adminNote: j['admin_note'] as String?,
      );
}

/// What the public tracking link returns. No personal details.
class TrackedOrder {
  const TrackedOrder({
    required this.orderNumber, required this.status, required this.restaurantName,
    required this.etaMinutes, required this.subtotal, required this.deliveryFee, required this.total,
    required this.createdAt, this.confirmedAt, this.outAt, this.deliveredAt, this.cancelledAt,
    required this.items,
  });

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
        items: ((j['items'] as List?) ?? const [])
            .map((e) => OrderItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  factory TrackedOrder.fromOrder(Order o) => TrackedOrder(
        orderNumber: o.orderNumber, status: o.status, restaurantName: o.restaurantName,
        etaMinutes: o.etaMinutes, subtotal: o.subtotal, deliveryFee: o.deliveryFee, total: o.total,
        createdAt: o.createdAt, confirmedAt: o.confirmedAt, outAt: o.outAt,
        deliveredAt: o.deliveredAt, cancelledAt: o.cancelledAt, items: o.items,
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
    required this.phone, required this.name, required this.orders,
    required this.deliveredOrders, required this.lastOrder, required this.isRepeat,
  });
  final String phone;
  final String name;
  final int orders;
  final int deliveredOrders;
  final DateTime lastOrder;
  final bool isRepeat;

  factory CustomerStat.fromJson(Map<String, dynamic> j) => CustomerStat(
        phone: j['customer_phone'] as String,
        name: j['name'] as String,
        orders: j['orders'] as int,
        deliveredOrders: j['delivered_orders'] as int,
        lastOrder: DateTime.parse(j['last_order'] as String),
        isRepeat: j['is_repeat'] as bool,
      );
}

class DailyReport {
  const DailyReport({
    required this.day, required this.orders, required this.delivered, required this.cancelled,
    required this.sales, required this.profit, required this.missingCosts,
  });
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
      );
}

class ItemSale {
  const ItemSale({required this.day, required this.restaurantName, required this.itemName, required this.quantity, required this.sales});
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
  const TestSummary({required this.deliveredOrders, required this.customers, required this.repeatCustomers, required this.repeatRate});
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
