// Items: one list of every item from every shop, to find and change any
// item quickly. It never opens the Shops section; each shop's own Items tab
// stays for building its menu. See FATTAFAT_V1.3.md section 8.

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/admin_path.dart';
import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/search_field.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';
import 'csv_import.dart' deferred as csv;
import 'delete_dialogs.dart';
import 'menu_chip.dart';
import 'menu_page.dart' show CategoryForm, ItemForm;

/// Draft: items saved but not shown to customers, such as new items from a file (v2.0).
enum Availability { all, on, off, draft }

/// The filters, kept in the address so refresh and Back keep them.
class ItemsQuery {
  const ItemsQuery({this.shopId, this.categoryId, this.availability = Availability.all, this.search = ''});

  factory ItemsQuery.fromUri(Map<String, String> p) => ItemsQuery(
    shopId: p['shop'],
    categoryId: p['shop'] == null ? null : p['cat'],
    availability: Availability.values.firstWhere((a) => a.name == p['avail'], orElse: () => Availability.all),
    search: p['q'] ?? '',
  );

  final String? shopId;
  final String? categoryId;
  final Availability availability;
  final String search;

  bool get anyFilter =>
      shopId != null || categoryId != null || availability != Availability.all || search.trim().isNotEmpty;

  ItemsQuery copy({
    String? Function()? shopId,
    String? Function()? categoryId,
    Availability? availability,
    String? search,
  }) => ItemsQuery(
    shopId: shopId == null ? this.shopId : shopId(),
    categoryId: categoryId == null ? this.categoryId : categoryId(),
    availability: availability ?? this.availability,
    search: search ?? this.search,
  );

  String get path => Uri(
    path: '$adminRoot/items',
    queryParameters: {
      'shop': ?shopId,
      'cat': ?categoryId,
      if (availability != Availability.all) 'avail': availability.name,
      if (search.trim().isNotEmpty) 'q': search.trim(),
    }.let((m) => m.isEmpty ? null : m),
  ).toString();
}

extension<K, V> on Map<K, V> {
  R let<R>(R Function(Map<K, V>) f) => f(this);
}

/// One row of the list, with the shop and category it belongs to.
class ItemRow {
  const ItemRow(this.item, this.shop, this.category);
  final MenuItem item;
  final Restaurant shop;
  final Category category;
}

class ItemsPage extends ConsumerStatefulWidget {
  const ItemsPage({super.key, this.query = const ItemsQuery()});
  final ItemsQuery query;

  @override
  ConsumerState<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends ConsumerState<ItemsPage> {
  static const _page = 50;
  late final _search = TextEditingController(text: widget.query.search);
  Timer? _debounce;
  int _shown = _page;

  /// The items ticked for Publish; null while not selecting.
  Set<String>? _picked;
  bool _publishing = false;

  Future<void> _publish(List<ItemRow> rows) async {
    final ids = [
      for (final r in rows)
        if (_picked!.contains(r.item.id) && r.item.isDraft) r.item.id,
    ];
    setState(() => _publishing = true);
    var n = 0;
    final ok = await runSave(context, () async => n = await ref.read(adminRepoProvider).publishItems(ids));
    if (!mounted) return;
    setState(() {
      _publishing = false;
      if (ok) _picked = null;
    });
    if (ok) {
      ref.invalidate(adminAllItemsProvider);
      AppSnackbar.show(context, S.itemsPublished(n));
    }
  }

  ItemsQuery get _q => widget.query;

  @override
  void didUpdateWidget(ItemsPage old) {
    super.didUpdateWidget(old);
    if (old.query.path != widget.query.path) _shown = _page;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _go(ItemsQuery q) => context.go(q.path);

  void _onSearch(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _go(_q.copy(search: v));
    });
  }

