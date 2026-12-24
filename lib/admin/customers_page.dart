import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/admin_path.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/models.dart';
import '../widgets/feedback.dart' show OneLine;
import '../widgets/app_button.dart';
import '../widgets/search_field.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_logic.dart';
import 'admin_widgets.dart';
import 'delete_dialogs.dart';
import 'menu_chip.dart';
import '../data/live.dart';
import '../widgets/stars.dart';

final customersProvider = FutureProvider<List<CustomerStat>>((ref) {
  ref.watch(liveOrdersProvider);
  return ref.watch(adminRepoProvider).customers();
});

class CustomersPage extends ConsumerStatefulWidget {
  const CustomersPage({super.key});

  @override
  ConsumerState<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends ConsumerState<CustomersPage> {
  final _search = TextEditingController();
  bool _repeatOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(customersProvider);
    final width = MediaQuery.sizeOf(context).width;

    Widget body;
    if (async.hasValue) {
      final all = async.requireValue;
      final list = all.where((c) => customerMatches(c, _search.text) && (!_repeatOnly || c.isRepeat)).toList();
      body = all.isEmpty
          ? const EmptyState(icon: AppIcons.people, message: S.noCustomers)
          : list.isEmpty
          ? EmptyState(
              icon: AppIcons.search,
              message: S.noMatches,
              actionLabel: S.clearFilters,
              onAction: () => setState(() {
                _search.clear();
                _repeatOnly = false;
              }),
            )
          : ResponsiveGrid(
              columns: width >= Breakpoints.large ? 2 : 1,
              gap: Space.m,
              children: [for (final c in list) _CustomerCard(c: c)],
            );
    } else if (async.hasError) {
      body = ErrorState(onRetry: () => ref.invalidate(customersProvider));
    } else {
      body = const AdminListSkeleton();
    }

    return AdminPage(
      title: S.customersTitle,
      subtitle: async.hasValue ? S.customersCount(async.requireValue.length) : null,
      onRefresh: () => ref.refresh(customersProvider.future),
      children: [
        SearchField(controller: _search, hint: S.searchCustomers, onChanged: (_) => setState(() {})),
        const SizedBox(height: Space.m),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MenuChip<bool>(
              icon: AppIcons.filter,
              value: _repeatOnly,
              isDefault: !_repeatOnly,
              choices: const [
                MenuChoice(false, S.allCustomers, icon: AppIcons.people),
                MenuChoice(true, S.repeatCustomers, icon: AppIcons.repeat),
              ],
              onSelected: (v) => setState(() => _repeatOnly = v),
            ),
            if (_repeatOnly || _search.text.isNotEmpty)
              ClearFiltersButton(
                onPressed: () => setState(() {
                  _search.clear();
                  _repeatOnly = false;
                }),
              ),
          ],
        ),
        const SizedBox(height: Space.xl),
        body,
      ],
    );
  }
}

class _CustomerCard extends ConsumerWidget {
  const _CustomerCard({required this.c});
  final CustomerStat c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void seeOrders() => context.go(Uri(path: '$adminRoot/orders', queryParameters: {'q': c.phone}).toString());
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: Space.s,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(c.name, style: AppText.itemTitle),
                    if (c.isRepeat) const AppBadge(label: S.repeat, icon: AppIcons.repeat),
                  ],
                ),
                Text(displayPhone(c.phone), style: AppText.tabular(AppText.body)),
                const SizedBox(height: Space.xs),
                Text(
                  // Every order counts, cancelled ones too.
                  '${S.ordersCount(c.orders + c.cancelledOrders)} · ${S.deliveredCount(c.deliveredOrders)} · ${S.cancelledCount(c.cancelledOrders)}',
                  style: AppText.bodySmall,
                ),
                if (c.staffRating != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${S.staffRatingShort} ', style: AppText.bodySmall),
                      StarScore(c.staffRating!, style: AppText.bodySmall),
                    ],
                  ),
                Text(S.lastOrder(formatDateTime(c.lastOrder)), style: AppText.tabular(AppText.bodySmall)),
              ],
            ),
          ),
          AppIconButton(icon: AppIcons.call, label: '${S.call} ${c.name}', onPressed: () => callNumber(c.phone)),
          AppIconButton(
            icon: AppIcons.whatsapp,
            label: '${S.whatsapp} ${c.name}',
            onPressed: () => whatsappNumber(c.phone),
          ),
          PopupMenuButton<String>(
            tooltip: S.moreActions,
            icon: const Icon(AppIcons.moreVert),
            onSelected: (v) async {
              if (v == 'orders') return seeOrders();
              final ok = await deleteCustomer(context, ref, c.name, c.phone, onSeeOrders: seeOrders);
              if (ok) ref.invalidate(customersProvider);
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'orders', child: Text(S.seeOrders)),
              PopupMenuItem(value: 'delete', child: OneLine(S.deleteNamed(c.name))),
            ],
          ),
        ],
      ),
    );
  }
}
