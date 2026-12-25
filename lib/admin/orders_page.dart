import '../core/admin_path.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import 'phone_order.dart' deferred as phone;
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/form_frame.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/order_items.dart';
import '../widgets/order_timeline.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';
import 'delete_dialogs.dart';
import 'menu_chip.dart';
import 'order_card.dart';
import 'order_run_cards.dart';
import '../widgets/search_field.dart';
import '../core/map_config.dart';
import '../widgets/osm_map.dart' show MapPreview;
import 'order_watch.dart';
import '../data/live.dart';
import '../widgets/stars.dart';

/// The date chip: All dates, Today, Yesterday, Last 7 days or chosen dates.
enum DateFilter {
  all(S.allDates),
  today(S.todayOnly),
  yesterday(S.yesterday),
  last7(S.last7),
  custom(S.chooseDates);

  const DateFilter(this.label);
  final String label;

  static DateFilter parse(String? s) => values.firstWhere((v) => v.name == s, orElse: () => all);
}

/// The status chip: All orders, each status, or Needs costs.
enum StatusFilter {
  all(null, S.allOrders, AppIcons.filter),
  newOrders(OrderStatus.placed, S.groupNew, AppIcons.statusNew),
  confirmed(OrderStatus.confirmed, S.statusConfirmed, AppIcons.confirmed),
  out(OrderStatus.outForDelivery, S.statusOut, AppIcons.outForDelivery),
  delivered(OrderStatus.delivered, S.statusDelivered, AppIcons.delivered),
  cancelled(OrderStatus.cancelled, S.statusCancelled, AppIcons.cancelled),
  costs(OrderStatus.delivered, S.needsCosts, AppIcons.cash);

  const StatusFilter(this.status, this.label, this.icon);
  final OrderStatus? status;
  final String label;
  final IconData icon;

  /// The key in the address and in the counts.
  String get key => switch (this) {
    newOrders => 'new',
    costs => 'costs',
    _ => name,
  };

  String get countKey => switch (this) {
    all => 'all',
    costs => 'costs',
    _ => status!.db,
  };

  static StatusFilter parse(String? s) => values.firstWhere((v) => v.key == s, orElse: () => all);
}

/// Everything the Orders list is filtered by. Kept in the address
/// (`?status=delivered&date=today`), so Back and refresh keep it.
class OrdersQuery {
  const OrdersQuery({
    this.status = StatusFilter.all,
    this.date = DateFilter.all,
    this.from,
    this.to,
    this.search = '',
    this.shopId,
    this.kind,
  });

  factory OrdersQuery.fromUri(Map<String, String> p) {
    DateTime? day(String? s) => s == null ? null : DateTime.tryParse(s);
    final costs = p['costs'] == 'missing';
    return OrdersQuery(
      status: costs ? StatusFilter.costs : StatusFilter.parse(p['status']),
      date: DateFilter.parse(p['date']),
      from: day(p['from']),
      to: day(p['to']),
      search: p['q'] ?? '',
      shopId: p['shop'],
      kind: const ['shop', 'parcel', 'errand', 'phone'].contains(p['kind']) ? p['kind'] : null,
    );
  }

  final StatusFilter status;
  final DateFilter date;

  /// Chosen dates, as Pakistan calendar days (to is included).
  final DateTime? from;
  final DateTime? to;
  final String search;
  final String? shopId;

  /// v2.0: shop, parcel, errand or phone; null for all.
  final String? kind;

  bool get searching => search.trim().isNotEmpty;
  bool get isDefault => status == StatusFilter.all && date == DateFilter.all && shopId == null && kind == null;

  Map<String, String> toParams() => {
    if (status != StatusFilter.all) 'status': status.key,
    if (date != DateFilter.all) 'date': date.name,
    if (date == DateFilter.custom && from != null) 'from': _ymd(from!),
    if (date == DateFilter.custom && to != null) 'to': _ymd(to!),
    if (searching) 'q': search.trim(),
    'shop': ?shopId,
    'kind': ?kind,
  };

  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Start and end in UTC for the Pakistan-time days chosen.
  (DateTime?, DateTime?) get range {
    final now = pkNow();
    final todayPk = DateTime.utc(now.year, now.month, now.day);
    DateTime utc(DateTime pkMidnight) => pkMidnight.subtract(const Duration(hours: 5));
    DateTime pkDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);
    return switch (date) {
      DateFilter.all => (null, null),
      DateFilter.today => (utc(todayPk), null),
      DateFilter.yesterday => (utc(todayPk.subtract(const Duration(days: 1))), utc(todayPk)),
      DateFilter.last7 => (utc(todayPk.subtract(const Duration(days: 6))), null),
      DateFilter.custom => (
        from == null ? null : utc(pkDay(from!)),
        to == null ? null : utc(pkDay(to!).add(const Duration(days: 1))),
      ),
    };
  }

  String get dateLabel => date == DateFilter.custom && from != null && to != null
      ? (from == to ? formatDay(from!) : '${formatDay(from!)} to ${formatDay(to!)}')
      : date.label;

  @override
  bool operator ==(Object other) =>
      other is OrdersQuery &&
      other.status == status &&
      other.date == date &&
      other.from == from &&
      other.to == to &&
      other.search == search &&
      other.shopId == shopId &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(status, date, from, to, search, shopId, kind);
}

bool needsCosts(Order o) =>
    o.status == OrderStatus.delivered && (o.admin?.costPaid == null || o.admin?.riderCost == null);

