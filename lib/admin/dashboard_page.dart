import 'alerts.dart';
import '../core/push_config.dart';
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
import '../data/push_repo.dart';
import '../data/admin_repo.dart';
import '../data/catalog_repo.dart' show storeStatusProvider;
import '../data/live.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../data/cart.dart' show prefs;
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_logic.dart';
import 'admin_widgets.dart';
import 'order_card.dart';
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

/// "What needs me now?" in one look. On computers (content 960 px or wider):
/// greeting with the switches, four figures, then Live orders beside Needs
/// attention and the last 7 days. On phones Live orders comes first.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(adminSettingsProvider);
    final stats = ref.watch(_dashboardProvider);
    final reviews = ref.watch(_recentReviewsProvider).value ?? const <OrderReview>[];
    final live = ref.watch(_liveOrdersListProvider);
    final setup = ref.watch(adminSetupProvider).value;

    final now = pkNow();
    final greeting = now.hour < 12
        ? S.goodMorning
        : now.hour < 17
        ? S.goodAfternoon
        : S.goodEvening;
    final today = isoDay(now);

    // Needs attention: everything but new orders, which are the red rows.
    final open = live.value ?? const <Order>[];
    final forgotten = [
      for (final o in open)
        if (isoDay(toPk(o.createdAt)) != today) o,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final low = reviews.where((r) => r.rating <= 2 && r.createdAt.isAfter(weekAgo)).toList();
    final missing = stats.value?.missing ?? 0;
    final reported = ref.watch(reportedOrdersProvider).value ?? const <Order>[];
    // While the store is open and no device has alerts, nobody hears orders when the page is closed.
    final devices = ref.watch(pushDevicesProvider).value;
    final alertsOff = alertsSetUp && (settings.value?.isOpen ?? false) && devices != null && devices.isEmpty;
    final attention = _AttentionCard(
      reported: reported,
      forgotten: forgotten,
      missing: missing,
      lowRatings: low,
      alertsOff: alertsOff,
      onTurnOnAlerts: () {
        final view = ref.read(alertsProvider).value?.view;
        if (view == AlertsView.off) {
          ref.read(alertsProvider.notifier).turnOn(context);
        } else {
          context.go('$adminRoot/settings');
        }
      },
    );

    // Today's figures compared with yesterday.
    final t = stats.value?.today;
    final y = stats.value?.yesterday;
    final known = stats.hasValue;
    final todayRating = averageOn(reviews, today);
    final yesterdayRating = averageOn(reviews, isoDay(now.subtract(const Duration(days: 1))));
    int sign(num a, num? b) => b == null ? 0 : (a - b).sign.toInt();
    List<Widget> figures() => [
      _Figure(
        label: S.ordersTodayLabel,
        value: '${t?.orders ?? 0}',
        icon: AppIcons.orders,
        compare: compareCount(t?.orders ?? 0, known ? (y?.orders ?? 0) : null),
        trend: sign(t?.orders ?? 0, known ? (y?.orders ?? 0) : null),
      ),
      _Figure(
        label: S.salesTodayLabel,
        value: formatPrice(t?.sales ?? 0),
        icon: AppIcons.cash,
        compare: compareMoney(t?.sales ?? 0, known ? (y?.sales ?? 0) : null),
        trend: sign(t?.sales ?? 0, known ? (y?.sales ?? 0) : null),
      ),
      _Figure(
        label: S.profitTodayLabel,
        value: formatPrice(t?.profit ?? 0),
        icon: AppIcons.reports,
        compare: compareMoney(t?.profit ?? 0, known ? (y?.profit ?? 0) : null),
        trend: sign(t?.profit ?? 0, known ? (y?.profit ?? 0) : null),
      ),
      _Figure(
        label: S.ratingTodayLabel,
        value: todayRating == null ? '—' : formatRating(todayRating),
        icon: AppIcons.star,
        compare: compareRating(todayRating, yesterdayRating),
        trend: todayRating == null ? 0 : sign(todayRating, yesterdayRating),
      ),
    ];
    Widget figureGrid(int columns) => stats.hasValue
        ? ResponsiveGrid(columns: columns, gap: Space.m, children: figures())
        : stats.hasError
        ? ErrorState(onRetry: () => ref.invalidate(_dashboardProvider))
        : const AdminListSkeleton(rows: 1);

    final chart = stats.hasValue ? _WeekChart(week: stats.requireValue.week) : null;

    final liveOrders = live.hasValue
        ? _LiveOrders(orders: live.requireValue, today: today)
        : live.hasError
        ? AppCard(child: ErrorState(onRetry: () => ref.invalidate(_liveOrdersListProvider)))
        : const AppCard(child: AdminListSkeleton(rows: 2));

    // The setup checklist until it is complete, above Live orders.
    final s = settings.value;
    final steps = setup == null || s == null
        ? null
        : <(String, bool, String?)>[
            (
              S.setupHub,
              s.hubLat != StoreStatus.defaultHubLat || s.hubLng != StoreStatus.defaultHubLng,
              '$adminRoot/delivery',
            ),
            (S.setupFees, setup.fees, '$adminRoot/rates'),
            (S.setupShop, setup.shop, '$adminRoot/shops'),
            (S.setupItem, setup.item, '$adminRoot/items'),
            (S.setupPhotos, setup.photos, '$adminRoot/shops'),
            (S.setupOpen, setup.hadOrder || s.isOpen, null),
          ];
    final checklist = steps == null || steps.every((x) => x.$2) ? null : _Checklist(steps: steps);

    Widget switches({required bool short}) => settings.hasValue
        ? _Switches(settings: settings.requireValue, short: short)
        : settings.hasError
        ? ErrorState(onRetry: () => ref.invalidate(adminSettingsProvider))
        : const SizedBox(height: Sizes.touch);

    // Shortcuts the owner needs while taking calls.
    final shortcuts = Wrap(
      spacing: Space.s,
      runSpacing: Space.s,
      children: [
        const PhoneOrderButton(),
        AppButton.outlined(label: S.ratesOpen, icon: AppIcons.rates, onPressed: () => context.go('$adminRoot/rates')),
      ],
    );

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(greeting, style: AppText.headline)),
        Text(DateFormat('EEEE d MMMM').format(now), style: AppText.bodySmall),
      ],
    );

    return AdminPage(
      title: null,
      onRefresh: () async {
        ref.invalidate(adminSettingsProvider);
        ref.invalidate(_dashboardProvider);
        ref.invalidate(_recentReviewsProvider);
        ref.invalidate(_liveOrdersListProvider);
        ref.invalidate(adminSetupProvider);
        await ref.read(orderWatchProvider.notifier).refresh();
      },
      children: [
        LayoutBuilder(
          builder: (context, c) {
            if (c.maxWidth >= Sizes.dashboardWide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: header),
                      const SizedBox(width: Space.l),
                      switches(short: false),
                    ],
                  ),
                  const SizedBox(height: Space.xl),
                  figureGrid(4),
                  const SizedBox(height: Space.l),
                  shortcuts,
                  const SizedBox(height: Space.xl),
                  if (checklist != null) ...[checklist, const SizedBox(height: Space.xl)],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: liveOrders),
                      const SizedBox(width: Space.xl),
                      SizedBox(
                        width: Sizes.dashboardSide,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            attention,
                            if (chart != null) ...[const SizedBox(height: Space.xl), chart],
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }
            return Spaced(
              gap: Space.xl,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    const SizedBox(height: Space.l),
                    switches(short: true),
                    const SizedBox(height: Space.m),
                    shortcuts,
                  ],
                ),
                ?checklist,
                liveOrders,
                attention,
                figureGrid(2),
                ?chart,
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Store and rider as two small pills: symbol, name, switch. Green when on,
/// grey when off; when off, a line below says what customers see.
class _Switches extends ConsumerWidget {
  const _Switches({required this.settings, required this.short});
  final StoreStatus settings;
  final bool short;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(adminRepoProvider);
    final store = _SwitchPill(
      icon: AppIcons.store,
      label: short ? S.storeShort : S.storeSwitch,
      semanticLabel: S.storeSwitch,
      value: settings.isOpen,
      offText: S.storeClosedHelp,
      onChanged: (v) async {
        final ok = await runSave(context, () => repo.updateSettings({'is_open': v}));
        if (ok && v) ref.read(orderWatchProvider.notifier).storeTurnedOn();
        if (ok) ref.invalidate(adminSettingsProvider);
      },
    );
    final rider = _SwitchPill(
      icon: AppIcons.rider,
      label: short ? S.riderShort : S.riderAvailable,
      semanticLabel: S.riderAvailable,
      value: settings.riderAvailable,
      offText: S.riderOffHelp,
      onChanged: (v) async {
        await runSave(context, () => repo.updateSettings({'rider_available': v}));
        ref.invalidate(adminSettingsProvider);
        ref.invalidate(storeStatusProvider);
      },
    );
    if (short) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: store),
          const SizedBox(width: Space.m),
          Expanded(child: rider),
        ],
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Sizes.dashboardSwitches),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(child: store),
          const SizedBox(width: Space.m),
          Flexible(child: rider),
        ],
      ),
    );
  }
}

