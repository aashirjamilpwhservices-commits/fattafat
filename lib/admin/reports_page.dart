import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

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
import 'admin_widgets.dart';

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

class ReportData {
  const ReportData({required this.summary, required this.days, required this.items, required this.areas});
  final TestSummary summary;
  final List<DailyReport> days;
  final List<({String restaurant, String item, int quantity, num sales})> items;
  final List<({String area, int orders, num sales})> areas;

  int get orders => days.fold(0, (a, d) => a + d.orders);
  int get delivered => days.fold(0, (a, d) => a + d.delivered);
  int get cancelled => days.fold(0, (a, d) => a + d.cancelled);
  num get sales => days.fold<num>(0, (a, d) => a + d.sales);
  num get profit => days.fold<num>(0, (a, d) => a + d.profit);
  int get missingCosts => days.fold(0, (a, d) => a + d.missingCosts);
}

final reportProvider = FutureProvider.family<ReportData, DayRange>((ref, r) async {
  final repo = ref.watch(adminRepoProvider);
  final results = await Future.wait([
    repo.testSummary(),
    repo.daily(from: r.from, to: r.to),
    repo.itemSales(from: r.from, to: r.to),
    repo.areaSales(from: r.from, to: r.to),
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
  return ReportData(
    summary: results[0] as TestSummary,
    days: results[1] as List<DailyReport>,
    items: items.values.toList()
      ..sort((a, b) => b.quantity != a.quantity ? b.quantity.compareTo(a.quantity) : b.sales.compareTo(a.sales)),
    areas: areas.values.toList()
      ..sort((a, b) => b.orders != a.orders ? b.orders.compareTo(a.orders) : b.sales.compareTo(a.sales)),
  );
});

/// One CSV cell. Text starting with = + - @ gets a leading apostrophe so a
/// spreadsheet doesn't run it as a formula.
String csvCell(Object? v) {
  if (v == null) return '';
  if (v is num) return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
  var s = v.toString();
  if (s.isNotEmpty && '=+-@\t\r'.contains(s[0])) s = "'$s";
  if (s.contains(RegExp('[",\n\r]'))) s = '"${s.replaceAll('"', '""')}"';
  return s;
}

String buildCsv(ReportData d, String rangeLabel) {
  final rows = <List<Object?>>[
    [S.reportsTitle, rangeLabel],
    [],
    [S.day, S.orders, S.deliveredShort, S.cancelledShort, S.sales, S.profit, S.missingCostsShort],
    for (final r in d.days) [isoDay(r.day), r.orders, r.delivered, r.cancelled, r.sales, r.profit, r.missingCosts],
    [S.total, d.orders, d.delivered, d.cancelled, d.sales, d.profit, d.missingCosts],
    [],
    [S.topItems],
    [S.restaurant, S.item, S.quantity, S.sales],
    for (final i in d.items) [i.restaurant, i.item, i.quantity, i.sales],
    [],
    [S.topAreas],
    [S.area, S.orders, S.sales],
    for (final a in d.areas) [a.area, a.orders, a.sales],
  ];
  return rows.map((r) => r.map(csvCell).join(',')).join('\r\n');
}

void downloadText(String fileName, String text) {
  // BOM so Excel reads UTF-8 names correctly.
  final bytes = utf8.encode('\uFEFF$text');
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: 'text/csv;charset=utf-8'));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.append(a);
  a.click();
  a.remove();
  web.URL.revokeObjectURL(url);
}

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

    final rangeChips = Wrap(
      spacing: Space.s,
      runSpacing: Space.s,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final p in RangePreset.values)
          ChoiceChip(
            label: Text(p.label),
            selected: _preset == p,
            onSelected: (_) => setState(() {
              _preset = p;
              _custom = null;
            }),
          ),
        ChoiceChip(
          avatar: const Icon(AppIcons.calendar, size: Sizes.iconInButton),
          label: Text(_custom == null ? S.dateRange : _rangeLabel),
          selected: _custom != null,
          onSelected: (_) => _pickRange(),
        ),
      ],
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
            ],
          ),
          if (d.missingCosts > 0) ...[
            const SizedBox(height: Space.l),
            InfoBanner.warning(text: S.missingCosts(d.missingCosts), icon: AppIcons.warning),
          ],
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
        Text(value, style: AppText.tabular(AppText.headline), maxLines: 1, overflow: TextOverflow.ellipsis),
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