  /// Sorted by shop (in the type order), then category, then menu order.
  List<ItemRow> _rows(AdminMenu all, List<Restaurant> shops, List<StoreType> types) {
    final typeOrder = {for (var i = 0; i < types.length; i++) types[i].id: i};
    final sortedShops = [...shops]
      ..sort((a, b) {
        final t = (typeOrder[a.storeTypeId] ?? 999).compareTo(typeOrder[b.storeTypeId] ?? 999);
        return t != 0 ? t : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    final shopRank = {for (var i = 0; i < sortedShops.length; i++) sortedShops[i].id: i};
    final shopById = {for (final s in shops) s.id: s};
    final catById = {for (final c in all.categories) c.id: c};
    final rows = <ItemRow>[];
    for (final i in all.items) {
      final c = catById[i.categoryId];
      final s = c == null ? null : shopById[c.restaurantId];
      if (c == null || s == null) continue;
      rows.add(ItemRow(i, s, c));
    }
    rows.sort((a, b) {
      final s = shopRank[a.shop.id]!.compareTo(shopRank[b.shop.id]!);
      if (s != 0) return s;
      final c = a.category.sortOrder.compareTo(b.category.sortOrder);
      if (c != 0) return c;
      return a.item.sortOrder.compareTo(b.item.sortOrder);
    });
    final q = _q;
    final text = q.search.trim().toLowerCase();
    return rows.where((r) {
      if (q.shopId != null && r.shop.id != q.shopId) return false;
      if (q.categoryId != null && r.category.id != q.categoryId) return false;
      if (q.availability == Availability.on && !r.item.isAvailable) return false;
      if (q.availability == Availability.off && r.item.isAvailable) return false;
      if (q.availability == Availability.draft && !r.item.isDraft) return false;
      if (text.isNotEmpty && !r.item.name.toLowerCase().contains(text)) return false;
      return true;
    }).toList();
  }

  Future<void> _edit(ItemRow r, AdminMenu all) async {
    final cats = all.categories.where((c) => c.restaurantId == r.shop.id).toList();
    await showItemSheet(
      context,
      title: S.editItem,
      child: ItemForm(item: r.item, categoryId: r.category.id, categories: cats, nextSort: 0),
    );
    ref.invalidate(adminAllItemsProvider);
  }

  /// Items from a file: the shop is chosen first, unless the list already shows one shop.
  Future<void> _fromFile(AdminMenu all, List<Restaurant> shops) async {
    var shop = shops.where((s) => s.id == _q.shopId).firstOrNull;
    shop ??= await showDialog<Restaurant>(
      context: context,
      builder: (_) => _ChooseShop(shops: shops),
    );
    if (shop == null || !mounted) return;
    await csv.loadLibrary();
    if (!mounted) return;
    final cats = all.categories.where((c) => c.restaurantId == shop!.id).toList();
    await csv.showImportItems(context, shopId: shop.id, shopName: shop.name, categories: cats);
    ref.invalidate(adminAllItemsProvider);
  }

  Future<void> _add(AdminMenu all, List<Restaurant> shops) async {
    final start = await showDialog<(Restaurant, Category)>(
      context: context,
      builder: (_) => _AddItemStart(shops: shops, shopId: _q.shopId, categoryId: _q.categoryId),
    );
    if (start == null || !mounted) return;
    final fresh = await ref.read(adminRepoProvider).categories(start.$1.id);
    if (!mounted) return;
    final count = all.items.where((i) => i.categoryId == start.$2.id).length;
    await showItemSheet(
      context,
      title: S.addItemTitle,
      child: ItemForm(categoryId: start.$2.id, categories: fresh, nextSort: count),
    );
    ref.invalidate(adminAllItemsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(adminAllItemsProvider);
    final shops = ref.watch(adminRestaurantsProvider);
    final types = ref.watch(adminStoreTypesProvider).value ?? const <StoreType>[];
    final q = _q;

    if (!all.hasValue || !shops.hasValue) {
      final failed = all.hasError || shops.hasError;
      return AdminPage(
        title: S.itemsTitle,
        children: [
          if (failed)
            ErrorState(
              onRetry: () {
                ref.invalidate(adminAllItemsProvider);
                ref.invalidate(adminRestaurantsProvider);
              },
            )
          else
            const AdminListSkeleton(),
        ],
      );
    }
    final menu = all.requireValue;
    final shopList = shops.requireValue;
    final rows = _rows(menu, shopList, types);
    final shown = rows.take(_shown).toList();
    final drafts = [
      for (final r in rows)
        if (r.item.isDraft) r,
    ];
    final picked = _picked;
    final pickedDrafts = picked == null ? 0 : drafts.where((r) => picked.contains(r.item.id)).length;
    final shop = shopList.where((s) => s.id == q.shopId).firstOrNull;
    final shopCats = shop == null ? const <Category>[] : menu.categories.where((c) => c.restaurantId == shop.id);

    // Shop choices: All shops, then each shop under its type.
    final byType = <String?, List<Restaurant>>{};
    for (final s in shopList) {
      (byType[s.storeTypeId] ??= []).add(s);
    }
    final shopChoices = <MenuChoice<String?>>[
      const MenuChoice(null, S.allShops, icon: AppIcons.store),
      for (final t in [...types.map((t) => t.id), null])
        if (byType[t] case final list?) ...[
          MenuChoice.header(t, types.where((x) => x.id == t).firstOrNull?.name ?? S.noTypeShops),
          for (final s in list..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())))
            MenuChoice(s.id, s.name, icon: AppIcons.shopType(types.where((x) => x.id == t).firstOrNull?.icon)),
        ],
    ];

    final filters = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SearchField(controller: _search, hint: S.searchItemsHint, onChanged: _onSearch),
        const SizedBox(height: Space.m),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MenuChip<String?>(
              icon: AppIcons.store,
              value: q.shopId,
              isDefault: q.shopId == null,
              searchHint: S.searchShops,
              choices: shopChoices,
              onSelected: (id) => _go(q.copy(shopId: () => id, categoryId: () => null)),
            ),
            if (shop != null)
              MenuChip<String?>(
                icon: AppIcons.menuBook,
                value: q.categoryId,
                isDefault: q.categoryId == null,
                label: q.categoryId == null ? S.categoryField : null,
                choices: [
                  const MenuChoice(null, S.allCategories, icon: AppIcons.menuBook),
                  for (final c in shopCats) MenuChoice(c.id, c.name, icon: AppIcons.menuBook),
                ],
                onSelected: (id) => _go(q.copy(categoryId: () => id)),
              ),
            MenuChip<Availability>(
              icon: AppIcons.filter,
              value: q.availability,
              isDefault: q.availability == Availability.all,
              label: q.availability == Availability.all ? S.availabilityFilter : null,
              choices: const [
                MenuChoice(Availability.all, S.allAvailability, icon: AppIcons.filter),
                MenuChoice(Availability.on, S.available, icon: AppIcons.delivered),
                MenuChoice(Availability.off, S.unavailable, icon: AppIcons.cancelled),
                MenuChoice(Availability.draft, S.draftFilter, icon: AppIcons.visibilityOff),
              ],
              onSelected: (a) => _go(q.copy(availability: a)),
            ),
            if (q.anyFilter)
              ClearFiltersButton(
                onPressed: () {
                  _search.clear();
                  _go(const ItemsQuery());
                },
              ),
          ],
        ),
        const SizedBox(height: Space.l),
        Row(
          children: [
            Expanded(child: Text(S.itemsCount(rows.length), style: AppText.tabular(AppText.bodySmall))),
            // Select is for publishing drafts, so it shows only when the list has some.
            if (drafts.isNotEmpty || picked != null)
              AppButton.text(
                label: picked == null ? S.select : S.cancel,
                size: AppButtonSize.small,
                onPressed: () => setState(() => _picked = picked == null ? <String>{} : null),
              ),
          ],
        ),
        if (picked != null) ...[
          const SizedBox(height: Space.s),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppButton(
                label: S.publishCount(pickedDrafts),
                icon: AppIcons.visibility,
                loading: _publishing,
                onPressed: pickedDrafts == 0 ? null : () => _publish(rows),
              ),
              AppButton.outlined(
                label: S.selectAllDrafts(drafts.length),
                onPressed: () => setState(() => _picked = {for (final r in drafts) r.item.id}),
              ),
            ],
          ),
        ],
        const SizedBox(height: Space.s),
      ],
    );

    final empty = menu.items.isEmpty
        ? EmptyState(
            icon: AppIcons.menuBook,
            message: S.noItemsYet,
            actionLabel: shopList.isEmpty ? null : S.addItemTitle,
            onAction: () => _add(menu, shopList),
          )
        : rows.isEmpty
        ? EmptyState(
            icon: AppIcons.search,
            message: S.noItemsMatch,
            actionLabel: S.clearFilters,
            onAction: () {
              _search.clear();
              _go(const ItemsQuery());
            },
          )
        : null;

    return AdminPage(
      title: S.itemsTitle,
      onRefresh: () async {
        ref.invalidate(adminAllItemsProvider);
        await ref.read(adminAllItemsProvider.future);
      },
      actions: [
        if (shopList.isNotEmpty) ...[
          AppButton.outlined(label: S.addFromFile, icon: AppIcons.upload, onPressed: () => _fromFile(menu, shopList)),
          AppButton(label: S.addItemTitle, icon: AppIcons.add, onPressed: () => _add(menu, shopList)),
        ],
      ],
      slivers: [
        SliverToBoxAdapter(child: filters),
        if (empty != null)
          SliverToBoxAdapter(child: empty)
        else
          SliverList.separated(
            itemCount: shown.length,
            separatorBuilder: (_, _) => const SizedBox(height: Space.s),
            itemBuilder: (context, i) {
              // Load 50 more as the end comes into view.
              if (i == shown.length - 1 && _shown < rows.length) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() => _shown += _page);
                });
              }
              final r = shown[i];
              return _ItemTile(
                row: r,
                onEdit: () => _edit(r, menu),
                picked: picked == null || !r.item.isDraft ? null : picked.contains(r.item.id),
                onPick: (v) => setState(() => v ? picked!.add(r.item.id) : picked!.remove(r.item.id)),
              );
            },
          ),
      ],
    );
  }
}