/// Orders for a query, newest first. A search looks through all dates.
final adminOrdersProvider = FutureProvider.family<List<Order>, OrdersQuery>((ref, f) async {
  ref.watch(liveOrdersProvider);
  final (from, to) = f.searching ? (null, null) : f.range;
  final costs = f.status == StatusFilter.costs;
  var list = await ref
      .read(adminRepoProvider)
      .orders(
        status: f.status.status,
        fromUtc: from,
        toUtc: to,
        limit: costs ? 1000 : 200,
        search: f.searching ? f.search : null,
        shopId: f.shopId,
        kind: f.kind,
      );
  if (costs) list = list.where(needsCosts).toList();
  return list;
});

/// Counts for the status menu, following the chosen dates.
final orderCountsProvider = FutureProvider.family<Map<String, int>, (DateTime?, DateTime?)>((ref, r) {
  ref.watch(liveOrdersProvider);
  return ref.read(adminRepoProvider).orderCounts(fromUtc: r.$1, toUtc: r.$2);
});

/// Orders the customer says didn't arrive, oldest report first.
final reportedOrdersProvider = FutureProvider<List<Order>>((ref) {
  ref.watch(liveOrdersProvider);
  return ref.read(adminRepoProvider).reportedOrders();
});

final adminOrderProvider = FutureProvider.family<Order?, String>((ref, id) {
  ref.watch(liveOrdersProvider);
  ref.watch(liveReviewsProvider);
  return ref.read(adminRepoProvider).order(id);
});

class OrdersPage extends ConsumerStatefulWidget {
  const OrdersPage({super.key, this.orderId, this.query = const OrdersQuery()});
  final String? orderId;
  final OrdersQuery query;

