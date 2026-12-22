import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/account_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'add_to_cart.dart';
import 'order_actions.dart';
import 'sign_in_dialog.dart';

class MyOrdersPage extends ConsumerWidget {
  const MyOrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(accountProvider.select((a) => a.signedIn));
    return PageScaffold(
      title: S.myOrdersTitle,
      maxWidth: Sizes.readingMaxWidth + Space.xxxl,
      onRefresh: () => ref.refresh(myOrdersProvider.future),
      children: [
        OrderList(
          empty: EmptyState(
            icon: AppIcons.orders,
            message: signedIn ? S.noOrdersForEmail : S.noOrders,
            helper: signedIn ? null : S.noOrdersHelp,
            actionLabel: S.cartEmptyAction,
            actionIcon: AppIcons.restaurant,
            onAction: () => context.go('/'),
            secondary: signedIn
                ? null
                : AppButton.text(
                    label: S.otherDeviceSignIn,
                    onPressed: () async {
                      if (await showSignInDialog(context) && context.mounted) context.go('/account');
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// The customer's orders with live status, delivery confirm, review and
/// Order again. Used by My orders and My account.
class OrderList extends ConsumerWidget {
  const OrderList({super.key, required this.empty});
  final Widget empty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myOrdersProvider);
    final dismissed = ref.watch(dismissedReviewsProvider);
    final width = MediaQuery.sizeOf(context).width;

    if (async.hasValue) {
      final list = async.requireValue;
      if (list.isEmpty) return empty;
      return Spaced(
        gap: Space.betweenCards(width),
        children: [
          for (final o in list)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _OrderCard(order: o),
                if (o.status == OrderStatus.outForDelivery && !o.confirmedByCustomer) ...[
                  const SizedBox(height: Space.s),
                  ReceivedCard(order: o),
                ],
                if (wantsReview(o, dismissed))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, 0),
                    child: ReviewPrompt(order: o),
                  ),
              ],
            ),
        ],
      );
    }
    if (async.hasError) return ErrorState(onRetry: () => ref.invalidate(myOrdersProvider));
    return const Spaced(
      gap: Space.m,
      children: [
        AppCard(child: SkeletonLines(lines: 3)),
        AppCard(child: SkeletonLines(lines: 3)),
      ],
    );
  }
}

class _OrderCard extends ConsumerWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
    onTap: () => context.go('/order/${order.id}'),
    semanticLabel: '${order.orderNumber}, ${order.status.label}',
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(order.orderNumber, style: AppText.title),
              const SizedBox(height: Space.xs),
              Text(order.restaurantName, style: AppText.body),
              Text(formatDateTime(order.createdAt), style: AppText.tabular(AppText.bodySmall)),
              const SizedBox(height: Space.s),
              Wrap(
                spacing: Space.s,
                runSpacing: Space.s,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(status: order.status),
                  if (order.status == OrderStatus.delivered)
                    AppButton.tonal(
                      label: S.orderAgain,
                      icon: AppIcons.repeat,
                      onPressed: () => orderAgain(context, ref, order),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: Space.l),
        PriceText(order.total),
        const ExcludeSemantics(child: Icon(AppIcons.chevronRight, color: AppColors.textMuted)),
      ],
    ),
  );
}
