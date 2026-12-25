import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';

enum OrderStatus {
  placed('placed', S.statusPlaced, AppIcons.placed, AppColors.placedBg, AppColors.placedFg),
  confirmed('confirmed', S.statusConfirmed, AppIcons.confirmed, AppColors.confirmedBg, AppColors.confirmedFg),
  outForDelivery('out_for_delivery', S.statusOut, AppIcons.outForDelivery, AppColors.outBg, AppColors.outFg),
  delivered('delivered', S.statusDelivered, AppIcons.delivered, AppColors.deliveredBg, AppColors.deliveredFg),
  cancelled('cancelled', S.statusCancelled, AppIcons.cancelled, AppColors.cancelledBg, AppColors.cancelledFg);

  const OrderStatus(this.db, this.label, this.icon, this.background, this.foreground);
  final String db;
  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;

  static OrderStatus parse(String s) => values.firstWhere((v) => v.db == s, orElse: () => OrderStatus.placed);

  OrderStatus? get next => switch (this) {
    placed => confirmed,
    confirmed => outForDelivery,
    outForDelivery => delivered,
    _ => null,
  };

  OrderStatus? get previous => switch (this) {
    outForDelivery => confirmed,
    delivered => outForDelivery,
    cancelled => confirmed,
    _ => null,
  };

  bool get isFinished => this == delivered || this == cancelled;

  /// The admin button that moves an order to this status.
  String get actionLabel => switch (this) {
    confirmed => S.confirmOrder,
    outForDelivery => S.markOut,
    _ => S.markDelivered,
  };
}

/// The word for a status, by kind of order (v2.0 section 6): a parcel is "Rider confirmed",
/// then "Picked up"; an errand is "Rider confirmed", then "Items bought". Shop orders keep theirs.
extension StatusWords on OrderStatus {
  String labelFor(String kind) => switch ((kind, this)) {
    ('parcel' || 'errand', OrderStatus.confirmed) => S.stepRiderConfirmed,
    ('parcel', OrderStatus.outForDelivery) => S.stepPickedUp,
    ('errand', OrderStatus.outForDelivery) => S.stepItemsBought,
    _ => label,
  };
}

/// Status color, icon and word together. Never color alone.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.kind = 'shop'});
  final OrderStatus status;

  /// shop, parcel or errand: picks the words.
  final String kind;

  @override
  Widget build(BuildContext context) =>
      _Pill(label: status.labelFor(kind), icon: status.icon, bg: status.background, fg: status.foreground);
}

/// Admin calls a Placed order New, the only red, filled chip. The other
/// states keep their pairs; each card has a bar on the left in [bar].
extension AdminStatus on OrderStatus {
  String get adminLabel => this == OrderStatus.placed ? S.newBadge : label;
  IconData get adminIcon => this == OrderStatus.placed ? AppIcons.statusNew : icon;
  Color get bar => switch (this) {
    OrderStatus.placed => AppColors.newOrderFg,
    OrderStatus.cancelled => AppColors.outline,
    _ => foreground,
  };
}

/// The admin's status chip: "New" filled red, the others as [StatusChip].
class AdminStatusChip extends StatelessWidget {
  const AdminStatusChip({super.key, required this.status});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) => status == OrderStatus.placed
      ? const _Pill(label: S.newBadge, icon: AppIcons.statusNew, bg: AppColors.newOrderFg, fg: AppColors.onNewOrderChip)
      : StatusChip(status: status);
}

/// Open or Closed chip using the Delivered / Cancelled pairs.
class OpenChip extends StatelessWidget {
  const OpenChip({super.key, required this.open});
  final bool open;

  @override
  Widget build(BuildContext context) => _Pill(
    label: open ? S.open : S.closed,
    icon: open ? AppIcons.delivered : AppIcons.schedule,
    bg: open ? AppColors.deliveredBg : AppColors.cancelledBg,
    fg: open ? AppColors.deliveredFg : AppColors.cancelledFg,
  );
}

/// Small neutral or accent badge, such as "Unavailable" or "Repeat".
class AppBadge extends StatelessWidget {
  const AppBadge({super.key, required this.label, this.icon, this.accent = false});
  final String label;
  final IconData? icon;
  final bool accent;

  @override
  Widget build(BuildContext context) => _Pill(
    label: label,
    icon: icon,
    bg: accent ? AppColors.accent : AppColors.surfaceDim,
    fg: accent ? AppColors.onAccent : AppColors.textMuted,
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.bg, required this.fg, this.icon});
  final String label;
  final IconData? icon;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: bg, borderRadius: Radii.pillAll),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            ExcludeSemantics(
              child: Icon(icon, size: AppText.caption.fontSize! + Space.xs, color: fg),
            ),
            const SizedBox(width: Space.xs),
          ],
          Flexible(
            child: Text(
              label,
              style: AppText.caption.copyWith(color: fg),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    ),
  );
}

/// One shop of a two-shop order: Preparing, Picked up, or Can't deliver (v2.0 section 5).
enum ShopStage { preparing, picked, cancelled }

class ShopStatusChip extends StatelessWidget {
  const ShopStatusChip({super.key, required this.stage});
  final ShopStage stage;

  @override
  Widget build(BuildContext context) => switch (stage) {
    ShopStage.preparing => const _Pill(
      label: S.shopPreparing,
      icon: AppIcons.store,
      bg: AppColors.placedBg,
      fg: AppColors.placedFg,
    ),
    ShopStage.picked => const _Pill(
      label: S.shopPicked,
      icon: AppIcons.rider,
      bg: AppColors.deliveredBg,
      fg: AppColors.deliveredFg,
    ),
    ShopStage.cancelled => const _Pill(
      label: S.shopCantDeliver,
      icon: AppIcons.blocked,
      bg: AppColors.cancelledBg,
      fg: AppColors.cancelledFg,
    ),
  };
}
