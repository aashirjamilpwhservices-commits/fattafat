import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supa.dart';
import 'live.dart';
import 'models.dart';

/// Error codes raised by place_order.
const placeOrderCodes = {
  'RECEIVER_DETAILS',
  'BAD_RECEIVER_PHONE',
  'STORE_CLOSED',
  'RESTAURANT_CLOSED',
  'ITEM_UNAVAILABLE',
  'PRICE_CHANGED',
  'BELOW_MIN_ORDER',
  'LOCATION_REQUIRED',
  'OUT_OF_RANGE',
  'RIDER_UNAVAILABLE',
  'BAD_PHONE',
  'MISSING_DETAILS',
  'TEXT_TOO_LONG',
  'BAD_QUANTITY',
  'EMPTY_CART',
  'TOO_MANY_OPEN_ORDERS',
  'NOT_SIGNED_IN',
};

class PlaceOrderException implements Exception {
  const PlaceOrderException(this.code, {this.network = false});

  /// One of [placeOrderCodes], or `UNKNOWN`.
  final String code;

  /// True when the request may not have reached the server.
  final bool network;

  @override
  String toString() => 'PlaceOrderException($code)';
}

const _orderSelect = '*, order_items(*), order_reviews(*)';

class OrderActionException implements Exception {
  const OrderActionException(this.code);
  final String code;
}

class OrderRepo {
  const OrderRepo();

  Future<void> _ensureSession({bool fresh = false}) async {
    if (fresh || supa.auth.currentSession == null) {
      await supa.auth.signInAnonymously();
    }
  }

  Future<PlacedOrder> placeOrder({
    required String clientRef,
    required String restaurantId,
    required String areaName,
    required String name,
    required String phone,
    required String address,
    String? landmark,
    required double lat,
    required double lng,
    String? note,
    required List<({String menuItemId, int quantity})> items,
    required num expectedTotal,
    String? receiverName,
    String? receiverPhone,
  }) async {
    Future<PlacedOrder> call() async {
      final res = await supa.rpc(
        'place_order',
        params: {
          'p_client_ref': clientRef,
          'p_restaurant_id': restaurantId,
          'p_area_name': areaName,
          'p_name': name,
          'p_phone': phone,
          'p_address': address,
          'p_landmark': landmark,
          'p_lat': lat,
          'p_lng': lng,
          'p_note': note,
          'p_items': [
            for (final i in items) {'menu_item_id': i.menuItemId, 'quantity': i.quantity},
          ],
          'p_expected_total': expectedTotal,
          // Only when ordering for someone else, so the request is as before otherwise.
          'p_receiver_name': ?receiverName,
          'p_receiver_phone': ?receiverPhone,
        },
      );
      return PlacedOrder.fromJson(Map<String, dynamic>.from(res as Map));
    }

    try {
      await _ensureSession();
      try {
        return await call();
      } on PlaceOrderException {
        rethrow;
      } catch (e) {
        final code = _code(e);
        if (code == 'NOT_SIGNED_IN' || (e is PostgrestException && (e.code == 'PGRST301' || e.code == '401'))) {
          // Sign in again and retry once.
          await _ensureSession(fresh: true);
          return await call();
        }
        rethrow;
      }
    } catch (e) {
      final code = _code(e);
      if (code != null) throw PlaceOrderException(code);
      if (e is PostgrestException || e is AuthApiException) throw const PlaceOrderException('UNKNOWN');
      throw const PlaceOrderException('UNKNOWN', network: true);
    }
  }

  String? _code(Object e) {
    final msg = switch (e) {
      PostgrestException(:final message) => message,
      _ => '$e',
    };
    for (final c in placeOrderCodes) {
      if (msg.contains(c)) return c;
    }
    return null;
  }

  /// Filter for the customer's own orders: placed on this browser, or, for
  /// someone who signed in with an email code in v1.1, with that email.
  /// Always applied, because an admin session can read everyone's orders.
  static String? _mine() {
    final user = supa.auth.currentUser;
    if (user == null) return null;
    final uid = user.id;
    final e = user.isAnonymous || isAdminSession ? null : user.email?.trim().toLowerCase();
    final email = e == null || e.isEmpty ? null : e;
    return email == null ? 'user_id.eq.$uid' : 'user_id.eq.$uid,account_email.eq."$email"';
  }

  /// The customer's orders, newest first.
  Future<List<Order>> myOrders() async {
    final mine = _mine();
    if (mine == null) return const [];
    final rows = await supa
        .from('orders')
        .select(_orderSelect)
        .or(mine)
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map(Order.fromJson).toList();
  }

