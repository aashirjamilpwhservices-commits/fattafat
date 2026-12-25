import '../core/admin_path.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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
import '../widgets/form_frame.dart';
import '../widgets/layout.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';
import 'csv_import.dart' deferred as csv;
import 'delete_dialogs.dart';

/// The admin address of one shop.
String shopPath(Restaurant r, {String? tab}) =>
    '$adminRoot/shops/${r.storeTypeId ?? 'none'}/${r.id}${tab == null ? '' : '?tab=$tab'}';

/// A shop's item categories and items: the Items tab of one shop.
class ShopItemsEditor extends ConsumerStatefulWidget {
  const ShopItemsEditor({super.key, required this.restaurantId, required this.shopName, this.justAdded = false});
  final String restaurantId;
  final String shopName;

  /// Added in this visit: "… was added. Now add what it sells."
  final bool justAdded;

  @override
  ConsumerState<ShopItemsEditor> createState() => _ShopItemsEditorState();
}

class _ShopItemsEditorState extends ConsumerState<ShopItemsEditor> {
  String get restaurantId => widget.restaurantId;

  void _reload() {
    ref.invalidate(adminMenuProvider(restaurantId));
    ref.invalidate(adminShopsWithItemsProvider);
    ref.invalidate(adminAllItemsProvider);
  }

  Future<void> _addItem(AdminMenu menu) async {
    final cats = menu.categories;
    if (cats.isEmpty) return;
    var saved = false;
    await AppDialog.form<void>(
      context,
      title: S.addItemTitle,
      builder: (_) => ItemForm(
        categoryId: cats.first.id,
        categories: cats,
        nextSort: menu.itemsIn(cats.first.id).length,
        onSaved: () => saved = true,
      ),
    );
    // However the dialog was closed, show what was saved.
    if (saved) _reload();
  }

  Future<void> _fromFile(AdminMenu menu) async {
    await csv.loadLibrary();
    if (!mounted) return;
    await csv.showImportItems(context, shopId: restaurantId, shopName: widget.shopName, categories: menu.categories);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminMenuProvider(restaurantId));
    final repo = ref.read(adminRepoProvider);