class _SwitchPill extends StatelessWidget {
  const _SwitchPill({
    required this.icon,
    required this.label,
    required this.semanticLabel,
    required this.value,
    required this.offText,
    required this.onChanged,
  });
  final IconData icon;
  final String label;
  final String semanticLabel;
  final bool value;
  final String offText;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final fg = value ? AppColors.deliveredFg : AppColors.textMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          toggled: value,
          label: semanticLabel,
          child: Material(
            color: value ? AppColors.deliveredBg : AppColors.surfaceDim,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onChanged(!value),
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.s, Space.xs),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: fg, size: Sizes.iconSmall),
                      const SizedBox(width: Space.s),
                      Flexible(
                        child: Text(
                          label,
                          style: AppText.label.copyWith(color: fg),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: Space.s),
                      Switch(
                        value: value,
                        onChanged: onChanged,
                        activeTrackColor: AppColors.deliveredFg,
                        activeThumbColor: AppColors.onPrimary,
                        trackOutlineColor: WidgetStateProperty.resolveWith(
                          (st) => st.contains(WidgetState.selected) ? AppColors.deliveredFg : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!value)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.s, 0),
            child: Text(offText, style: AppText.caption),
          ),
      ],
    );
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({
    required this.reported,
    required this.forgotten,
    required this.missing,
    required this.lowRatings,
    this.alertsOff = false,
    this.onTurnOnAlerts,
  });
  final List<Order> reported;
  final List<Order> forgotten;
  final int missing;
  final List<OrderReview> lowRatings;
  final bool alertsOff;
  final VoidCallback? onTurnOnAlerts;

  @override
  Widget build(BuildContext context) {
    final yesterday = isoDay(pkNow().subtract(const Duration(days: 1)));
    final allYesterday = forgotten.every((o) => isoDay(toPk(o.createdAt)) == yesterday);
    final rows = <Widget>[
      // A customer who says the order didn't arrive comes first, in red.
      for (final o in reported.take(5))
        _AttentionRow(
          icon: AppIcons.warning,
          color: AppColors.primary,
          text: S.notArrivedAttention(o.orderNumber),
          action: S.openOrder,
          semanticAction: '${S.openOrder} ${o.orderNumber}',
          onTap: () => context.go('$adminRoot/orders/${o.id}'),
        ),
      if (alertsOff)
        _AttentionRow(
          icon: AppIcons.notificationsOff,
          color: AppColors.text,
          text: S.alertsOffTitle,
          detail: S.alertsOffHelp,
          action: S.alertsTurnOn,
          onTap: onTurnOnAlerts!,
        ),
      if (forgotten.isNotEmpty)
        _AttentionRow(
          icon: AppIcons.history,
          color: AppColors.placedFg,
          text: allYesterday ? S.stillOpenYesterday(forgotten.length) : S.stillOpenBefore(forgotten.length),
          detail: forgotten.take(3).map((o) => o.orderNumber).join(', '),
          action: S.see,
          onTap: () => forgotten.length == 1
              ? context.go('$adminRoot/orders/${forgotten.first.id}')
              : context.go('$adminRoot/orders'),
        ),
      if (missing > 0)
        _AttentionRow(
          icon: AppIcons.cash,
          color: AppColors.text,
          text: S.missingCosts(missing),
          detail: S.toSeeProfit,
          action: S.enter,
          semanticAction: S.enterCosts,
          onTap: () => context.go('$adminRoot/orders?status=costs'),
        ),
      if (lowRatings.isNotEmpty)
        _AttentionRow(
          icon: AppIcons.star,
          color: AppColors.text,
          text: S.lowRatingsWeek(lowRatings.length),
          detail: lowRatings.length == 1 ? S.starsCount(lowRatings.first.rating) : null,
          action: S.see,
          semanticAction: S.seeReviews,
          onTap: () => context.go('$adminRoot/reviews'),
        ),
    ];
    if (rows.isEmpty) {
      return const AppCard(
        color: AppColors.deliveredBg,
        borderColor: AppColors.deliveredBg,
        child: IconText(icon: AppIcons.delivered, text: S.allClear, color: AppColors.deliveredFg),
      );
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(header: true, child: const Text(S.needsAttention, style: AppText.title)),
              const SizedBox(width: Space.s),
              _CountBadge(count: rows.length, color: AppColors.placedBg, fg: AppColors.placedFg),
            ],
          ),
          const SizedBox(height: Space.s),
          for (final (i, r) in rows.indexed) ...[if (i > 0) const Divider(height: Space.s), r],
        ],
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({
    required this.icon,
    required this.color,
    required this.text,
    required this.action,
    required this.onTap,
    this.detail,
    this.semanticAction,
  });
  final IconData icon;
  final Color color;
  final String text;
  final String? detail;
  final String action;
  final String? semanticAction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: Sizes.touch),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s),
      child: Row(
        children: [
          Icon(icon, color: color, fill: 1),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: AppText.body.copyWith(color: color == AppColors.primary ? color : AppColors.text)),
                if (detail != null) Text(detail!, style: AppText.caption),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          AppButton.text(label: action, semanticLabel: semanticAction, onPressed: onTap),
        ],
      ),
    ),
  );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.color, required this.fg});
  final int count;
  final Color color;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: Sizes.countBadge),
    height: Sizes.countBadge,
    padding: const EdgeInsets.symmetric(horizontal: Space.xs),
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, borderRadius: Radii.pillAll),
    child: Text(
      '$count',
      style: AppText.tabular(AppText.caption.copyWith(color: fg, fontWeight: FontWeight.w700)),
    ),
  );
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.icon,
    required this.compare,
    required this.trend,
  });
  final String label;
  final String value;
  final IconData icon;
  final String compare;

  /// 1 better than yesterday, -1 less, 0 the same or unknown.
  final int trend;

  @override
  Widget build(BuildContext context) {
    final color = trend > 0 ? AppColors.deliveredFg : AppColors.textMuted;
    return AppCard(
      semanticLabel: '$label: $value. $compare',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconText(icon: icon, text: label, style: AppText.bodySmall),
            const SizedBox(height: Space.s),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: AppText.tabular(AppText.headline), maxLines: 1),
            ),
            const SizedBox(height: Space.xs),
            if (trend == 0)
              Text(compare, style: AppText.caption)
            else
              IconText(
                icon: trend > 0 ? AppIcons.trendingUp : AppIcons.trendingDown,
                text: compare,
                color: color,
                style: AppText.caption.copyWith(color: color),
              ),
          ],
        ),
      ),
    );
  }
}

