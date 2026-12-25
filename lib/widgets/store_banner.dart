import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../data/models.dart';
import 'layout.dart';

/// What customers are told about ordering now: the hero label, its symbol and
/// the line below the headline (null while open). The app writes both lines
/// from the real state, so they always agree (v1.5 sections 1 and 3).
({String label, IconData icon, String? line}) storeMessage(StoreStatus s) => switch (s.ordering) {
  Ordering.open => (
    label: s.opensAt == s.closesAt ? S.openNow : S.heroOpen(formatTimeOfDay(s.closesAt)),
    icon: AppIcons.schedule,
    line: null,
  ),
  Ordering.closedByHours => (
    label: S.heroClosed(formatTimeOfDay(s.opensAt)),
    icon: AppIcons.schedule,
    line: S.closedLineHours(urduOpensAt(s.opensAt)),
  ),
  // Nobody knows when the switch goes on again, so no time.
  Ordering.closedByHand => (label: S.heroClosedForNow, icon: AppIcons.schedule, line: S.closedLineHand),
  Ordering.noRider => (
    label: S.heroNoRider,
    icon: AppIcons.rider,
    line: s.riderOffMessage.trim().isEmpty ? S.noRiderLine : s.riderOffMessage.trim(),
  ),
};

/// The message on the shop page, in the cart and at checkout while customers
/// can't order, or null while they can.
String? orderingNotice(StoreStatus? s, {bool cart = false}) => switch (s?.ordering) {
  Ordering.closedByHours => S.errStoreClosed(formatTimeOfDay(s!.opensAt), formatTimeOfDay(s.closesAt)),
  Ordering.closedByHand => S.errClosedForNow,
  Ordering.noRider => cart ? S.noRiderCart : S.noRiderShop,
  _ => null,
};

/// The box for [orderingNotice]: amber with the rider symbol when no rider is
/// available, the plain closed box otherwise.
class OrderingBanner extends StatelessWidget {
  const OrderingBanner({super.key, required this.status, this.cart = false});
  final StoreStatus? status;
  final bool cart;

  @override
  Widget build(BuildContext context) {
    final text = orderingNotice(status, cart: cart);
    if (text == null) return const SizedBox.shrink();
    return status!.ordering == Ordering.noRider
        ? InfoBanner.warning(text: text, icon: AppIcons.rider)
        : InfoBanner(text: text, icon: AppIcons.schedule);
  }
}

/// The admin Settings preview: what customers see in the hero now.
class StoreBanner extends StatelessWidget {
  const StoreBanner({super.key, required this.status});
  final StoreStatus status;

  @override
  Widget build(BuildContext context) {
    final m = storeMessage(status);
    if (status.ordering == Ordering.open) {
      final allDay = status.opensAt == status.closesAt;
      return InfoBanner.success(
        text: allDay ? S.openNow : S.openUntil(formatTimeOfDay(status.closesAt)),
        icon: AppIcons.delivered,
      );
    }
    final text = '${m.label}\n${m.line}';
    return status.ordering == Ordering.noRider
        ? InfoBanner.warning(text: text, icon: m.icon)
        : InfoBanner(text: text, icon: m.icon);
  }
}
