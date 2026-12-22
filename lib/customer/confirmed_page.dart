import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/account_repo.dart';
import '../data/catalog_repo.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import 'account_page.dart';

class ConfirmedPage extends ConsumerWidget {
  const ConfirmedPage({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(ownOrderProvider(orderId));
    final phone = ref.watch(contactNumberProvider);

    return PageScaffold(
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
                        Semantics(header: true, container: true, child: Text(o.orderNumber, style: AppText.display)),
                        const SizedBox(height: Space.l),
                        KeyValueRow(label: S.total, value: formatPrice(o.total), strong: true),
                        const SizedBox(height: Space.s),
                        const IconText(icon: AppIcons.cash, text: S.cashOnDelivery),
                        const SizedBox(height: Space.l),
                        const Text(S.wellCall, style: AppText.body),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.xl),
                  AppButton(
                    label: S.trackOrder,
                    icon: AppIcons.forward,
                    large: true,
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
                  if (!ref.watch(accountProvider.select((a) => a.signedIn))) ...[
                    const SizedBox(height: Space.betweenSections),
                    const AddEmailCard(),
                  ],
                  const SizedBox(height: Space.betweenSections),
                  const SectionHeader(title: S.needHelp),
                  Wrap(
                    spacing: Space.s,
                    runSpacing: Space.s,
                    children: [
                      AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(phone)),
                      AppButton.tonal(
                        label: S.whatsapp,
                        icon: AppIcons.whatsapp,
                        onPressed: () => whatsappNumber(phone),
                      ),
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
