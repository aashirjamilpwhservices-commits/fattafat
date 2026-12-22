// The free map services, in one place so the provider can be changed later.
// OpenStreetMap only: no Google Maps, no Mapbox, no API key.

abstract final class MapConfig {
  /// Map pictures. Never preload or bulk download them.
  static const tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Address lookup. At most 1 request a second, never while typing.
  static const nominatimUrl = 'https://nominatim.openstreetmap.org';

  /// Shown on every map.
  static const attribution = '© OpenStreetMap contributors';
  static const copyrightUrl = 'https://www.openstreetmap.org/copyright';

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