  @override
  ConsumerState<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends ConsumerState<OrdersPage> {
  late final _search = TextEditingController(text: widget.query.search);
  Timer? _debounce;

  /// Finished orders chosen for Delete; null when not selecting.
  Set<String>? _selected;

  OrdersQuery get _q => widget.query;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  String _path(OrdersQuery q, [String? id]) => Uri(
    path: id == null ? '$adminRoot/orders' : '$adminRoot/orders/$id',
    queryParameters: q.toParams().isEmpty ? null : q.toParams(),
  ).toString();

  void _go(OrdersQuery q) {
    setState(() => _selected = null);
    context.go(_path(q, widget.orderId));
  }

  void _open(String id) => context.go(_path(_q, id));

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _go(
        OrdersQuery(
          status: _q.status,
          date: _q.date,
          from: _q.from,
          to: _q.to,
          search: v,
          shopId: _q.shopId,
          kind: _q.kind,
        ),
      );
    });
  }

  Future<void> _pickDate(DateFilter d) async {
    if (d != DateFilter.custom) {
      return _go(OrdersQuery(status: _q.status, date: d, search: _q.search, shopId: _q.shopId, kind: _q.kind));
    }
    final now = pkNow();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDateRange: _q.from != null && _q.to != null ? DateTimeRange(start: _q.from!, end: _q.to!) : null,
    );
    if (picked == null || !mounted) return;
    _go(
      OrdersQuery(
        status: _q.status,
        date: DateFilter.custom,
        from: picked.start,
        to: picked.end,
        search: _q.search,
        shopId: _q.shopId,
        kind: _q.kind,
      ),
    );
  }

  Future<void> _deleteSelected(List<Order> all) async {
    final chosen = all.where((o) => _selected?.contains(o.id) ?? false).toList();
    final ok = await deleteOrders(context, ref, chosen);
    if (!ok || !mounted) return;
    setState(() => _selected = null);
    ref.invalidate(adminOrdersProvider);
    ref.invalidate(orderCountsProvider);
    if (chosen.any((o) => o.id == widget.orderId)) context.go(_path(_q));
  }

  Widget _filters() {
    final counts = ref.watch(orderCountsProvider(_q.range)).value;
    final q = _q;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(controller: _search, hint: S.searchOrdersHint, onChanged: _onSearch),
        const SizedBox(height: Space.m),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MenuChip<StatusFilter>(
              icon: AppIcons.filter,
              value: q.status,
              isDefault: q.status == StatusFilter.all,
              choices: [
                for (final f in StatusFilter.values)
                  MenuChoice(
                    f,
                    f.label,
                    icon: f.icon,
                    count: counts?[f.countKey] ?? (counts == null ? null : 0),
                    dividerBefore: f == StatusFilter.costs,
                  ),
              ],
              onSelected: (f) => _go(
                OrdersQuery(
                  status: f,
                  date: q.date,
                  from: q.from,
                  to: q.to,
                  search: q.search,
                  shopId: q.shopId,
                  kind: q.kind,
                ),
              ),
            ),
            MenuChip<DateFilter>(
              icon: AppIcons.today,
              value: q.date,
              label: q.dateLabel,
              isDefault: q.date == DateFilter.all,
              choices: [
                for (final d in DateFilter.values)
                  MenuChoice(d, d.label, icon: d == DateFilter.custom ? AppIcons.chooseDates : AppIcons.today),
              ],
              onSelected: _pickDate,
            ),
            MenuChip<String>(
              icon: AppIcons.orders,
              value: q.kind ?? 'all',
              isDefault: q.kind == null,
              choices: const [
                MenuChoice('all', S.allKinds),
                MenuChoice('shop', S.kindShop, icon: AppIcons.store),
                MenuChoice('parcel', S.parcelLabel, icon: AppIcons.parcel),
                MenuChoice('errand', S.errandLabel, icon: AppIcons.errand),
                MenuChoice('phone', S.kindPhone, icon: AppIcons.call),
              ],
              onSelected: (k) => _go(
                OrdersQuery(
                  status: q.status,
                  date: q.date,
                  from: q.from,
                  to: q.to,
                  search: q.search,
                  shopId: q.shopId,
                  kind: k == 'all' ? null : k,
                ),
              ),
            ),
            if (!q.isDefault) ClearFiltersButton(onPressed: () => _go(OrdersQuery(search: q.search))),
          ],
        ),
      ],
    );
  }

  Widget _list() {
    final q = _q;
    final async = ref.watch(adminOrdersProvider(q));
    final watch = ref.watch(orderWatchProvider);
    if (async.hasError && !async.hasValue) {
      return ErrorState(onRetry: () => ref.invalidate(adminOrdersProvider(q)));
    }
    if (!async.hasValue) return const AdminListSkeleton();
    final list = async.requireValue;
    final reported = q.isDefault && !q.searching
        ? (ref.watch(reportedOrdersProvider).value ?? const <Order>[])
        : const <Order>[];
    final shown = list.map((o) => o.id).toSet();

    // With a filter on, a new order outside it must not be missed.
    final hidden = watch.newIds.difference(shown).length;
    final banner = hidden > 0 && (!q.isDefault || q.searching)
        ? Padding(
            padding: const EdgeInsets.only(top: Space.l),
            child: InfoBanner.error(
              text: S.newOutsideFilter(hidden),
              icon: AppIcons.statusNew,
              action: AppButton.tonal(
                label: S.show,
                onPressed: () {
                  _search.clear();
                  _go(const OrdersQuery(status: StatusFilter.newOrders));
                },
              ),
            ),
          )
        : null;

    if (list.isEmpty && reported.isEmpty) {
      final filtered = !q.isDefault || q.searching;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?banner,
          const SizedBox(height: Space.l),
          EmptyState(
            icon: AppIcons.orders,
            message: q.searching
                ? S.ordersNoMatch(q.search.trim())
                : filtered
                ? S.noOrdersMatch(
                    q.status == StatusFilter.all ? null : q.status.label,
                    q.date == DateFilter.all ? null : q.dateLabel,
                  )
                : S.noOrdersAdmin,
            actionLabel: filtered ? S.clearFilters : null,
            onAction: filtered
                ? () {
                    _search.clear();
                    _go(const OrdersQuery());
                  }
                : null,
          ),
        ],
      );
    }

    Widget card(Order o, {bool selectable = false}) {
      final sel = _selected;
      final c = AdminOrderCard(
        order: o,
        selected: o.id == widget.orderId,
        justArrived: watch.arrivedIds.contains(o.id),
        onTap: sel != null && selectable
            ? () => setState(() => sel.contains(o.id) ? sel.remove(o.id) : sel.add(o.id))
            : () => _open(o.id),
      );
      if (sel == null || !selectable) return c;
      return Row(
        children: [
          Checkbox(
            value: sel.contains(o.id),
            onChanged: (v) => setState(() => v == true ? sel.add(o.id) : sel.remove(o.id)),
            semanticLabel: o.orderNumber,
          ),
          const SizedBox(width: Space.xs),
          Expanded(child: c),
        ],
      );
    }

    final finishedFilter = q.status == StatusFilter.delivered || q.status == StatusFilter.cancelled;
    Widget selectBar(List<Order> finished) {
      final sel = _selected;
      if (sel == null) {
        return AppButton.text(
          label: S.select,
          size: AppButtonSize.small,
          onPressed: finished.isEmpty ? null : () => setState(() => _selected = {}),
        );
      }
      return Wrap(
        spacing: Space.s,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(S.selectedCount(sel.length), style: AppText.bodySmall),
          AppButton.text(label: S.cancel, size: AppButtonSize.small, onPressed: () => setState(() => _selected = null)),
          AppButton(
            label: S.deleteNamed(S.ordersCount(sel.length)),
            icon: AppIcons.delete,
            size: AppButtonSize.small,
            onPressed: sel.isEmpty ? null : () => _deleteSelected(list),
          ),
        ],
      );
    }

    Widget group(String title, List<Order> orders, {bool selectable = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: Space.l, bottom: Space.s),
          child: Row(
            children: [
              Text(title, style: AppText.itemTitle.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(width: Space.s),
              Text('${orders.length}', style: AppText.tabular(AppText.body.copyWith(color: AppColors.textMuted))),
              const Spacer(),
              if (selectable) selectBar(orders),
            ],
          ),
        ),
        Spaced(
          gap: Space.m,
          children: [for (final o in orders) card(o, selectable: selectable)],
        ),
      ],
    );

    // One status chosen: no group titles.
    if (q.status != StatusFilter.all) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?banner,
          const SizedBox(height: Space.l),
          if (finishedFilter) Align(alignment: Alignment.centerRight, child: selectBar(list)),
          if (finishedFilter) const SizedBox(height: Space.s),
          Spaced(
            gap: Space.m,
            children: [for (final o in list) card(o, selectable: finishedFilter)],
          ),
        ],
      );
    }
    final newOnes = list.where((o) => o.status == OrderStatus.placed).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    final going = list.where((o) => o.status == OrderStatus.confirmed || o.status == OrderStatus.outForDelivery);
    final done = list.where((o) => o.status.isFinished).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?banner,
        if (reported.isNotEmpty) group(S.groupNotArrived, reported),
        if (newOnes.isNotEmpty) group(S.groupNew, newOnes),
        if (going.isNotEmpty) group(S.groupInProgress, going.toList()),
        if (done.isNotEmpty) group(S.groupFinished, done, selectable: true),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final split = width >= Breakpoints.large;
    final id = widget.orderId;

    if (!split && id != null) return OrderDetailPage(orderId: id, showBack: true, backTo: _path(_q));

    final filters = _filters();
    final list = _list();
    Future<void> refresh() async {
      ref.invalidate(orderCountsProvider);
      ref.invalidate(adminOrdersProvider(_q));
      await ref.read(adminOrdersProvider(_q).future);
    }

    final phoneButton = PhoneOrderButton(key: const ValueKey('phone-order'));
    if (!split) {
      return AdminPage(title: S.ordersTitle, onRefresh: refresh, actions: [phoneButton], children: [filters, list]);
    }

    // Laptop: list on the left, the open order on the right.
    return LayoutBuilder(
      builder: (context, c) {
        final insets = pageInsets(c.maxWidth, Sizes.adminMaxWidth);
        return Padding(
          padding: EdgeInsets.only(left: insets.left, right: insets.right),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: Sizes.adminListWidth,
                child: RefreshIndicator(
                  onRefresh: refresh,
                  child: CustomScrollView(
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.only(top: insets.top, bottom: insets.bottom),
                        sliver: SliverList.list(
                          children: [
                            PageTitle(title: S.ordersTitle, actions: [phoneButton]),
                            filters,
                            list,
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: Space.xl),
              const VerticalDivider(width: Sizes.border),
              const SizedBox(width: Space.xl),
              Expanded(
                child: id == null
                    ? const Center(
                        child: EmptyState(icon: AppIcons.orders, message: S.selectOrder),
                      )
                    : OrderDetailPage(key: ValueKey(id), orderId: id, embedded: true, backTo: _path(_q)),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Order detail
// ---------------------------------------------------------------------------

class OrderDetailPage extends ConsumerStatefulWidget {
  const OrderDetailPage({super.key, required this.orderId, this.showBack = false, this.embedded = false, this.backTo});
  final String orderId;
  final bool showBack;
  final bool embedded;

  /// The Orders list with its filters, for Back and after a delete.
  final String? backTo;

  @override
  ConsumerState<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends ConsumerState<OrderDetailPage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Opening an order stops its alarm.
    Future.microtask(() => ref.read(orderWatchProvider.notifier).ack(widget.orderId));
  }

  Future<void> _setStatus(Order o, OrderStatus s, {String? reason}) async {
    // Delivered finishes the order: only after the rider has the cash.
    if (s == OrderStatus.delivered) {
      final yes = await AppDialog.confirm(
        context,
        title: S.deliveredAskTitle,
        body: S.deliveredAsk(formatPrice(o.total)),
        confirmLabel: S.yesDelivered,
        cancelLabel: S.notYet,
      );
      if (!yes || !mounted) return;
    }
    setState(() => _busy = true);
    // Send out and Mark delivered also tell the customer, so they can be
    // undone for 8 seconds.
    final undoable = s == OrderStatus.outForDelivery || s == OrderStatus.delivered;
    final before = o.status;
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).setStatus(o.id, s, cancelReason: reason),
      done: undoable ? S.statusNow(o.orderNumber, s.label) : S.statusUpdated,
      undo: undoable ? () => _undo(o, before) : null,
    );
    if (ok) {
      ref.invalidate(adminOrderProvider(o.id));
      ref.read(liveProvider.notifier).catchUp();
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _undo(Order o, OrderStatus back) async {
    final repo = ref.read(adminRepoProvider);
    await repo.setStatus(o.id, back).catchError((_) {});
    ref.invalidate(adminOrderProvider(o.id));
    ref.read(liveProvider.notifier).catchUp();
  }

  /// Opens WhatsApp with the link filled in and notes that it was sent.
  Future<void> _sendTracking(Order o) async {
    whatsappNumber(o.customerPhone, S.trackingMessage(o.customerName, o.orderNumber, trackingLink(o.trackingToken)));
    try {
      await ref.read(adminRepoProvider).saveOrderAdmin(o.id, {
        'tracking_sent_at': DateTime.now().toUtc().toIso8601String(),
      });
      ref.invalidate(adminOrderProvider(o.id));
    } catch (_) {}
  }

  Future<void> _delete(Order o) async {
    final ok = await deleteOrders(context, ref, [o]);
    if (!ok || !mounted) return;
    ref.invalidate(adminOrdersProvider);
    ref.invalidate(orderCountsProvider);
    context.go(widget.backTo ?? '$adminRoot/orders');
  }

  Future<void> _solve(Order o) async {
    setState(() => _busy = true);
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).resolveNotReceived(o.id),
      done: S.problemSolvedDone,
    );
    if (ok) {
      ref.invalidate(adminOrderProvider(o.id));
      ref.invalidate(reportedOrdersProvider);
      ref.read(liveProvider.notifier).catchUp();
    }
    if (mounted) setState(() => _busy = false);
  }

  /// One shop of a two-shop order can't deliver (v2.0 section 9).
  Future<void> _cancelShop(Order o, OrderStore st) async {
    final reason = await AppDialog.form<String>(
      context,
      title: S.shopCantDeliverTitle,
      builder: (context) => _CancelForm(
        reasons: S.shopCancelReasons,
        confirmLabel: S.removeShopItems,
        keepLabel: S.keepShop,
        intro: S.shopCantDeliverBody(st.name),
      ),
    );
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final why = await ref.read(adminRepoProvider).cancelOrderStore(st.id, reason);
      if (!mounted) return;
      AppSnackbar.show(context, switch (why) {
        null => S.shopRemoved(st.name),
        'LAST_SHOP' => S.lastShopCancel,
        'CANNOT_CANCEL' => S.cannotCancelShop,
        _ => S.enterReason,
      });
      ref.invalidate(adminOrderProvider(o.id));
      ref.read(liveProvider.notifier).catchUp();
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(Order o) async {
    final reason = await AppDialog.form<String>(
      context,
      title: S.cancelOrderTitle,
      builder: (context) => const _CancelForm(),
    );
    if (reason != null && mounted) await _setStatus(o, OrderStatus.cancelled, reason: reason);
  }

  Future<void> _copyForRider(Order o) async {
    // For someone else: the rider calls and hands over to the receiver.
    final text = S.riderText(
      name: o.receiverName ?? o.customerName,
      number: o.orderNumber,
      restaurant: o.restaurantName,
      // Two shops: each shop's items under its name, in pickup order; a shop that can't
      // deliver is left out.
      items: !o.run.isShop
          ? (o.run.what ?? '')
          : o.manyShops
          ? [
              for (final st in o.stores)
                if (!st.cancelled)
                  '${st.name}:\n${o.itemsOf(st).map((i) => S.qtyName(i.quantity, i.name, i.unitLabel)).join('\n')}',
            ].join('\n\n')
          : o.items.map((i) => S.qtyName(i.quantity, i.name, i.unitLabel)).join('\n'),
      area: o.areaName,
      address: o.address,
      landmark: (o.landmark ?? '').trim().isEmpty ? null : o.landmark,
      phone: displayPhone(o.receiverPhone ?? o.customerPhone),
      map: o.lat != null && o.lng != null ? mapLink(o.lat!, o.lng!) : null,
      cash: formatPrice(o.total),
      note: (o.note ?? '').trim().isEmpty ? null : o.note,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) AppSnackbar.show(context, S.copied);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminOrderProvider(widget.orderId));
    final width = MediaQuery.sizeOf(context).width;
    final back = widget.showBack
        ? [
            AppIconButton(
              icon: AppIcons.back,
              label: S.back,
              onPressed: () => context.go(widget.backTo ?? '$adminRoot/orders'),
            ),
          ]
        : <Widget>[];

    if (!async.hasValue) {
      return AdminPage(
        title: S.ordersTitle,
        actions: back,
        children: [
          if (async.hasError)
            ErrorState(onRetry: () => ref.invalidate(adminOrderProvider(widget.orderId)))
          else
            const AdminListSkeleton(rows: 3),
        ],
      );
    }
    final o = async.requireValue;
    if (o == null) {
      return AdminPage(
        title: S.ordersTitle,
        actions: back,
        children: const [EmptyState(icon: AppIcons.orders, message: S.orderNotFound)],
      );
    }

    final next = o.status.next;
    final prev = o.status.previous;
    final menu = PopupMenuButton<String>(
      tooltip: S.moreActions,
      icon: const Icon(AppIcons.more),
      enabled: !_busy,
      onSelected: (v) {
        if (v == 'back' && prev != null) _setStatus(o, prev);
        if (v == 'cancel') _cancel(o);
        if (v == 'delete') _delete(o);
      },
      itemBuilder: (_) => [
        if (prev != null) const PopupMenuItem(value: 'back', child: Text(S.goBackStep)),
        if (o.status != OrderStatus.cancelled && o.status != OrderStatus.delivered)
          const PopupMenuItem(value: 'cancel', child: Text(S.cancelOrder)),
        // Only a finished order can be deleted.
        if (o.status.isFinished)
          PopupMenuItem(value: 'delete', child: Text(S.deleteNamed(o.orderNumber)))
        else
          const PopupMenuItem(enabled: false, child: Text(S.finishFirst)),
      ],
    );

    final statusCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              AdminStatusChip(status: o.status),
              const SizedBox(width: Space.m),
              if (o.status == OrderStatus.placed) WaitingTimer(since: o.createdAt),
              const Spacer(),
              menu,
            ],
          ),
          if (o.reportedNotReceived) ...[
            const SizedBox(height: Space.s),
            _NotArrivedCard(
              order: o,
              busy: _busy,
              onBack: () => _setStatus(o, OrderStatus.outForDelivery),
              onSolved: () => _solve(o),
            ),
          ],
          if (o.isLarge) ...[
            const SizedBox(height: Space.s),
            const InfoBanner.warning(text: '${S.largeOrder}. ${S.largeOrderHelp}', icon: AppIcons.warning),
          ],
          if (o.confirmedByCustomer) ...[
            const SizedBox(height: Space.s),
            const Align(
              alignment: Alignment.centerLeft,
              child: AppBadge(label: S.confirmedByCustomer, icon: AppIcons.person),
            ),
          ],
          if (o.cancelledByCustomer) ...[
            const SizedBox(height: Space.s),
            const IconText(icon: AppIcons.person, text: S.cancelledByCustomerBadge, style: AppText.label),
          ],
          if (o.status == OrderStatus.cancelled && (o.cancelReason ?? '').isNotEmpty) ...[
            const SizedBox(height: Space.xs),
            Text(S.cancelReason(o.cancelReason!), style: AppText.body),
          ],
          if (needsAdvanceBack(o)) ...[const SizedBox(height: Space.s), ReturnAdvanceCard(order: o)],
          // After Confirm, the tracking link is the main step until it is sent.
          if (o.status == OrderStatus.confirmed || o.status == OrderStatus.outForDelivery) ...[
            const SizedBox(height: Space.s),
            o.admin?.trackingSentAt == null
                ? const IconText(
                    icon: AppIcons.warning,
                    text: S.trackingNotSent,
                    color: AppColors.placedFg,
                    style: AppText.label,
                  )
                : IconText(icon: AppIcons.check, text: S.trackingSent(formatWhen(o.admin!.trackingSentAt!))),
          ],
          if (next != null) ...[
            const SizedBox(height: Space.l),
            if (o.status != OrderStatus.placed && o.admin?.trackingSentAt == null) ...[
              AppButton(
                label: S.sendTracking,
                icon: AppIcons.whatsapp,
                size: AppButtonSize.main,
                expand: true,
                onPressed: () => _sendTracking(o),
              ),
              const SizedBox(height: Space.s),
              AppButton.outlined(
                label: next.actionLabel,
                icon: next.icon,
                expand: true,
                loading: _busy,
                onPressed: () => _setStatus(o, next),
              ),
            ] else ...[
              AppButton(
                label: next.actionLabel,
                icon: next.icon,
                size: AppButtonSize.main,
                expand: true,
                loading: _busy,
                onPressed: () => _setStatus(o, next),
              ),
              if (o.status != OrderStatus.placed) ...[
                const SizedBox(height: Space.s),
                AppButton.outlined(
                  label: S.sendTrackingAgain,
                  icon: AppIcons.whatsapp,
                  expand: true,
                  onPressed: () => _sendTracking(o),
                ),
              ],
            ],
          ],
          const SizedBox(height: Space.l),
          OrderTimeline(current: o.status, times: o.times, kind: o.kind),
        ],
      ),
    );

    final customerCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            title: S.customer,
            trailing: o.forSomeoneElse ? const AppBadge(label: S.forSomeoneElseBadge, icon: AppIcons.person) : null,
          ),
          _Person(label: o.forSomeoneElse ? S.orderedBy : null, name: o.customerName, phone: o.customerPhone),
          _CustomerHistory(phone: o.customerPhone),
          if (o.forSomeoneElse) ...[
            const SizedBox(height: Space.m),
            _Person(label: S.receiver, name: o.receiverName!, phone: o.receiverPhone!),
          ],
          const SizedBox(height: Space.l),
          const Text(S.delivery, style: AppText.label),
          const SizedBox(height: Space.xs),
          Text('${o.address}, ${o.areaName}', style: AppText.body),
          if (o.distanceKm != null) ...[
            const SizedBox(height: Space.xs),
            IconText(icon: AppIcons.rider, text: S.distanceKm(formatKm(o.distanceKm!))),
          ],
          if (o.lat != null && o.lng != null) ...[
            const SizedBox(height: Space.m),
            MapPreview(lat: o.lat!, lng: o.lng!, height: 180),
          ],
          if ((o.landmark ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: Space.s),
            KeyValueRow(label: S.landmarkLabel, value: o.landmark!),
          ],
          if ((o.note ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: Space.s),
            InfoBanner(text: '${S.noteLabel}: ${o.note}', icon: AppIcons.info),
          ],
          const SizedBox(height: Space.l),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              if (!o.forSomeoneElse)
                AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(o.customerPhone)),
              AppButton.tonal(
                label: S.whatsapp,
                icon: AppIcons.whatsapp,
                onPressed: () => whatsappNumber(o.customerPhone),
              ),
              if (o.lat != null && o.lng != null)
                AppButton.tonal(
                  label: S.openInGoogleMaps,
                  icon: AppIcons.map,
                  onPressed: () => openUrl(MapConfig.googleMapsLink(o.lat!, o.lng!)),
                ),
              AppButton.outlined(label: S.copyForRider, icon: AppIcons.copy, onPressed: () => _copyForRider(o)),
            ],
          ),
        ],
      ),
    );

    final bill = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BillSummary(subtotal: o.subtotal, deliveryFee: o.deliveryFee, showCash: true),
          _FeeParts(order: o),
        ],
      ),
    );
    final itemsCard = !o.run.isShop
        ? Spaced(
            gap: Space.l,
            children: [
              RunCard(key: ValueKey('run-${o.id}'), order: o),
              bill,
            ],
          )
        : AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(title: S.items, subtitle: o.restaurantName),
                OrderItemsList(order: o, status: o.status),
                // Two shops, before pickup: one of them can be taken off the order.
                if (o.stores.where((st) => !st.cancelled).length > 1 &&
                    (o.status == OrderStatus.placed || o.status == OrderStatus.confirmed))
                  Wrap(
                    spacing: Space.s,
                    runSpacing: Space.s,
                    children: [
                      for (final st in o.stores)
                        if (!st.cancelled && !st.picked)
                          AppButton.outlined(
                            label: S.shopCantDeliverButton(st.name),
                            icon: AppIcons.blocked,
                            size: AppButtonSize.small,
                            onPressed: _busy ? null : () => _cancelShop(o, st),
                          ),
                    ],
                  ),
                const SizedBox(height: Space.m),
                BillSummary(subtotal: o.subtotal, deliveryFee: o.deliveryFee, showCash: true),
                _FeeParts(order: o),
                const SizedBox(height: Space.m),
                const Text(S.cantEditItems, style: AppText.bodySmall),
              ],
            ),
          );

    final costs = _CostsCard(key: ValueKey('costs-${o.id}'), order: o);
    // The rider's link once the order is confirmed, and afterwards to see who took it.
    final rider = o.status == OrderStatus.placed || o.status == OrderStatus.cancelled
        ? null
        : RiderLinkCard(key: ValueKey('rider-${o.id}'), order: o);
    final review = o.review == null
        ? null
        : AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(title: S.customerReviewTitle, subtitle: formatDateTime(o.review!.createdAt)),
                StarPicker(value: o.review!.rating),
                const SizedBox(height: Space.s),
                Text(
                  (o.review!.comment ?? '').isEmpty ? S.noComment : o.review!.comment!,
                  style: AppText.body.copyWith(
                    color: (o.review!.comment ?? '').isEmpty ? AppColors.textMuted : AppColors.text,
                  ),
                ),
              ],
            ),
          );
    final staff = o.status == OrderStatus.delivered || o.status == OrderStatus.cancelled
        ? _StaffReviewCard(key: ValueKey('staff-${o.id}'), order: o)
        : null;

    final two = widget.embedded ? width >= 1600 : width >= Breakpoints.expanded;
    final cards = two
        ? [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Spaced(gap: Space.l, children: [statusCard, ?rider, customerCard, ?staff]),
                ),
                const SizedBox(width: Space.l),
                Expanded(
                  child: Spaced(gap: Space.l, children: [itemsCard, ?review, costs]),
                ),
              ],
            ),
          ]
        : [
            Spaced(gap: Space.l, children: [statusCard, ?rider, customerCard, itemsCard, ?review, ?staff, costs]),
          ];

    return AdminPage(
      title: o.orderNumber,
      subtitle: S.placedOn(formatDateTime(o.createdAt)),
      actions: back,
      onRefresh: () => ref.refresh(adminOrderProvider(o.id).future),
      children: cards,
    );
  }
}