/// Edit opens beside the list on computers, as a full page on phones, so
/// saving returns to the same place in the list.
Future<void> showItemSheet(BuildContext context, {required String title, required Widget child}) {
  final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;
  Widget body(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.s, Space.s),
        child: Row(
          children: [
            Expanded(
              child: Semantics(header: true, child: Text(title, style: AppText.title)),
            ),
            // Through the form's unsaved-changes question.
            AppIconButton(icon: AppIcons.close, label: S.close, onPressed: () => Navigator.of(context).maybePop()),
          ],
        ),
      ),
      // The form scrolls its own fields and keeps its buttons at the bottom.
      Expanded(child: child),
    ],
  );
  if (phone) {
    return showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(child: SafeArea(child: body(context))),
    );
  }
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: S.close,
    barrierColor: AppColors.scrim,
    transitionDuration: Motion.of(context, Motion.slow),
    pageBuilder: (context, _, _) => Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: AppColors.surface,
        elevation: Shadows.elevation,
        child: SizedBox(
          width: Sizes.sideSheetWidth,
          height: double.infinity,
          child: SafeArea(child: body(context)),
        ),
      ),
    ),
    transitionBuilder: (context, a, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: Motion.curve)),
      child: child,
    ),
  );
}

/// Photo, name, shop, category, price with its size or pack, the Available
/// switch, Edit, and Delete in a menu. A card with the same on phones.
class _ItemTile extends ConsumerWidget {
  const _ItemTile({required this.row, required this.onEdit, this.picked, this.onPick});
  final ItemRow row;
  final VoidCallback onEdit;

