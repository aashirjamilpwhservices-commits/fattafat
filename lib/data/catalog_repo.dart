import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/boot.dart';
import '../core/supa.dart';
import 'models.dart';
import 'live.dart';

/// Customer-side reads. The only customer code that talks to Supabase
/// besides [OrderRepo].
class CatalogRepo {
  const CatalogRepo();

  Future<StoreStatus> storeStatus() async {
    // The first load uses what the HTML first screen already fetched.
    final boot = await takeBootData('status');
    if (boot is List && boot.isNotEmpty && boot.first is Map<String, dynamic>) {
      return StoreStatus.fromJson(boot.first as Map<String, dynamic>);
    }
    final row = await supa.from('store_status').select().single();
    return StoreStatus.fromJson(row);
  }

  /// Shop types that are turned on, in the admin's order.
  Future<List<StoreType>> storeTypes() async {
    final boot = await takeBootData('types');
    final rows = boot is List
        ? boot.whereType<Map<String, dynamic>>().toList()
        : await supa
              .from('store_types')
              .select('id,name,icon,is_active,sort_order')
              .eq('is_active', true)
              .order('sort_order', ascending: true)
              .order('name', ascending: true);
    return rows.map(StoreType.fromJson).where((t) => t.isActive).toList();
  }

  Future<List<RestaurantSummary>> restaurants() async {
    final boot = await takeBootData('restaurants');
    final rows = boot is List
        ? boot.whereType<Map<String, dynamic>>().toList()
        : await supa
              .from('restaurant_list')
              .select()
              .order('sort_order', ascending: true)
              .order('name', ascending: true);
    final list = rows.map(RestaurantSummary.fromJson).toList();
    // Open ones first, then sort_order.
    list.sort((a, b) {
      if (a.openNow != b.openNow) return a.openNow ? -1 : 1;
      return a.sortOrder.compareTo(b.sortOrder);
    });
    return list;
  }

  Future<RestaurantSummary?> restaurant(String id) async {
    final row = await supa.from('restaurant_list').select().eq('id', id).maybeSingle();
    return row == null ? null : RestaurantSummary.fromJson(row);
  }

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

  /// Every item of the visible shops with its shop id, for Home search and
  /// FattaFat picks. Only the columns those need.
  Future<List<ShopItem>> shopItems() async {
    final rows = await supa
        .from('menu_items')
        .select(
          'id, category_id, name, price, unit_label, image_url, is_available, is_featured, sort_order, '
          'categories!inner(restaurant_id)',
        )
        .order('sort_order', ascending: true)
        .limit(3000);
    return rows.map(ShopItem.fromJson).toList();
  }

  Future<List<MenuItem>> itemsById(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await supa.from('menu_items').select().inFilter('id', ids);
    return rows.map(MenuItem.fromJson).toList();
  }
}

class RestaurantMenu {
  const RestaurantMenu({required this.restaurant, required this.categories, required this.items});
  final RestaurantSummary restaurant;
  final List<Category> categories;
  final List<MenuItem> items;

  List<MenuItem> itemsIn(String categoryId) => items.where((i) => i.categoryId == categoryId).toList();
}

final catalogRepoProvider = Provider((ref) => const CatalogRepo());

final storeStatusProvider = FutureProvider<StoreStatus>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(catalogRepoProvider).storeStatus();
});

/// Contact number from settings, with the default until settings load.
final contactNumberProvider = Provider<String>(
  (ref) => ref.watch(storeStatusProvider).value?.contactNumber ?? StoreStatus.fallback.contactNumber,
);

/// Shop types that are turned on, in the admin's order.
final storeTypesProvider = FutureProvider<List<StoreType>>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(catalogRepoProvider).storeTypes();
});

final restaurantsProvider = FutureProvider<List<RestaurantSummary>>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(catalogRepoProvider).restaurants();
});

final shopItemsProvider = FutureProvider<List<ShopItem>>((ref) {
  ref.watch(liveCatalogProvider);
  return ref.watch(catalogRepoProvider).shopItems();
});

final restaurantMenuProvider = FutureProvider.family<RestaurantMenu?, String>((ref, id) async {
  ref.watch(liveCatalogProvider);
  final repo = ref.watch(catalogRepoProvider);
  final r = await repo.restaurant(id);
  if (r == null) return null;
  final cats = await repo.categories(id);
  final items = await repo.items(cats.map((c) => c.id).toList());
  return RestaurantMenu(restaurant: r, categories: cats, items: items);
});