/// "Customer says it didn't arrive": the note, Call customer, and the two ways to close it.
class _NotArrivedCard extends StatelessWidget {
  const _NotArrivedCard({required this.order, required this.busy, required this.onBack, required this.onSolved});
  final Order order;
  final bool busy;
  final VoidCallback onBack;
  final VoidCallback onSolved;

  @override
  Widget build(BuildContext context) {
    final note = (order.notReceivedNote ?? '').trim();
    return AppCard(
      color: AppColors.placedBg,
      borderColor: AppColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconText(icon: AppIcons.warning, text: S.notArrivedTitle, style: AppText.itemTitle),
          if (order.notReceivedAt != null)
            Text(formatDateTime(order.notReceivedAt!), style: AppText.tabular(AppText.bodySmall)),
          const SizedBox(height: Space.s),
          Text(note.isEmpty ? S.noCustomerNote : S.customerNote(note), style: AppText.body),
          const SizedBox(height: Space.m),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              AppButton.tonal(
                label: S.callCustomer,
                icon: AppIcons.call,
                onPressed: () => callNumber(order.customerPhone),
              ),
              AppButton.outlined(label: S.backToOut, icon: AppIcons.outForDelivery, onPressed: busy ? null : onBack),
              AppButton(label: S.problemSolved, icon: AppIcons.delivered, loading: busy, onPressed: onSolved),
            ],
          ),
        ],
      ),
    );
  }
}