/// One bar per day. Today is the strong red and named "Today", the other
/// days soft; a day with 0 orders has no bar, only the 0.
class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.week});
  final List<({DateTime day, int orders})> week;

  static const _height = 110.0;

  @override
  Widget build(BuildContext context) {
    final most = week.fold<int>(0, (a, d) => math.max(a, d.orders));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: const Text(S.lastSevenDays, style: AppText.title)),
          const SizedBox(height: Space.l),
          SizedBox(
            height: _height + Space.xxxl + Space.l,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, d) in week.indexed) ...[
                  if (i > 0) const SizedBox(width: Space.s),
                  Expanded(
                    child: Tooltip(
                      message: S.barLabel(DateFormat('EEE d MMM').format(d.day), d.orders),
                      triggerMode: TooltipTriggerMode.tap,
                      child: Semantics(
                        label: S.barLabel(DateFormat('EEEE d MMMM').format(d.day), d.orders),
                        excludeSemantics: true,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('${d.orders}', style: AppText.tabular(AppText.caption)),
                            const SizedBox(height: Space.xs),
                            if (d.orders > 0)
                              Container(
                                constraints: const BoxConstraints(maxWidth: Sizes.chartBar),
                                height: math.max(Space.xs, _height * d.orders / most),
                                decoration: BoxDecoration(
                                  color: i == week.length - 1 ? AppColors.primary : AppColors.chartSoft,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.input / 2)),
                                ),
                              ),
                            const SizedBox(height: Space.s),
                            Text(
                              i == week.length - 1 ? S.today : DateFormat('EEE').format(d.day),
                              style: AppText.caption,
                              maxLines: 1,
                            ),
                          ],
                        ),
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

