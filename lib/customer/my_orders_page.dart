import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/order_timeline.dart';
import '../widgets/shop_image.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'add_to_cart.dart';
import 'crumbs.dart';
import 'my_details.dart';
import 'order_actions.dart';
import 'call_us.dart';

/// My orders (section 15): In progress and Past orders on the left; from
/// 960 px a 360 px column on the right with Find order and Your details.
class MyOrdersPage extends ConsumerWidget {
  const MyOrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final two = width >= Sizes.ordersTwoColumns;
    final hasOrders = ref.watch(myOrdersProvider).value?.isNotEmpty ?? false;
    final side = [FindOrderCard(hasOrders: hasOrders), const YourDetailsCard()];
    return PageScaffold(
      breadcrumbs: const [Crumbs.home, (S.myOrdersTitle, null)],
      title: S.myOrdersTitle,
      maxWidth: Sizes.customerMaxWidth,
      onRefresh: () => ref.refresh(myOrdersProvider.future),
      children: [
        if (two)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(child: OrderList()),
              const SizedBox(width: Space.xl),
              SizedBox(
                width: Sizes.ordersSide,
                child: Spaced(gap: Space.l, children: side),
              ),
            ],
          )
        else
          Spaced(gap: Space.betweenSections, children: [const OrderList(), ...side]),
      ],
    );
  }
}

/// An order still needs the customer while it is on its way, or while
/// "Did you get it?" waits for an answer.
bool _inProgress(Order o) => !o.status.isFinished || showsDeliveredCheck(o);

/// The customer's orders: one card per order in progress, then one list of
/// past orders, 10 at a time.
class OrderList extends ConsumerStatefulWidget {
  const OrderList({super.key});

  @override
  ConsumerState<OrderList> createState() => _OrderListState();
}

class _OrderListState extends ConsumerState<OrderList> {
  static const _page = 10;
  int _shown = _page;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myOrdersProvider);
    final dismissed = ref.watch(dismissedReviewsProvider);

    if (async.hasValue) {
      final list = async.requireValue;
      if (list.isEmpty) {
        return AppCard(
          child: EmptyState(
            icon: AppIcons.orders,
            message: S.noOrders,
            helper: S.noOrdersHelp,
            actionLabel: S.seeShops,
            actionIcon: AppIcons.store,
            onAction: () => context.go('/?s=shops'),
          ),
        );
      }
      final active = list.where(_inProgress).toList();
      final past = list.where((o) => !_inProgress(o)).toList();
      // The review question shows only on the latest delivered order.
      final latestDelivered = past.where((o) => o.status == OrderStatus.delivered).firstOrNull;
      final reviewFor = latestDelivered != null && wantsReview(latestDelivered, dismissed) ? latestDelivered.id : null;
      final shown = past.take(_shown).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (active.isNotEmpty) ...[
            const SectionHeader(title: S.inProgress),
            Spaced(
              gap: Space.m,
              children: [for (final o in active) _ActiveCard(order: o)],
            ),
            if (past.isNotEmpty) const SizedBox(height: Space.betweenSections),
          ],
          if (past.isNotEmpty) ...[
            const SectionHeader(title: S.pastOrders),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < shown.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    _PastRow(order: shown[i], askReview: shown[i].id == reviewFor),
                  ],
                ],
              ),
            ),
            if (past.length > _shown) ...[
              const SizedBox(height: Space.m),
              Center(
                child: AppButton.outlined(label: S.showMore, onPressed: () => setState(() => _shown += _page)),
              ),
            ],
          ],
        ],
      );
    }
    if (async.hasError) return ErrorState(onRetry: () => ref.invalidate(myOrdersProvider));
    return const _OrdersSkeleton();
  }
}

/// The shop's square picture for an order. A deleted shop keeps its name.
class _OrderThumb extends ConsumerWidget {
  const _OrderThumb({required this.order, required this.size});
  final Order order;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Two shops: the first shop's picture; the name says both.
    final id = order.restaurantId ?? order.stores.firstOrNull?.restaurantId;
    final shop = ref.watch(restaurantsProvider).value?.where((r) => r.id == id).firstOrNull;
    return ShopImage(
      id: id ?? order.restaurantName,
      name: order.restaurantName,
      imageUrl: shop?.imageUrl,
      typeIcon: shop?.storeTypeIcon,
      height: size,
      radius: Radii.smallImage,
      small: true,
    );
  }
}

/// One line about where the order is. Parcels and errands have no shop getting it ready.
String _stepLine(Order o) => switch (o.status) {
  OrderStatus.placed when o.run.waitingForPayment => S.waitingForPayment,
  OrderStatus.placed => S.stepPlacedLine,
  OrderStatus.confirmed when o.run.isParcel => S.stepRiderOnWayToPickup,
  OrderStatus.confirmed when o.run.isErrand => o.run.waitingForPayment ? S.waitingForPayment : S.stepRiderShopping,
  OrderStatus.confirmed => S.stepConfirmedLine,
  OrderStatus.outForDelivery => S.stepOutLine,
  _ => '',
};

