import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart' show prefs;
import '../data/models.dart';
import '../widgets/app_button.dart';
import 'order_alerts.dart';

/// The orders the bar showed when the customer closed it. It stays closed,
/// also after a refresh, until they place another order (section 14).
class _Dismissed extends Notifier<Set<String>> {
  static const _key = 'ff_order_bar_closed';

  @override
  Set<String> build() => (prefs.getStringList(_key) ?? const []).toSet();

  void close(List<Order> active) {
    state = {for (final o in active) o.id};
    prefs.setStringList(_key, state.toList());
  }
}

final _closedProvider = NotifierProvider<_Dismissed, Set<String>>(_Dismissed.new);

/// True when every order in progress was already showing when the bar was closed.
bool orderBarClosed(WidgetRef ref, List<Order> active) {
  final closed = ref.watch(_closedProvider);
  return active.every((o) => closed.contains(o.id));
}

/// One slim bar for active orders, floating at the bottom of Home:
/// "FF-0014, Out for delivery" with Track, or "3 orders in progress" with View.
class ActiveOrdersBar extends ConsumerWidget {
  const ActiveOrdersBar({super.key, required this.orders});
  final List<Order> orders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final one = orders.length == 1 ? orders.first : null;
    final needsTap = ref.watch(orderAlertsProvider.select((a) => a.needsTap));
    final text = one == null ? S.ordersInProgress(orders.length) : S.orderBarOne(one.orderNumber, one.status.label);
    return Semantics(
      container: true,
      liveRegion: true,
      child: Material(
        color: AppColors.text,
        elevation: 6,
        shadowColor: AppColors.shadow,
        borderRadius: Radii.pillAll,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.xs, Space.xs),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(one?.status.icon ?? AppIcons.orders, color: AppColors.onFooter, size: Sizes.iconInButton),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text,
                      style: AppText.label.copyWith(color: AppColors.onFooter),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (needsTap) Text(S.tapForSounds, style: AppText.caption.copyWith(color: AppColors.footerLink)),
                  ],
                ),
              ),
              const SizedBox(width: Space.s),
              AppButton(
                label: one == null ? S.viewOrders : S.track,
                semanticLabel: one == null ? S.viewOrders : '${S.track} ${one.orderNumber}',
                onPressed: () => context.go(one == null ? '/orders' : '/order/${one.id}'),
              ),
              IconButton(
                tooltip: S.dismiss,
                icon: const Icon(AppIcons.close, color: AppColors.onFooter, size: Sizes.iconInButton),
                onPressed: () => ref.read(_closedProvider.notifier).close(orders),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
