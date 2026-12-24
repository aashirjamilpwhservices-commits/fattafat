import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/page_events.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/order_timeline.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'crumbs.dart';
import 'order_alerts.dart';
import 'order_actions.dart';

/// Same design for the own-order page and the public link.
class OrderView extends ConsumerWidget {
  const OrderView({
    super.key,
    required this.order,
    required this.breadcrumbs,
    this.cancelReason,
    this.onRefresh,
    this.own,
  });
  final TrackedOrder order;
  final List<(String, String?)> breadcrumbs;

  /// Set only on the customer's own order page: adds I received my order,
  /// the review and the sound switch. The public link never shows them.
  final Order? own;

  /// Shown only on the customer's own order page.
  final String? cancelReason;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(contactNumberProvider);
    final width = MediaQuery.sizeOf(context).width;
    final two = width >= Breakpoints.expanded;
    final o = order;

    final status = AppCard(
      child: o.status == OrderStatus.cancelled
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StatusChip(status: OrderStatus.cancelled),
                const SizedBox(height: Space.m),
                Text(own?.cancelledByCustomer == true ? S.cancelledByYou : S.orderCancelled, style: AppText.title),
                if (cancelReason != null && cancelReason!.trim().isNotEmpty) ...[
                  const SizedBox(height: Space.xs),
                  Text(S.cancelReason(cancelReason!), style: AppText.body),
                ],
                const SizedBox(height: Space.xs),
                const Text(S.cancelledHelp, style: AppText.bodySmall),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusChip(status: o.status),
                const SizedBox(height: Space.l),
                OrderTimeline(current: o.status, times: o.times),
                if (!o.status.isFinished) ...[
                  const SizedBox(height: Space.l),
                  IconText(
                    icon: AppIcons.outForDelivery,
                    text: o.confirmedAt == null || o.status == OrderStatus.placed
                        ? S.etaLine(o.etaMinutes)
                        : S.etaBy(formatClock(o.confirmedAt!.add(Duration(minutes: o.etaMinutes)))),
                  ),
                ],
              ],
            ),
    );

    final mine = own;
    final dismissed = ref.watch(dismissedReviewsProvider);
    final sound = mine != null && !o.status.isFinished ? const AppCard(child: OrderSoundSwitch()) : null;
    final received = mine == null
        ? null
        : canConfirmReceived(mine)
        ? ReceivedCard(order: mine)
        : showsDeliveredCheck(mine)
        ? DeliveredCheckCard(key: ValueKey('check-${mine.id}'), order: mine)
        : null;
    final review = mine != null && (mine.review != null || wantsReview(mine, dismissed))
        ? ReviewCard(key: ValueKey('review-${mine.id}'), order: mine)
        : null;

    final items = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: S.items, subtitle: o.restaurantName),
          for (final i in o.items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(S.qtyName(i.quantity, i.name, i.unitLabel), style: AppText.body)),
                const SizedBox(width: Space.l),
                PriceText(i.price * i.quantity, style: AppText.body),
              ],
            ),
            const SizedBox(height: Space.s),
          ],
          const SizedBox(height: Space.s),
          BillSummary(subtotal: o.subtotal, deliveryFee: o.deliveryFee, showCash: true),
        ],
      ),
    );

    // The customer's own order before delivery: Cancel order while Placed,
    // then "To cancel, please call us". The public link never shows Cancel.
    final help = mine != null && !o.status.isFinished
        ? AppCard(child: CancelOrCall(order: mine))
        : AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(S.needHelp, style: AppText.itemTitle),
                const SizedBox(height: Space.m),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(phone)),
                    AppButton.tonal(label: S.whatsapp, icon: AppIcons.whatsapp, onPressed: () => whatsappNumber(phone)),
                  ],
                ),
              ],
            ),
          );

    return PageScaffold(
      breadcrumbs: [...breadcrumbs, (o.orderNumber, null)],
      title: o.orderNumber,
      subtitle: S.placedAt(formatDateTime(o.createdAt)),
      maxWidth: two ? Sizes.customerMaxWidth : Sizes.readingMaxWidth + Space.xxxl,
      onRefresh: onRefresh,
      children: [
        if (two)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Spaced(gap: Space.l, children: [status, ?received, ?review, ?sound, help]),
              ),
              const SizedBox(width: Space.xl),
              Expanded(child: items),
            ],
          )
        else
          Spaced(gap: Space.betweenCards(width), children: [status, ?received, ?review, ?sound, items, help]),
      ],
    );
  }
}

