import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/models.dart';
import 'layout.dart';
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

/// A parcel or an errand on the order pages (v2.0 section 6): what it is, for an errand the most
/// to spend, payment first, and after buying the price on the receipt with its photo. Then the
/// rider's fee and the total, all as the database saved them.
class RunSummary extends StatelessWidget {
  const RunSummary({super.key, required this.run, required this.deliveryFee, required this.total});
  final RunInfo run;
  final num deliveryFee;
  final num total;

  @override
  Widget build(BuildContext context) {
    final bought = run.goodsActual != null;
    final receipt = run.receiptUrl;
    return Spaced(
      gap: Space.s,
      children: [
        if ((run.what ?? '').trim().isNotEmpty) Text(run.what!.trim(), style: AppText.body),
        if (run.isErrand) ...[
          if (!bought && run.goodsLimit != null) KeyValueRow(label: S.mostToSpend, value: formatPrice(run.goodsLimit!)),
          if (run.advanceRequired)
            IconText(
              icon: run.advancePaid ? AppIcons.check : AppIcons.cash,
              text: run.advancePaid ? S.paymentReceived : S.waitingForPayment,
            ),
          if (bought) KeyValueRow(label: S.realPrice, value: formatPrice(run.goodsActual!)),
          if (receipt != null && receipt.isNotEmpty)
            Semantics(
              link: true,
              label: S.receipt,
              child: InkWell(
                borderRadius: Radii.smallImageAll,
                onTap: () => openUrl(receipt),
                child: ClipRRect(
                  borderRadius: Radii.smallImageAll,
                  child: Image.network(
                    receipt,
                    height: Sizes.receiptThumb,
                    fit: BoxFit.cover,
                    cacheHeight: (Sizes.receiptThumb * 2).round(),
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
        ],
        const Divider(),
        KeyValueRow(label: S.riderFee, value: formatPrice(deliveryFee)),
        KeyValueRow(
          label: run.isErrand && !bought ? S.youPayAtMostLabel : S.total,
          value: formatPrice(run.isErrand && !bought && run.goodsLimit != null ? run.goodsLimit! + deliveryFee : total),
          strong: true,
        ),
        const IconText(icon: AppIcons.cash, text: S.payCashAtDoor),
      ],
    );
  }
}
