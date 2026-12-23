import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import 'layout.dart';

/// `Rs 1,250` with tabular figures, and the unit label after it when there is one.
class PriceText extends StatelessWidget {
  const PriceText(this.value, {super.key, this.style = AppText.itemTitle, this.color, this.unit});
  final num value;
  final TextStyle style;
  final Color? color;

  /// Such as "1 kg". Shown in smaller muted text after the price.
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final u = shownUnit(unit) ?? '';
    if (u.isEmpty) return Text(formatPrice(value), style: AppText.tabular(style).copyWith(color: color));
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: formatPrice(value),
            style: AppText.tabular(style).copyWith(color: color),
          ),
          TextSpan(
            text: S.perUnit(u),
            style: AppText.caption.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// Subtotal, Delivery fee, Total. Same block everywhere.
class BillSummary extends StatelessWidget {
  const BillSummary({
    super.key,
    required this.subtotal,
    required this.deliveryFee,
    this.deliveryFeeText,
    this.minDeliveryFee,
    this.showCash = false,
  });

  final num subtotal;

  /// Null when the fee isn't known yet; then [deliveryFeeText] is shown.
  final num? deliveryFee;
  final String? deliveryFeeText;

  /// When the fee isn't known, the total shows "From" with this fee added.
  final num? minDeliveryFee;
  final bool showCash;

  @override
  Widget build(BuildContext context) {
    final total = subtotal + (deliveryFee ?? 0);
    return Spaced(
      gap: Space.s,
      children: [
        KeyValueRow(label: S.subtotal, value: formatPrice(subtotal)),
        if (deliveryFee != null)
          KeyValueRow(label: S.deliveryFee, value: formatPrice(deliveryFee!))
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(S.deliveryFee, style: AppText.body.copyWith(color: AppColors.textMuted)),
              ),
              const SizedBox(width: Space.l),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(deliveryFeeText ?? '', style: AppText.tabular(AppText.body), textAlign: TextAlign.end),
                ),
              ),
            ],
          ),
        const Divider(),
        KeyValueRow(
          label: S.total,
          value: deliveryFee == null && minDeliveryFee != null
              ? S.fromPrice(formatPrice(subtotal + minDeliveryFee!))
              : formatPrice(total),
          strong: true,
        ),
        if (showCash) const IconText(icon: AppIcons.cash, text: S.cashOnDelivery),
      ],
    );
  }
}
