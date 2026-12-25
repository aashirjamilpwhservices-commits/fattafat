import '../core/admin_path.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/file_io.dart';
import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import 'admin_logic.dart';
import 'admin_widgets.dart';
import 'menu_chip.dart';
import 'orders_page.dart' show reportedOrdersProvider;
import '../data/live.dart';

enum RangePreset {
  today(S.todayOnly, 0),
  last7(S.last7, 6),
  last30(S.last30, 29),
  all(S.allTime, null);

  const RangePreset(this.label, this.days);
  final String label;
  final int? days;
}

/// A Pakistan-time date range; null ends mean open.
typedef DayRange = ({String? from, String? to});

final reportProvider = FutureProvider.family<ReportData, DayRange>((ref, r) async {
  ref.watch(liveOrdersProvider);
  final repo = ref.watch(adminRepoProvider);
  final results = await Future.wait([
    repo.testSummary(),
    repo.daily(from: r.from, to: r.to),
    repo.itemSales(from: r.from, to: r.to),
    repo.areaSales(from: r.from, to: r.to),
    repo.kindReport(from: r.from, to: r.to),
    repo.callTaps(from: r.from, to: r.to),
    repo.orders(
      fromUtc: r.from == null ? null : pkDayStartUtc(r.from!),
      toUtc: r.to == null ? null : pkDayStartUtc(r.to!).add(const Duration(days: 1)),
      limit: 5000,
    ),
  ]);
  final items = <String, ({String restaurant, String item, int quantity, num sales})>{};
  for (final s in results[2] as List<ItemSale>) {
    final key = '${s.restaurantName}\u0000${s.itemName}';
    final old = items[key];
    items[key] = (
      restaurant: s.restaurantName,
      item: s.itemName,
      quantity: (old?.quantity ?? 0) + s.quantity,
      sales: (old?.sales ?? 0) + s.sales,
    );
  }
  final areas = <String, ({String area, int orders, num sales})>{};
  for (final s in results[3] as List<AreaSale>) {
    final old = areas[s.areaName];
    areas[s.areaName] = (area: s.areaName, orders: (old?.orders ?? 0) + s.orders, sales: (old?.sales ?? 0) + s.sales);
  }
  final kinds = <String, ({String kind, String source, int orders, int delivered, num sales})>{};
  for (final k in results[4] as List<KindReport>) {
    final key = '${k.kind}/${k.source}';
    final old = kinds[key];
    kinds[key] = (
      kind: k.kind,
      source: k.source,
      orders: (old?.orders ?? 0) + k.orders,
      delivered: (old?.delivered ?? 0) + k.delivered,
      sales: (old?.sales ?? 0) + k.sales,
    );
  }
  final taps = <String, ({String screen, int calls, int whatsapp})>{};
  for (final t in results[5] as List<CallTaps>) {
    final old = taps[t.screen];
    taps[t.screen] = (
      screen: t.screen,
      calls: (old?.calls ?? 0) + (t.way == 'call' ? t.taps : 0),
      whatsapp: (old?.whatsapp ?? 0) + (t.way == 'whatsapp' ? t.taps : 0),
    );
  }
  return ReportData(
    summary: results[0] as TestSummary,
    days: results[1] as List<DailyReport>,
    items: items.values.toList()
      ..sort((a, b) => b.quantity != a.quantity ? b.quantity.compareTo(a.quantity) : b.sales.compareTo(a.sales)),
    areas: areas.values.toList()
      ..sort((a, b) => b.orders != a.orders ? b.orders.compareTo(a.orders) : b.sales.compareTo(a.sales)),
    orderRows: results[6] as List<Order>,
    kinds: kinds.values.toList()..sort((a, b) => b.orders.compareTo(a.orders)),
    taps: taps.values.toList()..sort((a, b) => (b.calls + b.whatsapp).compareTo(a.calls + a.whatsapp)),
  );
});

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  RangePreset? _preset = RangePreset.last30;
  DateTimeRange? _custom;

  DayRange get _range {
    if (_custom != null) return (from: isoDay(_custom!.start), to: isoDay(_custom!.end));
    final days = _preset?.days;
    if (days == null) return (from: null, to: null);
    final today = pkNow();
    return (from: isoDay(today.subtract(Duration(days: days))), to: isoDay(today));
  }

  String get _rangeLabel => _custom != null
      ? '${formatDay(_custom!.start)} - ${formatDay(_custom!.end)}'
      : (_preset ?? RangePreset.all).label;

  Future<void> _pickRange() async {
    final now = pkNow();
    final today = DateTime(now.year, now.month, now.day);
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2026),
      lastDate: today,
      initialDateRange: _custom ?? DateTimeRange(start: today.subtract(const Duration(days: 13)), end: today),
    );
    if (r != null) {
      setState(() {
        _custom = r;
        _preset = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final async = ref.watch(reportProvider(range));
    final width = MediaQuery.sizeOf(context).width;

    // The same date menu as Orders; Choose dates opens the range picker.
    final rangeChips = Align(
      alignment: Alignment.centerLeft,
      child: MenuChip<RangePreset?>(
        icon: AppIcons.today,
        value: _custom != null ? null : _preset,
        isDefault: _custom == null && _preset == RangePreset.last30,
        label: _custom == null ? null : _rangeLabel,
        choices: [
          for (final p in RangePreset.values) MenuChoice(p, p.label, icon: AppIcons.today),
          const MenuChoice(null, S.chooseDates, icon: AppIcons.chooseDates, dividerBefore: true),
        ],
        onSelected: (p) {
          if (p == null) {
            _pickRange();
            return;
          }
          setState(() {
            _preset = p;
            _custom = null;
          });
        },
      ),
    );

    final List<Widget> content;
    if (async.hasValue) {
      final d = async.requireValue;
      content = [
        _MarketTest(s: d.summary),
        const SizedBox(height: Space.betweenSections),
        SectionHeader(
          title: _rangeLabel,
          trailing: AppButton.tonal(
            label: S.exportCsv,
            icon: AppIcons.download,
            onPressed: () {
              final name = 'fattafat-report-${range.from ?? 'start'}-to-${range.to ?? isoDay(pkNow())}.csv';
              downloadText(name, buildCsv(d, _rangeLabel));
              AppSnackbar.show(context, S.csvDownloaded);
            },
          ),
        ),
        rangeChips,
        const SizedBox(height: Space.l),
        if (d.days.isEmpty)
          const EmptyState(icon: AppIcons.reports, message: S.noData)
        else ...[
          ResponsiveGrid(
            columns: width >= Breakpoints.expanded ? 4 : 2,
            gap: Space.betweenCards(width),
            children: [
              _Figure(S.orders, '${d.orders}'),
              _Figure(S.deliveredShort, '${d.delivered}'),
              _Figure(S.sales, formatPrice(d.sales)),
              _Figure(S.profit, formatPrice(d.profit)),
              // Errands the customer didn't take; already taken off the profit (v2.0).
              if (d.losses > 0) _Figure(S.losses, formatPrice(d.losses)),
            ],
          ),
          if (d.missingCosts > 0) ...[
            const SizedBox(height: Space.l),
            InfoBanner.warning(text: S.missingCosts(d.missingCosts), icon: AppIcons.warning),
          ],
          const SizedBox(height: Space.l),
          _ReportedCount(count: ref.watch(reportedOrdersProvider).value?.length),
          const SizedBox(height: Space.betweenSections),
          const SectionHeader(title: S.ordersPerDay),
          _Table(
            columns: const [S.day, S.orders, S.deliveredShort, S.cancelledShort, S.sales, S.profit],
            numeric: const [false, true, true, true, true, true],
            rows: [
              for (final r in d.days)
                [
                  formatDay(r.day),
                  '${r.orders}',
                  '${r.delivered}',
                  '${r.cancelled}',
                  formatPrice(r.sales),
                  formatPrice(r.profit),
                ],
            ],
          ),
          const SizedBox(height: Space.betweenSections),
          const SectionHeader(title: S.byKind),
          _Table(
            columns: const [S.kindColumn, S.sourceColumn, S.orders, S.deliveredShort, S.sales],
            numeric: const [false, false, true, true, true],
            rows: [
              for (final k in d.kinds)
                [kindName(k.kind), sourceName(k.source), '${k.orders}', '${k.delivered}', formatPrice(k.sales)],
            ],
          ),
          const SizedBox(height: Space.betweenSections),
          const SectionHeader(title: S.callTapsTitle),
          const Text(S.callTapsNote, style: AppText.bodySmall),
          const SizedBox(height: Space.s),
          if (d.taps.isEmpty)
            const Text(S.noCallTaps, style: AppText.bodySmall)
          else
            _Table(
              columns: const [S.screenColumn, S.calls, S.whatsapp],
              numeric: const [false, true, true],
              rows: [
                for (final t in d.taps) [screenName(t.screen), '${t.calls}', '${t.whatsapp}'],
              ],
            ),
          const SizedBox(height: Space.betweenSections),
          LayoutBuilder(
            builder: (context, c) {
              final items = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(title: S.topItems),
                  d.items.isEmpty
                      ? const Text(S.noDelivered, style: AppText.bodySmall)
                      : _Table(
                          columns: const [S.item, S.quantity, S.sales],
                          numeric: const [false, true, true],
                          rows: [
                            for (final i in d.items.take(10))
                              ['${i.item}\n${i.restaurant}', '${i.quantity}', formatPrice(i.sales)],
                          ],
                        ),
                ],
              );
              final areas = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(title: S.topAreas),
                  d.areas.isEmpty
                      ? const Text(S.noDelivered, style: AppText.bodySmall)
                      : _Table(
                          columns: const [S.area, S.orders, S.sales],
                          numeric: const [false, true, true],
                          rows: [
                            for (final a in d.areas.take(10)) [a.area, '${a.orders}', formatPrice(a.sales)],
                          ],
                        ),
                ],
              );
              if (c.maxWidth < Breakpoints.expanded) {
                return Column(
                  children: [
                    items,
                    const SizedBox(height: Space.betweenSections),
                    areas,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: items),
                  const SizedBox(width: Space.xl),
                  Expanded(child: areas),
                ],
              );
            },
          ),
        ],
      ];
    } else if (async.hasError) {
      content = [
        rangeChips,
        const SizedBox(height: Space.l),
        ErrorState(onRetry: () => ref.invalidate(reportProvider(range))),
      ];
    } else {
      content = const [AdminListSkeleton(rows: 3)];
    }

    return AdminPage(
      title: S.reportsTitle,
      onRefresh: () => ref.refresh(reportProvider(range).future),
      children: content,
    );
  }
}