    return AsyncView(
      value: async,
      onRetry: _reload,
      loading: const AdminListSkeleton(),
      data: (menu) {
        final cats = menu.categories;
        final empty = menu.items.isEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (empty) ...[
              _FirstSteps(
                title: widget.justAdded ? S.shopAdded(widget.shopName) : S.noItemsHidden,
                warning: !widget.justAdded,
                hasCategory: cats.isNotEmpty,
                onAddCategory: () => _editCategory(context, ref, null, cats),
                onAddItem: () => _addItem(menu),
              ),
              const SizedBox(height: Space.xl),
            ],
            Wrap(
              spacing: Space.m,
              runSpacing: Space.s,
              children: [
                if (cats.isNotEmpty)
                  AppButton.tonal(
                    label: S.addCategory,
                    icon: AppIcons.add,
                    onPressed: () => _editCategory(context, ref, null, cats),
                  ),
                // Many items at once, as drafts (v2.0).
                AppButton.outlined(label: S.addFromFile, icon: AppIcons.upload, onPressed: () => _fromFile(menu)),
              ],
            ),
            const SizedBox(height: Space.l),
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
                        _reload();
                      },
                onDown: ci == cats.length - 1
                    ? null
                    : () async {
                        final ids = cats.map((c) => c.id).toList();
                        ids.insert(ci + 1, ids.removeAt(ci));
                        await runSave(context, () => repo.reorder('categories', ids));
                        _reload();
                      },
                onEdit: () => _editCategory(context, ref, cats[ci], cats),
                onChanged: _reload,
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _editCategory(BuildContext context, WidgetRef ref, Category? c, List<Category> all) async {
    var changed = false;
    await AppDialog.form<void>(
      context,
      title: c == null ? S.addCategory : S.editCategory,
      builder: (_) => CategoryForm(
        restaurantId: restaurantId,
        shopName: widget.shopName,
        category: c,
        siblings: all,
        nextSort: all.length,
        onSaved: () => changed = true,
      ),
    );
    if (changed) _reload();
  }
}

/// A new or empty shop: the two steps to its first item. Step 2 is active
/// once there is an item category.
class _FirstSteps extends StatelessWidget {
  const _FirstSteps({
    required this.title,
    required this.warning,
    required this.hasCategory,
    required this.onAddCategory,
    required this.onAddItem,
  });
  final String title;
  final bool warning;
  final bool hasCategory;
  final VoidCallback onAddCategory;
  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    Widget step(int n, String text, {required bool done, required bool active, required Widget button}) {
      final dot = Container(
        width: Sizes.stepDot,
        height: Sizes.stepDot,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? AppColors.deliveredFg : (active ? AppColors.primary : AppColors.surface),
          border: Border.all(color: done ? AppColors.deliveredFg : (active ? AppColors.primary : AppColors.disabled)),
        ),
        child: done
            ? const Icon(AppIcons.check, size: Sizes.iconSmall, color: AppColors.onPrimary)
            : Text('$n', style: AppText.label.copyWith(color: active ? AppColors.onPrimary : AppColors.textMuted)),
      );
      final label = Text(
        text,
        style: AppText.itemTitle.copyWith(color: active || done ? AppColors.text : AppColors.textMuted),
      );
      return Padding(
        padding: const EdgeInsets.only(top: Space.m),
        child: LayoutBuilder(
          builder: (context, c) {
            // Narrow: the button goes under its step, so the words keep one line.
            if (c.maxWidth < Sizes.formBarStack) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  dot,
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: Space.xs),
                          child: label,
                        ),
                        if (button is! SizedBox) ...[const SizedBox(height: Space.s), button],
                      ],
                    ),
                  ),
                ],
              );
            }
            return Row(
              children: [
                dot,
                const SizedBox(width: Space.m),
                Expanded(child: label),
                const SizedBox(width: Space.s),
                button,
              ],
            );
          },
        ),
      );
    }

    return AppCard(
      color: warning ? AppColors.placedBg : AppColors.deliveredBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                warning ? AppIcons.warning : AppIcons.check,
                color: warning ? AppColors.placedFg : AppColors.deliveredFg,
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    title,
                    style: AppText.title.copyWith(color: warning ? AppColors.placedFg : AppColors.deliveredFg),
                  ),
                ),
              ),
            ],
          ),
          step(
            1,
            S.stepAddItemCategory,
            done: hasCategory,
            active: !hasCategory,
            button: hasCategory
                ? const SizedBox.shrink()
                : AppButton(label: S.addCategory, icon: AppIcons.add, onPressed: onAddCategory),
          ),
          step(
            2,
            S.stepAddItem,
            done: false,
            active: hasCategory,
            button: AppButton(label: S.addItemTitle, icon: AppIcons.add, onPressed: hasCategory ? onAddItem : null),
          ),
        ],
      ),
    );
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
                            if (items[i].isDraft)
                              const AppBadge(label: S.draftBadge, icon: AppIcons.visibilityOff, accent: true),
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
    var saved = false;
    await AppDialog.form<void>(
      context,
      title: item == null ? S.addItemTitle : S.editItem,
      builder: (_) => ItemForm(
        item: item,
        categoryId: category.id,
        categories: allCategories,
        nextSort: items.length,
        onSaved: () => saved = true,
      ),
    );
    // However the dialog was closed (Done, Esc or a click outside), show what was saved.
    if (saved) onChanged();
  }
}

/// Add or edit an item category of one shop.
class CategoryForm extends ConsumerStatefulWidget {
  const CategoryForm({
    super.key,
    required this.restaurantId,
    this.shopName,
    this.category,
    this.siblings = const [],
    required this.nextSort,
    this.onSaved,
  });
  final String restaurantId;
  final String? shopName;
  final Category? category;

  /// The shop's item categories, to warn about the same name twice.
  final List<Category> siblings;
  final int nextSort;

  /// Called once it is saved or deleted, however the dialog closes.
  final VoidCallback? onSaved;

  @override
  ConsumerState<CategoryForm> createState() => CategoryFormState();
}

class CategoryFormState extends ConsumerState<CategoryForm> {
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  final _focus = FocusNode();
  String? _err;
  bool _busy = false;

  bool get _dirty => _name.text.trim() != (widget.category?.name ?? '');

