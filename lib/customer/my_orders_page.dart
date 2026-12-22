import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'order_actions.dart';

class MyOrdersPage extends ConsumerWidget {
  const MyOrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myOrdersProvider);
    final dismissed = ref.watch(dismissedReviewsProvider);
    final width = MediaQuery.sizeOf(context).width;

    Widget body;
    if (async.hasValue) {
      final list = async.requireValue;
      body = list.isEmpty
          ? EmptyState(
              icon: AppIcons.orders,
              message: S.noOrders,
              helper: S.noOrdersHelp,
              actionLabel: S.cartEmptyAction,
              actionIcon: AppIcons.restaurant,
              onAction: () => context.go('/'),
            )
          : Spaced(
              gap: Space.betweenCards(width),
              children: [
                for (final o in list)
                  if (wantsReview(o, dismissed))
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _OrderCard(order: o),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, 0),
                          child: ReviewPrompt(order: o),
                        ),
                      ],
                    )
                  else
                    _OrderCard(order: o),
              ],
            );
    } else if (async.hasError) {
      body = ErrorState(onRetry: () => ref.invalidate(myOrdersProvider));
    } else {
      body = const Spaced(
        gap: Space.m,
        children: [
          AppCard(child: SkeletonLines(lines: 3)),
          AppCard(child: SkeletonLines(lines: 3)),
        ],
      );
    }

    return PageScaffold(
      title: S.myOrdersTitle,
      maxWidth: Sizes.readingMaxWidth + Space.xxxl,
      onRefresh: () => ref.refresh(myOrdersProvider.future),
      children: [body],
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) => AppCard(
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
              StatusChip(status: order.status),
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