class _MarketTest extends StatelessWidget {
  const _MarketTest({required this.s});
  final TestSummary s;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final ordersMet = s.deliveredOrders >= 30;
    final repeatMet = s.repeatRate >= 20;
    final result = s.deliveredOrders < 10
        ? S.resultStop
        : s.deliveredOrders < 30
        ? S.resultWeak
        : repeatMet
        ? S.resultReal
        : S.resultNoReturn;

    Widget metric(String label, String value, String target, bool met) => Expanded(
      child: Semantics(
        label: '$label $value, $target',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppText.bodySmall),
            const SizedBox(height: Space.xs),
            Text(value, style: AppText.tabular(AppText.display)),
            const SizedBox(height: Space.xs),
            IconText(
              icon: met ? AppIcons.check : AppIcons.schedule,
              text: target,
              color: met ? AppColors.deliveredFg : AppColors.textMuted,
            ),
          ],
        ),
      ),
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: S.marketTest),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              metric(S.deliveredOrders, '${s.deliveredOrders}', S.target30, ordersMet),
              SizedBox(width: Space.betweenCards(width)),
              metric(S.repeatRate, '${_pct(s.repeatRate)}%', S.target20, repeatMet),
            ],
          ),
          const SizedBox(height: Space.l),
          Text(
            '${S.customersLine(s.customers)} · ${S.repeatCustomersLine(s.repeatCustomers)}',
            style: AppText.bodySmall,
          ),
          const SizedBox(height: Space.l),
          s.deliveredOrders >= 30 && repeatMet
              ? InfoBanner.success(text: result, icon: AppIcons.check)
              : s.deliveredOrders < 10
              ? InfoBanner.error(text: result, icon: AppIcons.info)
              : InfoBanner.warning(text: result, icon: AppIcons.info),
        ],
      ),
    );
  }

  static String _pct(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}