  /// While selecting drafts: whether this one is ticked; null shows no tick box.
  final bool? picked;
  final ValueChanged<bool>? onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = row.item;
    final repo = ref.read(adminRepoProvider);
    final hidden = !row.shop.isActive;
    final available = Tooltip(
      message: S.available,
      child: Switch(
        value: i.isAvailable,
        onChanged: (v) async {
          await runSave(context, () => repo.saveItem(i.id, {'is_available': v}));
          ref.invalidate(adminAllItemsProvider);
        },
      ),
    );
    final menu = PopupMenuButton<String>(
      tooltip: S.moreActions,
      icon: const Icon(AppIcons.moreVert),
      onSelected: (v) async {
        if (v != 'delete') return;
        final ok = await deleteItem(context, ref, i);
        if (ok) ref.invalidate(adminAllItemsProvider);
      },
      itemBuilder: (_) => [PopupMenuItem(value: 'delete', child: OneLine(S.deleteNamed(i.name)))],
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: Space.s,
          runSpacing: Space.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(i.name, style: AppText.itemTitle),
            if (hidden) const AppBadge(label: S.hiddenShop, icon: AppIcons.visibilityOff),
            if (!i.isAvailable) const AppBadge(label: S.unavailable),
            if (i.isDraft) const AppBadge(label: S.draftBadge, icon: AppIcons.visibilityOff, accent: true),
          ],
        ),
        Text(
          '${row.shop.name} · ${row.category.name}',
          style: AppText.bodySmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        _PriceCell(item: i),
      ],
    );
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
      child: AdminListRow(
        leading: picked == null
            ? AdminThumb(url: i.imageUrl, label: i.name, size: Sizes.touch)
            : Checkbox(value: picked, semanticLabel: S.selectNamed(i.name), onChanged: (v) => onPick?.call(v ?? false)),
        content: details,
        controls: [
          available,
          AppButton.text(label: S.edit, icon: AppIcons.edit, size: AppButtonSize.small, onPressed: onEdit),
          menu,
        ],
      ),
    );
  }
}

