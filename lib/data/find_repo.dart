import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/supa.dart';
import 'live.dart';
import 'location_repo.dart';
import 'models.dart';

/// What Home, the items page and search ask for (v2.0 sections 1 and 2). The database
/// decides which shops deliver to the location, the fee and which items show.
class FindRepo {
  const FindRepo();

  /// Shops that deliver to the point, with their fee; every shop and no fee without a point.
  Future<Map<String, NearbyShop>> nearbyShops(double? lat, double? lng) async {
    final rows = await supa.rpc('nearby_shops', params: {'p_lat': lat, 'p_lng': lng}) as List;
    return {for (final r in rows.whereType<Map<String, dynamic>>()) r['id'] as String: NearbyShop.fromJson(r)};
  }

  /// `section` is all, popular or deals.
  Future<List<FoundItem>> findItems({
    String section = 'all',
    double? lat,
    double? lng,
    String? type,
    String? query,
    int offset = 0,
    int limit = 24,
  }) async {
    final rows = await supa.rpc(
      'find_items',
      params: {
        'p_section': section,
        'p_lat': lat,
        'p_lng': lng,
        'p_type': type,
        'p_query': (query ?? '').trim().isEmpty ? null : query!.trim(),
        'p_offset': offset,
        'p_limit': limit,
      },
    ) as List;
    return rows.whereType<Map<String, dynamic>>().map(FoundItem.fromJson).toList();
  }

  /// One item with its shop, for the item sheet. Null when it is gone, its shop is hidden, or it is a draft.
  /// An item that is switched off comes back too, so the sheet can offer its shop.
  Future<ItemWithShop?> item(String id) async {
    final row = await supa.from('menu_items').select('*, categories!inner(restaurant_id)').eq('id', id).maybeSingle();
    if (row == null) return null;
    final item = MenuItem.fromJson(row);
    if (item.isDraft) return null;
    final cat = row['categories'];
    final shopId = ((cat is List ? cat.first : cat) as Map<String, dynamic>)['restaurant_id'] as String;
    final shop = await supa.from('restaurant_list').select().eq('id', shopId).maybeSingle();
    if (shop == null) return null;
    return ItemWithShop(item: item, shop: RestaurantSummary.fromJson(shop));
  }
}

final findRepoProvider = Provider((ref) => const FindRepo());

/// Shops that deliver to the saved location, by id, with their fee. Changes live with the rates.
final nearbyShopsProvider = FutureProvider<Map<String, NearbyShop>>((ref) {
  ref.watch(liveCatalogProvider);
  final loc = ref.watch(deliveryLocationProvider);
  return ref.watch(findRepoProvider).nearbyShops(loc?.lat, loc?.lng);
});

/// A row of items on Home: popular or deals, for the chosen shop category.
typedef ItemRow = ({String section, String? type});

final homeItemsProvider = FutureProvider.family<List<FoundItem>, ItemRow>((ref, row) {
  ref.watch(liveCatalogProvider);
  final loc = ref.watch(deliveryLocationProvider);
  return ref
      .watch(findRepoProvider)
      .findItems(section: row.section, lat: loc?.lat, lng: loc?.lng, type: row.type, limit: 12);
});

final itemSheetProvider = FutureProvider.family<ItemWithShop?, String>((ref, id) {
  ref.watch(liveCatalogProvider);
  return ref.watch(findRepoProvider).item(id);
});