/// How many orders customers say didn't arrive, still open.
class _ReportedCount extends StatelessWidget {
  const _ReportedCount({required this.count});
  final int? count;

  @override
  Widget build(BuildContext context) {
    final n = count;
    return AppCard(
      semanticLabel: '${S.reportedOrders}: ${n ?? ''}',
      onTap: n != null && n > 0 ? () => context.go(adminRoot) : null,
      child: Row(
        children: [
          Icon(AppIcons.warning, color: n != null && n > 0 ? AppColors.primary : AppColors.textMuted, fill: 1),
          const SizedBox(width: Space.m),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(S.reportedOrders, style: AppText.itemTitle),
                Text(S.reportedHelp, style: AppText.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: Space.m),
          Text(n == null ? '' : '$n', style: AppText.tabular(AppText.headline)),
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => AppCard(
    semanticLabel: '$label: $value',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.bodySmall),
        const SizedBox(height: Space.xs),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value, style: AppText.tabular(AppText.headline), maxLines: 1),
        ),
      ],
    ),
  );
}

/// A simple table inside a card. Scrolls sideways if it doesn't fit.
class _Table extends StatelessWidget {
  const _Table({required this.columns, required this.numeric, required this.rows});
  final List<String> columns;
  final List<bool> numeric;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: EdgeInsets.zero,
    child: LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: c.maxWidth),
          child: DataTable(
            headingTextStyle: AppText.label,
            dataTextStyle: AppText.tabular(AppText.body),
            horizontalMargin: Space.l,
            columnSpacing: Space.xl,
            dataRowMinHeight: Sizes.touch,
            dataRowMaxHeight: Sizes.touch + Space.l,
            columns: [
              for (var i = 0; i < columns.length; i++) DataColumn(label: Text(columns[i]), numeric: numeric[i]),
            ],
            rows: [
              for (final r in rows) DataRow(cells: [for (final v in r) DataCell(Text(v))]),
            ],
          ),
        ),
      ),
    ),
  );
}
