import '../core/admin_path.dart';

import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/live.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_logic.dart';
import 'admin_widgets.dart';
import 'delivery_page.dart' show RiderSwitch;
import 'order_watch.dart';
import 'orders_page.dart';

/// Today and yesterday (Pakistan days), the last 7 days, and orders missing
/// costs across all days.
final _dashboardProvider =
    FutureProvider<
      ({DailyReport? today, DailyReport? yesterday, List<({DateTime day, int orders})> week, int missing})
    >((ref) async {
      ref.watch(liveOrdersProvider);
      final rows = await ref.read(adminRepoProvider).daily();
      final now = pkNow();
      final today = isoDay(now);
      final yesterday = isoDay(now.subtract(const Duration(days: 1)));
      return (
        today: rows.where((r) => isoDay(r.day) == today).firstOrNull,
        yesterday: rows.where((r) => isoDay(r.day) == yesterday).firstOrNull,
        week: lastSevenDays(rows, now),
        missing: rows.fold<int>(0, (a, r) => a + r.missingCosts),
      );
    });

/// Recent reviews, for today's average and low ratings this week.
final _recentReviewsProvider = FutureProvider<List<OrderReview>>((ref) async {
  ref.watch(liveReviewsProvider);
  final rows = await ref.read(adminRepoProvider).reviews(limit: 300);
  return [for (final r in rows) r.review];
});

/// Orders in progress.
final _liveOrdersListProvider = FutureProvider<List<Order>>((ref) async {
  ref.watch(liveOrdersProvider);
  final all = await ref.read(adminRepoProvider).orders(limit: 200);
  return [
    for (final o in all)
      if (!o.status.isFinished) o,
  ];
});

