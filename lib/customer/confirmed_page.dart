import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import 'crumbs.dart';
import 'call_us.dart';

class ConfirmedPage extends ConsumerWidget {
  const ConfirmedPage({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ownOrderProvider(orderId));

    final number = async.value?.orderNumber;
    return PageScaffold(
      breadcrumbs: [Crumbs.home, Crumbs.myOrders, if (number != null) (number, null)],
      maxWidth: Sizes.formMaxWidth + Space.xxxl,
      children: [
        if (async.hasValue && async.requireValue != null)
          Builder(
            builder: (context) {
              final o = async.requireValue!;
              final link = trackingLink(o.trackingToken);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const InfoBanner.success(text: S.orderPlaced, icon: AppIcons.delivered),
                  const SizedBox(height: Space.xl),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(S.orderNumber, style: AppText.bodySmall),
                        Row(
                          children: [
                            Flexible(
                              child: Semantics(
                                header: true,
                                container: true,
                                child: SelectableText(o.orderNumber, style: AppText.display),
                              ),
                            ),
                            const SizedBox(width: Space.m),
                            AppButton.tonal(
                              label: S.copy,
                              icon: AppIcons.copy,
                              size: AppButtonSize.small,
                              onPressed: () async {
                                await Clipboard.setData(ClipboardData(text: o.orderNumber));
                                if (context.mounted) AppSnackbar.show(context, S.numberCopied);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.l),
                        // An errand's price is known only from the receipt: "You pay at most".
                        o.run.isErrand && o.run.goodsActual == null && o.run.goodsLimit != null
                            ? KeyValueRow(
                                label: S.youPayAtMostLabel,
                                value: formatPrice(o.run.goodsLimit! + o.deliveryFee),
                                strong: true,
                              )
                            : KeyValueRow(label: S.total, value: formatPrice(o.total), strong: true),
                        const SizedBox(height: Space.s),
                        const IconText(icon: AppIcons.cash, text: S.cashOnDelivery),
                        const SizedBox(height: Space.l),
                        Text(
                          o.run.waitingForPayment ? S.payFirst(formatPrice(o.run.goodsLimit ?? 0)) : S.wellCall,
                          style: AppText.body,
                        ),
                        if (o.forSomeoneElse) ...[
                          const SizedBox(height: Space.s),
                          Text(S.bothCanTrack(o.receiverName!), style: AppText.body),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.xl),
                  AppButton(
                    label: S.trackOrder,
                    icon: AppIcons.forward,
                    size: AppButtonSize.main,
                    expand: true,
                    onPressed: () => context.go('/order/${o.id}'),
                  ),
                  const SizedBox(height: Space.m),
                  AppButton.outlined(
                    label: S.saveOnWhatsapp,
                    icon: AppIcons.share,
                    expand: true,
                    onPressed: () => whatsappShare(S.whatsappSaveText(o.orderNumber, link)),
                  ),
                  const SizedBox(height: Space.s),
                  const Text(S.saveOnWhatsappHelp, style: AppText.bodySmall, textAlign: TextAlign.center),
                  const SizedBox(height: Space.betweenSections),
                  const SectionHeader(title: S.needHelp),
                  Wrap(
                    spacing: Space.s,
                    runSpacing: Space.s,
                    children: [
                      AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callUs(context)),
                      AppButton.tonal(label: S.whatsapp, icon: AppIcons.whatsapp, onPressed: () => whatsappUs(context)),
                    ],
                  ),
                ],
              );
            },
          )
        else if (async.hasValue)
          EmptyState(
            icon: AppIcons.orders,
            message: S.notFound,
            helper: S.notFoundHelp,
            actionLabel: S.goHome,
            onAction: () => context.go('/'),
          )
        else if (async.hasError)
          ErrorState(onRetry: () => ref.invalidate(ownOrderProvider(orderId)))
        else
          const AppCard(child: SkeletonLines(lines: 5)),
      ],
    );
  }
}
