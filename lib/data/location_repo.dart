import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/map_config.dart';
import '../core/supa.dart';
import 'cart.dart';
import 'live.dart';
import 'models.dart';

/// A place found by the address lookup.
class FoundPlace {
  const FoundPlace({
    required this.lat,
    required this.lng,
    required this.areaName,
    required this.line,
    required this.label,
  });
  final double lat;
  final double lng;
  final String areaName;
  final String line;

  /// Full name for search results.
  final String label;
}

/// Delivery quotes from Supabase, and address lookups from OpenStreetMap
/// Nominatim with its rules: 1 request a second at most, and results kept
/// for the session.
class LocationRepo {
  LocationRepo();

  final _cache = <String, Object?>{};
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _queue = Future.value();

  /// Is this point inside the city circle, and how far from the office (straight line).
  Future<LocationCheck> check(double lat, double lng) async {
    final res = await supa.rpc('location_check', params: {'p_lat': lat, 'p_lng': lng});
    return LocationCheck.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// The fee for these shops to this point (v2.0). Reasons come back with ok false.
  Future<PointQuote> pointQuote(PointAsk a) async {
    final res = await supa.rpc(
      'point_quote',
      params: {'p_kind': a.kind, 'p_pick_lat': a.pickLat, 'p_pick_lng': a.pickLng, 'p_lat': a.lat, 'p_lng': a.lng},
    );
    return PointQuote.fromJson(Map<String, dynamic>.from(res as Map));
  }

  Future<ShopQuote> shopQuote(List<String> shops, double lat, double lng) async {
    final res = await supa.rpc('shop_quote', params: {'p_shops': shops, 'p_lat': lat, 'p_lng': lng});
    return ShopQuote.fromJson(Map<String, dynamic>.from(res as Map));
  }

  /// Runs Nominatim requests one at a time, at least a second apart.
  Future<T> _throttled<T>(Future<T> Function() run) {
    final done = Completer<T>();
    _queue = _queue.then((_) async {
      final wait = MapConfig.minGap - DateTime.now().difference(_last);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
      _last = DateTime.now();
      try {
        done.complete(await run());
      } catch (e, st) {
        done.completeError(e, st);
      }
    });
    return done.future;
  }

  Future<Object?> _get(String path, Map<String, String> query) async {
    final uri = Uri.parse('${MapConfig.nominatimUrl}$path')
        .replace(queryParameters: {...query, 'format': 'jsonv2', 'addressdetails': '1', 'accept-language': 'en'});
    final key = uri.toString();
    if (_cache.containsKey(key)) return _cache[key];
    final body = await _throttled(() async {
      final res = await http.get(uri).timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) throw StateError('LOOKUP_${res.statusCode}');
      return jsonDecode(utf8.decode(res.bodyBytes));
    });
    _cache[key] = body;
    return body;
  }

  static FoundPlace? _place(Object? j) {
    if (j is! Map || j['lat'] == null) return null;
    final a = (j['address'] as Map?) ?? const {};
    String? pick(List<String> keys) {
      for (final k in keys) {
        final v = a[k];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
      return null;
    }

    final area = pick(['neighbourhood', 'suburb', 'quarter', 'residential', 'hamlet', 'village', 'town', 'city']) ?? '';
    final road = pick(['road', 'pedestrian', 'street']);
    final house = pick(['house_number']);
    final name = (j['name'] as String?)?.trim();
    final line = [
      if (name != null && name.isNotEmpty && name != road && name != area) name,
      if (road != null) house == null ? road : '$house $road',
    ].join(', ');
    return FoundPlace(
      lat: double.parse('${j['lat']}'),
      lng: double.parse('${j['lon']}'),
      areaName: area,
      line: line,
      label: (j['display_name'] as String?) ?? line,
    );
  }

  /// Address for a map point. Returns null when nothing useful is found.
  Future<FoundPlace?> reverse(double lat, double lng) async {
    // Round so tiny moves reuse the cached answer.
    final body = await _get('/reverse', {'lat': lat.toStringAsFixed(5), 'lon': lng.toStringAsFixed(5), 'zoom': '18'});
    return _place(body);
  }

  /// Places matching [q] near the hub. Only called when Search is tapped.
  Future<List<FoundPlace>> search(String q, double hubLat, double hubLng) async {
    const d = MapConfig.searchBoxDegrees;
    final body = await _get('/search', {
      'q': q.trim(),
      'countrycodes': MapConfig.countryCodes,
      'viewbox': '${hubLng - d},${hubLat + d},${hubLng + d},${hubLat - d}',
      'bounded': '1',
      'limit': '5',
    });
    return [for (final j in (body as List? ?? const [])) ?_place(j)];
  }
}

final locationRepoProvider = Provider((ref) => LocationRepo());

/// The delivery location, remembered in the browser.
class DeliveryLocationNotifier extends Notifier<DeliveryLocation?> {
  static const _key = 'ff_location';

  @override
  DeliveryLocation? build() {
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return DeliveryLocation.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  void set(DeliveryLocation? l) {
    state = l;
    if (l == null) {
      prefs.remove(_key);
    } else {
      prefs.setString(_key, jsonEncode(l.toJson()));
    }
  }
}

final deliveryLocationProvider = NotifierProvider<DeliveryLocationNotifier, DeliveryLocation?>(
  DeliveryLocationNotifier.new,
);

/// The fee for the shops in the cart to the saved location, from `shop_quote`. Null without
/// a location or with an empty cart. Asked again when the shops, the location or the rates change.
final cartQuoteProvider = FutureProvider<ShopQuote?>((ref) async {
  final loc = ref.watch(deliveryLocationProvider);
  final shops = ref.watch(cartProvider.select((c) => c.shopIds.join(',')));
  ref.watch(liveCatalogProvider);
  if (loc == null || shops.isEmpty) return null;
  return ref.watch(locationRepoProvider).shopQuote(shops.split(','), loc.lat, loc.lng);
});

/// What Rider bulao asks the database for: the kind, the pickup point (empty for "Any shop") and
/// where it goes.
typedef PointAsk = ({String kind, double? pickLat, double? pickLng, double lat, double lng});

/// The rider's fee from `point_quote`, asked again when the rates change.
final pointQuoteProvider = FutureProvider.family<PointQuote, PointAsk>((ref, a) {
  ref.watch(liveCatalogProvider);
  return ref.watch(locationRepoProvider).pointQuote(a);
});

/// Is the saved location inside the city circle (v2.0)? Null until a location is set.
final locationCheckProvider = FutureProvider<LocationCheck?>((ref) async {
  final loc = ref.watch(deliveryLocationProvider);
  ref.watch(liveCatalogProvider);
  if (loc == null) return null;
  return ref.watch(locationRepoProvider).check(loc.lat, loc.lng);
});
