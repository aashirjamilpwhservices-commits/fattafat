// Every delete in admin names the exact thing, says what goes with it, and
// only then asks. See FATTAFAT_V1.3.md sections 6 and 9.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/live.dart';
import '../data/models.dart';
import '../widgets/feedback.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart' show runSave;
import '../widgets/states.dart';

/// One button of a delete dialog. The [main] one is the filled red button.
class DialogAction {
  const DialogAction(this.key, this.label, {this.main = false});
  final String key;
  final String label;
  final bool main;
}

/// Symbol, title, message and buttons; returns the key of the button pressed.
Future<String?> showChoiceDialog(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String body,
  required List<DialogAction> actions,
}) => showDialog<String>(
  context: context,
  builder: (context) => _ChoiceDialog(icon: icon, title: title, body: body, actions: actions),
);

class _ChoiceDialog extends StatelessWidget {
  const _ChoiceDialog({required this.icon, required this.title, required this.body, required this.actions});
  final IconData icon;
  final String title;
  final String body;
  final List<DialogAction> actions;

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: Icon(icon, color: AppColors.primary),
    title: Semantics(container: true, header: true, child: Text(title, textAlign: TextAlign.center)),
    content: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth),
      child: Semantics(container: true, child: Text(body, style: AppText.body)),
    ),
    actionsPadding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl),
    actionsOverflowButtonSpacing: Space.s,
    actions: [
      for (final a in actions)
        a.main
            ? FilledButton(onPressed: () => Navigator.of(context).pop(a.key), child: OneLine(a.label))
            : TextButton(onPressed: () => Navigator.of(context).pop(a.key), child: OneLine(a.label)),
    ],
  );
}

/// What the admin chose in the shop delete dialog.
enum ShopDeleteResult { deleted, hidden, seeOrders }

/// Counts the shop's orders when the dialog opens and shows one of three
/// versions: no orders, only past orders, or orders in progress (no delete
/// at all). An order that arrives meanwhile switches it by itself.
Future<ShopDeleteResult?> deleteShop(BuildContext context, Restaurant shop) => showDialog<ShopDeleteResult>(
  context: context,
  builder: (_) => _ShopDeleteDialog(shop: shop),
);

class _ShopDeleteDialog extends ConsumerStatefulWidget {
  const _ShopDeleteDialog({required this.shop});
  final Restaurant shop;

  @override
  ConsumerState<_ShopDeleteDialog> createState() => _ShopDeleteDialogState();
}

class _ShopDeleteDialogState extends ConsumerState<_ShopDeleteDialog> {
  ShopSituation? _s;
  bool _failed = false;
  bool _busy = false;

