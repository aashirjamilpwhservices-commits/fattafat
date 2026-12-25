import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/models.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/status_chip.dart';

/// A ticking clock for waiting timers.
final clockProvider = StreamProvider<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now()),
);

/// "Waiting 1m 07s" on a new order: bold, red, and with a warning symbol
/// after 2 minutes.
class WaitingTimer extends ConsumerWidget {
  const WaitingTimer({super.key, required this.since});
  final DateTime since;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    var wait = now.difference(since);
    if (wait.isNegative) wait = Duration.zero;
    final late = wait >= const Duration(minutes: 2);
    return IconText(
      icon: late ? AppIcons.warning : AppIcons.timer,
      text: S.waiting(formatWait(wait)),
      color: AppColors.newOrderFg,
      style: AppText.tabular(AppText.label.copyWith(color: AppColors.newOrderFg, fontWeight: FontWeight.w700)),
    );
  }
}

/// Order ids whose card has already pulsed, so it pulses only once.
final _pulsed = <String>{};

/// One order in admin: a 6 px bar on the left and a status chip in the
/// same colour. Only a new order is a filled red card. The open order has a
/// dark outline. A new order that just arrived pulses its border 3 times.
class AdminOrderCard extends StatefulWidget {
  const AdminOrderCard({super.key, required this.order, this.onTap, this.selected = false, this.justArrived = false});
  final Order order;
  final VoidCallback? onTap;
  final bool selected;
  final bool justArrived;

  @override
  State<AdminOrderCard> createState() => _AdminOrderCardState();
}

class _AdminOrderCardState extends State<AdminOrderCard> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: Motion.pulse);

  @override
  void initState() {
    super.initState();
    _maybePulse();
  }

  @override
  void didUpdateWidget(AdminOrderCard old) {
    super.didUpdateWidget(old);
    _maybePulse();
  }

  void _maybePulse() {
    final o = widget.order;
    if (!widget.justArrived || o.status != OrderStatus.placed || !_pulsed.add(o.id)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
      for (var i = 0; i < 3 && mounted; i++) {
        await _pulse.forward(from: 0);
        if (mounted) await _pulse.reverse();
      }
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final isNew = o.status == OrderStatus.placed;
    final when = o.status == OrderStatus.placed ? null : formatWhen(o.createdAt);
    final badges = [
      if (o.reportedNotReceived) const AppBadge(label: S.notArrivedBadge, icon: AppIcons.warning, accent: true),
      if (o.forSomeoneElse) const AppBadge(label: S.forSomeoneElseBadge, icon: AppIcons.person),
      if (o.cancelledByCustomer) const AppBadge(label: S.cancelledByCustomerBadge, icon: AppIcons.person),
      if (o.isLarge) const AppBadge(label: S.largeOrder, icon: AppIcons.warning, accent: true),
    ];
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, Space.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(o.orderNumber, style: AppText.itemTitle.copyWith(fontWeight: FontWeight.w700)),
              ),
              PriceText(o.total, style: AppText.itemTitle.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: Space.xs),
          Text('${o.customerName} · ${o.areaName}', style: AppText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            o.run.isShop
                ? '${kindLabel(o)} · ${o.restaurantName} · ${S.itemsCount(o.itemCount)}'
                : '${kindLabel(o)} · ${o.run.what ?? ''}',
            style: AppText.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: Space.s),
          Wrap(
            spacing: Space.m,
            runSpacing: Space.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AdminStatusChip(status: o.status),
              if (isNew) WaitingTimer(since: o.createdAt) else Text(when!, style: AppText.tabular(AppText.bodySmall)),
              ...badges,
            ],
          ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_pulse.value);
        final border = widget.selected
            ? const BorderSide(color: AppColors.selectedOutline, width: Sizes.selectedOutline)
            : isNew
            ? BorderSide(color: AppColors.newOrderFg, width: Sizes.border + t * Sizes.selectedOutline)
            : const BorderSide(color: AppColors.divider);
        return Semantics(
          label: [
            o.orderNumber,
            o.status.adminLabel,
            o.customerName,
            formatPrice(o.total),
            // v2.0: Parcel, Buy for me and Phone are said; plain shop orders stay as before.
            if (!o.run.isShop || o.byPhone) kindLabel(o),
            if (o.reportedNotReceived) S.notArrivedBadge,
            if (o.forSomeoneElse) S.forSomeoneElseBadge,
            if (o.cancelledByCustomer) S.cancelledByCustomerBadge,
            if (o.isLarge) S.largeOrder,
          ].join(', '),
          button: widget.onTap != null,
          selected: widget.selected,
          container: true,
          child: Material(
            color: isNew ? AppColors.newOrderBg : AppColors.surface,
            shape: RoundedRectangleBorder(borderRadius: Radii.cardAll, side: border),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        );
      },
      child: InkWell(
        onTap: widget.onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: o.status.bar,
                child: const SizedBox(width: Sizes.statusBar),
              ),
              Expanded(child: ExcludeSemantics(child: content)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kind of order as a short label for lists and filters: Shop, Parcel, Buy for me, Phone.
String kindLabel(Order o) => o.byPhone
    ? S.kindPhone
    : switch (o.kind) {
        'parcel' => S.parcelLabel,
        'errand' => S.errandLabel,
        _ => S.kindShop,
      };