class _CancelForm extends StatefulWidget {
  const _CancelForm({
    this.reasons = S.adminCancelReasons,
    this.confirmLabel = S.cancelOrder,
    this.keepLabel = S.keepOrder,
    this.intro,
  });
  final List<String> reasons;
  final String confirmLabel;
  final String keepLabel;

  /// Said above the reasons.
  final String? intro;

  @override
  State<_CancelForm> createState() => _CancelFormState();
}

class _CancelFormState extends State<_CancelForm> {
  final _c = TextEditingController();
  final _focus = FocusNode();
  String? _error;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (_error != null && _c.text.trim().isNotEmpty) _error = null;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final r = _c.text.trim();
    if (r.isEmpty) {
      setState(() => _error = S.enterReason);
      return focusField(_focus);
    }
    Navigator.of(context).pop(r);
  }

  @override
  Widget build(BuildContext context) => DialogForm(
    dirty: _c.text.trim().isNotEmpty,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.intro != null) ...[Text(widget.intro!, style: AppText.body), const SizedBox(height: Space.l)],
        // Quick reasons fill the field; it can still be changed.
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            for (final r in widget.reasons)
              ChoiceChip(
                label: Text(r),
                selected: _c.text.trim() == r,
                onSelected: (_) => setState(() {
                  _c.text = r;
                  _error = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: Space.l),
        AppTextField(
          label: S.cancelReasonLabel,
          controller: _c,
          focusNode: _focus,
          helper: S.cancelReasonHelp,
          error: _error,
          autofocus: true,
          maxLength: 200,
          maxLines: 3,
          minLines: 2,
        ),
      ],
    ),
    bar: FormBar(
      error: _error == null ? null : S.checkMarkedFields,
      buttons: [
        AppButton.text(label: widget.keepLabel, onPressed: () => Navigator.of(context).maybePop()),
        AppButton(label: widget.confirmLabel, onPressed: _submit),
      ],
    ),
  );
}