/// "What needs me now?" in one look.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(adminSettingsProvider);
    final stats = ref.watch(_dashboardProvider);
    final reviews = ref.watch(_recentReviewsProvider).value ?? const <OrderReview>[];
    final live = ref.watch(_liveOrdersListProvider);
    final setup = ref.watch(adminSetupProvider).value;
    final width = MediaQuery.sizeOf(context).width;

    final now = pkNow();
    final greeting = now.hour < 12
        ? S.goodMorning
        : now.hour < 17
        ? S.goodAfternoon
        : S.goodEvening;

    // 1. Store and rider switches side by side.
    final switches = settings.hasValue
        ? ResponsiveGrid(
            columns: width >= Breakpoints.medium ? 2 : 1,
            gap: Space.betweenCards(width),
            children: [
              _SwitchCard(
                on: settings.requireValue.isOpen,
                child: SwitchRow(
                  label: S.storeSwitch,
                  helper: settings.requireValue.isOpen ? S.storeOpenHelp : S.storeClosedHelp,
                  value: settings.requireValue.isOpen,
                  onChanged: (v) async {
                    final ok = await runSave(context, () => ref.read(adminRepoProvider).updateSettings({'is_open': v}));
                    if (ok && v) ref.read(orderWatchProvider.notifier).storeTurnedOn();
                    if (ok) ref.invalidate(adminSettingsProvider);
                  },
                ),
              ),
              _SwitchCard(
                on: settings.requireValue.riderAvailable,
                child: RiderSwitch(settings: settings.requireValue),
              ),
            ],
          )
        : settings.hasError
        ? ErrorState(onRetry: () => ref.invalidate(adminSettingsProvider))
        : const AdminListSkeleton(rows: 1);

    // 2. Needs attention.
    final waiting = [
      for (final o in live.value ?? const <Order>[])
        if (o.status == OrderStatus.placed) o,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final low = reviews.where((r) => r.rating <= 2 && r.createdAt.isAfter(weekAgo)).length;
    final missing = stats.value?.missing ?? 0;
    final reported = ref.watch(reportedOrdersProvider).value ?? const <Order>[];
    final attention = _AttentionCard(reported: reported, waiting: waiting, missing: missing, lowRatings: low);

    // 3. Today's figures compared with yesterday, in words.
    final t = stats.value?.today;
    final y = stats.value?.yesterday;
    final known = stats.hasValue;
    final todayRating = averageOn(reviews, isoDay(now));
    final yesterdayRating = averageOn(reviews, isoDay(now.subtract(const Duration(days: 1))));
    final figures = stats.hasValue
        ? ResponsiveGrid(
            columns: width >= Breakpoints.expanded ? 4 : 2,
            gap: Space.betweenCards(width),
            children: [
              _Figure(
                label: S.ordersToday,
                value: '${t?.orders ?? 0}',
                icon: AppIcons.orders,
                compare: compareCount(t?.orders ?? 0, known ? (y?.orders ?? 0) : null),
              ),
              _Figure(
                label: S.salesToday,
                value: formatPrice(t?.sales ?? 0),
                icon: AppIcons.cash,
                compare: compareMoney(t?.sales ?? 0, known ? (y?.sales ?? 0) : null),
              ),
              _Figure(
                label: S.profitToday,
                value: formatPrice(t?.profit ?? 0),
                icon: AppIcons.reports,
                compare: compareMoney(t?.profit ?? 0, known ? (y?.profit ?? 0) : null),
              ),
              _Figure(
                label: S.averageToday,
                value: todayRating == null ? '—' : formatRating(todayRating),
                icon: AppIcons.star,
                compare: compareRating(todayRating, yesterdayRating),
              ),
            ],
          )
        : stats.hasError
        ? ErrorState(onRetry: () => ref.invalidate(_dashboardProvider))
        : const AdminListSkeleton(rows: 1);

    // 4. Orders per day, last 7 days.
    final chart = stats.hasValue ? _WeekChart(week: stats.requireValue.week) : null;

    // 5. Live orders grouped by status.
    final liveOrders = live.hasValue
        ? _LiveOrders(orders: live.requireValue)
        : live.hasError
        ? ErrorState(onRetry: () => ref.invalidate(_liveOrdersListProvider))
        : const AdminListSkeleton(rows: 2);

    // 6. Setup checklist until it is complete.
    final s = settings.value;
    final steps = setup == null || s == null
        ? null
        : <(String, bool, String?)>[
            (
              S.setupHub,
              s.hubLat != StoreStatus.defaultHubLat || s.hubLng != StoreStatus.defaultHubLng,
              '$adminRoot/delivery',
            ),
            (S.setupFees, setup.fees, '$adminRoot/delivery'),
            (S.setupShop, setup.shop, '$adminRoot/shops'),
            (S.setupItem, setup.item, '$adminRoot/items'),
            (S.setupPhotos, setup.photos, '$adminRoot/shops'),
            (S.setupOpen, setup.hadOrder || s.isOpen, null),
          ];
    final checklist = steps == null || steps.every((x) => x.$2) ? null : _Checklist(steps: steps);

    return AdminPage(
      title: greeting,
      subtitle: DateFormat('EEEE d MMMM').format(now),
      onRefresh: () async {
        ref.invalidate(adminSettingsProvider);
        ref.invalidate(_dashboardProvider);
        ref.invalidate(_recentReviewsProvider);
        ref.invalidate(_liveOrdersListProvider);
        ref.invalidate(adminSetupProvider);
        await ref.read(orderWatchProvider.notifier).refresh();
      },
      children: [
        Spaced(
          gap: Space.betweenSections,
          children: [
            switches,
            attention,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: S.today),
                figures,
              ],
            ),
            ?chart,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title: S.liveOrders,
                  trailing: AppButton.text(label: S.seeAll, onPressed: () => context.go('$adminRoot/orders')),
                ),
                liveOrders,
              ],
            ),
            ?checklist,
          ],
        ),
      ],
    );
  }
}

