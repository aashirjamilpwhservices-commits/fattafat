// Material Symbols Rounded only. Screens use these names.
// One exception: the official WhatsApp glyph, because people know that logo.
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

abstract final class AppIcons {
  static const IconData call = Symbols.call_rounded;

  /// The official WhatsApp glyph, from the Font Awesome Free Brands font
  /// bundled as assets/fonts/WhatsAppGlyph.otf.
  static const IconData whatsapp = IconData(0xf232, fontFamily: 'WhatsAppGlyph');
  static const IconData home = Symbols.home_rounded;
  static const IconData cart = Symbols.shopping_bag_rounded;
  static const IconData orders = Symbols.receipt_long_rounded;
  static const IconData restaurant = Symbols.restaurant_rounded;
  static const IconData add = Symbols.add_rounded;
  static const IconData remove = Symbols.remove_rounded;
  static const IconData delete = Symbols.delete_rounded;
  static const IconData close = Symbols.close_rounded;
  static const IconData back = Symbols.arrow_back_rounded;
  static const IconData forward = Symbols.arrow_forward_rounded;
  static const IconData chevronRight = Symbols.chevron_right_rounded;
  static const IconData schedule = Symbols.schedule_rounded;
  static const IconData timer = Symbols.timer_rounded;
  static const IconData location = Symbols.my_location_rounded;
  static const IconData locationOn = Symbols.location_on_rounded;
  static const IconData map = Symbols.map_rounded;
  static const IconData error = Symbols.error_rounded;
  static const IconData info = Symbols.info_rounded;
  static const IconData warning = Symbols.warning_rounded;
  static const IconData fitScreen = Symbols.fit_screen_rounded;
  static const IconData refresh = Symbols.refresh_rounded;
  static const IconData cash = Symbols.payments_rounded;
  static const IconData share = Symbols.share_rounded;
  static const IconData link = Symbols.link_rounded;
  static const IconData copy = Symbols.content_copy_rounded;
  static const IconData edit = Symbols.edit_rounded;
  static const IconData store = Symbols.storefront_rounded;
  static const IconData menuBook = Symbols.menu_book_rounded;
  static const IconData dashboard = Symbols.dashboard_rounded;
  static const IconData areas = Symbols.pin_drop_rounded;
  static const IconData rates = Symbols.price_change_rounded;
  static const IconData settings = Symbols.settings_rounded;
  static const IconData people = Symbols.group_rounded;
  static const IconData reports = Symbols.bar_chart_rounded;
  static const IconData more = Symbols.more_horiz_rounded;
  static const IconData moreVert = Symbols.more_vert_rounded;
  static const IconData logout = Symbols.logout_rounded;
  static const IconData volumeOn = Symbols.volume_up_rounded;
  static const IconData volumeOff = Symbols.volume_off_rounded;
  static const IconData play = Symbols.play_arrow_rounded;
  static const IconData pause = Symbols.pause_rounded;
  static const IconData parcel = Symbols.package_2_rounded;
  static const IconData errand = Symbols.shopping_basket_rounded;
  static const IconData checklist = Symbols.checklist_rounded;
  static const IconData bag = Symbols.local_mall_rounded;
  static const IconData upload = Symbols.upload_rounded;
  static const IconData image = Symbols.image_rounded;
  static const IconData arrowUp = Symbols.arrow_upward_rounded;
  static const IconData arrowDown = Symbols.arrow_downward_rounded;
  static const IconData search = Symbols.search_rounded;
  static const IconData download = Symbols.download_rounded;
  static const IconData wifiOff = Symbols.wifi_off_rounded;
  static const IconData undo = Symbols.undo_rounded;
  static const IconData check = Symbols.check_rounded;
  static const IconData checkCircle = Symbols.check_circle_rounded;
  static const IconData camera = Symbols.photo_camera_rounded;
  static const IconData note = Symbols.sticky_note_2_rounded;
  static const IconData lock = Symbols.lock_rounded;
  static const IconData calendar = Symbols.calendar_month_rounded;
  static const IconData visibility = Symbols.visibility_rounded;
  static const IconData visibilityOff = Symbols.visibility_off_rounded;
  static const IconData repeat = Symbols.repeat_rounded;
  static const IconData widgets = Symbols.widgets_rounded;