class _CostsCard extends ConsumerStatefulWidget {
  const _CostsCard({super.key, required this.order});
  final Order order;

  @override
  ConsumerState<_CostsCard> createState() => _CostsCardState();
}

class _CostsCardState extends ConsumerState<_CostsCard> {
  late final OrderAdmin? _a = widget.order.admin;
  late final _cost = TextEditingController(text: _num(_a?.costPaid));
  late final _rider = TextEditingController(text: _num(_a?.riderCost));
  late final _why = TextEditingController(text: _a?.whyUs ?? '');
  late final _note = TextEditingController(text: _a?.adminNote ?? '');
  bool _saving = false;

  static String _num(num? v) => v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toString());

  @override
  void dispose() {
    for (final c in [_cost, _rider, _why, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  num? get _costValue => num.tryParse(_cost.text.trim());
  num? get _riderValue => num.tryParse(_rider.text.trim());

  Future<void> _save() async {
    setState(() => _saving = true);
    String? text(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    await runSave(context, () async {
      await ref.read(adminRepoProvider).saveOrderAdmin(widget.order.id, {
        'cost_paid': _costValue,
        'rider_cost': _riderValue,
        'why_us': text(_why),
        'admin_note': text(_note),
      });
      ref.invalidate(adminOrderProvider(widget.order.id));
    });
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final cost = _costValue, rider = _riderValue;
    final profit = cost != null && rider != null ? widget.order.total - cost - rider : null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: S.costsAndFeedback),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: S.foodCost,
                  controller: _cost,
                  prefixText: 'Rs ',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: decimalOnly,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: Space.l),
              Expanded(
                child: AppTextField(
                  label: S.riderPay,
                  controller: _rider,
                  prefixText: 'Rs ',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: decimalOnly,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.m),
          profit == null
              ? const Text(S.profitPending, style: AppText.bodySmall)
              : KeyValueRow(label: S.profit, value: formatPrice(profit), strong: true),
          const SizedBox(height: Space.fieldToField),
          AppTextField(label: S.whyUs, controller: _why, optional: true, maxLines: 3, minLines: 1, maxLength: 500),
          const SizedBox(height: Space.fieldToField),
          AppTextField(
            label: S.privateNote,
            controller: _note,
            optional: true,
            helper: S.privateNoteHelp,
            maxLines: 3,
            minLines: 1,
            maxLength: 500,
          ),
          const SizedBox(height: Space.l),
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(label: S.save, loading: _saving, onPressed: _save),
          ),
        ],
      ),
    );
  }
}

