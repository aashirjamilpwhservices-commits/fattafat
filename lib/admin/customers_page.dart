import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../widgets/layout.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_logic.dart';
import 'admin_widgets.dart';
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
      final list = all.where((c) => customerMatches(c, _search.text)).toList();
      body = all.isEmpty
          ? const EmptyState(icon: AppIcons.people, message: S.noCustomers)
          : list.isEmpty
          ? const EmptyState(icon: AppIcons.search, message: S.noMatches)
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
        FormWidth(
          child: AppTextField(
            label: S.searchCustomers,
            controller: _search,
            textInputAction: TextInputAction.search,
            suffix: const Icon(AppIcons.search, color: AppColors.textMuted),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: Space.xl),
        body,
      ],
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.c});
  final CustomerStat c;

  @override
  Widget build(BuildContext context) => AppCard(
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
                '${S.ordersCount(c.orders)} · ${S.deliveredCount(c.deliveredOrders)} · ${S.cancelledCount(c.cancelledOrders)}',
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
      ],
    ),
  );
}