/// Tapping the price edits it in place; Enter or the check saves it.
class _PriceCell extends ConsumerStatefulWidget {
  const _PriceCell({required this.item});
  final MenuItem item;

  @override
  ConsumerState<_PriceCell> createState() => _PriceCellState();
}

class _PriceCellState extends ConsumerState<_PriceCell> {
  bool _editing = false;
  bool _busy = false;
  late final _c = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = num.tryParse(_c.text.trim());
    if (v == null || v < 0) return setState(() => _err = S.enterNumber);
    setState(() => _busy = true);
    final ok = await runSave(context, () => ref.read(adminRepoProvider).saveItem(widget.item.id, {'price': v}));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _editing = false;
    });
    if (ok) ref.invalidate(adminAllItemsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.item;
    final unit = (i.unitLabel ?? '').trim();
    if (!_editing) {
      return Semantics(
        button: true,
        label: S.changePriceOf(i.name),
        child: InkWell(
          borderRadius: Radii.inputAll,
          onTap: () => setState(() {
            _editing = true;
            _err = null;
            _c.text = i.price == i.price.roundToDouble() ? '${i.price.round()}' : '${i.price}';
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs),
            child: Text(
              unit.isEmpty ? formatPrice(i.price) : '${formatPrice(i.price)} · $unit',
              style: AppText.tabular(AppText.body.copyWith(color: AppColors.primary)),
            ),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: Space.xs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: Sizes.priceField,
            child: TextField(
              controller: _c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(prefixText: 'Rs ', isDense: true, errorText: _err),
            ),
          ),
          AppIconButton(icon: AppIcons.check, label: S.save, onPressed: _busy ? null : _save),
          AppIconButton(icon: AppIcons.close, label: S.cancel, onPressed: () => setState(() => _editing = false)),
        ],
      ),
    );
  }
}

/// Add item asks for the shop and category first, already chosen when the
/// filters have one. A new category can be added from here.
class _AddItemStart extends ConsumerStatefulWidget {
  const _AddItemStart({required this.shops, this.shopId, this.categoryId});
  final List<Restaurant> shops;
  final String? shopId;
  final String? categoryId;

  @override
  ConsumerState<_AddItemStart> createState() => _AddItemStartState();
}

class _AddItemStartState extends ConsumerState<_AddItemStart> {
  late String? _shop = widget.shopId ?? (widget.shops.length == 1 ? widget.shops.first.id : null);
  late String? _cat = widget.categoryId;
  String? _err;

