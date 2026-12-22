import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import 'admin_widgets.dart';
import 'delivery_page.dart' show RiderSwitch;
import 'order_watch.dart';
import 'orders_page.dart';
import '../data/live.dart';
import '../widgets/stars.dart';
import 'reviews_page.dart' show adminReviewSummaryProvider;

/// Today's figures (Pakistan day) and orders missing costs across all days.
final _dashboardProvider = FutureProvider<({DailyReport? today, int missing})>((ref) async {
  ref.watch(liveOrdersProvider);
  final rows = await ref.read(adminRepoProvider).daily();
  final day = isoDay(pkNow());
  final today = rows.where((r) => isoDay(r.day) == day).firstOrNull;
  return (today: today, missing: rows.fold<int>(0, (a, r) => a + r.missingCosts));
});

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(_dashboardProvider);
    final settings = ref.watch(adminSettingsProvider);
    final pending = ref.watch(orderWatchProvider.select((s) => s.placedIds.length));
    final newest = ref.watch(adminOrdersProvider((status: null, date: DateFilter.all, missingCosts: false)));
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= Breakpoints.expanded ? 4 : 2;

    Widget tile(String label, String value, IconData icon, {bool highlight = false}) => AppCard(
      semanticLabel: '$label: $value',
      color: highlight ? AppColors.primaryContainer : AppColors.surface,
      borderColor: highlight ? AppColors.primaryContainer : AppColors.divider,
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
        ],
      ),
    );

    final t = stats.value?.today;
    final figures = stats.hasValue
        ? ResponsiveGrid(
            columns: cols,
            gap: Space.betweenCards(width),
            children: [
              tile(S.ordersToday, '${t?.orders ?? 0}', AppIcons.orders),
              tile(S.salesToday, formatPrice(t?.sales ?? 0), AppIcons.cash),
              tile(S.profitToday, formatPrice(t?.profit ?? 0), AppIcons.reports),
              tile(S.pending, '$pending', AppIcons.timer, highlight: pending > 0),
            ],
          )
        : stats.hasError
        ? ErrorState(onRetry: () => ref.invalidate(_dashboardProvider))
        : const AdminListSkeleton(rows: 1);

    final missing = stats.value?.missing ?? 0;
    final rating = ref.watch(adminReviewSummaryProvider).value;
    final ratingRow = rating == null || rating.reviews == 0
        ? null
        : AppCard(
            onTap: () => context.go('/admin/reviews'),
            semanticLabel:
                '${S.averageRating}: ${S.ratingWithCount(formatRating(rating.average ?? 0), rating.reviews)}',
            child: Row(
              children: [
                const Expanded(child: Text(S.averageRating, style: AppText.label)),
                StarScore(rating.average ?? 0, count: rating.reviews, style: AppText.itemTitle),
                const ExcludeSemantics(child: Icon(AppIcons.chevronRight, color: AppColors.textMuted)),
              ],
            ),
          );

    final store = settings.hasValue
        ? AppCard(
            child: Column(
              children: [
                RiderSwitch(settings: settings.requireValue),
                const Divider(height: Space.l),
                SwitchRow(
                  label: S.storeSwitch,
                  helper: settings.requireValue.isOpen ? S.storeOpenHelp : S.storeClosedHelp,
                  value: settings.requireValue.isOpen,
                  onChanged: (v) async {
                    final ok = await runSave(context, () => ref.read(adminRepoProvider).updateSettings({'is_open': v}));
                    if (ok) ref.invalidate(adminSettingsProvider);
                  },
                ),
              ],
            ),
          )
        : const SizedBox.shrink();

    return AdminPage(
      title: S.navDashboard,
      subtitle: '${S.today}, ${formatDay(pkNow())}',
      onRefresh: () async {
        ref.invalidate(adminSettingsProvider);
        ref.invalidate(_dashboardProvider);
        await ref.read(orderWatchProvider.notifier).refresh();
      },
      children: [
        Spaced(
          gap: Space.l,
          children: [
            figures,
            ?ratingRow,
            if (missing > 0)
              InfoBanner.warning(
                text: S.missingCosts(missing),
                icon: AppIcons.warning,
                action: AppButton.tonal(
                  label: S.enterCosts,
                  onPressed: () => context.go('/admin/orders?costs=missing'),
                ),
              ),
            store,
          ],
        ),
        const SizedBox(height: Space.betweenSections),
        SectionHeader(
          title: S.newestOrders,
          trailing: AppButton.text(label: S.seeAll, onPressed: () => context.go('/admin/orders')),
        ),
        if (newest.hasValue)
          newest.requireValue.isEmpty
              ? const EmptyState(icon: AppIcons.orders, message: S.noOrdersAdmin)
              : ResponsiveGrid(
                  columns: width >= Breakpoints.large ? 2 : 1,
                  gap: Space.m,
                  children: [
                    for (final o in newest.requireValue.take(6))
                      OrderRow(order: o, onTap: () => context.go('/admin/orders/${o.id}')),
                  ],
                )
        else if (newest.hasError)
          ErrorState(
            onRetry: () =>
                ref.invalidate(adminOrdersProvider((status: null, date: DateFilter.all, missingCosts: false))),
          )
        else
          const AdminListSkeleton(rows: 2),
      ],
    );
  }
}
