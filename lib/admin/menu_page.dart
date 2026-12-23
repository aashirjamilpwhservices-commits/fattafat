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
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';

/// Items in the side menu: a shortcut that lists every shop by type and
/// opens the chosen shop's Items tab. Old /admin/menu?r= links land here and
/// go straight to that shop.
class MenuAdminPage extends ConsumerWidget {
  const MenuAdminPage({super.key, this.restaurantId});
  final String? restaurantId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restaurants = ref.watch(adminRestaurantsProvider);
    final types = ref.watch(adminStoreTypesProvider).value ?? const <StoreType>[];
    return AdminPage(
      title: S.menuTitle,
      children: [
        AsyncView(
          value: restaurants,
          onRetry: () => ref.invalidate(adminRestaurantsProvider),
          loading: const AdminListSkeleton(rows: 3),
          data: (list) {
            if (list.isEmpty) {
              return EmptyState(
                icon: AppIcons.store,
                message: S.noShops,
                actionLabel: S.addShop,
                onAction: () => context.go('/admin/shops'),
              );
            }
            final wanted = list.where((r) => r.id == restaurantId).firstOrNull;
            if (wanted != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) context.go(shopPath(wanted, tab: 'items'));
              });
              return const AdminListSkeleton(rows: 3);
            }
            final byType = <String?, List<Restaurant>>{};
            for (final r in list) {
              (byType[r.storeTypeId] ??= []).add(r);
            }
            final order = [
              for (final t in types)
                if (byType.containsKey(t.id)) t.id,
              if (byType.containsKey(null)) null,
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(S.chooseShopForItems, style: AppText.body),
                for (final id in order) ...[
                  SectionHeader(title: types.where((t) => t.id == id).firstOrNull?.name ?? S.noTypeShops),
                  Spaced(
                    gap: Space.s,
                    children: [
                      for (final r in byType[id]!)
                        AppCard(
                          onTap: () => context.go(shopPath(r, tab: 'items')),
                          semanticLabel: r.name,
                          padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
                          child: AdminListRow(
                            leading: AdminThumb(url: r.imageUrl, label: r.name, size: Sizes.touch),
                            content: Text(r.name, style: AppText.itemTitle),
                            controls: const [
                              ExcludeSemantics(child: Icon(AppIcons.chevronRight, color: AppColors.textMuted)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// The admin address of one shop.
String shopPath(Restaurant r, {String? tab}) =>
    '/admin/shops/${r.storeTypeId ?? 'none'}/${r.id}${tab == null ? '' : '?tab=$tab'}';

/// A shop's sections and items: the Items tab of one shop.
class ShopItemsEditor extends ConsumerStatefulWidget {
  const ShopItemsEditor({super.key, required this.restaurantId, this.startAdding = false});
  final String restaurantId;

  /// "Add the first item": opens Add section (if there is none) and then Add item.
  final bool startAdding;

  @override
  ConsumerState<ShopItemsEditor> createState() => _ShopItemsEditorState();
}

class _ShopItemsEditorState extends ConsumerState<ShopItemsEditor> {
  late bool _pendingAdd = widget.startAdding;
  String get restaurantId => widget.restaurantId;

  Future<void> _startAdding(AdminMenu menu) async {
    var cats = menu.categories;
    if (cats.isEmpty) {
      await _editCategory(context, ref, null, 0);
      cats = (await ref.read(adminMenuProvider(restaurantId).future)).categories;
      if (cats.isEmpty || !mounted) return;
    }
    final saved = await AppDialog.show<bool>(
      context,
      title: S.addItemTitle,
      builder: (_) =>
          _ItemForm(categoryId: cats.first.id, categories: cats, nextSort: menu.itemsIn(cats.first.id).length),
    );
    if (saved == true) ref.invalidate(adminMenuProvider(restaurantId));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminMenuProvider(restaurantId));
    if (_pendingAdd && async.hasValue) {
      _pendingAdd = false;
      final menu = async.requireValue;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startAdding(menu);
      });
    }
    void reload() => ref.invalidate(adminMenuProvider(restaurantId));
    final repo = ref.read(adminRepoProvider);

    return AsyncView(
      value: async,
      onRetry: reload,
      loading: const AdminListSkeleton(),
      data: (menu) {
        final cats = menu.categories;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: AppButton.tonal(
                label: S.addCategory,
                icon: AppIcons.add,
                onPressed: () => _editCategory(context, ref, null, cats.length),
              ),
            ),
            const SizedBox(height: Space.l),
            if (cats.isEmpty)
              const EmptyState(icon: AppIcons.menuBook, message: S.noCategories)
            else
              for (var ci = 0; ci < cats.length; ci++) ...[
                if (ci > 0) const SizedBox(height: Space.xl),
                _CategoryBlock(
                  category: cats[ci],
                  items: menu.itemsIn(cats[ci].id),
                  allCategories: cats,
                  onUp: ci == 0
                      ? null
                      : () async {
                          final ids = cats.map((c) => c.id).toList();
                          ids.insert(ci - 1, ids.removeAt(ci));
                          await runSave(context, () => repo.reorder('categories', ids));
                          reload();
                        },
                  onDown: ci == cats.length - 1
                      ? null
                      : () async {
                          final ids = cats.map((c) => c.id).toList();
                          ids.insert(ci + 1, ids.removeAt(ci));
                          await runSave(context, () => repo.reorder('categories', ids));
                          reload();
                        },
                  onEdit: () => _editCategory(context, ref, cats[ci], cats.length),
                  onChanged: reload,
                ),
              ],
          ],
        );
      },
    );
  }

  Future<void> _editCategory(BuildContext context, WidgetRef ref, Category? c, int count) async {
    final saved = await AppDialog.show<bool>(
      context,
      title: c == null ? S.addCategory : S.editCategory,
      builder: (_) => _CategoryForm(restaurantId: restaurantId, category: c, nextSort: count),
    );
    if (saved == true) ref.invalidate(adminMenuProvider(restaurantId));
  }
}

class _CategoryBlock extends ConsumerWidget {
  const _CategoryBlock({
    required this.category,
    required this.items,
    required this.allCategories,
    required this.onUp,
    required this.onDown,
    required this.onEdit,
    required this.onChanged,
  });

  final Category category;
  final List<MenuItem> items;
  final List<Category> allCategories;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback onEdit;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(adminRepoProvider);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(header: true, container: true, child: Text(category.name, style: AppText.title)),
                      Text(S.itemsCount(items.length), style: AppText.caption),
                    ],
                  ),
                ),
                ReorderButtons(onUp: onUp, onDown: onDown),
                AppIconButton(icon: AppIcons.edit, label: S.editCategory, onPressed: onEdit),
              ],
            ),
          ),
          const Divider(),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(Space.l),
              child: Text(S.noItemsInCategory, style: AppText.bodySmall),
            ),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(),
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => _editItem(context, ref, items[i]),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
                  child: AdminListRow(
                    leading: AdminThumb(url: items[i].imageUrl, label: items[i].name, size: Sizes.touch),
                    content: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(items[i].name, style: AppText.itemTitle),
                        Wrap(
                          spacing: Space.s,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(formatPrice(items[i].price), style: AppText.tabular(AppText.bodySmall)),
                            if (!items[i].isAvailable) const AppBadge(label: S.unavailable),
                            if ((items[i].imageUrl ?? '').isEmpty) const AddPhotoBadge(),
                            if (isNumberOnlyUnit(items[i].unitLabel))
                              const AppBadge(label: S.unitNeedsFix, icon: AppIcons.warning, accent: true),
                          ],
                        ),
                      ],
                    ),
                    controls: [
                      ReorderButtons(
                        onUp: i == 0
                            ? null
                            : () async {
                                final ids = items.map((m) => m.id).toList();
                                ids.insert(i - 1, ids.removeAt(i));
                                await runSave(context, () => repo.reorder('menu_items', ids));
                                onChanged();
                              },
                        onDown: i == items.length - 1
                            ? null
                            : () async {
                                final ids = items.map((m) => m.id).toList();
                                ids.insert(i + 1, ids.removeAt(i));
                                await runSave(context, () => repo.reorder('menu_items', ids));
                                onChanged();
                              },
                      ),
                      Tooltip(
                        message: S.available,
                        child: Switch(
                          value: items[i].isAvailable,
                          onChanged: (v) async {
                            await runSave(context, () => repo.saveItem(items[i].id, {'is_available': v}));
                            onChanged();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(Space.s),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppButton.text(
                label: S.addItemTitle,
                icon: AppIcons.add,
                onPressed: () => _editItem(context, ref, null),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editItem(BuildContext context, WidgetRef ref, MenuItem? item) async {
    final saved = await AppDialog.show<bool>(
      context,
      title: item == null ? S.addItemTitle : S.editItem,
      builder: (_) => _ItemForm(item: item, categoryId: category.id, categories: allCategories, nextSort: items.length),
    );
    if (saved == true) onChanged();
  }
}

class _CategoryForm extends ConsumerStatefulWidget {
  const _CategoryForm({required this.restaurantId, this.category, required this.nextSort});
  final String restaurantId;
  final Category? category;
  final int nextSort;

  @override
  ConsumerState<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends ConsumerState<_CategoryForm> {
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _err = _name.text.trim().isEmpty ? S.required : null);
    if (_err != null) return;
    setState(() => _busy = true);
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).saveCategory(widget.category?.id, {
        'name': _name.text.trim(),
        if (widget.category == null) ...{'restaurant_id': widget.restaurantId, 'sort_order': widget.nextSort},
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final c = widget.category!;
    final menu = await ref.read(adminMenuProvider(widget.restaurantId).future);
    if (!mounted) return;
    final yes = await AppDialog.confirm(
      context,
      title: S.deleteCategory,
      body: S.deleteCategoryBody(c.name, menu.itemsIn(c.id).length),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final repo = ref.read(adminRepoProvider);
    final ok = await runSave(context, () async {
      await repo.deleteCategory(c.id);
      for (final i in menu.itemsIn(c.id)) {
        await repo.deleteImageByUrl(i.imageUrl);
      }
    });
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Spaced(
    gap: Space.fieldToField,
    children: [
      AppTextField(
        label: S.categoryName,
        controller: _name,
        error: _err,
        maxLength: 60,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (_) => _save(),
      ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          if (widget.category != null)
            AppButton.text(label: S.deleteCategory, icon: AppIcons.delete, onPressed: _delete),
          Wrap(
            spacing: Space.s,
            children: [
              AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).pop(false)),
              AppButton(label: S.save, loading: _busy, onPressed: _save),
            ],
          ),
        ],
      ),
    ],
  );
}

class _ItemForm extends ConsumerStatefulWidget {
  const _ItemForm({this.item, required this.categoryId, required this.categories, required this.nextSort});
  final MenuItem? item;
  final String categoryId;
  final List<Category> categories;
  final int nextSort;

  @override
  ConsumerState<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends ConsumerState<_ItemForm> {
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _price = TextEditingController(text: widget.item == null ? '' : _plain(widget.item!.price));
  late final _desc = TextEditingController(text: widget.item?.description ?? '');
  late final _unit = TextEditingController(text: widget.item?.unitLabel ?? '');
  late bool _featured = widget.item?.isFeatured ?? false;
  final _nameFocus = FocusNode();
  late String _categoryId = widget.item?.categoryId ?? widget.categoryId;
  late bool _available = widget.item?.isAvailable ?? true;
  late String? _image = widget.item?.imageUrl;
  final _uploaded = <String>[];
  late int _nextSort = widget.nextSort;
  String? _nameErr, _priceErr, _unitErr;
  bool _busy = false;
  int _added = 0;

  static String _plain(num n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _desc.dispose();
    _unit.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _save({bool another = false}) async {
    final price = num.tryParse(_price.text);
    setState(() {
      _nameErr = _name.text.trim().isEmpty ? S.required : null;
      _priceErr = price == null || price < 0 ? S.enterNumber : null;
      _unitErr = isNumberOnlyUnit(_unit.text.trim()) ? S.unitNumberOnly : null;
    });
    if (_nameErr != null || _priceErr != null || _unitErr != null) return;
    setState(() => _busy = true);
    final repo = ref.read(adminRepoProvider);
    final item = widget.item;
    if (item != null) {
      final now = await repo.current('menu_items', item.id, MenuItem.fromJson).catchError((_) => null);
      if (!mounted) return;
      if (!await okToSaveOver(context, item.editFields, now?.editFields)) {
        setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
    }
    final old = widget.item?.imageUrl;
    final ok = await runSave(context, () async {
      await repo.saveItem(widget.item?.id, {
        'name': _name.text.trim(),
        'price': price,
        'description': _desc.text.trim().isEmpty ? null : _desc.text.trim(),
        'image_url': _image,
        'is_available': _available,
        'unit_label': _unit.text.trim().isEmpty ? null : _unit.text.trim(),
        'is_featured': _featured,
        'category_id': _categoryId,
        if (widget.item == null) 'sort_order': _nextSort,
      });
      if (old != null && old != _image) await repo.deleteImageByUrl(old);
      for (final u in _uploaded) {
        if (u != _image) await repo.deleteImageByUrl(u);
      }
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    if (another) {
      setState(() {
        _added++;
        _nextSort++;
        _name.clear();
        _price.clear();
        _desc.clear();
        _unit.clear();
        _featured = false;
        _image = null;
        _uploaded.clear();
        _available = true;
      });
      _nameFocus.requestFocus();
    } else {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _delete() async {
    final item = widget.item!;
    final yes = await AppDialog.confirm(
      context,
      title: S.deleteItem,
      body: S.deleteItemBody(item.name),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final repo = ref.read(adminRepoProvider);
    final ok = await runSave(context, () async {
      await repo.deleteItem(item.id);
      await repo.deleteImageByUrl(item.imageUrl);
    });
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.item == null;
    return Spaced(
      gap: Space.fieldToField,
      children: [
        AppTextField(
          label: S.itemName,
          controller: _name,
          focusNode: _nameFocus,
          error: _nameErr,
          maxLength: 80,
          autofocus: isNew,
          textCapitalization: TextCapitalization.sentences,
        ),
        AppTextField(
          label: S.price,
          controller: _price,
          error: _priceErr,
          prefixText: 'Rs ',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: decimalOnly,
        ),
        AppTextField(
          label: S.unitLabel,
          controller: _unit,
          optional: true,
          helper: S.unitLabelHelp,
          error: _unitErr ?? (isNumberOnlyUnit(widget.item?.unitLabel) ? S.unitNumberOnly : null),
          maxLength: 30,
        ),
        AppTextField(label: S.description, controller: _desc, optional: true, maxLines: 3, minLines: 2, maxLength: 200),
        if (widget.categories.length > 1)
          AppDropdown<String>(
            label: S.section,
            value: _categoryId,
            items: [for (final c in widget.categories) DropdownMenuItem(value: c.id, child: Text(c.name))],
            onChanged: (v) => setState(() => _categoryId = v ?? _categoryId),
          ),
        PhotoField(
          url: _image,
          label: _name.text,
          onChanged: (u) => setState(() {
            if (u != null) _uploaded.add(u);
            _image = u;
          }),
        ),
        SwitchRow(label: S.available, value: _available, onChanged: (v) => setState(() => _available = v)),
        SwitchRow(
          label: S.featured,
          helper: S.featuredHelp,
          value: _featured,
          onChanged: (v) => setState(() => _featured = v),
        ),
        if (_added > 0) Text(S.itemsSaved(_added), style: AppText.bodySmall),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            if (!isNew) AppButton.text(label: S.deleteItem, icon: AppIcons.delete, onPressed: _delete),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                AppButton.text(
                  label: _added > 0 ? S.done : S.cancel,
                  onPressed: () => Navigator.of(context).pop(_added > 0),
                ),
                if (isNew)
                  AppButton.outlined(label: S.saveAndAddAnother, onPressed: _busy ? null : () => _save(another: true)),
                AppButton(label: S.save, loading: _busy, onPressed: _save),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