  /// The server said an order is in progress, whatever the count showed.
  bool _blocked = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await ref.read(adminRepoProvider).shopSituation(widget.shop.id);
      if (mounted) setState(() => _s = s);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await ref.read(adminRepoProvider).deleteRestaurant(widget.shop.id, imageUrl: widget.shop.imageUrl);
      if (mounted) Navigator.of(context).pop(ShopDeleteResult.deleted);
    } on DeleteBlocked {
      _blocked = true;
      await _load();
      if (mounted) setState(() => _busy = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnackbar.show(context, S.somethingWrong);
    }
  }

  Future<void> _hide() async {
    setState(() => _busy = true);
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).saveRestaurant(widget.shop.id, {'is_active': false}),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(ShopDeleteResult.hidden);
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(liveOrdersProvider, (_, _) => _load());
    final name = widget.shop.name;
    final s = _s;
    void close() => Navigator.of(context).pop();
    if (s == null) {
      return AlertDialog(
        title: Text(S.deleteTitle(name)),
        content: _failed
            ? ErrorState(
                onRetry: () {
                  setState(() => _failed = false);
                  _load();
                },
              )
            : const Padding(
                padding: EdgeInsets.all(Space.xl),
                child: Center(child: CircularProgressIndicator()),
              ),
        actions: [TextButton(onPressed: close, child: const Text(S.cancel))],
      );
    }
    final active = s.activeNumbers.isNotEmpty || _blocked;
    final (IconData icon, String title, String body) = active
        ? (
            AppIcons.blocked,
            S.cantDeleteNow(name),
            s.activeNumbers.isEmpty ? S.finishFirst : S.shopActiveOrders(s.activeNumbers),
          )
        : s.past == 0
        ? (AppIcons.delete, S.deleteTitle(name), S.shopNoOrders(s.categories, s.items))
        : (AppIcons.history, S.deleteTitle(name), S.shopPastOrders(s.delivered, s.cancelled, s.categories, s.items));
    return AlertDialog(
      icon: Icon(icon, color: AppColors.primary),
      title: Semantics(container: true, header: true, child: Text(title, textAlign: TextAlign.center)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth),
        child: Semantics(container: true, liveRegion: true, child: Text(body, style: AppText.body)),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.xl),
      actionsOverflowButtonSpacing: Space.s,
      actions: active
          ? [
              TextButton(onPressed: _busy ? null : close, child: const Text(S.close)),
              TextButton(onPressed: _busy || !widget.shop.isActive ? null : _hide, child: const Text(S.hideFromApp)),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(ShopDeleteResult.seeOrders),
                child: const Text(S.seeOrders),
              ),
            ]
          : [
              TextButton(onPressed: _busy ? null : close, child: const Text(S.cancel)),
              if (s.past > 0 && widget.shop.isActive)
                TextButton(onPressed: _busy ? null : _hide, child: const Text(S.hideFromApp)),
              FilledButton(onPressed: _busy ? null : _delete, child: OneLine(S.deleteNamed(name))),
            ],
    );
  }
}

/// A shop type can go only when no shop uses it.
/// Returns true when it was deleted; [onSeeShops] opens its shops.
Future<bool> deleteShopType(
  BuildContext context,
  WidgetRef ref,
  StoreType type, {
  required VoidCallback onSeeShops,
}) async {
  final repo = ref.read(adminRepoProvider);
  int shops;
  try {
    shops = await repo.shopsOfType(type.id);
  } catch (_) {
    if (context.mounted) AppSnackbar.show(context, S.somethingWrong);
    return false;
  }
  if (!context.mounted) return false;
  if (shops > 0) {
    final r = await showChoiceDialog(
      context,
      icon: AppIcons.blocked,
      title: S.cantDeleteNow(type.name),
      body: S.typeHasShops(type.name, shops),
      actions: const [DialogAction('close', S.close), DialogAction('see', S.seeShops, main: true)],
    );
    if (r == 'see') onSeeShops();
    return false;
  }
  final r = await showChoiceDialog(
    context,
    icon: AppIcons.delete,
    title: S.deleteTitle(type.name),
    body: S.typeNoShops,
    actions: [const DialogAction('cancel', S.cancel), DialogAction('delete', S.deleteNamed(type.name), main: true)],
  );
  if (r != 'delete' || !context.mounted) return false;
  final ok = await runSave(context, () => repo.deleteStoreType(type.id));
  if (ok && context.mounted) AppSnackbar.show(context, S.wasDeleted(type.name));
  return ok;
}

/// A category and its items, then their photos.
Future<bool> deleteCategory(BuildContext context, WidgetRef ref, Category c, List<MenuItem> items) async {
  final r = await showChoiceDialog(
    context,
    icon: AppIcons.delete,
    title: S.deleteTitle(c.name),
    body: S.categoryDeleteBody(items.length),
    actions: [const DialogAction('cancel', S.cancel), DialogAction('delete', S.deleteNamed(c.name), main: true)],
  );
  if (r != 'delete' || !context.mounted) return false;
  final repo = ref.read(adminRepoProvider);
  final ok = await runSave(context, () async {
    await repo.deleteCategory(c.id);
    for (final i in items) {
      await repo.deleteImageByUrl(i.imageUrl);
    }
  });
  if (ok && context.mounted) AppSnackbar.show(context, S.wasDeleted(c.name));
  return ok;
}

