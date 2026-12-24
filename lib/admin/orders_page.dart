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
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/order_timeline.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';
import '../core/map_config.dart';
import '../widgets/osm_map.dart' show MapPreview;
import 'order_watch.dart';
import '../data/live.dart';
import '../widgets/stars.dart';

enum DateFilter {
  all(S.allDates),
  today(S.todayOnly),
  yesterday(S.yesterday),
  last7(S.last7);

  const DateFilter(this.label);
  final String label;

  /// Start and end in UTC for a Pakistan-time day range.
  (DateTime?, DateTime?) get range {
    final now = pkNow();
    final todayPk = DateTime.utc(now.year, now.month, now.day);
    DateTime utc(DateTime pkMidnight) => pkMidnight.subtract(const Duration(hours: 5));
    return switch (this) {
      all => (null, null),
      today => (utc(todayPk), null),
      yesterday => (utc(todayPk.subtract(const Duration(days: 1))), utc(todayPk)),
      last7 => (utc(todayPk.subtract(const Duration(days: 6))), null),
    };
  }
}

typedef OrderFilter = ({OrderStatus? status, DateFilter date, bool missingCosts});

bool needsCosts(Order o) =>
    o.status == OrderStatus.delivered && (o.admin?.costPaid == null || o.admin?.riderCost == null);

/// Orders for a filter. Placed orders first (oldest waiting at the top),
/// then everything else newest first.
final adminOrdersProvider = FutureProvider.family<List<Order>, OrderFilter>((ref, f) async {
  ref.watch(liveOrdersProvider);
  final (from, to) = f.date.range;
  var list = await ref
      .read(adminRepoProvider)
      .orders(
        status: f.missingCosts ? OrderStatus.delivered : f.status,
        fromUtc: from,
        toUtc: to,
        limit: f.missingCosts ? 1000 : 200,
      );
  if (f.missingCosts) list = list.where(needsCosts).toList();
  final placed = list.where((o) => o.status == OrderStatus.placed).toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return [...placed, ...list.where((o) => o.status != OrderStatus.placed)];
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

/// A ticking clock for waiting timers.
final _clockProvider = StreamProvider<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
);

class OrdersPage extends ConsumerStatefulWidget {
  const OrdersPage({super.key, this.orderId, this.missingCosts = false});
  final String? orderId;
  final bool missingCosts;

  @override
  ConsumerState<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends ConsumerState<OrdersPage> {
  OrderStatus? _status;
  DateFilter _date = DateFilter.all;
  late bool _missing = widget.missingCosts;

  OrderFilter get _filter => (status: _status, date: _date, missingCosts: _missing);

  void _open(String id) => context.go(_missing ? '$adminRoot/orders/$id?costs=missing' : '$adminRoot/orders/$id');

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final split = width >= Breakpoints.large;
    final id = widget.orderId;

    if (!split && id != null) return OrderDetailPage(orderId: id, showBack: true);

    final list = _OrderList(filter: _filter, selectedId: id, onOpen: _open);
    final filters = _Filters(
      status: _status,
      date: _date,
      missingCosts: _missing,
      onStatus: (s) => setState(() {
        _status = s;
        _missing = false;
      }),
      onDate: (d) => setState(() => _date = d),
      onMissing: (v) => setState(() => _missing = v),
    );

    if (!split) {
      return AdminPage(
        title: S.ordersTitle,
        onRefresh: () => ref.refresh(adminOrdersProvider(_filter).future),
        children: [
          filters,
          const SizedBox(height: Space.l),
          list,
        ],
      );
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
                child: CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.only(top: insets.top, bottom: insets.bottom),
                      sliver: SliverList.list(
                        children: [
                          const PageTitle(title: S.ordersTitle),
                          filters,
                          const SizedBox(height: Space.l),
                          list,
                        ],
                      ),
                    ),
                  ],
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
                    : OrderDetailPage(key: ValueKey(id), orderId: id, embedded: true),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.status,
    required this.date,
    required this.missingCosts,
    required this.onStatus,
    required this.onDate,
    required this.onMissing,
  });
  final OrderStatus? status;
  final DateFilter date;
  final bool missingCosts;
  final ValueChanged<OrderStatus?> onStatus;
  final ValueChanged<DateFilter> onDate;
  final ValueChanged<bool> onMissing;

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> chips) => Wrap(spacing: Space.s, runSpacing: Space.s, children: chips);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row([
          ChoiceChip(
            label: const Text(S.allStatuses),
            selected: status == null && !missingCosts,
            onSelected: (_) => onStatus(null),
          ),
          for (final s in OrderStatus.values)
            ChoiceChip(label: Text(s.label), selected: status == s && !missingCosts, onSelected: (_) => onStatus(s)),
          FilterChip(label: const Text(S.needsCosts), selected: missingCosts, onSelected: onMissing),
        ]),
        const SizedBox(height: Space.s),
        row([
          for (final d in DateFilter.values)
            ChoiceChip(label: Text(d.label), selected: date == d, onSelected: (_) => onDate(d)),
        ]),
      ],
    );
  }
}

