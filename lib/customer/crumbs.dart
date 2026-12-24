import '../core/strings.dart';

/// The parts of the customer breadcrumbs (section 10). Each is (label, address);
/// a null address is plain text.
typedef Crumb = (String, String?);

abstract final class Crumbs {
  static const Crumb home = (S.navHome, '/');
  static const Crumb myOrders = (S.navOrders, '/orders');
  static const Crumb trackOrder = (S.trackOrder, null);

  /// A shop type opens Home with that type already chosen.
  static Crumb type(String id, String name) => (name, '/?s=shops&type=$id');

  static Crumb shop(String id, String name) => (name, '/r/$id');

  /// Home › {shop} › Cart; with an empty cart, Home › Cart.
  static List<Crumb> cart({String? shopId, String? shopName}) => [
    home,
    if (shopId != null && shopName != null) shop(shopId, shopName),
    (S.navCart, '/cart'),
  ];
}