class _SwitchCard extends StatelessWidget {
  const _SwitchCard({required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
    color: on ? AppColors.deliveredBg : AppColors.surfaceDim,
    borderColor: on ? AppColors.deliveredBg : AppColors.divider,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppBadge(
          label: on ? S.switchOn : S.switchOff,
          icon: on ? AppIcons.delivered : AppIcons.cancelled,
          accent: false,
        ),
        const SizedBox(height: Space.s),
        child,
      ],
    ),
  );
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({
    required this.reported,
    required this.waiting,
    required this.missing,
    required this.lowRatings,
  });
  final List<Order> reported;
  final List<Order> waiting;
  final int missing;
  final int lowRatings;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      // A customer who says the order didn't arrive comes first.
      for (final o in reported.take(5))
        _AttentionRow(
          icon: AppIcons.warning,
          color: AppColors.primary,
          text: S.notArrivedAttention(o.orderNumber),
          action: AppButton(
            label: S.openOrder,
            semanticLabel: '${S.openOrder} ${o.orderNumber}',
            onPressed: () => context.go('$adminRoot/orders/${o.id}'),
          ),
        ),
      for (final o in waiting.take(5))
        _AttentionRow(
          icon: AppIcons.timer,
          color: AppColors.primary,
          text: S.waitingOrder(o.orderNumber, o.customerName),
          extra: WaitingTimer(since: o.createdAt),
          action: AppButton(
            label: S.openOrder,
            semanticLabel: '${S.openOrder} ${o.orderNumber}',
            onPressed: () => context.go('$adminRoot/orders/${o.id}'),
          ),
        ),
      if (missing > 0)
        _AttentionRow(
          icon: AppIcons.warning,
          color: AppColors.placedFg,
          text: S.missingCosts(missing),
          action: AppButton.tonal(label: S.enterCosts, onPressed: () => context.go('$adminRoot/orders?costs=missing')),
        ),
      if (lowRatings > 0)
        _AttentionRow(
          icon: AppIcons.star,
          color: AppColors.star,
          text: S.lowRatingsWeek(lowRatings),
          action: AppButton.tonal(label: S.seeReviews, onPressed: () => context.go('$adminRoot/reviews')),
        ),
    ];
    return AppCard(
      color: rows.isEmpty ? AppColors.deliveredBg : AppColors.surface,
      borderColor: rows.isEmpty ? AppColors.deliveredBg : AppColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: S.needsAttention),
          if (rows.isEmpty)
            const IconText(icon: AppIcons.delivered, text: S.allClear)
          else
            for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: Space.l), r],
        ],
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({required this.icon, required this.color, required this.text, required this.action, this.extra});
  final IconData icon;
  final Color color;
  final String text;
  final Widget action;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final label = Row(
      children: [
        Icon(icon, color: color, fill: 1),
        const SizedBox(width: Space.m),
        Expanded(
          child: Wrap(
            spacing: Space.s,
            runSpacing: Space.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(text, style: AppText.itemTitle),
              ?extra,
            ],
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth < Breakpoints.compactRow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                label,
                const SizedBox(height: Space.s),
                Padding(
                  padding: const EdgeInsets.only(left: Sizes.icon + Space.m),
                  child: action,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: label),
                const SizedBox(width: Space.m),
                action,
              ],
            ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.icon, required this.compare});
  final String label;
  final String value;
  final IconData icon;
  final String compare;

  @override
  Widget build(BuildContext context) => AppCard(
    semanticLabel: '$label: $value. $compare',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconText(icon: icon, text: label),
        const SizedBox(height: Space.s),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: AppText.tabular(AppText.headline), maxLines: 1),
        ),
        const SizedBox(height: Space.xs),
        Text(compare, style: AppText.bodySmall),
      ],
    ),
  );
}

/// Simple bars in primary, one per day, with the count above and the day below.
class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.week});
  final List<({DateTime day, int orders})> week;

  static const _height = 140.0;

  @override
  Widget build(BuildContext context) {
    final most = week.fold<int>(0, (a, d) => math.max(a, d.orders));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: S.last7Days),
          SizedBox(
            height: _height + Space.xxxl + Space.l,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, d) in week.indexed) ...[
                  if (i > 0) const SizedBox(width: Space.s),
                  Expanded(
                    child: Semantics(
                      label: S.barLabel(DateFormat('EEEE').format(d.day), d.orders),
                      excludeSemantics: true,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('${d.orders}', style: AppText.tabular(AppText.label)),
                          const SizedBox(height: Space.xs),
                          Container(
                            constraints: const BoxConstraints(maxWidth: Sizes.touch),
                            height: most == 0 ? Space.xs : math.max(Space.xs, _height * d.orders / most),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.input / 2)),
                            ),
                          ),
                          const SizedBox(height: Space.s),
                          Text(DateFormat('EEE').format(d.day), style: AppText.caption),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// New, Confirmed and Out for delivery: columns from 840 px, a list on phones.