class _TrackingSkeleton extends StatelessWidget {
  const _TrackingSkeleton();

  @override
  Widget build(BuildContext context) => const PageScaffold(
    maxWidth: Sizes.readingMaxWidth + Space.xxxl,
    children: [
      Skeleton(width: Sizes.cartPanelWidth / 2, height: Space.xxl),
      SizedBox(height: Space.betweenSections),
      AppCard(child: SkeletonLines(lines: 5)),
      SizedBox(height: Space.m),
      AppCard(child: SkeletonLines(lines: 4)),
    ],
  );
}

class _NotFound extends ConsumerWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ref.watch(contactNumberProvider);
    return PageScaffold(
      children: [
        EmptyState(
          icon: AppIcons.orders,
          message: S.notFound,
          helper: S.notFoundHelp,
          actionLabel: S.callUs,
          actionIcon: AppIcons.call,
          onAction: () => callNumber(phone),
          secondary: AppButton.text(
            label: S.whatsappUs,
            icon: AppIcons.whatsapp,
            onPressed: () => whatsappNumber(phone),
          ),
        ),
      ],
    );
  }
}

/// `/order/:orderId`: the customer's own order, kept live by the shared live service.
class OwnOrderPage extends ConsumerStatefulWidget {
  const OwnOrderPage({super.key, required this.orderId});
  final String orderId;

  @override
  ConsumerState<OwnOrderPage> createState() => _OwnOrderPageState();
}

class _OwnOrderPageState extends ConsumerState<OwnOrderPage> {
  void _refetch() {
    if (mounted) ref.invalidate(ownOrderProvider(widget.orderId));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(ownOrderProvider(widget.orderId));
    if (async.hasValue) {
      final o = async.requireValue;
      if (o == null) return const _NotFound();
      return OrderView(
        breadcrumbs: const [Crumbs.home, Crumbs.myOrders],
        order: TrackedOrder.fromOrder(o),
        cancelReason: o.cancelReason,
        own: o,
        onRefresh: () => ref.refresh(ownOrderProvider(widget.orderId).future),
      );
    }
    if (async.hasError) return PageScaffold(children: [ErrorState(onRetry: _refetch)]);
    return const _TrackingSkeleton();
  }
}

/// `/track/:token`: works on any phone without a session. Refreshes every
/// 5 seconds while visible, and stops when the order is finished.
/// How often the public tracking link refetches while visible.
const publicRefresh = Duration(seconds: 5);

class PublicTrackingPage extends ConsumerStatefulWidget {
  const PublicTrackingPage({super.key, required this.token});
  final String token;

  @override
  ConsumerState<PublicTrackingPage> createState() => _PublicTrackingPageState();
}

class _PublicTrackingPageState extends ConsumerState<PublicTrackingPage> {
  Timer? _timer;
  void Function()? _unlisten;

  void _refetch() {
    final current = ref.read(trackedOrderProvider(widget.token)).value;
    if (current != null && current.status.isFinished) return;
    ref.invalidate(trackedOrderProvider(widget.token));
  }

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(publicRefresh, (_) {
      if (pageVisible) _refetch();
    });
    _unlisten = listenPageEvents(onVisible: _refetch, onOnline: _refetch);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _unlisten?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(trackedOrderProvider(widget.token));
    if (async.hasValue) {
      final o = async.requireValue;
      if (o == null) return const _NotFound();
      if (o.status.isFinished) _timer?.cancel();
      return OrderView(
        breadcrumbs: const [Crumbs.home, Crumbs.trackOrder],
        order: o,
        onRefresh: () => ref.refresh(trackedOrderProvider(widget.token).future),
      );
    }
    if (async.hasError) {
      return PageScaffold(children: [ErrorState(onRetry: () => ref.invalidate(trackedOrderProvider(widget.token)))]);
    }
    return const _TrackingSkeleton();
  }
}

/// Helper used by My orders and Confirmed to open tracking.
void openOwnOrder(BuildContext context, String id) => context.go('/order/$id');
