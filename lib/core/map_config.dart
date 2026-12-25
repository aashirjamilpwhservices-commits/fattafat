// The free map services, in one place so the provider can be changed later.
// OpenFreeMap vector tiles with OpenStreetMap data, and Nominatim for addresses:
// no Google Maps, no Mapbox, no API key.

abstract final class MapConfig {
  /// The map style (v2.0): OpenFreeMap, free and without a key. Its credits
  /// ("OpenFreeMap", "OpenStreetMap") show on every map.
  static const styleUrl = 'https://tiles.openfreemap.org/styles/liberty';

  /// MapLibre GL JS, shipped with the app and loaded only when a map opens.
  static const mapLibreJs = 'assets/maplibre/maplibre-gl.js';
  static const mapLibreCss = 'assets/maplibre/maplibre-gl.css';

  /// A map that hasn't drawn after this long counts as not loaded.
  static const loadTimeout = Duration(seconds: 20);

  /// Address lookup. At most 1 request a second, never while typing.
  static const nominatimUrl = 'https://nominatim.openstreetmap.org';

  /// Search only in Pakistan, near the hub.
  static const countryCodes = 'pk';
  static const searchBoxDegrees = 0.35;

  static const lookupAfterStill = Duration(seconds: 1);
  static const minGap = Duration(seconds: 1);

  static const zoomPick = 16.0;
  static const zoomArea = 12.0;
  static const zoomPreview = 15.0;
  static const maxZoom = 19.0;
  static const minZoom = 5.0;

  /// A normal link for the rider, not an API.
  static String googleMapsLink(double lat, double lng) => 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
}
