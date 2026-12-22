import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import 'layout.dart';

/// `Rs 1,250` with tabular figures.
class PriceText extends StatelessWidget {
  const PriceText(this.value, {super.key, this.style = AppText.itemTitle, this.color});
  final num value;
  final TextStyle style;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      Text(formatPrice(value), style: AppText.tabular(style).copyWith(color: color));
}

/// Subtotal, Delivery fee, Total. Same block everywhere.
class BillSummary extends StatelessWidget {
  const BillSummary({
    super.key,
    required this.subtotal,
    required this.deliveryFee,
    this.deliveryFeeText,
    this.showCash = false,
  });

  final num subtotal;

  /// Null when the fee isn't known yet; then [deliveryFeeText] is shown.
  final num? deliveryFee;
  final String? deliveryFeeText;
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
                child: Text(deliveryFeeText ?? '', style: AppText.bodySmall, textAlign: TextAlign.end),
              ),
            ],
          ),
        const Divider(),
        KeyValueRow(label: S.total, value: formatPrice(total), strong: true),
        if (showCash)
          const IconText(icon: AppIcons.cash, text: S.cashOnDelivery),
      ],
    );
  }
}