  /// Number and status of this browser's orders from the last two days, for alerts.
  Future<List<({String id, String number, String status})>> myRecentStatuses() async {
    final mine = _mine();
    if (mine == null) return const [];
    final since = DateTime.now().toUtc().subtract(const Duration(days: 2)).toIso8601String();
    final rows = await supa
        .from('orders')
        .select('id, order_number, status')
        .or(mine)
        .gte('created_at', since)
        .limit(20);
    return [
      for (final r in rows) (id: r['id'] as String, number: r['order_number'] as String, status: r['status'] as String),
    ];
  }

  /// The customer says the order arrived. Allowed when out for delivery or delivered.
  Future<void> confirmReceived(String orderId) async {
    try {
      await supa.rpc('confirm_received', params: {'p_order_id': orderId});
    } on PostgrestException catch (e) {
      throw OrderActionException(_actionCode(e.message));
    }
  }

  /// "I didn't get it" on a delivered order, within a day. CANNOT_REPORT
  /// when this browser didn't place it, or it is too late.
  Future<void> reportNotReceived(String orderId, String note) async {
    try {
      await supa.rpc('report_not_received', params: {'p_order_id': orderId, 'p_note': note});
    } on PostgrestException catch (e) {
      throw OrderActionException(_actionCode(e.message));
    }
  }

  /// The customer cancels while the order is still Placed. CANNOT_CANCEL once
  /// the admin has confirmed it, or when this phone didn't place it.
  Future<void> cancelMyOrder(String orderId, String reason) async {
    try {
      await supa.rpc('cancel_my_order', params: {'p_order_id': orderId, 'p_reason': reason});
    } on PostgrestException catch (e) {
      throw OrderActionException(_actionCode(e.message));
    }
  }

  /// One review per order, after delivery; it can't be changed.
  Future<void> submitReview(String orderId, int rating, String comment) async {
    try {
      await supa.rpc('submit_review', params: {'p_order_id': orderId, 'p_rating': rating, 'p_comment': comment});
    } on PostgrestException catch (e) {
      throw OrderActionException(_actionCode(e.message));
    }
  }

  static String _actionCode(String message) {
    for (final c in const [
      'CANNOT_CONFIRM',
      'CANNOT_REPORT',
      'CANNOT_CANCEL',
      'CANNOT_REVIEW',
      'ALREADY_REVIEWED',
      'BAD_RATING',
      'TEXT_TOO_LONG',
    ]) {
      if (message.contains(c)) return c;
    }
    return 'UNKNOWN';
  }

  /// The signed-in user id, or null.
  String? get userId => supa.auth.currentUser?.id;

  Future<Order?> order(String id) async {
    final mine = _mine();
    if (mine == null) return null;
    final row = await supa.from('orders').select(_orderSelect).eq('id', id).or(mine).maybeSingle();
    return row == null ? null : Order.fromJson(row);
  }

  Future<TrackedOrder?> track(String token) async {
    final res = await supa.rpc('track_order', params: {'p_token': token});
    if (res == null) return null;
    return TrackedOrder.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Find my order: the order number and the phone it was placed with give
  /// the tracking token. Throws [FindOrderException] with NOT_FOUND,
  /// TOO_MANY_TRIES or BAD_PHONE.
  Future<String> findOrder(String number, String phone) async {
    final res = await supa.rpc('find_order', params: {'p_order_number': number.trim(), 'p_phone': phone.trim()});
    final m = Map<String, dynamic>.from(res as Map);
    final token = m['tracking_token'] as String?;
    if (m['ok'] == true && token != null) return token;
    throw FindOrderException((m['reason'] as String?) ?? 'NOT_FOUND');
  }
}

class FindOrderException implements Exception {
  const FindOrderException(this.code);
  final String code;
}

final orderRepoProvider = Provider((ref) => const OrderRepo());

final myOrdersProvider = FutureProvider<List<Order>>((ref) {
  ref.watch(liveOrdersProvider);
  return ref.watch(orderRepoProvider).myOrders();
});

final ownOrderProvider = FutureProvider.family<Order?, String>((ref, id) {
  ref.watch(liveOrdersProvider);
  return ref.watch(orderRepoProvider).order(id);
});

final trackedOrderProvider = FutureProvider.family<TrackedOrder?, String>(
  (ref, token) => ref.watch(orderRepoProvider).track(token),
);