  @override
  void initState() {
    super.initState();
    _name.addListener(() {
      if (_err != null && _name.text.trim().isNotEmpty) _err = null;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    setState(() => _err = name.isEmpty ? S.required : null);
    if (_err != null) return focusField(_focus);
    final c = widget.category;
    if (c == null || !sameName(c.name, name)) {
      final twin = widget.siblings.where((x) => x.id != c?.id && sameName(x.name, name)).firstOrNull;
      if (twin != null) {
        final go = await AppDialog.confirm(
          context,
          title: S.sameNameThere(twin.name, widget.shopName ?? S.shopField),
          confirmLabel: S.addAnother,
          cancelLabel: S.changeName,
        );
        if (!mounted) return;
        if (!go) return focusField(_focus);
      }
    }
    setState(() => _busy = true);
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).saveCategory(widget.category?.id, {
        'name': name,
        if (widget.category == null) ...{'restaurant_id': widget.restaurantId, 'sort_order': widget.nextSort},
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      widget.onSaved?.call();
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _delete() async {
    final c = widget.category!;
    final menu = await ref.read(adminMenuProvider(widget.restaurantId).future);
    if (!mounted) return;
    final ok = await deleteCategory(context, ref, c, menu.itemsIn(c.id));
    if (ok && mounted) {
      widget.onSaved?.call();
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) => DialogForm(
    dirty: _dirty,
    body: AppTextField(
      label: S.categoryName,
      hint: S.categoryNameHint,
      controller: _name,
      focusNode: _focus,
      error: _err,
      maxLength: 60,
      autofocus: true,
      textCapitalization: TextCapitalization.words,
      onSubmitted: (_) => _save(),
    ),
    bar: FormBar(
      error: _err == null ? null : S.checkMarkedFields,
      leading: widget.category == null
          ? null
          : AppButton.text(label: S.deleteNamed(widget.category!.name), icon: AppIcons.delete, onPressed: _delete),
      buttons: [
        AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).maybePop()),
        AppButton(label: S.save, loading: _busy, onPressed: _save),
      ],
    ),
  );
}

/// Add or edit one item. "Save and add another" keeps the dialog open for
/// the next item.
class ItemForm extends ConsumerStatefulWidget {
  const ItemForm({
    super.key,
    this.item,
    required this.categoryId,
    required this.categories,
    required this.nextSort,
    this.onSaved,
  });
  final MenuItem? item;
  final String categoryId;
  final List<Category> categories;
  final int nextSort;

  /// Called after every saved or deleted item, so the list can load again
  /// however the dialog closes.
  final VoidCallback? onSaved;

  @override
  ConsumerState<ItemForm> createState() => ItemFormState();
}

class ItemFormState extends ConsumerState<ItemForm> {
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _price = TextEditingController(text: widget.item == null ? '' : _plain(widget.item!.price));
  late final _desc = TextEditingController(text: widget.item?.description ?? '');
  late final _unit = TextEditingController(text: widget.item?.unitLabel ?? '');
  late bool _featured = widget.item?.isFeatured ?? false;
  late final _old = TextEditingController(text: widget.item?.oldPrice == null ? '' : _plain(widget.item!.oldPrice!));
  // Items from a file start as drafts; one made here is live unless the admin switches it off.
  late bool _live = !(widget.item?.isDraft ?? false);
  final _nameFocus = FocusNode(), _priceFocus = FocusNode(), _unitFocus = FocusNode(), _oldFocus = FocusNode();
  final _scroll = ScrollController();
  late String _categoryId = widget.item?.categoryId ?? widget.categoryId;
  late bool _available = widget.item?.isAvailable ?? true;
  late String? _image = widget.item?.imageUrl;
  final _uploaded = <String>[];
  late int _nextSort = widget.nextSort;
  String? _nameErr, _priceErr, _unitErr, _oldErr;
  bool _busy = false;
  int _added = 0;

  static String _plain(num n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

  List<Object?> get _values => [
    _name.text.trim(),
    _price.text.trim(),
    _desc.text.trim(),
    _unit.text.trim(),
    _featured,
    _categoryId,
    _available,
    _image,
    _old.text.trim(),
    _live,
  ];

  /// The values a fresh form starts with (and returns to after "Save and add another").
  late List<Object?> _start = [..._values];

  bool get _dirty {
    final now = _values;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _start[i]) return true;
    }
    return false;
  }

  bool get _empty =>
      _name.text.trim().isEmpty && _price.text.trim().isEmpty && _desc.text.trim().isEmpty && _unit.text.trim().isEmpty;

  @override
  void initState() {
    super.initState();
    _start;
    // A field's message goes as soon as its value is right.
    _name.addListener(() {
      if (_nameErr != null && _name.text.trim().isNotEmpty) _nameErr = null;
      setState(() {});
    });
    _price.addListener(() {
      final p = num.tryParse(_price.text);
      if (_priceErr != null && p != null && p > 0) _priceErr = null;
      setState(() {});
    });
    _unit.addListener(() {
      if (_unitErr != null && !isNumberOnlyUnit(_unit.text.trim())) _unitErr = null;
      setState(() {});
    });
    _desc.addListener(() => setState(() {}));
    _old.addListener(() {
      if (_oldErr != null && _oldMessage() == null) _oldErr = null;
      setState(() {});
    });
  }

  /// Old price: empty, or more than the price (then the item is in Deals).
  String? _oldMessage() {
    final t = _old.text.trim();
    if (t.isEmpty) return null;
    final old = num.tryParse(t);
    if (old == null) return S.enterNumber;
    final price = num.tryParse(_price.text);
    if (price != null && old <= price) return S.oldPriceAbove;
    return null;
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _desc.dispose();
    _unit.dispose();
    _old.dispose();
    _oldFocus.dispose();
    _nameFocus.dispose();
    _priceFocus.dispose();
    _unitFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _save({bool another = false}) async {
    // After "Save and add another", Save on an empty form just closes.
    if (!another && widget.item == null && _added > 0 && _empty) {
      Navigator.of(context).pop(true);
      return;
    }
    final price = num.tryParse(_price.text);
    setState(() {
      _nameErr = _name.text.trim().isEmpty ? S.required : null;
      _priceErr = price == null ? S.enterNumber : (price <= 0 ? S.priceAbove0 : null);
      _unitErr = isNumberOnlyUnit(_unit.text.trim()) ? S.unitNumberOnly : null;
      _oldErr = _oldMessage();
    });
    final first = [
      if (_nameErr != null) _nameFocus,
      if (_priceErr != null) _priceFocus,
      if (_oldErr != null) _oldFocus,
      if (_unitErr != null) _unitFocus,
    ].firstOrNull;
    if (first != null) return focusField(first);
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
        'old_price': _old.text.trim().isEmpty ? null : num.parse(_old.text.trim()),
        'is_draft': !_live,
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
    widget.onSaved?.call();
    if (another) {
      setState(() {
        _added++;
        _nextSort++;
        _name.clear();
        _price.clear();
        _desc.clear();
        _unit.clear();
        _old.clear();
        _featured = false;
        _image = null;
        _uploaded.clear();
        _available = true;
        _start = [..._values];
      });
      // Back to the top, ready for the next item's name.
      if (_scroll.hasClients) _scroll.jumpTo(0);
      // After the buttons have settled, or the pressed button takes focus back.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nameFocus.requestFocus();
      });
    } else {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _delete() async {
    final ok = await deleteItem(context, ref, widget.item!);
    if (ok && mounted) {
      widget.onSaved?.call();
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.item == null;
    final hasError = _nameErr != null || _priceErr != null || _unitErr != null || _oldErr != null;
    return DialogForm(
      dirty: _dirty,
      controller: _scroll,
      body: Spaced(
        gap: Space.fieldToField,
        children: [
          if (_added > 0) Text(S.itemsSaved(_added), style: AppText.bodySmall),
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
            focusNode: _priceFocus,
            error: _priceErr,
            prefixText: 'Rs ',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: decimalOnly,
          ),
          AppTextField(
            label: S.oldPrice,
            controller: _old,
            focusNode: _oldFocus,
            error: _oldErr,
            optional: true,
            helper: S.oldPriceHelp,
            prefixText: 'Rs ',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: decimalOnly,
          ),
          AppTextField(
            label: S.unitLabel,
            controller: _unit,
            focusNode: _unitFocus,
            optional: true,
            helper: S.unitLabelHelp,
            error:
                _unitErr ??
                (isNumberOnlyUnit(widget.item?.unitLabel) && _unit.text.trim() == (widget.item?.unitLabel ?? '')
                    ? S.unitNumberOnly
                    : null),
            maxLength: 30,
          ),
          AppTextField(
            label: S.description,
            controller: _desc,
            optional: true,
            maxLines: 3,
            minLines: 2,
            maxLength: 200,
          ),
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
          SwitchRow(
            label: S.itemLive,
            helper: _live ? S.itemLiveHelp : S.itemDraftHelp,
            value: _live,
            onChanged: (v) => setState(() => _live = v),
          ),
        ],
      ),
      bar: FormBar(
        error: hasError ? S.checkMarkedFields : null,
        leading: isNew
            ? null
            : AppButton.text(label: S.deleteNamed(widget.item!.name), icon: AppIcons.delete, onPressed: _delete),
        buttons: [
          AppButton.text(
            label: _added > 0 ? S.done : S.cancel,
            onPressed: () => _added > 0 && !_dirty ? Navigator.of(context).pop(true) : Navigator.of(context).maybePop(),
          ),
          if (isNew)
            AppButton.outlined(label: S.saveAndAddAnother, onPressed: _busy ? null : () => _save(another: true)),
          AppButton(label: S.save, loading: _busy, onPressed: _save),
        ],
      ),
    );
  }
}
