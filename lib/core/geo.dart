import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Asks the browser for the location. Only call this after a tap.
/// Returns null if refused or unavailable.
Future<({double lat, double lng})?> currentLocation() {
  final c = Completer<({double lat, double lng})?>();
  try {
    web.window.navigator.geolocation.getCurrentPosition(
      ((web.GeolocationPosition p) {
        if (!c.isCompleted) c.complete((lat: p.coords.latitude, lng: p.coords.longitude));
      }).toJS,
      ((web.GeolocationPositionError _) {
        if (!c.isCompleted) c.complete(null);
      }).toJS,
      web.PositionOptions(enableHighAccuracy: true, timeout: 15000, maximumAge: 60000),
    );
  } catch (_) {
    if (!c.isCompleted) c.complete(null);
  }
  return c.future.timeout(const Duration(seconds: 20), onTimeout: () => null);
}