  static const IconData star = Symbols.star_rounded;
  static const IconData account = Symbols.account_circle_rounded;
  static const IconData person = Symbols.person_rounded;
  static const IconData mail = Symbols.mail_rounded;
  static const IconData devices = Symbols.devices_rounded;
  static const IconData admin = Symbols.admin_panel_settings_rounded;
  static const IconData rider = Symbols.two_wheeler_rounded;
  static const IconData radius = Symbols.radar_rounded;
  static const IconData category = Symbols.category_rounded;
  static const IconData openExternal = Symbols.open_in_new_rounded;
  static const IconData notifications = Symbols.notifications_active_rounded;
  static const IconData notificationsOff = Symbols.notifications_off_rounded;
  static const IconData grid = Symbols.apps_rounded;
  static const IconData pickFood = Symbols.storefront_rounded;
  static const IconData addPhoto = Symbols.add_a_photo_rounded;
  static const IconData privacy = Symbols.shield_rounded;
  static const IconData radioOff = Symbols.radio_button_unchecked_rounded;
  static const IconData help = Symbols.help_rounded;

  // Home hero symbols, shown filled.
  static const IconData lunch = Symbols.lunch_dining_rounded;
  static const IconData pizza = Symbols.local_pizza_rounded;
  static const IconData bakery = Symbols.bakery_dining_rounded;
  static const IconData ramen = Symbols.ramen_dining_rounded;
  static const IconData grill = Symbols.outdoor_grill_rounded;

  /// The hero mosaic, in order. Change here when other shop types launch.
  static const heroTiles = [lunch, rider, bakery, ramen, store, pizza];

  /// Icons a shop type can use. Icon fonts are trimmed at build time, so the
  /// list is fixed in the app; the database stores the name.
  static const Map<String, IconData> shopTypes = {
    'restaurant': Symbols.restaurant_rounded,
    'bakery_dining': Symbols.bakery_dining_rounded,
    'grocery': Symbols.grocery_rounded,
    'checkroom': Symbols.checkroom_rounded,
    'flatware': Symbols.flatware_rounded,
    'local_pharmacy': Symbols.local_pharmacy_rounded,
    'devices': Symbols.devices_rounded,
    'toys': Symbols.toys_rounded,
    'menu_book': Symbols.menu_book_rounded,
    'spa': Symbols.spa_rounded,
    'storefront': Symbols.storefront_rounded,
  };

  static IconData shopType(String? name) => shopTypes[name] ?? Symbols.storefront_rounded;

  // Status symbols.
  static const IconData placed = Symbols.receipt_long_rounded;
  static const IconData confirmed = Symbols.task_alt_rounded;
  static const IconData outForDelivery = Symbols.two_wheeler_rounded;
  static const IconData delivered = Symbols.check_circle_rounded;
  static const IconData cancelled = Symbols.cancel_rounded;

  /// Admin calls a Placed order New, with this symbol.
  static const IconData statusNew = Symbols.notifications_active_rounded;

  // Admin lists: filter chips, dates and the dashboard.
  static const IconData filter = Symbols.filter_list_rounded;
  static const IconData today = Symbols.calendar_today_rounded;
  static const IconData chooseDates = Symbols.edit_calendar_rounded;
  static const IconData dropDown = Symbols.arrow_drop_down_rounded;
  static const IconData dropUp = Symbols.arrow_drop_up_rounded;
  static const IconData trendingUp = Symbols.trending_up_rounded;
  static const IconData trendingDown = Symbols.trending_down_rounded;
  static const IconData history = Symbols.history_rounded;
  static const IconData blocked = Symbols.block_rounded;
  static const IconData open = Symbols.open_in_new_rounded;
}