  Future<void> _newCategory(List<Category> cats) async {
    final shop = _shop;
    if (shop == null) return;
    final shopName = widget.shops.where((s) => s.id == shop).firstOrNull?.name;
    final saved = await AppDialog.form<bool>(
      context,
      title: S.addCategory,
      builder: (_) => CategoryForm(restaurantId: shop, shopName: shopName, siblings: cats, nextSort: cats.length),
    );
    if (saved != true || !mounted) return;
    ref.invalidate(adminAllItemsProvider);
    final fresh = await ref.read(adminRepoProvider).categories(shop);
    if (mounted && fresh.isNotEmpty) setState(() => _cat = fresh.last.id);
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(adminAllItemsProvider).value;
    final cats = _shop == null || all == null
        ? const <Category>[]
        : all.categories.where((c) => c.restaurantId == _shop).toList();
    if (_cat != null && !cats.any((c) => c.id == _cat)) _cat = null;
    if (_cat == null && cats.length == 1) _cat = cats.first.id;
    final shops = [...widget.shops]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return AlertDialog(
      title: const Text(S.addItemTitle),
      content: SizedBox(
        width: Sizes.addItemDialog,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownMenu<String>(
              initialSelection: _shop,
              label: const Text(S.shopField),
              expandedInsets: EdgeInsets.zero,
              enableFilter: shops.length > 10,
              requestFocusOnTap: shops.length > 10,
              dropdownMenuEntries: [for (final s in shops) DropdownMenuEntry(value: s.id, label: s.name)],
              onSelected: (v) => setState(() {
                _shop = v;
                _cat = null;
                _err = null;
              }),
            ),
            const SizedBox(height: Space.fieldToField),
            if (_shop != null) ...[
              if (cats.isEmpty)
                const Text(S.noCategoriesYet, style: AppText.bodySmall)
              else
                DropdownMenu<String>(
                  key: ValueKey(_shop),
                  initialSelection: _cat,
                  label: const Text(S.categoryField),
                  expandedInsets: EdgeInsets.zero,
                  dropdownMenuEntries: [for (final c in cats) DropdownMenuEntry(value: c.id, label: c.name)],
                  onSelected: (v) => setState(() {
                    _cat = v;
                    _err = null;
                  }),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: AppButton.text(label: S.addCategory, icon: AppIcons.add, onPressed: () => _newCategory(cats)),
              ),
            ],
            if (_err != null) Text(_err!, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(S.cancel)),
        FilledButton(
          onPressed: () {
            final shop = widget.shops.where((s) => s.id == _shop).firstOrNull;
            final cat = cats.where((c) => c.id == _cat).firstOrNull;
            if (shop == null || cat == null) {
              return setState(() => _err = shop == null ? S.chooseShop : S.chooseCategory);
            }
            Navigator.of(context).pop((shop, cat));
          },
          child: const Text(S.continueLabel),
        ),
      ],
    );
  }
}

/// Which shop the file's items go to.
class _ChooseShop extends StatefulWidget {
  const _ChooseShop({required this.shops});
  final List<Restaurant> shops;

  @override
  State<_ChooseShop> createState() => _ChooseShopState();
}

class _ChooseShopState extends State<_ChooseShop> {
  late String? _shop = widget.shops.length == 1 ? widget.shops.first.id : null;
  String? _err;

  @override
  Widget build(BuildContext context) {
    final shops = [...widget.shops]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return AlertDialog(
      title: const Text(S.addFromFileTitle),
      content: SizedBox(
        width: Sizes.addItemDialog,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownMenu<String>(
              initialSelection: _shop,
              label: const Text(S.shopField),
              expandedInsets: EdgeInsets.zero,
              enableFilter: shops.length > 10,
              requestFocusOnTap: shops.length > 10,
              dropdownMenuEntries: [for (final s in shops) DropdownMenuEntry(value: s.id, label: s.name)],
              onSelected: (v) => setState(() {
                _shop = v;
                _err = null;
              }),
            ),
            if (_err != null) ...[
              const SizedBox(height: Space.s),
              Text(_err!, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text(S.cancel)),
        FilledButton(
          onPressed: () {
            final shop = widget.shops.where((s) => s.id == _shop).firstOrNull;
            if (shop == null) return setState(() => _err = S.chooseShop);
            Navigator.of(context).pop(shop);
          },
          child: const Text(S.continueLabel),
        ),
      ],
    );
  }
}