/// One item, then its photo. Past orders keep its name and price.
Future<bool> deleteItem(BuildContext context, WidgetRef ref, MenuItem item) async {
  final r = await showChoiceDialog(
    context,
    icon: AppIcons.delete,
    title: S.deleteTitle(item.name),
    body: S.itemDeleteBody,
    actions: [const DialogAction('cancel', S.cancel), DialogAction('delete', S.deleteNamed(item.name), main: true)],
  );
  if (r != 'delete' || !context.mounted) return false;
  final repo = ref.read(adminRepoProvider);
  final ok = await runSave(context, () async {
    await repo.deleteItem(item.id);
    await repo.deleteImageByUrl(item.imageUrl);
  });
  if (ok && context.mounted) AppSnackbar.show(context, S.wasDeleted(item.name));
  return ok;
}

/// Delivered or cancelled orders, for good. A delivered one also leaves
/// the sales and profit reports, so its total is named.
Future<bool> deleteOrders(BuildContext context, WidgetRef ref, List<Order> orders) async {
  final done = orders.where((o) => o.status.isFinished).toList();
  if (done.isEmpty) return false;
  final deliveredTotal = done.where((o) => o.status == OrderStatus.delivered).fold<num>(0, (sum, o) => sum + o.total);
  final one = done.length == 1;
  final r = await showChoiceDialog(
    context,
    icon: AppIcons.delete,
    title: one ? S.deleteOrderTitle(done.first.orderNumber) : S.deleteOrdersTitle(done.length),
    body: deliveredTotal > 0 ? S.deleteDeliveredBody(formatPrice(deliveredTotal), several: !one) : S.cantUndo,
    actions: [
      const DialogAction('cancel', S.cancel),
      DialogAction(
        'delete',
        one ? S.deleteNamed(done.first.orderNumber) : S.deleteNamed(S.ordersCount(done.length)),
        main: true,
      ),
    ],
  );
  if (r != 'delete' || !context.mounted) return false;
  var n = 0;
  final ok = await runSave(
    context,
    () async => n = await ref.read(adminRepoProvider).deleteOrders([for (final o in done) o.id]),
  );
  if (ok && context.mounted) AppSnackbar.show(context, S.ordersDeleted(n));
  return ok;
}

/// A customer is a phone number: their name, addresses, orders and reviews
/// go together. Not while an order of theirs is in progress.
Future<bool> deleteCustomer(
  BuildContext context,
  WidgetRef ref,
  String name,
  String phone, {
  required VoidCallback onSeeOrders,
}) async {
  final repo = ref.read(adminRepoProvider);
  CustomerSituation s;
  try {
    s = await repo.customerSituation(phone);
  } catch (_) {
    if (context.mounted) AppSnackbar.show(context, S.somethingWrong);
    return false;
  }
  if (!context.mounted) return false;
  Future<bool> blocked(int n) async {
    final r = await showChoiceDialog(
      context,
      icon: AppIcons.blocked,
      title: S.cantDeleteNow(name),
      body: S.customerActive(name, n),
      actions: const [DialogAction('close', S.close), DialogAction('see', S.seeOrders, main: true)],
    );
    if (r == 'see') onSeeOrders();
    return false;
  }

  if (s.activeNumbers.isNotEmpty) return blocked(s.activeNumbers.length);
  final r = await showChoiceDialog(
    context,
    icon: AppIcons.delete,
    title: S.deleteCustomerTitle(name),
    body: S.deleteCustomerBody(s.orders, formatPrice(s.total)),
    actions: [const DialogAction('cancel', S.cancel), DialogAction('delete', S.deleteNamed(name), main: true)],
  );
  if (r != 'delete' || !context.mounted) return false;
  try {
    await repo.deleteCustomer(phone);
  } on DeleteBlocked {
    if (!context.mounted) return false;
    final again = await repo.customerSituation(phone).catchError((_) => s);
    if (context.mounted) return blocked(again.activeNumbers.length.clamp(1, 99));
    return false;
  } catch (_) {
    if (context.mounted) AppSnackbar.show(context, S.somethingWrong);
    return false;
  }
  if (context.mounted) AppSnackbar.show(context, S.wasDeleted(name));
  return true;
}