class _OrderList extends ConsumerWidget {
  const _OrderList({required this.filter, required this.selectedId, required this.onOpen});
  final OrderFilter filter;
  final String? selectedId;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminOrdersProvider(filter));
    final newIds = ref.watch(orderWatchProvider.select((s) => s.newIds));
    if (async.hasValue) {
      final list = async.requireValue;
      if (list.isEmpty) return const EmptyState(icon: AppIcons.orders, message: S.noOrdersAdmin);
      return Spaced(
        gap: Space.m,
        children: [
          for (final o in list)
            OrderRow(order: o, selected: o.id == selectedId, isNew: newIds.contains(o.id), onTap: () => onOpen(o.id)),
        ],
      );
    }
    if (async.hasError) return ErrorState(onRetry: () => ref.invalidate(adminOrdersProvider(filter)));
    return const AdminListSkeleton();
  }
}

class OrderRow extends StatelessWidget {
  const OrderRow({super.key, required this.order, required this.onTap, this.selected = false, this.isNew = false});
  final Order order;
  final VoidCallback onTap;
  final bool selected;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final o = order;
    return AppCard(
      onTap: onTap,
      borderColor: selected ? AppColors.primary : AppColors.divider,
      color: selected ? AppColors.primaryContainer : AppColors.surface,
      semanticLabel: '${o.orderNumber}, ${o.status.label}, ${o.customerName}, ${formatPrice(o.total)}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(o.orderNumber, style: AppText.itemTitle),
              if (isNew) ...[const SizedBox(width: Space.s), const AppBadge(label: S.newBadge)],
              if (o.reportedNotReceived) ...[
                const SizedBox(width: Space.s),
                const AppBadge(label: S.notArrivedBadge, icon: AppIcons.warning, accent: true),
              ],
              if (o.isLarge) ...[
                const SizedBox(width: Space.s),
                const AppBadge(label: S.largeOrder, icon: AppIcons.warning, accent: true),
              ],
              const Spacer(),
              PriceText(o.total, style: AppText.itemTitle),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text('${o.customerName} · ${o.areaName}', style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            '${o.restaurantName} · ${S.itemsCount(o.itemCount)}',
            style: AppText.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: Space.s),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(status: o.status),
              if (o.status == OrderStatus.placed)
                WaitingTimer(since: o.createdAt)
              else
                Text(formatDateTime(o.createdAt), style: AppText.tabular(AppText.bodySmall)),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Waiting 3:12". Turns primary after 2 minutes.
class WaitingTimer extends ConsumerWidget {
  const WaitingTimer({super.key, required this.since});
  final DateTime since;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(_clockProvider).value ?? DateTime.now();
    var wait = now.difference(since);
    if (wait.isNegative) wait = Duration.zero;
    final late = wait >= const Duration(minutes: 2);
    return IconText(
      icon: AppIcons.timer,
      text: S.waiting(formatWait(wait)),
      color: late ? AppColors.primary : AppColors.textMuted,
      style: AppText.tabular(late ? AppText.label.copyWith(color: AppColors.primary) : AppText.bodySmall),
    );
  }
}

// ---------------------------------------------------------------------------
// Order detail
// ---------------------------------------------------------------------------

class OrderDetailPage extends ConsumerStatefulWidget {
  const OrderDetailPage({super.key, required this.orderId, this.showBack = false, this.embedded = false});
  final String orderId;
  final bool showBack;
  final bool embedded;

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
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).setStatus(o.id, s, cancelReason: reason),
      done: S.statusUpdated,
    );
    if (ok) {
      ref.invalidate(adminOrderProvider(o.id));
      ref.read(liveProvider.notifier).catchUp();
    }
    if (mounted) setState(() => _busy = false);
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

  Future<void> _cancel(Order o) async {
    final reason = await AppDialog.show<String>(
      context,
      title: S.cancelOrderTitle,
      builder: (context) => const _CancelForm(),
    );
    if (reason != null && mounted) await _setStatus(o, OrderStatus.cancelled, reason: reason);
  }

  Future<void> _copyForRider(Order o) async {
    final text = S.riderText(
      number: o.orderNumber,
      restaurant: o.restaurantName,
      items: o.items.map((i) => S.qtyName(i.quantity, i.name, i.unitLabel)).join('\n'),
      area: o.areaName,
      address: o.address,
      landmark: (o.landmark ?? '').trim().isEmpty ? null : o.landmark,
      phone: displayPhone(o.customerPhone),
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
        ? [AppIconButton(icon: AppIcons.back, label: S.back, onPressed: () => context.go('$adminRoot/orders'))]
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

    // A report that arrives while this order is open stops ringing too.
    if (o.reportedNotReceived && ref.watch(orderWatchProvider.select((s) => s.newIds.contains('nr:${o.id}')))) {
      Future.microtask(() => ref.read(orderWatchProvider.notifier).ack(o.id));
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
      },
      itemBuilder: (_) => [
        if (prev != null) const PopupMenuItem(value: 'back', child: Text(S.goBackStep)),
        if (o.status != OrderStatus.cancelled && o.status != OrderStatus.delivered)
          const PopupMenuItem(value: 'cancel', child: Text(S.cancelOrder)),
      ],
    );

    final statusCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StatusChip(status: o.status),
              const SizedBox(width: Space.s),
              if (o.status == OrderStatus.placed) WaitingTimer(since: o.createdAt),
              const Spacer(),
              if (prev != null || !o.status.isFinished) menu,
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
          if (o.status == OrderStatus.cancelled && (o.cancelReason ?? '').isNotEmpty) ...[
            const SizedBox(height: Space.s),
            Text(S.cancelReason(o.cancelReason!), style: AppText.body),
          ],
          if (next != null) ...[
            const SizedBox(height: Space.l),
            AppButton(
              label: switch (next) {
                OrderStatus.confirmed => S.confirmOrder,
                OrderStatus.outForDelivery => S.markOut,
                _ => S.markDelivered,
              },
              icon: next.icon,
              large: true,
              expand: true,
              loading: _busy,
              onPressed: () => _setStatus(o, next),
            ),
            // At the Confirm step: send the tracking link on WhatsApp, already filled in.
            if (next == OrderStatus.confirmed || next == OrderStatus.outForDelivery) ...[
              const SizedBox(height: Space.s),
              AppButton.outlined(
                label: S.sendTracking,
                icon: AppIcons.whatsapp,
                expand: true,
                onPressed: () => whatsappNumber(
                  o.customerPhone,
                  S.trackingMessage(o.customerName, o.orderNumber, trackingLink(o.trackingToken)),
                ),
              ),
            ],
          ],
          const SizedBox(height: Space.l),
          OrderTimeline(current: o.status, times: o.times),
        ],
      ),
    );

    final customerCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: S.customer),
          Text(o.customerName, style: AppText.itemTitle),
          Text(displayPhone(o.customerPhone), style: AppText.tabular(AppText.body)),
          _CustomerHistory(phone: o.customerPhone),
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
              AppButton.outlined(
                label: S.sendTracking,
                icon: AppIcons.share,
                onPressed: () => whatsappNumber(
                  o.customerPhone,
                  S.trackingMessage(o.customerName, o.orderNumber, trackingLink(o.trackingToken)),
                ),
              ),
              AppButton.outlined(label: S.copyForRider, icon: AppIcons.copy, onPressed: () => _copyForRider(o)),
            ],
          ),
        ],
      ),
    );

    final itemsCard = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: S.items, subtitle: o.restaurantName),
          for (final i in o.items) ...[
            Row(
              children: [
                Expanded(child: Text(S.qtyName(i.quantity, i.name, i.unitLabel), style: AppText.body)),
                PriceText(i.price * i.quantity, style: AppText.body),
              ],
            ),
            const SizedBox(height: Space.s),
          ],
          const SizedBox(height: Space.s),
          BillSummary(subtotal: o.subtotal, deliveryFee: o.deliveryFee, showCash: true),
          const SizedBox(height: Space.m),
          const Text(S.cantEditItems, style: AppText.bodySmall),
        ],
      ),
    );

    final costs = _CostsCard(key: ValueKey('costs-${o.id}'), order: o);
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
                  child: Spaced(gap: Space.l, children: [statusCard, customerCard, ?staff]),
                ),
                const SizedBox(width: Space.l),
                Expanded(
                  child: Spaced(gap: Space.l, children: [itemsCard, ?review, costs]),
                ),
              ],
            ),
          ]
        : [
            Spaced(gap: Space.l, children: [statusCard, customerCard, itemsCard, ?review, ?staff, costs]),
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
  const _CancelForm();

  @override
  State<_CancelForm> createState() => _CancelFormState();
}

class _CancelFormState extends State<_CancelForm> {
  final _c = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _submit() {
    final r = _c.text.trim();
    if (r.isEmpty) return setState(() => _error = S.enterReason);
    Navigator.of(context).pop(r);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      AppTextField(
        label: S.cancelReasonLabel,
        controller: _c,
        helper: S.cancelReasonHelp,
        error: _error,
        autofocus: true,
        maxLength: 200,
        maxLines: 3,
        minLines: 2,
      ),
      const SizedBox(height: Space.xl),
      Wrap(
        alignment: WrapAlignment.end,
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          AppButton.text(label: S.keepOrder, onPressed: () => Navigator.of(context).pop()),
          AppButton(label: S.cancelOrder, onPressed: _submit),
        ],
      ),
    ],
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