/// Staff's private rating of the customer. Never sent to the customer side.
class _StaffReviewCard extends ConsumerStatefulWidget {
  const _StaffReviewCard({super.key, required this.order});
  final Order order;

  @override
  ConsumerState<_StaffReviewCard> createState() => _StaffReviewCardState();
}

class _StaffReviewCardState extends ConsumerState<_StaffReviewCard> {
  late int _rating = widget.order.admin?.customerRating ?? 0;
  late final _note = TextEditingController(text: widget.order.admin?.customerReview ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await runSave(context, () async {
      await ref.read(adminRepoProvider).saveOrderAdmin(widget.order.id, {
        'customer_rating': _rating == 0 ? null : _rating,
        'customer_review': _note.text.trim().isEmpty ? null : _note.text.trim(),
      });
      ref.invalidate(adminOrderProvider(widget.order.id));
    });
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: S.staffReviewTitle),
        const IconText(icon: AppIcons.privacy, text: S.staffOnly),
        const SizedBox(height: Space.s),
        StarPicker(value: _rating, onChanged: (v) => setState(() => _rating = v)),
        const SizedBox(height: Space.m),
        AppTextField(
          label: S.staffNote,
          controller: _note,
          optional: true,
          helper: S.staffNoteHint,
          maxLines: 3,
          minLines: 2,
          maxLength: 500,
        ),
        const SizedBox(height: Space.s),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton.tonal(label: S.saveRating, loading: _saving, onPressed: _save),
        ),
      ],
    ),
  );
}