enum _LiveFilter { all, placed, confirmed, out }

/// One list with filter chips: All, New, Confirmed, Out for delivery. All
/// is chosen every time the dashboard opens.
class _LiveOrders extends StatefulWidget {
  const _LiveOrders({required this.orders, required this.today});
  final List<Order> orders;
  final String today;

  @override
  State<_LiveOrders> createState() => _LiveOrdersState();
}

class _LiveOrdersState extends State<_LiveOrders> {
  static const _max = 8;
  var _filter = _LiveFilter.all;

  static OrderStatus? _status(_LiveFilter f) => switch (f) {
    _LiveFilter.all => null,
    _LiveFilter.placed => OrderStatus.placed,
    _LiveFilter.confirmed => OrderStatus.confirmed,
    _LiveFilter.out => OrderStatus.outForDelivery,
  };

  static String _label(_LiveFilter f) => switch (f) {
    _LiveFilter.all => S.chipAll,
    _LiveFilter.placed => S.groupNew,
    _LiveFilter.confirmed => OrderStatus.confirmed.label,
    _LiveFilter.out => OrderStatus.outForDelivery.label,
  };

  /// New (longest waiting first), then Out for delivery, then Confirmed.
  static int _rank(OrderStatus s) => switch (s) {
    OrderStatus.placed => 0,
    OrderStatus.outForDelivery => 1,
    _ => 2,
  };

