import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:web/web.dart' as web;

import '../core/supa.dart';
import '../widgets/status_chip.dart';
import 'models.dart';
import 'live.dart';

const _orderSelect = '*, order_items(*), order_admin(*), order_reviews(*)';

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
  Future<List<DeliveryBand>> bands() async {
    final rows = await supa.from('delivery_bands').select().order('up_to_km', ascending: true);
    return rows.map(DeliveryBand.fromJson).toList();
  }

  Future<void> saveBand(String? id, num upToKm, num fee) async {
    final v = {'up_to_km': upToKm, 'fee': fee};
    if (id == null) {
      await supa.from('delivery_bands').insert(v);
    } else {
      await supa.from('delivery_bands').update(v).eq('id', id);
    }
  }

  Future<void> deleteBand(String id) => supa.from('delivery_bands').delete().eq('id', id);

  // ---------- Shop types ----------
  Future<List<StoreType>> storeTypes() async {
    final rows = await supa
        .from('store_types')
        .select()
        .order('sort_order', ascending: true)
        .order('name', ascending: true);
    return rows.map(StoreType.fromJson).toList();
  }

  Future<void> saveStoreType(String? id, Map<String, dynamic> values) async {
    if (id == null) {
      await supa.from('store_types').insert(values);
    } else {
      await supa.from('store_types').update(values).eq('id', id);
    }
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
    return rows.isNotEmpty;
  }

  Future<void> deleteRestaurant(String id) => supa.from('restaurants').delete().eq('id', id);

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
  Future<List<Order>> orders({OrderStatus? status, DateTime? fromUtc, DateTime? toUtc, int limit = 200}) async {
    var q = supa.from('orders').select(_orderSelect);
    if (status != null) q = q.eq('status', status.db);
    if (fromUtc != null) q = q.gte('created_at', fromUtc.toIso8601String());
    if (toUtc != null) q = q.lt('created_at', toUtc.toIso8601String());
    final rows = await q.order('created_at', ascending: false).limit(limit);
    return rows.map(Order.fromJson).toList();
  }

  Future<List<Order>> placedOrders() => orders(status: OrderStatus.placed);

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
    return [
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

  Future<TestSummary> testSummary() async => TestSummary.fromJson(await supa.from('test_summary').select().single());

  // ---------- Reviews ----------
  /// What the setup checklist needs: is there at least one band, shop, item,
  /// photo and order. Small "is there one" queries, not counts.
  Future<SetupState> setupState() async {
    Future<bool> any(String table, [String? notNullColumn]) async {
      var q = supa.from(table).select('id');
      if (notNullColumn != null) q = q.not(notNullColumn, 'is', null);
      return (await q.limit(1)).isNotEmpty;
    }

    final r = await Future.wait([
      any('delivery_bands'),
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

final adminRepoProvider = Provider((ref) => const AdminRepo());

final adminSetupProvider = FutureProvider<SetupState>((ref) {
  ref.watch(liveCatalogProvider);
  ref.watch(liveOrdersProvider);
  return ref.watch(adminRepoProvider).setupState();
});

final adminSettingsProvider = FutureProvider<StoreStatus>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(adminRepoProvider).settings();
});
final adminBandsProvider = FutureProvider<List<DeliveryBand>>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(adminRepoProvider).bands();
});
final adminStoreTypesProvider = FutureProvider<List<StoreType>>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(adminRepoProvider).storeTypes();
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