class _ActiveCard extends ConsumerWidget {
  const _ActiveCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    final narrow = MediaQuery.sizeOf(context).width < Breakpoints.compactRow;
    final line = _stepLine(o);
    final buttons = Wrap(
      spacing: Space.s,
      runSpacing: Space.s,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (o.status == OrderStatus.placed)
          AppButton.text(label: S.cancelOrder, onPressed: () => cancelOwnOrder(context, ref, o)),
        AppButton.text(label: S.call, icon: AppIcons.call, onPressed: () => callUs(context)),
        AppButton(label: S.trackOrder, size: AppButtonSize.main, onPressed: () => context.go('/order/${o.id}')),
      ],
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _OrderThumb(order: o, size: Sizes.activeThumb),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.restaurantName, style: AppText.itemTitle),
                    Text(
                      '${o.orderNumber} · ${S.itemsCount(o.itemCount)} · ${formatWhen(o.createdAt)}',
                      style: AppText.tabular(AppText.bodySmall),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Space.m),
              PriceText(o.total),
            ],
          ),
          const SizedBox(height: Space.l),
          StepBar(current: o.status),
          if (canConfirmReceived(o)) ...[const SizedBox(height: Space.l), ReceivedCard(order: o)],
          if (showsDeliveredCheck(o)) ...[
            const SizedBox(height: Space.l),
            DeliveredCheckCard(key: ValueKey('check-${o.id}'), order: o),
          ],
          if (!o.status.isFinished) ...[
            const SizedBox(height: Space.l),
            const Divider(height: 1),
            const SizedBox(height: Space.m),
            if (narrow) ...[
              if (line.isNotEmpty) Text(line, style: AppText.bodySmall),
              const SizedBox(height: Space.s),
              buttons,
            ] else
              Row(
                children: [
                  Expanded(child: Text(line, style: AppText.bodySmall)),
                  buttons,
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _PastRow extends ConsumerWidget {
  const _PastRow({required this.order, required this.askReview});
  final Order order;
  final bool askReview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    final narrow = MediaQuery.sizeOf(context).width < Breakpoints.compactRow;
    final names = o.items.take(2).map((i) => S.qtyName(i.quantity, i.name)).join(', ');
    final more = o.items.length > 2 ? ' ${S.moreItems(o.items.length - 2)}' : '';
    final action = o.status == OrderStatus.delivered
        ? AppButton.tonal(label: S.orderAgain, size: AppButtonSize.small, onPressed: () => orderAgain(context, ref, o))
        : AppButton.text(label: S.details, size: AppButtonSize.small, onPressed: () => context.go('/order/${o.id}'));
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(o.restaurantName, style: AppText.itemTitle),
        Text(
          '${o.orderNumber} · $names$more',
          style: AppText.tabular(AppText.bodySmall),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        Text(formatDateTime(o.createdAt), style: AppText.tabular(AppText.bodySmall)),
        const SizedBox(height: Space.s),
        StatusChip(status: o.status, kind: o.kind),
      ],
    );
    return InkWell(
      onTap: () => context.go('/order/${o.id}'),
      child: Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _OrderThumb(order: o, size: Sizes.orderThumb),
                const SizedBox(width: Space.m),
                Expanded(child: info),
                if (!narrow) ...[
                  const SizedBox(width: Space.m),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      PriceText(o.total),
                      const SizedBox(height: Space.s),
                      action,
                    ],
                  ),
                ],
              ],
            ),
            // On phones the total and the button get their own line.
            if (narrow) ...[
              const SizedBox(height: Space.s),
              Row(
                children: [
                  const SizedBox(width: Sizes.orderThumb + Space.m),
                  Expanded(child: PriceText(o.total)),
                  action,
                ],
              ),
            ],
            if (askReview)
              Padding(
                padding: const EdgeInsets.only(left: Sizes.orderThumb + Space.m, top: Space.s),
                child: ReviewPrompt(order: o),
              ),
          ],
        ),
      ),
    );
  }
}

/// The same shapes as the cards it stands for.
class _OrdersSkeleton extends StatelessWidget {
  const _OrdersSkeleton();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Skeleton(width: Sizes.cartPanelWidth / 3, height: Space.l),
      const SizedBox(height: Space.m),
      for (var i = 0; i < 3; i++) ...[
        const AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skeleton.box(width: Sizes.orderThumb, height: Sizes.orderThumb),
              SizedBox(width: Space.m),
              Expanded(child: SkeletonLines(lines: 3)),
            ],
          ),
        ),
        const SizedBox(height: Space.m),
      ],
    ],
  );
}