  @override
  Widget build(BuildContext context) {
    final all = [...widget.orders]
      ..sort((a, b) {
        final r = _rank(a.status).compareTo(_rank(b.status));
        return r != 0 ? r : a.createdAt.compareTo(b.createdAt);
      });
    int count(_LiveFilter f) => f == _LiveFilter.all ? all.length : all.where((o) => o.status == _status(f)).length;
    final list = _filter == _LiveFilter.all ? all : all.where((o) => o.status == _status(_filter)).toList();
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;

    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final (i, f) in _LiveFilter.values.indexed) ...[
            if (i > 0) const SizedBox(width: Space.s),
            _LiveChip(
              label: _label(f),
              count: count(f),
              selected: _filter == f,
              alert: f == _LiveFilter.placed && count(f) > 0,
              onTap: () => setState(() => _filter = f),
            ),
          ],
        ],
      ),
    );

    final Widget body;
    if (list.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.l),
        child: Text(switch (_filter) {
          _LiveFilter.all => S.noLiveOrders,
          _LiveFilter.placed => S.noNewOrders,
          _LiveFilter.confirmed => S.noConfirmedOrders,
          _LiveFilter.out => S.noOutOrders,
        }, style: AppText.body),
      );
    } else {
      body = Spaced(
        gap: Space.s,
        children: [
          for (final o in list.take(_max))
            LayoutBuilder(
              builder: (context, c) =>
                  _LiveRow(order: o, phone: phone || c.maxWidth < Sizes.liveRowMin, today: widget.today),
            ),
          if (list.length > _max)
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton.text(
                label: S.seeAllNOrders(list.length),
                onPressed: () => context.go(
                  _filter == _LiveFilter.all
                      ? '$adminRoot/orders'
                      : '$adminRoot/orders?status=${switch (_filter) {
                          _LiveFilter.placed => 'new',
                          _LiveFilter.confirmed => 'confirmed',
                          _ => 'out',
                        }}',
                ),
              ),
            ),
        ],
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(header: true, child: const Text(S.liveOrders, style: AppText.title)),
            ),
            AppButton.text(label: S.seeAllOrders, onPressed: () => context.go('$adminRoot/orders')),
          ],
        ),
        const SizedBox(height: Space.s),
        chips,
        const SizedBox(height: Space.l),
        body,
      ],
    );
    // On phones the rows are cards of their own, not inside another card.
    return phone ? content : AppCard(child: content);
  }
}