/// Past orders, cancellations and staff rating for this phone, shown when they ordered before.
class _CustomerHistory extends ConsumerWidget {
  const _CustomerHistory({required this.phone});
  final String phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(adminCustomerProvider(phone)).value;
    if (c == null) return const SizedBox.shrink();
    final before = c.orders + c.cancelledOrders - 1;
    if (before <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.s),
      child: Wrap(
        spacing: Space.m,
        runSpacing: Space.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          IconText(icon: AppIcons.orders, text: S.history(before, c.cancelledOrders)),
          if (c.staffRating != null)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${S.staffRatingShort} ', style: AppText.bodySmall),
                StarScore(c.staffRating!, style: AppText.bodySmall),
              ],
            ),
        ],
      ),
    );
  }
}

final adminCustomerProvider = FutureProvider.family<CustomerStat?, String>((ref, phone) {
  ref.watch(liveOrdersProvider);
  return ref.read(adminRepoProvider).customer(phone);
});

/// A name, a phone number and Call, for the customer and the receiver.
class _Person extends StatelessWidget {
  const _Person({required this.name, required this.phone, this.label});
  final String? label;
  final String name;
  final String phone;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (label != null) Text(label!, style: AppText.caption.copyWith(color: AppColors.textMuted)),
            Text(name, style: AppText.itemTitle),
            Text(displayPhone(phone), style: AppText.tabular(AppText.body)),
          ],
        ),
      ),
      if (label != null)
        AppButton.tonal(
          label: S.call,
          icon: AppIcons.call,
          size: AppButtonSize.small,
          semanticLabel: S.callName(name),
          onPressed: () => callNumber(phone),
        ),
    ],
  );
}

/// Distances and how the delivery fee was worked out, from what the order saved when it
/// was placed (v2.0 section 9). New rates never change an old order.
class _FeeParts extends StatelessWidget {
  const _FeeParts({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final p = o.feeParts;
    num? n(String k) => p[k] is num ? p[k] as num : num.tryParse('${p[k] ?? ''}');
    final parts = <String>[
      if (p.containsKey('set_by_hand')) S.feeSetByHand,
      if (!p.containsKey('set_by_hand') && n('base') != null) S.feeBasePart(formatPrice(n('base')!)),
      if (!p.containsKey('set_by_hand') && n('km') != null && n('per_km') != null)
        S.feeKmPart(formatKm(n('km')!), formatPrice(n('per_km')!)),
      if ((n('shop_extra') ?? 0) > 0) S.feeShopPart(formatPrice(n('shop_extra')!)),
      if ((n('extra_shops') ?? 0) > 0 && (n('extra_shop_fee') ?? 0) > 0)
        S.feeExtraShopPart(formatPrice(n('extra_shop_fee')!)),
    ];
    if (o.tripKm == null && o.officeKm == null && parts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.m),
      child: Spaced(
        gap: Space.xs,
        children: [
          if (o.officeKm != null) KeyValueRow(label: S.officeKm, value: S.kmValue(formatKm(o.officeKm!))),
          if (o.tripKm != null) KeyValueRow(label: S.tripKm, value: S.kmValue(formatKm(o.tripKm!))),
          if (parts.isNotEmpty) Text('${S.feeParts}: ${parts.join(' + ')}', style: AppText.bodySmall),
        ],
      ),
    );
  }
}

/// "Phone order": the form is loaded only when opened (v2.0 section 9).
class PhoneOrderButton extends StatelessWidget {
  const PhoneOrderButton({super.key, this.outlined = false});
  final bool outlined;

  Future<void> _open(BuildContext context) async {
    await phone.loadLibrary();
    if (context.mounted) await phone.showPhoneOrder(context);
  }

  @override
  Widget build(BuildContext context) => outlined
      ? AppButton.outlined(label: S.phoneOrder, icon: AppIcons.call, onPressed: () => _open(context))
      : AppButton(label: S.phoneOrder, icon: AppIcons.call, onPressed: () => _open(context));
}
