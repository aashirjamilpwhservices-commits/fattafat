import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/models.dart';
import 'money.dart';
import 'status_chip.dart';

/// The items of an order. With two shops, each shop's items come under its name with
/// Preparing or Picked up; a shop that couldn't deliver has its items crossed out with
/// the reason, and the total above them is already the new one (v2.0 section 5).
class OrderItemsList extends StatelessWidget {
  const OrderItemsList({super.key, required this.order, required this.status, this.showStages = true});
  final OrderShops order;
  final OrderStatus status;

  /// Shows each shop's Preparing or Picked up.
  final bool showStages;

  ShopStage _stage(OrderStore s) => s.cancelled
      ? ShopStage.cancelled
      : (s.picked || status == OrderStatus.outForDelivery || status == OrderStatus.delivered)
      ? ShopStage.picked
      : ShopStage.preparing;

  @override
  Widget build(BuildContext context) {
    Widget row(OrderItem i, {bool struck = false}) {
      final style = struck
          ? AppText.body.copyWith(color: AppColors.textMuted, decoration: TextDecoration.lineThrough)
          : AppText.body;
      return Padding(
        padding: const EdgeInsets.only(bottom: Space.s),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(S.qtyName(i.quantity, i.name, i.unitLabel), style: style)),
            const SizedBox(width: Space.l),
            if (struck)
              Text(formatPrice(i.price * i.quantity), style: AppText.tabular(style))
            else
              PriceText(i.price * i.quantity, style: AppText.body),
          ],
        ),
      );
    }

    // One shop, or an order from before v2.0: a plain list.
    final grouped = order.stores.length > 1 || order.stores.any((s) => s.cancelled);
    if (!grouped) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final i in order.items) row(i)]);
    }
    final known = {for (final s in order.stores) s.id};
    final loose = [
      for (final i in order.items)
        if (!known.contains(i.storeId)) i,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (n, s) in order.stores.indexed) ...[
          if (n > 0) const SizedBox(height: Space.m),
          Semantics(
            container: true,
            child: Row(
              children: [
                Expanded(
                  child: Text(s.name, style: AppText.label.copyWith(color: AppColors.textMuted)),
                ),
                if (showStages && status != OrderStatus.cancelled) ...[
                  const SizedBox(width: Space.s),
                  ShopStatusChip(stage: _stage(s)),
                ],
              ],
            ),
          ),
          const SizedBox(height: Space.s),
          for (final i in order.itemsOf(s)) row(i, struck: s.cancelled),
          if (s.cancelled && (s.cancelReason ?? '').trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Text(S.shopCancelledWhy(s.cancelReason!.trim()), style: AppText.bodySmall),
            ),
        ],
        for (final i in loose) row(i),
      ],
    );
  }
}