class _LiveChip extends StatelessWidget {
  const _LiveChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.alert,
    required this.onTap,
  });
  final String label;
  final int count;
  final bool selected;
  final bool alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: '$label, $count',
    child: Material(
      color: selected ? AppColors.primaryContainer : AppColors.surface,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.primaryContainer : AppColors.outline)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Sizes.chip),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: AppText.label.copyWith(color: selected ? AppColors.primary : AppColors.text)),
                  const SizedBox(width: Space.s),
                  _CountBadge(
                    count: count,
                    color: alert ? AppColors.primary : AppColors.surfaceDim,
                    fg: alert ? AppColors.onPrimary : AppColors.text,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// One order: number and status, customer and shop, total and time, and
/// one button for the next step. A card with a full width button on phones.
class _LiveRow extends ConsumerStatefulWidget {
  const _LiveRow({required this.order, required this.phone, required this.today});
  final Order order;
  final bool phone;
  final String today;

  @override
  ConsumerState<_LiveRow> createState() => _LiveRowState();
}

class _LiveRowState extends ConsumerState<_LiveRow> {
  bool _busy = false;

  void _refresh() {
    ref.invalidate(_liveOrdersListProvider);
    ref.read(liveProvider.notifier).catchUp();
  }

  Future<void> _next(OrderStatus next) async {
    final o = widget.order;
    setState(() => _busy = true);
    final before = o.status;
    final repo = ref.read(adminRepoProvider);
    final ok = await runSave(
      context,
      () => repo.setStatus(o.id, next),
      done: S.statusNow(o.orderNumber, next.label),
      undo: () async {
        await repo.setStatus(o.id, before).catchError((_) {});
        _refresh();
      },
    );
    if (ok) _refresh();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final isNew = o.status == OrderStatus.placed;
    final open = '$adminRoot/orders/${o.id}';
    final next = o.status.next;
    final day = isoDay(toPk(o.createdAt));
    final yesterday = isoDay(pkNow().subtract(const Duration(days: 1)));

    final Widget button;
    if (isNew) {
      button = AppButton(
        label: S.open,
        icon: AppIcons.open,
        size: widget.phone ? AppButtonSize.main : AppButtonSize.normal,
        expand: widget.phone,
        semanticLabel: '${S.open} ${o.orderNumber}',
        onPressed: () => context.go(open),
      );
    } else {
      button = AppButton.outlined(
        label: (next ?? o.status).actionLabel,
        icon: next?.icon,
        loading: _busy,
        size: widget.phone ? AppButtonSize.main : AppButtonSize.normal,
        expand: widget.phone,
        semanticLabel: '${o.orderNumber}: ${(next ?? o.status).actionLabel}',
        onPressed: next == null ? null : () => _next(next),
      );
    }

    final Widget when = isNew
        ? WaitingTimer(since: o.createdAt)
        : day != widget.today
        ? IconText(
            icon: AppIcons.schedule,
            text: day == yesterday ? S.sinceYesterday : S.sinceDay(DateFormat('d MMM').format(toPk(o.createdAt))),
            color: AppColors.placedFg,
            style: AppText.caption.copyWith(color: AppColors.placedFg),
          )
        : Text(formatClock(o.createdAt), style: AppText.tabular(AppText.caption));

    final number = Text(o.orderNumber, style: AppText.itemTitle.copyWith(fontWeight: FontWeight.w700));
    final total = PriceText(o.total, style: AppText.label.copyWith(fontWeight: FontWeight.w700));
    final who = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(o.customerName, style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(
          '${o.restaurantName} · ${S.itemsCount(o.itemCount)}',
          style: AppText.caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    final Widget content = widget.phone
        ? Padding(
            padding: const EdgeInsets.all(Space.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          number,
                          const SizedBox(height: Space.xs),
                          AdminStatusChip(status: o.status),
                        ],
                      ),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [total, when]),
                  ],
                ),
                const SizedBox(height: Space.m),
                who,
                const SizedBox(height: Space.m),
                button,
              ],
            ),
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.m, Space.m),
            child: Row(
              children: [
                SizedBox(
                  width: Sizes.liveRowLead,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      number,
                      const SizedBox(height: Space.xs),
                      AdminStatusChip(status: o.status),
                    ],
                  ),
                ),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      who,
                      const SizedBox(height: Space.xs),
                      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: when),
                    ],
                  ),
                ),
                const SizedBox(width: Space.m),
                total,
                const SizedBox(width: Space.l),
                SizedBox(width: Sizes.liveRowButton, child: button),
              ],
            ),
          );

    return Semantics(
      container: true,
      child: Material(
        color: isNew ? AppColors.newOrderBg : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.cardAll,
          side: BorderSide(color: isNew ? AppColors.newOrderFg : AppColors.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.go(open),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ColoredBox(
                  color: o.status.bar,
                  child: const SizedBox(width: Sizes.statusBar),
                ),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The setup checklist while it isn't complete. It can be folded.
class _Checklist extends StatefulWidget {
  const _Checklist({required this.steps});
  final List<(String, bool, String?)> steps;

  @override
  State<_Checklist> createState() => _ChecklistState();
}

class _ChecklistState extends State<_Checklist> {
  static const _key = 'ff_admin_setup_folded';
  late bool _folded = prefs.getBool(_key) ?? true;

  @override
  Widget build(BuildContext context) {
    final steps = widget.steps;
    final done = steps.where((s) => s.$2).length;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: !_folded,
            child: InkWell(
              onTap: () {
                setState(() => _folded = !_folded);
                prefs.setBool(_key, _folded);
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.m, Space.m),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(S.setupTitle, style: AppText.title),
                          Text(S.setupProgress(done, steps.length), style: AppText.bodySmall),
                        ],
                      ),
                    ),
                    Icon(_folded ? AppIcons.dropDown : AppIcons.dropUp, color: AppColors.textMuted),
                  ],
                ),
              ),
            ),
          ),
          if (!_folded)
            Padding(
              padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.m, Space.m),
              child: Column(
                children: [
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
            ),
        ],
      ),
    );
  }
}
