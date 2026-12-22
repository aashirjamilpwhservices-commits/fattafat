import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/order_repo.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';

class MyOrdersPage extends ConsumerWidget {
  const MyOrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myOrdersProvider);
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
                  AppCard(
                    onTap: () => context.go('/order/${o.id}'),
                    semanticLabel: '${o.orderNumber}, ${o.status.label}',
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(o.orderNumber, style: AppText.title),
                              const SizedBox(height: Space.xs),
                              Text(o.restaurantName, style: AppText.body),
                              Text(formatDateTime(o.createdAt), style: AppText.tabular(AppText.bodySmall)),
                              const SizedBox(height: Space.s),
                              StatusChip(status: o.status),
                            ],
                          ),
                        ),
                        const SizedBox(width: Space.l),
                        PriceText(o.total),
                        const ExcludeSemantics(child: Icon(AppIcons.chevronRight, color: AppColors.textMuted)),
                      ],
                    ),
                  ),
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
