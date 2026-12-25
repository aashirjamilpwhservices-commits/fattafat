import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:web/web.dart' as web;

import '../core/supa.dart';
import '../widgets/status_chip.dart';
import 'models.dart';
import 'live.dart';
import 'order_repo.dart' show placeOrderCodes;

const _orderSelect = '*, order_items(*), order_stores(*), order_admin(*), order_reviews(*)';

/// Admin reads and writes. Database rules decide what is allowed.
class AdminRepo {
  /// One row as it is now, to check whether someone else changed it.
  Future<T?> current<T>(String table, String id, T Function(Map<String, dynamic>) fromJson) async {
    final row = await supa.from(table).select().eq('id', id).maybeSingle();
    return row == null ? null : fromJson(row);
  }

  const AdminRepo();

  // ---------- Auth ----------
  Future<void> signIn(String email, String password) async {
    await supa.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<void> signOut() => supa.auth.signOut();

  // ---------- Settings ----------
  Future<StoreStatus> settings() async => StoreStatus.fromJson(await supa.from('store_status').select().single());

  Future<void> updateSettings(Map<String, dynamic> values) async {
    await supa.from('settings').update(values).eq('id', 1);
  }

  // ---------- Delivery area ----------
  // ---------- Rates (v2.0) ----------
  Future<RiderRates> riderRates() async =>
      RiderRates.fromJson(await supa.from('rider_rates').select().eq('id', 1).single());

  /// Customer rates go to settings, rider pay to rider_rates. New rates count for new orders only.
  Future<void> saveRates(Map<String, Object?> customer, Map<String, Object?> rider) async {
    await supa.from('settings').update(customer).eq('id', 1);
    await supa.from('rider_rates').update(rider).eq('id', 1);
  }

  /// The admin's example while typing, from the same formula as the real quote.
  Future<RatePreview> previewRates(Map<String, Object?> p) async =>
      RatePreview.fromJson(Map<String, dynamic>.from(await supa.rpc('preview_rates', params: {'p': p}) as Map));

  // ---------- Shop types ----------
  Future<List<StoreType>> storeTypes() async {
    final rows = await supa
        .from('store_types')
        .select()
        .order('sort_order', ascending: true)
        .order('name', ascending: true);
    return rows.map(StoreType.fromJson).toList();
  }

  /// Gives the id, for a new one too.
  Future<String> saveStoreType(String? id, Map<String, dynamic> values) async {
    if (id == null) {
      final row = await supa.from('store_types').insert(values).select('id').single();
      return row['id'] as String;
    }
    await supa.from('store_types').update(values).eq('id', id);
    return id;
  }

  /// Shops with at least one available item; the others are hidden from customers.
  Future<Set<String>> shopsWithItems() async {
    final rows = await supa
        .from('categories')
        .select('restaurant_id, menu_items!inner(id)')
        .eq('menu_items.is_available', true)
        .limit(1, referencedTable: 'menu_items');
    return {for (final r in rows) r['restaurant_id'] as String};
  }

  Future<void> deleteStoreType(String id) => supa.from('store_types').delete().eq('id', id);

  // ---------- Restaurants ----------
  Future<List<Restaurant>> restaurants() async {
    final rows = await supa
        .from('restaurants')
        .select()
        .order('sort_order', ascending: true)
        .order('name', ascending: true);
    return rows.map(Restaurant.fromJson).toList();
  }

  Future<String> saveRestaurant(String? id, Map<String, dynamic> values) async {
    if (id == null) {
      final row = await supa.from('restaurants').insert(values).select('id').single();
      return row['id'] as String;
    }
    await supa.from('restaurants').update(values).eq('id', id);
    return id;
  }

  Future<bool> restaurantHasOrders(String id) async {
    final rows = await supa.from('orders').select('id').eq('restaurant_id', id).limit(1);
    if (rows.isNotEmpty) return true;
    final stores = await supa.from('order_stores').select('id').eq('restaurant_id', id).limit(1);
    return stores.isNotEmpty;
  }

  /// A shop's orders as one filter: its own orders, and orders from two shops it is part of
  /// (v2.0: those have no single restaurant_id).
  Future<String> _shopOrdersFilter(String id) async {
    final rows = await supa.from('order_stores').select('order_id').eq('restaurant_id', id).limit(500);
    final ids = {for (final r in rows) r['order_id'] as String};
    return ids.isEmpty ? 'restaurant_id.eq.$id' : 'restaurant_id.eq.$id,id.in.(${ids.join(',')})';
  }

  /// Deletes the shop, its categories and items, then their photos.
  /// Past orders stay, without the shop. Throws [DeleteBlocked] while an
  /// order is in progress.
  Future<void> deleteRestaurant(String id, {String? imageUrl}) async {
    final cats = await supa.from('categories').select('id').eq('restaurant_id', id);
    final catIds = [for (final c in cats) c['id'] as String];
    final items = catIds.isEmpty
        ? const <Map<String, dynamic>>[]
        : await supa.from('menu_items').select('image_url').inFilter('category_id', catIds);
    try {
      await supa.from('restaurants').delete().eq('id', id);
    } on PostgrestException catch (e) {
      if (e.message.contains('SHOP_HAS_ACTIVE_ORDERS')) throw const DeleteBlocked();
      rethrow;
    }
    for (final u in [imageUrl, for (final i in items) i['image_url'] as String?]) {
      await deleteImageByUrl(u);
    }
  }

  /// What deleting a shop would touch: its orders by state, categories, items.
  Future<ShopSituation> shopSituation(String id) async {
    final orders = await supa.from('orders').select('status, order_number').or(await _shopOrdersFilter(id));
    final cats = await supa.from('categories').select('id').eq('restaurant_id', id);
    final catIds = [for (final c in cats) c['id'] as String];
    final items = catIds.isEmpty
        ? 0
        : (await supa.from('menu_items').select('id').inFilter('category_id', catIds).count(CountOption.exact)).count;
    var delivered = 0, cancelled = 0;
    final active = <String>[];
    for (final o in orders) {
      switch (o['status']) {
        case 'delivered':
          delivered++;
        case 'cancelled':
          cancelled++;
        default:
          active.add(o['order_number'] as String);
      }
    }
    active.sort();
    return ShopSituation(
      delivered: delivered,
      cancelled: cancelled,
      activeNumbers: active,
      categories: cats.length,
      items: items,
    );
  }

  /// Shops of one type, for its delete dialog.
  Future<int> shopsOfType(String typeId) async {
    final r = await supa.from('restaurants').select('id').eq('store_type_id', typeId).count(CountOption.exact);
    return r.count;
  }

  /// Deletes finished orders (Delivered or Cancelled) for good. Returns how many.
  Future<int> deleteOrders(List<String> ids) async {
    final n = await supa.rpc('delete_orders', params: {'p_ids': ids});
    return (n as num?)?.toInt() ?? 0;
  }

  /// A customer's orders, their total, and the ones still in progress.
  Future<CustomerSituation> customerSituation(String phone) async {
    final rows = await supa.from('orders').select('status, order_number, total').eq('customer_phone', phone);
    num total = 0;
    final active = <String>[];
    for (final o in rows) {
      total += (o['total'] as num?) ?? 0;
      if (!{'delivered', 'cancelled'}.contains(o['status'])) active.add(o['order_number'] as String);
    }
    return CustomerSituation(orders: rows.length, total: total, activeNumbers: active);
  }

  /// Deletes a customer: every order and review of this phone number, and
  /// with them the name and addresses. Throws [DeleteBlocked] while an
  /// order is in progress.
  Future<int> deleteCustomer(String phone) async {
    try {
      final n = await supa.rpc('delete_customer', params: {'p_phone': phone});
      return (n as num?)?.toInt() ?? 0;
    } on PostgrestException catch (e) {
      if (e.message.contains('CUSTOMER_HAS_ACTIVE_ORDERS')) throw const DeleteBlocked();
      rethrow;
    }
  }

  // ---------- Menu ----------
  Future<List<Category>> categories(String restaurantId) async {
    final rows = await supa
        .from('categories')
        .select()
        .eq('restaurant_id', restaurantId)
        .order('sort_order', ascending: true)
        .order('name', ascending: true);
    return rows.map(Category.fromJson).toList();
  }

  Future<List<MenuItem>> items(List<String> categoryIds) async {
    if (categoryIds.isEmpty) return const [];
    final rows = await supa
        .from('menu_items')
        .select()
        .inFilter('category_id', categoryIds)
        .order('sort_order', ascending: true)
        .order('name', ascending: true);
    return rows.map(MenuItem.fromJson).toList();
  }

  Future<void> saveCategory(String? id, Map<String, dynamic> values) async {
    if (id == null) {
      await supa.from('categories').insert(values);
    } else {
      await supa.from('categories').update(values).eq('id', id);
    }
  }

  Future<void> deleteCategory(String id) => supa.from('categories').delete().eq('id', id);

  Future<void> saveItem(String? id, Map<String, dynamic> values) async {
    if (id == null) {
      await supa.from('menu_items').insert(values);
    } else {
      await supa.from('menu_items').update(values).eq('id', id);
    }
  }

  Future<void> deleteItem(String id) => supa.from('menu_items').delete().eq('id', id);

  /// The last order from this number, to fill in a phone order (v2.0 section 9).
  Future<Order?> lastOrderFor(String phone) async {
    final rows = await supa
        .from('orders')
        .select(_orderSelect)
        .eq('customer_phone', phone)
        .order('created_at', ascending: false)
        .limit(1);
    return rows.isEmpty ? null : Order.fromJson(rows.first);
  }

  /// An order typed in by the admin from a call: create_order with source 'phone'. It starts as
  /// Confirmed and makes no alert. Throws [AdminCodeException] with create_order's code.
  Future<PlacedOrder> createPhoneOrder(Map<String, Object?> order) async {
    try {
      final res = await supa.rpc(
        'create_order',
        params: {
          'p': {...order, 'source': 'phone'},
        },
      );
      return PlacedOrder.fromJson(Map<String, dynamic>.from(res as Map));
    } on PostgrestException catch (e) {
      final m = e.message.trim();
      final codes = placeOrderCodes.toList()..sort((a, b) => b.length.compareTo(a.length));
      for (final c in codes) {
        if (m.contains(c)) throw AdminCodeException(c);
      }
      if (m.contains('NOT_ALLOWED')) throw const AdminCodeException('NOT_ALLOWED');
      rethrow;
    }
  }

  /// Checks (apply false) or saves (apply true) items from a file through import_items: new
  /// items become drafts, the same category and name changes only the price, wrong rows are skipped.
  Future<ImportResult> importItems(String shopId, List<Map<String, String>> rows, {required bool apply}) async {
    final res = await supa.rpc('import_items', params: {'p_shop_id': shopId, 'p_rows': rows, 'p_apply': apply});
    return ImportResult.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Makes draft items live; returns how many changed (v2.0).
  Future<int> publishItems(List<String> ids) async {
    if (ids.isEmpty) return 0;
    final n = await supa.rpc('publish_items', params: {'p_ids': ids});
    return (n as num?)?.toInt() ?? 0;
  }

  /// Writes sort_order 0..n-1 in the given order.
  Future<void> reorder(String table, List<String> ids) async {
    for (var i = 0; i < ids.length; i++) {
      await supa.from(table).update({'sort_order': i}).eq('id', ids[i]);
    }
  }

  // ---------- Photos ----------
  static const bucket = 'images';

  /// Uploads with progress (0.0 to 1.0) and returns the public URL.
  Future<String> uploadImage(
    Uint8List bytes,
    String contentType,
    String ext, {
    void Function(double)? onProgress,
  }) async {
    final name = '${const Uuid().v4()}.$ext';
    final token = supa.auth.currentSession?.accessToken;
    if (token == null) throw StateError('NOT_SIGNED_IN');
    final done = Completer<void>();
    final xhr = web.XMLHttpRequest()
      ..open('POST', '${Env.supabaseUrl}/storage/v1/object/$bucket/$name')
      ..setRequestHeader('Authorization', 'Bearer $token')
      ..setRequestHeader('apikey', Env.supabaseAnonKey)
      ..setRequestHeader('Content-Type', contentType)
      ..setRequestHeader('cache-control', '604800')
      ..setRequestHeader('x-upsert', 'false');
    xhr.upload.onprogress = ((web.ProgressEvent e) {
      if (e.lengthComputable && e.total > 0) onProgress?.call(e.loaded / e.total);
    }).toJS;
    xhr.onload = ((web.Event _) {
      if (xhr.status >= 200 && xhr.status < 300) {
        done.complete();
      } else {
        done.completeError(StateError('UPLOAD_${xhr.status}'));
      }
    }).toJS;
    xhr.onerror = ((web.Event _) => done.completeError(StateError('UPLOAD_NETWORK'))).toJS;
    xhr.send(bytes.toJS);
    await done.future;
    onProgress?.call(1);
    return supa.storage.from(bucket).getPublicUrl(name);
  }

  /// Deletes an old photo after a successful replacement. Ignores failures.
  Future<void> deleteImageByUrl(String? url) async {
    if (url == null) return;
    final marker = '/object/public/$bucket/';
    final i = url.indexOf(marker);
    if (i < 0) return;
    try {
      await supa.storage.from(bucket).remove([url.substring(i + marker.length)]);
    } catch (_) {}
  }

  // ---------- Orders ----------
  Future<List<Order>> orders({
    OrderStatus? status,
    DateTime? fromUtc,
    DateTime? toUtc,
    int limit = 200,
    String? search,
    String? shopId,
    String? kind,
  }) async {
    var q = supa.from('orders').select(_orderSelect);
    if (status != null) q = q.eq('status', status.db);
    // v2.0 kind filter: phone orders by where they came from, the rest by kind.
    if (kind == 'phone') {
      q = q.eq('source', 'phone');
    } else if (kind != null) {
      q = q.eq('kind', kind);
    }
    final f = search == null ? null : orderSearchFilter(search);
    final shop = shopId == null ? null : await _shopOrdersFilter(shopId);
    // Both: one expression, so the shop and the search must both match.
    if (shop != null && f != null) {
      q = q.or('and(or($shop),or($f))');
    } else if (shop != null || f != null) {
      q = q.or((shop ?? f)!);
    }
    if (fromUtc != null) q = q.gte('created_at', fromUtc.toIso8601String());
    if (toUtc != null) q = q.lt('created_at', toUtc.toIso8601String());
    final rows = await q.order('created_at', ascending: false).limit(limit);
    return rows.map(Order.fromJson).toList();
  }

  Future<List<Order>> placedOrders() => orders(status: OrderStatus.placed);

  /// Orders per status and those that need costs, between two times,
  /// counted in the database and not from a loaded page.
  Future<Map<String, int>> orderCounts({DateTime? fromUtc, DateTime? toUtc}) async {
    var q = supa.from('orders').select('status, order_admin(cost_paid, rider_cost)');
    if (fromUtc != null) q = q.gte('created_at', fromUtc.toIso8601String());
    if (toUtc != null) q = q.lt('created_at', toUtc.toIso8601String());
    final rows = await q.limit(100000);
    final counts = <String, int>{'all': rows.length};
    for (final r in rows) {
      final st = r['status'] as String;
      counts[st] = (counts[st] ?? 0) + 1;
      final a = r['order_admin'];
      final m = a is List ? (a.isEmpty ? null : a.first) : a;
      if (st == 'delivered' && (m == null || m['cost_paid'] == null || m['rider_cost'] == null)) {
        counts['costs'] = (counts['costs'] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// Orders the customer says didn't arrive, oldest report first.
  Future<List<Order>> reportedOrders() async {
    final rows = await supa
        .from('orders')
        .select(_orderSelect)
        .not('not_received_at', 'is', null)
        .order('not_received_at')
        .limit(50);
    return rows.map(Order.fromJson).toList();
  }

  Future<void> resolveNotReceived(String orderId) async {
    await supa.rpc('resolve_not_received', params: {'p_order_id': orderId});
  }

  Future<Order?> order(String id) async {
    final row = await supa.from('orders').select(_orderSelect).eq('id', id).maybeSingle();
    return row == null ? null : Order.fromJson(row);
  }

  Future<void> setStatus(String id, OrderStatus status, {String? cancelReason}) async {
    await supa
        .from('orders')
        .update({'status': status.db, if (status == OrderStatus.cancelled) 'cancel_reason': cancelReason})
        .eq('id', id);
  }

  /// v2.0: one shop of a two-shop order can't deliver. Its items come off the order and the
  /// total goes down. Returns null when done, or why not: LAST_SHOP, CANNOT_CANCEL.
  Future<String?> cancelOrderStore(String storeId, String reason) async {
    try {
      await supa.rpc('cancel_order_store', params: {'p_store_id': storeId, 'p_reason': reason});
      return null;
    } on PostgrestException catch (e) {
      for (final c in const ['LAST_SHOP', 'CANNOT_CANCEL', 'CANCEL_REASON_REQUIRED']) {
        if (e.message.contains(c)) return c;
      }
      rethrow;
    }
  }

  /// Runs an admin database function. Returns null when done, or the first of [codes] in the
  /// refusal; anything else is thrown.
  Future<String?> _rpcCode(String fn, Map<String, dynamic> params, List<String> codes) async {
    try {
      await supa.rpc(fn, params: params);
      return null;
    } on PostgrestException catch (e) {
      for (final c in codes) {
        if (e.message.contains(c)) return c;
      }
      rethrow;
    }
  }

  // ---- v2.0 rider link and errand money (sections 7 and 9)

  /// The order's rider link, or null before one is made.
  Future<RiderLink?> riderLink(String orderId) async {
    final row = await supa
        .from('rider_links')
        .select('token, rider_name, rider_phone')
        .eq('order_id', orderId)
        .maybeSingle();
    return row == null ? null : RiderLink.fromJson(row);
  }

  /// Riders used before, newest first, for the name and phone suggestions.
  Future<List<({String name, String phone})>> recentRiders() async {
    final rows = await supa
        .from('rider_links')
        .select('rider_name, rider_phone')
        .order('created_at', ascending: false)
        .limit(100);
    final seen = <String>{};
    return [
      for (final r in rows)
        if (seen.add(r['rider_phone'] as String)) (name: r['rider_name'] as String, phone: r['rider_phone'] as String),
    ];
  }

  /// Makes the link, or keeps it for the same rider. A new rider stops the old link. Returns the
  /// token, or throws [AdminCodeException] with NOT_CONFIRMED, ADVANCE_NOT_PAID or MISSING_DETAILS.
  Future<String> makeRiderLink(String orderId, String name, String phone) async {
    try {
      final res = await supa.rpc('make_rider_link', params: {'p_order_id': orderId, 'p_name': name, 'p_phone': phone});
      return res as String;
    } on PostgrestException catch (e) {
      for (final c in const ['NOT_CONFIRMED', 'ADVANCE_NOT_PAID', 'MISSING_DETAILS']) {
        if (e.message.contains(c)) throw AdminCodeException(c);
      }
      rethrow;
    }
  }

  /// The customer agreed to spend more. Null, or BAD_AMOUNT, AMOUNT_TOO_HIGH, NOT_ALLOWED.
  Future<String?> setGoodsLimit(String orderId, num limit) => _rpcCode(
    'set_goods_limit',
    {'p_order_id': orderId, 'p_limit': limit},
    const ['BAD_AMOUNT', 'AMOUNT_TOO_HIGH', 'NOT_ALLOWED'],
  );

  /// Payment first arrived. Null, or ADVANCE_TOO_LOW, BAD_AMOUNT.
  Future<String?> setAdvancePaid(String orderId, num amount) => _rpcCode(
    'set_advance_paid',
    {'p_order_id': orderId, 'p_amount': amount},
    const ['ADVANCE_TOO_LOW', 'BAD_AMOUNT'],
  );

  /// The price on the receipt. Null, or ADVANCE_NOT_PAID, BAD_AMOUNT, OVER_LIMIT, NOT_ALLOWED.
  Future<String?> setGoodsCost(String orderId, num amount) => _rpcCode(
    'set_goods_cost',
    {'p_order_id': orderId, 'p_amount': amount},
    const ['ADVANCE_NOT_PAID', 'BAD_AMOUNT', 'OVER_LIMIT', 'NOT_ALLOWED'],
  );

  /// Is this number asked to pay first for Buy for me?
  Future<bool> advanceOnly(String phone) async {
    final row = await supa.from('customer_flags').select('errand_advance_only').eq('phone', phone).maybeSingle();
    return row?['errand_advance_only'] == true;
  }

  Future<void> setAdvanceOnly(String phone, bool on) async {
    await supa.from('customer_flags').upsert({'phone': phone, 'errand_advance_only': on});
  }

  /// "The customer didn't take it": cancels the order and saves what was lost.
  Future<void> customerDidntTake(String orderId, {required String reason, required num loss}) async {
    await saveOrderAdmin(orderId, {'loss': loss});
    await setStatus(orderId, OrderStatus.cancelled, cancelReason: reason);
  }

  Future<void> saveOrderAdmin(String orderId, Map<String, dynamic> values) async {
    await supa.from('order_admin').upsert({
      'order_id': orderId,
      ...values,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  /// Customer confirmations and reviews after [since], as (key, time) pairs.
  Future<List<(String, String)>> customerEventsSince(DateTime since) async {
    final at = since.toIso8601String();
    final received = await supa.from('orders').select('id, customer_received_at').gt('customer_received_at', at);
    final reviews = await supa.from('order_reviews').select('order_id, created_at').gt('created_at', at);
    final reported = await supa.from('orders').select('id, not_received_at').gt('not_received_at', at);
    final cancelled = await supa
        .from('orders')
        .select('id, cancelled_at')
        .eq('cancelled_by', 'customer')
        .gt('cancelled_at', at);
    return [
      for (final r in reported) ('nr:${r['id']}', r['not_received_at'] as String),
      for (final r in cancelled) ('cancel:${r['id']}', r['cancelled_at'] as String),
      for (final r in received) ('received:${r['id']}', r['customer_received_at'] as String),
      for (final r in reviews) ('review:${r['order_id']}', r['created_at'] as String),
    ];
  }

  // ---------- Reports ----------
  Future<List<DailyReport>> daily({String? from, String? to}) async {
    var q = supa.from('daily_report').select();
    if (from != null) q = q.gte('day', from);
    if (to != null) q = q.lte('day', to);
    final rows = await q.order('day', ascending: false);
    return rows.map(DailyReport.fromJson).toList();
  }

  Future<List<ItemSale>> itemSales({String? from, String? to}) async {
    var q = supa.from('item_sales').select();
    if (from != null) q = q.gte('day', from);
    if (to != null) q = q.lte('day', to);
    final rows = await q;
    return rows.map(ItemSale.fromJson).toList();
  }

  Future<List<AreaSale>> areaSales({String? from, String? to}) async {
    var q = supa.from('area_sales').select();
    if (from != null) q = q.gte('day', from);
    if (to != null) q = q.lte('day', to);
    final rows = await q;
    return rows.map(AreaSale.fromJson).toList();
  }

  Future<List<KindReport>> kindReport({String? from, String? to}) async {
    var q = supa.from('kind_report').select();
    if (from != null) q = q.gte('day', from);
    if (to != null) q = q.lte('day', to);
    return (await q).map(KindReport.fromJson).toList();
  }

  Future<List<CallTaps>> callTaps({String? from, String? to}) async {
    var q = supa.from('call_taps').select();
    if (from != null) q = q.gte('day', from);
    if (to != null) q = q.lte('day', to);
    return (await q).map(CallTaps.fromJson).toList();
  }

  Future<TestSummary> testSummary() async => TestSummary.fromJson(await supa.from('test_summary').select().single());

  // ---------- Reviews ----------
  /// What the setup checklist needs: are there rates, a shop, an item,
  /// photo and order. Small "is there one" queries, not counts.
  Future<SetupState> setupState() async {
    Future<bool> any(String table, [String? notNullColumn]) async {
      var q = supa.from(table).select('id');
      if (notNullColumn != null) q = q.not(notNullColumn, 'is', null);
      return (await q.limit(1)).isNotEmpty;
    }

    final r = await Future.wait([
      // Rates come with the v2.0 database update; the fee bands are no longer used.
      supa.from('settings').select('fee_base').eq('id', 1).then((_) => true, onError: (_) => false),
      any('restaurants'),
      any('menu_items'),
      any('restaurants', 'image_url'),
      any('menu_items', 'image_url'),
      any('orders'),
    ]);
    return SetupState(fees: r[0], shop: r[1], item: r[2], photos: r[3] || r[4], hadOrder: r[5]);
  }

  Future<ReviewSummary> reviewSummary() async {
    final row = await supa.from('review_summary').select().maybeSingle();
    return row == null ? ReviewSummary.empty : ReviewSummary.fromJson(row);
  }

  /// Newest first; [stars] filters to one rating.
  Future<List<ReviewRow>> reviews({int? stars, int limit = 200}) async {
    var q = supa.from('order_reviews').select('*, orders(order_number, customer_name, customer_phone)');
    if (stars != null) q = q.eq('rating', stars);
    final rows = await q.order('created_at', ascending: false).limit(limit);
    return rows.map(ReviewRow.fromJson).toList();
  }

  /// Past orders, cancellations and staff rating for one phone number.
  Future<CustomerStat?> customer(String phone) async {
    final row = await supa.from('customer_stats').select().eq('customer_phone', phone).maybeSingle();
    return row == null ? null : CustomerStat.fromJson(row);
  }

  Future<List<CustomerStat>> customers() async {
    final rows = await supa.from('customer_stats').select().order('last_order', ascending: false);
    return rows.map(CustomerStat.fromJson).toList();
  }
}

class AdminCodeException implements Exception {
  const AdminCodeException(this.code);
  final String code;
}

/// The rider link of one order, or null.
final riderLinkProvider = FutureProvider.autoDispose.family<RiderLink?, String>((ref, id) {
  ref.watch(liveOrdersProvider);
  return ref.read(adminRepoProvider).riderLink(id);
});

final adminRepoProvider = Provider((ref) => const AdminRepo());

/// A PostgREST `or` filter for the Orders search: an order number, a
/// phone number (spaces, dashes and +92 are fine) or a name. Null when
/// there is nothing to search for.
String? orderSearchFilter(String input) {
  final text = input.trim().replaceAll(RegExp(r'[,()*%\\"]'), ' ').trim();
  if (text.isEmpty) return null;
  final parts = <String>['customer_name.ilike.*$text*', 'receiver_name.ilike.*$text*'];
  var digits = text.replaceAll(RegExp(r'[^0-9]'), '');
  final looksLikeNumber = RegExp(r'^(ff)?[\s-]*\d+$', caseSensitive: false).hasMatch(text);
  if (looksLikeNumber && digits.length <= 6) {
    parts.add('order_number.ilike.*${digits.padLeft(4, '0')}*');
  }
  if (text.toLowerCase().startsWith('ff')) parts.add('order_number.ilike.*$text*');
  if (digits.length >= 4 && RegExp(r'^[+\d\s-]+$').hasMatch(text)) {
    if (digits.startsWith('92')) digits = '0${digits.substring(2)}';
    final local = digits.startsWith('0') ? digits.substring(1) : digits;
    parts.add('customer_phone.ilike.*$local*');
    parts.add('receiver_phone.ilike.*$local*');
  }
  return parts.join(',');
}

/// The server refused a delete because an order is still in progress.
class DeleteBlocked implements Exception {
  const DeleteBlocked();
}

class ShopSituation {
  const ShopSituation({
    required this.delivered,
    required this.cancelled,
    required this.activeNumbers,
    required this.categories,
    required this.items,
  });
  final int delivered;
  final int cancelled;
  final List<String> activeNumbers;
  final int categories;
  final int items;
  int get past => delivered + cancelled;
}

class CustomerSituation {
  const CustomerSituation({required this.orders, required this.total, required this.activeNumbers});
  final int orders;
  final num total;
  final List<String> activeNumbers;
}

final adminSetupProvider = FutureProvider<SetupState>((ref) {
  ref.watch(liveCatalogProvider);
  ref.watch(liveOrdersProvider);
  return ref.watch(adminRepoProvider).setupState();
});

final adminSettingsProvider = FutureProvider<StoreStatus>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(adminRepoProvider).settings();
});
final adminRiderRatesProvider = FutureProvider<RiderRates>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(adminRepoProvider).riderRates();
});
final adminShopsWithItemsProvider = FutureProvider<Set<String>>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(adminRepoProvider).shopsWithItems();
});
final adminStoreTypesProvider = FutureProvider<List<StoreType>>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(adminRepoProvider).storeTypes();
});

/// Every category and item of every shop, for the Items list.
final adminAllItemsProvider = FutureProvider<AdminMenu>((ref) async {
  ref.watch(liveCatalogProvider);
  final cats = await supa.from('categories').select().order('sort_order').limit(10000);
  final items = await supa.from('menu_items').select().order('sort_order').limit(50000);
  return AdminMenu(cats.map(Category.fromJson).toList(), items.map(MenuItem.fromJson).toList());
});

final adminRestaurantsProvider = FutureProvider<List<Restaurant>>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(adminRepoProvider).restaurants();
});

class AdminMenu {
  const AdminMenu(this.categories, this.items);
  final List<Category> categories;
  final List<MenuItem> items;
  List<MenuItem> itemsIn(String id) => items.where((i) => i.categoryId == id).toList();
}

final adminMenuProvider = FutureProvider.family<AdminMenu, String>((ref, restaurantId) async {
  ref.watch(liveCatalogProvider);
  final repo = ref.watch(adminRepoProvider);
  final cats = await repo.categories(restaurantId);
  final items = await repo.items(cats.map((c) => c.id).toList());
  return AdminMenu(cats, items);
});