class _LiveOrders extends StatelessWidget {
  const _LiveOrders({required this.orders});
  final List<Order> orders;

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) return const Text(S.noLiveOrders, style: AppText.body);
    const groups = [OrderStatus.placed, OrderStatus.confirmed, OrderStatus.outForDelivery];
    Widget group(OrderStatus status) {
      final list = [
        for (final o in orders)
          if (o.status == status) o,
      ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            container: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: Row(
                children: [
                  StatusChip(status: status),
                  const SizedBox(width: Space.s),
                  Text('${list.length}', style: AppText.tabular(AppText.label)),
                ],
              ),
            ),
          ),
          if (list.isEmpty)
            const Text(S.nothingHere, style: AppText.bodySmall)
          else
            Spaced(
              gap: Space.m,
              children: [for (final o in list) _LiveOrderCard(order: o)],
            ),
        ],
      );
    }

    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, g) in groups.indexed) ...[
            if (i > 0) const SizedBox(width: Space.l),
            Expanded(child: group(g)),
          ],
        ],
      );
    }
    return Spaced(
      gap: Space.xl,
      children: [
        for (final g in groups)
          if (orders.any((o) => o.status == g)) group(g),
      ],
    );
  }
}

class _LiveOrderCard extends ConsumerStatefulWidget {
  const _LiveOrderCard({required this.order});
  final Order order;

  @override
  ConsumerState<_LiveOrderCard> createState() => _LiveOrderCardState();
}

class _LiveOrderCardState extends ConsumerState<_LiveOrderCard> {
  bool _busy = false;

  Future<void> _next(OrderStatus next) async {
    setState(() => _busy = true);
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).setStatus(widget.order.id, next),
      done: S.statusUpdated,
    );
    if (ok) {
      ref.invalidate(_liveOrdersListProvider);
      ref.read(liveProvider.notifier).catchUp();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final next = o.status.next;
    final nextLabel = switch (next) {
      OrderStatus.confirmed => S.confirmOrder,
      OrderStatus.outForDelivery => S.markOut,
      _ => S.markDelivered,
    };
    return AppCard(
      onTap: () => context.go('$adminRoot/orders/${o.id}'),
      semanticLabel: '${o.orderNumber}, ${o.customerName}, ${formatPrice(o.total)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(o.orderNumber, style: AppText.itemTitle)),
              PriceText(o.total, style: AppText.itemTitle),
            ],
          ),
          Text(
            '${o.customerName} · ${o.restaurantName}',
            style: AppText.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: Space.s),
          if (o.status == OrderStatus.placed)
            WaitingTimer(since: o.createdAt)
          else
            Text(formatDateTime(o.createdAt), style: AppText.tabular(AppText.bodySmall)),
          if (next != null) ...[
            const SizedBox(height: Space.m),
            AppButton.tonal(
              label: nextLabel,
              icon: next.icon,
              loading: _busy,
              semanticLabel: '${o.orderNumber}: $nextLabel',
              onPressed: () => _next(next),
            ),
          ],
        ],
      ),
    );
  }
}

class _Checklist extends StatelessWidget {
  const _Checklist({required this.steps});
  final List<(String, bool, String?)> steps;

  @override
  Widget build(BuildContext context) {
    final done = steps.where((s) => s.$2).length;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: S.setupTitle, subtitle: S.setupProgress(done, steps.length)),
          for (final (label, ok, to) in steps)
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.touch),
              child: Row(
                children: [
                  Icon(
                    ok ? AppIcons.delivered : AppIcons.radioOff,
                    fill: ok ? 1 : 0,
                    color: ok ? AppColors.deliveredFg : AppColors.outline,
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Text(
                      label,
                      style: AppText.body.copyWith(
                        color: ok ? AppColors.textMuted : AppColors.text,
                        decoration: ok ? TextDecoration.lineThrough : null,
                      ),
                    ),
                  ),
                  if (!ok && to != null) AppButton.text(label: S.doIt, onPressed: () => context.go(to)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
