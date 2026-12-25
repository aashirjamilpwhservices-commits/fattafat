// Admin Shops: one section with three levels.
//   /admin/shops                  shop categories, Add shop category, and a search for any shop
//   /admin/shops/:typeId          that category's shops, Add restaurant / garments shop
//   /admin/shops/:typeId/:shopId  one shop: Items and Details tabs
// The database still calls a shop category a "store type".
import '../core/admin_path.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/phone_field.dart';
import '../widgets/app_button.dart';
import '../widgets/breadcrumbs.dart';
import '../widgets/app_text_field.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/form_frame.dart';
import '../widgets/layout.dart';
import '../widgets/vector_map.dart' show LatLng;
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';
import 'delete_dialogs.dart';
import 'menu_page.dart';
import 'shop_location.dart';

/// The id used in addresses for shops that have no category.
const _noType = 'none';

/// Shop categories and shops added in this visit, for the "was added, now
/// add …" message. Kept in memory only, so a refresh never shows it again.
final _justAdded = <String>{};

void _catalogChanged(WidgetRef ref) {
  ref.invalidate(adminStoreTypesProvider);
  ref.invalidate(adminRestaurantsProvider);
  ref.invalidate(adminShopsWithItemsProvider);
  ref.invalidate(restaurantsProvider);
}

/// Add or edit a shop category. A new one opens at once, with its next step.
Future<void> _editType(BuildContext context, WidgetRef ref, StoreType? t, int count) async {
  var changed = false;
  final id = await AppDialog.form<String>(
    context,
    title: t == null ? S.addShopType : S.editShopType,
    builder: (_) => TypeForm(type: t, nextSort: count, onChanged: () => changed = true),
  );
  if (id != null || changed) _catalogChanged(ref);
  if (t == null && id != null && context.mounted) {
    _justAdded.add('type:$id');
    context.go('$adminRoot/shops/$id');
  }
}

// ---------------------------------------------------------------- level 1

class ShopsPage extends ConsumerStatefulWidget {
  const ShopsPage({super.key});

  @override
  ConsumerState<ShopsPage> createState() => _ShopsPageState();
}

class _ShopsPageState extends ConsumerState<ShopsPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final types = ref.watch(adminStoreTypesProvider);
    final shops = ref.watch(adminRestaurantsProvider).value ?? const <Restaurant>[];
    final repo = ref.read(adminRepoProvider);
    final width = MediaQuery.sizeOf(context).width;
    final q = _search.text.trim().toLowerCase();

    return AdminPage(
      title: S.shopsTitle,
      onRefresh: () async {
        _catalogChanged(ref);
        await ref.read(adminStoreTypesProvider.future);
      },
      actions: [
        AppButton(
          label: S.addShopType,
          icon: AppIcons.add,
          onPressed: () => _editType(context, ref, null, types.value?.length ?? 0),
        ),
      ],
      children: [
        FormWidth(
          child: AppTextField(
            label: S.findShopByName,
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            maxLength: 80,
          ),
        ),
        const SizedBox(height: Space.l),
        if (q.isNotEmpty)
          Builder(
            builder: (context) {
              final hits = shops.where((r) => r.name.toLowerCase().contains(q)).toList();
              if (hits.isEmpty) return const Text(S.noShopFound, style: AppText.body);
              final names = {for (final t in types.value ?? const <StoreType>[]) t.id: t.name};
              return Spaced(
                gap: Space.s,
                children: [
                  for (final r in hits)
                    AppCard(
                      onTap: () => context.go(shopPath(r)),
                      semanticLabel: '${r.name}, ${names[r.storeTypeId] ?? S.noTypeShops}',
                      padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
                      child: AdminListRow(
                        leading: AdminThumb(url: r.imageUrl, label: r.name, size: Sizes.touch),
                        content: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.name, style: AppText.itemTitle),
                            Text(names[r.storeTypeId] ?? S.noTypeShops, style: AppText.bodySmall),
                          ],
                        ),
                        controls: const [
                          ExcludeSemantics(child: Icon(AppIcons.chevronRight, color: AppColors.textMuted)),
                        ],
                      ),
                    ),
                ],
              );
            },
          )
        else
          AsyncView(
            value: types,
            onRetry: () => ref.invalidate(adminStoreTypesProvider),
            loading: const AdminListSkeleton(),
            data: (list) {
              final untyped = shops.where((r) => r.storeTypeId == null || !list.any((t) => t.id == r.storeTypeId));
              if (list.isEmpty && untyped.isEmpty) {
                return EmptyState(
                  icon: AppIcons.category,
                  message: S.noShopTypes,
                  actionLabel: S.addShopType,
                  actionIcon: AppIcons.add,
                  onAction: () => _editType(context, ref, null, 0),
                );
              }
              final cols = width >= Breakpoints.large ? 3 : (width >= Breakpoints.medium ? 2 : 1);
              Future<void> move(int i, int to) async {
                final ids = list.map((a) => a.id).toList();
                ids.insert(to, ids.removeAt(i));
                await runSave(context, () => repo.reorder('store_types', ids));
                _catalogChanged(ref);
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const IconText(icon: AppIcons.info, text: S.shopsPageHelp),
                  const SizedBox(height: Space.l),
                  ResponsiveGrid(
                    columns: cols,
                    gap: Space.betweenCards(width),
                    children: [
                      for (var i = 0; i < list.length; i++)
                        _TypeCard(
                          type: list[i],
                          count: shops.where((r) => r.storeTypeId == list[i].id).length,
                          onUp: i == 0 ? null : () => move(i, i - 1),
                          onDown: i == list.length - 1 ? null : () => move(i, i + 1),
                          onToggle: (v) async {
                            await runSave(context, () => repo.saveStoreType(list[i].id, {'is_active': v}));
                            _catalogChanged(ref);
                          },
                        ),
                      if (untyped.isNotEmpty)
                        AppCard(
                          onTap: () => context.go('$adminRoot/shops/$_noType'),
                          semanticLabel: '${S.noTypeShops}, ${S.shopCount(untyped.length)}',
                          child: Row(
                            children: [
                              const TypeIcon(icon: 'storefront'),
                              const SizedBox(width: Space.m),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(S.noTypeShops, style: AppText.itemTitle),
                                    Text(S.shopCount(untyped.length), style: AppText.bodySmall),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({
    required this.type,
    required this.count,
    required this.onUp,
    required this.onDown,
    required this.onToggle,
  });
  final StoreType type;
  final int count;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: () => context.go('$adminRoot/shops/${type.id}'),
    semanticLabel: '${type.name}, ${S.shopCount(count)}${type.isActive ? '' : ', ${S.hidden}'}',
    padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.s, Space.s),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            TypeIcon(icon: type.icon),
            const SizedBox(width: Space.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.name, style: AppText.itemTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(S.shopCount(count), style: AppText.bodySmall),
                ],
              ),
            ),
            if (!type.isActive) const AppBadge(label: S.hidden, icon: AppIcons.visibilityOff),
          ],
        ),
        const SizedBox(height: Space.s),
        Row(
          children: [
            AppIconButton(icon: AppIcons.arrowUp, label: S.moveEarlier, onPressed: onUp),
            AppIconButton(icon: AppIcons.arrowDown, label: S.moveLater, onPressed: onDown),
            const Spacer(),
            MiniSwitch(label: S.showInApp, value: type.isActive, onChanged: onToggle),
          ],
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- level 2

class ShopTypePage extends ConsumerStatefulWidget {
  const ShopTypePage({super.key, required this.typeId});
  final String typeId;

  @override
  ConsumerState<ShopTypePage> createState() => _ShopTypePageState();
}

class _ShopTypePageState extends ConsumerState<ShopTypePage> {
  /// Just added in this visit: show "Garments was added. Now add the first garments shop."
  late final bool _justAdded0 = _justAdded.remove('type:${widget.typeId}');

  String get typeId => widget.typeId;

  @override
  Widget build(BuildContext context) {
    final typesAsync = ref.watch(adminStoreTypesProvider);
    final shopsAsync = ref.watch(adminRestaurantsProvider);
    final withItems = ref.watch(adminShopsWithItemsProvider).value;
    final repo = ref.read(adminRepoProvider);
    final types = typesAsync.value ?? const <StoreType>[];
    final type = types.where((t) => t.id == typeId).firstOrNull;
    final none = typeId == _noType;
    final title = none ? S.noTypeShops : (type?.name ?? '');

    if (!none && type == null) {
      if (typesAsync.isLoading) return const AdminPage(title: S.shopsTitle, children: [AdminListSkeleton()]);
      return AdminPage(
        title: S.shopsTitle,
        children: [
          EmptyState(
            icon: AppIcons.category,
            message: S.typeNotFound,
            actionLabel: S.shopsTitle,
            onAction: () => context.go('$adminRoot/shops'),
          ),
        ],
      );
    }

    final addLabel = none ? S.addShop : S.addOfType(type!.name);
    void add() => context.go('$adminRoot/shops/$typeId/new');
    final allShops = shopsAsync.value ?? const <Restaurant>[];
    Future<void> menuAction(String v) async {
      switch (v) {
        case 'edit':
          await _editType(context, ref, type, types.length);
        case 'toggle':
          await runSave(context, () => repo.saveStoreType(type!.id, {'is_active': !type.isActive}));
          _catalogChanged(ref);
        case 'delete':
          // On its own page the shops are already listed below.
          final ok = await deleteShopType(context, ref, type!, onSeeShops: () {});
          if (!ok) return;
          _catalogChanged(ref);
          if (context.mounted) context.go('$adminRoot/shops');
      }
    }

    final mine = allShops
        .where(
          (r) => none ? (r.storeTypeId == null || !types.any((t) => t.id == r.storeTypeId)) : r.storeTypeId == typeId,
        )
        .toList();

    return AdminPage(
      title: title,
      subtitle: none ? null : S.shopCount(mine.length),
      onRefresh: () async {
        _catalogChanged(ref);
        await ref.read(adminRestaurantsProvider.future);
      },
      actions: [
        AppButton(label: addLabel, icon: AppIcons.add, onPressed: add),
        if (!none)
          PopupMenuButton<String>(
            tooltip: S.moreActions,
            icon: const Icon(AppIcons.moreVert),
            onSelected: menuAction,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text(S.editType)),
              PopupMenuItem(value: 'toggle', child: Text(type!.isActive ? S.hideFromApp : S.showInApp)),
              PopupMenuItem(value: 'delete', child: OneLine(S.deleteNamed(type.name))),
            ],
          ),
      ],
      children: [
        Breadcrumbs(parts: [(S.shopsTitle, '$adminRoot/shops'), (title, null)]),
        const SizedBox(height: Space.m),
        if (_justAdded0 && !none && mine.isEmpty) ...[
          InfoBanner.success(
            text: S.shopTypeAdded(type!.name),
            icon: AppIcons.check,
            action: AppButton(label: addLabel, icon: AppIcons.add, onPressed: add),
          ),
          const SizedBox(height: Space.l),
        ],
        if (!none && !type!.isActive) ...[
          const InfoBanner(icon: AppIcons.visibilityOff, text: S.typeHiddenBanner),
          const SizedBox(height: Space.l),
        ],
        AsyncView(
          value: shopsAsync,
          onRetry: () => ref.invalidate(adminRestaurantsProvider),
          loading: const AdminListSkeleton(),
          data: (_) {
            if (mine.isEmpty) {
              if (_justAdded0 && !none) return const SizedBox.shrink();
              return EmptyState(
                icon: AppIcons.store,
                message: none ? S.noShopFound : S.noShopsInType(type!.name),
                actionLabel: addLabel,
                actionIcon: AppIcons.add,
                onAction: add,
              );
            }
            return Spaced(
              gap: Space.betweenCards(MediaQuery.sizeOf(context).width),
              children: [
                for (final r in mine) _ShopRow(shop: r, typeId: typeId, hasItems: withItems?.contains(r.id) ?? true),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ShopRow extends ConsumerWidget {
  const _ShopRow({required this.shop, required this.typeId, required this.hasItems});
  final Restaurant shop;
  final String typeId;

  /// False: no available item, so customers can't see it.
  final bool hasItems;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = shop;
    final repo = ref.read(adminRepoProvider);
    return AppCard(
      onTap: () => context.go('$adminRoot/shops/$typeId/${r.id}'),
      semanticLabel: [r.name, if (!hasItems) S.noItemsHidden].join(', '),
      child: LayoutBuilder(
        builder: (context, c) {
          final narrow = c.maxWidth < Breakpoints.medium - Space.xxxl;
          final switches = Wrap(
            spacing: Space.l,
            runSpacing: Space.s,
            children: [
              MiniSwitch(
                label: S.openToday,
                value: r.isOpen,
                onChanged: (v) async {
                  await runSave(context, () => repo.saveRestaurant(r.id, {'is_open': v}));
                  _catalogChanged(ref);
                },
              ),
              MiniSwitch(
                label: S.showInApp,
                value: r.isActive,
                onChanged: (v) async {
                  await runSave(context, () => repo.saveRestaurant(r.id, {'is_active': v}));
                  _catalogChanged(ref);
                },
              ),
            ],
          );
          final info = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.name, style: AppText.title),
              const SizedBox(height: Space.xs),
              Wrap(
                spacing: Space.s,
                runSpacing: Space.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (!hasItems) const AppBadge(label: S.noItemsHidden, icon: AppIcons.warning, accent: true),
                  if (!r.isActive) const AppBadge(label: S.hidden, icon: AppIcons.visibilityOff),
                  if ((r.imageUrl ?? '').isEmpty) const AddPhotoBadge(),
                  if (!r.hasPin && (ref.watch(adminSettingsProvider).value?.rates.loaded ?? false))
                    const AppBadge(label: S.shopLocationNotSet, icon: AppIcons.areas),
                  IconText(
                    icon: AppIcons.schedule,
                    text: S.hours(formatTimeOfDay(r.opensAt), formatTimeOfDay(r.closesAt)),
                  ),
                ],
              ),
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AdminThumb(url: r.imageUrl, label: r.name, size: Sizes.touch + Space.l),
                  const SizedBox(width: Space.l),
                  Expanded(child: info),
                  if (!narrow) ...[const SizedBox(width: Space.l), switches],
                ],
              ),
              if (narrow) ...[const SizedBox(height: Space.s), switches],
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- level 3

class ShopDetailPage extends ConsumerStatefulWidget {
  const ShopDetailPage({super.key, required this.typeId, this.shopId, this.tab});
  final String typeId;

  /// Null for a new shop.
  final String? shopId;
  final String? tab;

  @override
  ConsumerState<ShopDetailPage> createState() => _ShopDetailPageState();
}

class _ShopDetailPageState extends ConsumerState<ShopDetailPage> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this, initialIndex: _index);
  final _form = GlobalKey<ShopFormState>();
  final _bar = FormBarController();

  /// Added in this visit: the Items tab shows "… was added. Now add what it sells."
  late final bool _justAddedShop = widget.shopId != null && _justAdded.remove('shop:${widget.shopId}');

  int get _index => widget.shopId == null || widget.tab == 'details' ? 1 : 0;

  @override
  void didUpdateWidget(ShopDetailPage old) {
    super.didUpdateWidget(old);
    if (_tabs.index != _index) _tabs.index = _index;
  }

  @override
  void dispose() {
    _tabs.dispose();
    _bar.dispose();
    super.dispose();
  }

  String get _base => '$adminRoot/shops/${widget.typeId}';

  @override
  Widget build(BuildContext context) {
    final types = ref.watch(adminStoreTypesProvider).value ?? const <StoreType>[];
    final shopsAsync = ref.watch(adminRestaurantsProvider);
    final shops = shopsAsync.value ?? const <Restaurant>[];
    final shop = widget.shopId == null ? null : shops.where((r) => r.id == widget.shopId).firstOrNull;
    final type = types.where((t) => t.id == widget.typeId).firstOrNull;
    final typeName = widget.typeId == _noType ? S.noTypeShops : (type?.name ?? S.shopsTitle);
    final isNew = widget.shopId == null;

    if (!isNew && shop == null) {
      return AdminPage(
        title: S.shopsTitle,
        children: [
          if (shopsAsync.isLoading)
            const AdminListSkeleton()
          else
            EmptyState(
              icon: AppIcons.store,
              message: S.shopNotFound,
              actionLabel: typeName,
              onAction: () => context.go(_base),
            ),
        ],
      );
    }

    final title = isNew ? (type == null ? S.addShop : S.addOfType(type.name)) : shop!.name;
    final nextSort = shops.fold<int>(0, (m, r) => r.sortOrder > m ? r.sortOrder : m) + 1;

    // [typeId] is the category the shop was saved under, which may not be
    // the one it was opened from.
    void onDone(String? id, {String? typeId, bool cancelled = false}) {
      _catalogChanged(ref);
      final t = typeId ?? widget.typeId;
      if (cancelled) {
        context.go(isNew ? _base : '$_base/${widget.shopId}');
      } else if (id == null) {
        context.go(_base);
      } else if (isNew) {
        // Straight to its Items tab, with the next step.
        _justAdded.add('shop:$id');
        context.go('$adminRoot/shops/$t/$id');
      } else if (t != widget.typeId) {
        context.go('$adminRoot/shops/$t/$id?tab=details');
      }
    }

    final details = FormWidth(
      child: ShopForm(
        key: _form,
        restaurant: shop,
        typeId: widget.typeId == _noType ? null : widget.typeId,
        nextSort: nextSort,
        bar: _bar,
        onDone: onDone,
      ),
    );
    final bar = ListenableBuilder(
      listenable: _bar,
      builder: (context, _) => FormBar(
        error: _bar.error,
        leading: isNew
            ? null
            : AppButton.text(
                label: S.deleteNamed(shop!.name),
                icon: AppIcons.delete,
                onPressed: () => _form.currentState?.delete(),
              ),
        buttons: [
          AppButton.text(label: S.cancel, onPressed: () => _form.currentState?.cancel()),
          AppButton(label: S.save, loading: _bar.busy, onPressed: () => _form.currentState?.save()),
        ],
      ),
    );

    Future<void> openTab(int i) async {
      if (i == _index) return;
      // Leaving Details with typed changes asks first.
      if (!await Unsaved.confirmLeave(context)) {
        _tabs.index = _index;
        return;
      }
      if (context.mounted) context.go('$_base/${widget.shopId}?tab=${i == 0 ? 'items' : 'details'}');
    }

    return AdminPage(
      title: title,
      bottomBar: isNew || _index == 1 ? bar : null,
      children: [
        Breadcrumbs(parts: [(S.shopsTitle, '$adminRoot/shops'), (typeName, _base), (title, null)]),
        const SizedBox(height: Space.s),
        if (isNew)
          details
        else ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TabBar(
              controller: _tabs,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              onTap: openTab,
              tabs: const [
                Tab(text: S.tabItems),
                Tab(text: S.tabDetails),
              ],
            ),
          ),
          const Divider(),
          const SizedBox(height: Space.l),
          if (_index == 0)
            ShopItemsEditor(
              key: ValueKey('items-${widget.shopId}'),
              restaurantId: widget.shopId!,
              shopName: shop!.name,
              justAdded: _justAddedShop,
            )
          else
            details,
        ],
      ],
    );
  }
}

class TypeIcon extends StatelessWidget {
  const TypeIcon({super.key, required this.icon});
  final String icon;

  @override
  Widget build(BuildContext context) => Container(
    width: Sizes.touch,
    height: Sizes.touch,
    decoration: const BoxDecoration(color: AppColors.primaryContainer, borderRadius: Radii.inputAll),
    child: Icon(AppIcons.shopType(icon), color: AppColors.onPrimaryContainer),
  );
}

/// Add or edit a shop category. Closes with the category's id once saved.
class TypeForm extends ConsumerStatefulWidget {
  const TypeForm({super.key, this.type, required this.nextSort, this.onChanged});
  final StoreType? type;
  final int nextSort;

  /// Called when it was deleted.
  final VoidCallback? onChanged;

  @override
  ConsumerState<TypeForm> createState() => TypeFormState();
}

class TypeFormState extends ConsumerState<TypeForm> {
  late final _name = TextEditingController(text: widget.type?.name ?? '');
  final _nameFocus = FocusNode();
  late String _icon = widget.type?.icon ?? 'storefront';
  late bool _active = widget.type?.isActive ?? true;
  String? _nameErr;
  bool _busy = false;

  bool get _dirty =>
      _name.text.trim() != (widget.type?.name ?? '') ||
      _icon != (widget.type?.icon ?? 'storefront') ||
      _active != (widget.type?.isActive ?? true);

  @override
  void initState() {
    super.initState();
    _name.addListener(() {
      if (_nameErr != null && _name.text.trim().isNotEmpty) _nameErr = null;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    setState(() => _nameErr = name.isEmpty ? S.required : null);
    if (_nameErr != null) return focusField(_nameFocus);
    setState(() => _busy = true);
    final t = widget.type;
    if (t != null) {
      final now = await ref
          .read(adminRepoProvider)
          .current('store_types', t.id, StoreType.fromJson)
          .catchError((_) => null);
      if (!mounted) return;
      if (!await okToSaveOver(context, t.editFields, now?.editFields)) {
        setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
    }
    try {
      final id = await ref.read(adminRepoProvider).saveStoreType(widget.type?.id, {
        'name': name,
        'icon': _icon,
        'is_active': _active,
        if (widget.type == null) 'sort_order': widget.nextSort,
      });
      if (mounted) Navigator.of(context).pop(id);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      if (e.code == '23505') {
        setState(() => _nameErr = S.nameTaken);
        focusField(_nameFocus);
      } else {
        AppSnackbar.show(context, S.somethingWrong);
      }
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final t = widget.type!;
    final ok = await deleteShopType(
      context,
      ref,
      t,
      onSeeShops: () {
        Navigator.of(context).pop();
        context.go('$adminRoot/shops/${t.id}');
      },
    );
    if (ok && mounted) {
      widget.onChanged?.call();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => DialogForm(
    dirty: _dirty,
    body: Spaced(
      gap: Space.fieldToField,
      children: [
        AppTextField(
          label: S.shopTypeName,
          hint: S.shopTypeNameHint,
          controller: _name,
          focusNode: _nameFocus,
          error: _nameErr,
          maxLength: 40,
          autofocus: widget.type == null,
          textCapitalization: TextCapitalization.words,
          onSubmitted: (_) => _save(),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const FieldLabel(label: S.icon),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                for (final e in AppIcons.shopTypes.entries)
                  IconButton.outlined(
                    tooltip: e.key.replaceAll('_', ' '),
                    isSelected: _icon == e.key,
                    icon: Icon(e.value),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(Sizes.touch, Sizes.touch),
                      backgroundColor: _icon == e.key ? AppColors.primaryContainer : null,
                      foregroundColor: _icon == e.key ? AppColors.onPrimaryContainer : AppColors.text,
                      side: BorderSide(color: _icon == e.key ? AppColors.primary : AppColors.divider),
                    ),
                    onPressed: () => setState(() => _icon = e.key),
                  ),
              ],
            ),
          ],
        ),
        SwitchRow(
          label: S.showInApp,
          helper: S.shopTypeActiveHelp,
          value: _active,
          onChanged: (v) => setState(() => _active = v),
        ),
      ],
    ),
    bar: FormBar(
      error: _nameErr == null ? null : S.checkMarkedFields,
      leading: widget.type == null
          ? null
          : AppButton.text(label: S.deleteNamed(widget.type!.name), icon: AppIcons.delete, onPressed: _delete),
      buttons: [
        AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).maybePop()),
        AppButton(label: S.save, loading: _busy, onPressed: _save),
      ],
    ),
  );
}

class MiniSwitch extends StatelessWidget {
  const MiniSwitch({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppText.label),
        const SizedBox(width: Space.s),
        Switch(value: value, onChanged: onChanged),
      ],
    ),
  );
}

/// The shop's details. Its Cancel, Save and Delete live in the page's fixed
/// bar (see [ShopDetailPage]) and call [cancel], [save] and [delete].
class ShopForm extends ConsumerStatefulWidget {
  const ShopForm({super.key, this.restaurant, this.typeId, this.nextSort = 1, required this.bar, required this.onDone});
  final Restaurant? restaurant;

  /// The category the new shop belongs to (already chosen from the category's page).
  final String? typeId;
  final int nextSort;
  final FormBarController bar;

  /// Called after saving (with the shop's id and the category it was saved
  /// under), deleting or hiding (null), and Cancel (null).
  final void Function(String? savedId, {String? typeId, bool cancelled}) onDone;

  @override
  ConsumerState<ShopForm> createState() => ShopFormState();
}

class ShopFormState extends ConsumerState<ShopForm> {
  late final r = widget.restaurant;
  late final _name = TextEditingController(text: r?.name ?? '');
  late final _phone = TextEditingController(text: r?.phone ?? '');
  late final _eta = TextEditingController(text: '${r?.etaMinutes ?? 40}');
  late final _sort = TextEditingController(text: '${r?.sortOrder ?? widget.nextSort}');
  late final _radius = TextEditingController(text: r?.radiusKm == null ? '' : formatKm(r!.radiusKm!));
  late final _extraFee = TextEditingController(text: r == null || r!.extraFee == 0 ? '' : formatKm(r!.extraFee));
  late LatLng? _pin = r?.hasPin == true ? LatLng(r!.lat!, r!.lng!) : null;
  final _radiusFocus = FocusNode(), _extraFeeFocus = FocusNode();
  String? _radiusErr, _extraFeeErr;
  final _nameFocus = FocusNode(), _typeFocus = FocusNode(), _phoneFocus = FocusNode(), _etaFocus = FocusNode();
  late String _opens = (r?.opensAt ?? '12:00').substring(0, 5);
  late String _closes = (r?.closesAt ?? '23:00').substring(0, 5);
  late bool _isOpen = r?.isOpen ?? true;
  late bool _isActive = r?.isActive ?? true;
  late String? _image = r?.imageUrl;
  late String? _typeId = r?.storeTypeId ?? widget.typeId;
  String? _typeErr;
  final _uploaded = <String>[];
  String? _nameErr, _etaErr, _phoneErr;

  /// What the form held when it opened, to tell whether anything changed.
  late final List<Object?> _start = [..._values];

  /// Where the shop category sits in [_values].
  static const _typeAt = 9;

  List<Object?> get _values => [
    _name.text.trim(),
    _phone.text.trim(),
    _eta.text.trim(),
    _sort.text.trim(),
    _opens,
    _closes,
    _isOpen,
    _isActive,
    _image,
    _typeId,
    _pin?.latitude,
    _pin?.longitude,
    _radius.text.trim(),
    _extraFee.text.trim(),
  ];

  void _changed() {
    var dirty = false;
    final now = _values;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _start[i]) dirty = true;
    }
    Unsaved.mark(this, dirty);
  }

  void _setState(VoidCallback f) {
    setState(f);
    _changed();
  }

  @override
  void initState() {
    super.initState();
    _start;
    // A field's message goes as soon as its value is right.
    _name.addListener(() {
      if (_nameErr != null && _name.text.trim().isNotEmpty) setState(() => _nameErr = null);
      _clearBarError();
      _changed();
    });
    _eta.addListener(() {
      final v = int.tryParse(_eta.text);
      if (_etaErr != null && v != null && v > 0) setState(() => _etaErr = null);
      _clearBarError();
      _changed();
    });
    _phone.addListener(() {
      if (_phoneErr != null && phoneError(_phone.text, optional: true) == null) setState(() => _phoneErr = null);
      _clearBarError();
      _changed();
    });
    _sort.addListener(_changed);
    _radius.addListener(() {
      if (_radiusErr != null) setState(() => _radiusErr = null);
      _clearBarError();
      _changed();
    });
    _extraFee.addListener(() {
      if (_extraFeeErr != null) setState(() => _extraFeeErr = null);
      _clearBarError();
      _changed();
    });
  }

  /// Empty: the city radius.
  num? get _radiusValue => num.tryParse(_radius.text.trim());

  void _clearBarError() {
    if (_nameErr == null &&
        _etaErr == null &&
        _phoneErr == null &&
        _typeErr == null &&
        _radiusErr == null &&
        _extraFeeErr == null) {
      widget.bar.error = null;
    }
  }

  @override
  void dispose() {
    Unsaved.mark(this, false);
    for (final c in [_name, _phone, _eta, _sort, _radius, _extraFee]) {
      c.dispose();
    }
    for (final f in [_nameFocus, _typeFocus, _phoneFocus, _etaFocus, _radiusFocus, _extraFeeFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  void cancel() => widget.onDone(null, cancelled: true);

  Future<void> save() async {
    if (widget.bar.busy) return;
    final eta = int.tryParse(_eta.text);
    setState(() {
      _nameErr = _name.text.trim().isEmpty ? S.required : null;
      _typeErr = _typeId == null ? S.chooseShopType : null;
      _phoneErr = phoneError(_phone.text, optional: true);
      _etaErr = eta == null || eta <= 0 ? S.enterNumber : null;
      final rad = _radius.text.trim();
      final radN = num.tryParse(rad);
      _radiusErr = rad.isNotEmpty && (radN == null || radN < 0.1 || radN > 50) ? S.enterRadius : null;
      final fee = _extraFee.text.trim();
      final feeN = num.tryParse(fee);
      _extraFeeErr = fee.isNotEmpty && (feeN == null || feeN < 0 || feeN > 100000) ? S.enterRupees : null;
    });
    // The first wrong field, from the top.
    final first = [
      if (_nameErr != null) _nameFocus,
      if (_typeErr != null) _typeFocus,
      if (_phoneErr != null) _phoneFocus,
      if (_etaErr != null) _etaFocus,
      if (_radiusErr != null) _radiusFocus,
      if (_extraFeeErr != null) _extraFeeFocus,
    ].firstOrNull;
    if (first != null) {
      widget.bar.error = S.checkMarkedFields;
      focusField(first);
      return;
    }
    widget.bar.error = null;
    final name = _name.text.trim();
    // The same name twice in one category asks first.
    if (r == null || !sameName(r!.name, name) || r!.storeTypeId != _typeId) {
      final shops = ref.read(adminRestaurantsProvider).value ?? const <Restaurant>[];
      final twin = shops.where((s) => s.id != r?.id && s.storeTypeId == _typeId && sameName(s.name, name)).firstOrNull;
      if (twin != null) {
        final types = ref.read(adminStoreTypesProvider).value ?? const <StoreType>[];
        final place = types.where((t) => t.id == _typeId).firstOrNull?.name ?? S.shopsTitle;
        final go = await AppDialog.confirm(
          context,
          title: S.sameNameThere(twin.name, place),
          confirmLabel: S.addAnother,
          cancelLabel: S.changeName,
        );
        if (!mounted) return;
        if (!go) return focusField(_nameFocus);
      }
    }
    widget.bar.busy = true;
    final repo = ref.read(adminRepoProvider);
    if (r != null) {
      final now = await repo.current('restaurants', r!.id, Restaurant.fromJson).catchError((_) => null);
      if (!mounted) return;
      if (!await okToSaveOver(context, r!.editFields, now?.editFields)) {
        widget.bar.busy = false;
        return;
      }
      if (!mounted) return;
    }
    String? id;
    final ok = await runSave(context, () async {
      id = await repo.saveRestaurant(r?.id, {
        'name': name,
        'store_type_id': _typeId,
        'phone': _phone.text.trim().isEmpty ? null : normalizePhone(_phone.text),
        'image_url': _image,
        'opens_at': _opens,
        'closes_at': _closes,
        'eta_minutes': eta,
        'is_open': _isOpen,
        'is_active': _isActive,
        'sort_order': int.tryParse(_sort.text) ?? 0,
        // v2.0: where the shop is and how far it delivers. Only after the v2.0 database update.
        if (ref.read(adminSettingsProvider).value?.rates.loaded ?? false) ...{
          'lat': _pin == null ? null : double.parse(_pin!.latitude.toStringAsFixed(6)),
          'lng': _pin == null ? null : double.parse(_pin!.longitude.toStringAsFixed(6)),
          'radius_km': _radiusValue,
          'extra_fee': num.tryParse(_extraFee.text.trim()) ?? 0,
        },
      });
      // Delete replaced photos only after a successful save.
      if (r?.imageUrl != null && r!.imageUrl != _image) await repo.deleteImageByUrl(r!.imageUrl);
      for (final u in _uploaded) {
        if (u != _image) await repo.deleteImageByUrl(u);
      }
    });
    if (!mounted) return;
    widget.bar.busy = false;
    if (ok) {
      Unsaved.mark(this, false);
      widget.onDone(id ?? r?.id, typeId: _typeId);
    }
  }

  Future<void> delete() async {
    final result = await deleteShop(context, r!);
    if (!mounted || result == null) return;
    Unsaved.mark(this, false);
    switch (result) {
      case ShopDeleteResult.deleted:
        AppSnackbar.show(context, S.wasDeleted(r!.name));
        widget.onDone(null);
      case ShopDeleteResult.hidden:
        widget.onDone(null);
      case ShopDeleteResult.seeOrders:
        context.go('$adminRoot/orders?shop=${r!.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Spaced(
      gap: Space.fieldToField,
      children: [
        AppTextField(
          label: S.shopName,
          hint: S.shopNameHint,
          controller: _name,
          focusNode: _nameFocus,
          error: _nameErr,
          maxLength: 80,
          autofocus: r == null,
          textCapitalization: TextCapitalization.words,
        ),
        Builder(
          builder: (context) {
            final types = ref.watch(adminStoreTypesProvider).value ?? const <StoreType>[];
            if (_typeId == null && types.isNotEmpty && r == null) {
              _typeId = types.first.id;
              _start[_typeAt] = _typeId;
            }
            return AppDropdown<String>(
              label: S.shopType,
              hint: S.chooseShopType,
              focusNode: _typeFocus,
              value: types.any((t) => t.id == _typeId) ? _typeId : null,
              error: _typeErr,
              items: [
                for (final t in types)
                  DropdownMenuItem(
                    value: t.id,
                    child: Row(
                      children: [
                        Icon(AppIcons.shopType(t.icon), size: Sizes.iconInButton),
                        const SizedBox(width: Space.s),
                        Text(t.name),
                      ],
                    ),
                  ),
              ],
              onChanged: (v) => _setState(() {
                _typeId = v;
                _typeErr = null;
                _clearBarError();
              }),
            );
          },
        ),
        PhoneField(
          label: S.restaurantPhone,
          controller: _phone,
          focusNode: _phoneFocus,
          error: _phoneErr,
          optional: true,
          helper: S.restaurantPhoneHelp,
          autofill: false,
        ),
        PhotoField(
          url: _image,
          label: _name.text,
          onChanged: (u) => _setState(() {
            if (u != null) _uploaded.add(u);
            _image = u;
          }),
        ),
        Row(
          children: [
            Expanded(
              child: TimeField(label: S.opensAt, value: _opens, onChanged: (v) => _setState(() => _opens = v)),
            ),
            const SizedBox(width: Space.l),
            Expanded(
              child: TimeField(label: S.closesAt, value: _closes, onChanged: (v) => _setState(() => _closes = v)),
            ),
          ],
        ),
        const Text(S.sameTime24h, style: AppText.bodySmall),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: S.deliveryMinutes,
                controller: _eta,
                focusNode: _etaFocus,
                error: _etaErr,
                helper: S.deliveryMinutesHelp,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
              ),
            ),
            const SizedBox(width: Space.l),
            Expanded(
              child: AppTextField(
                label: S.orderInList,
                controller: _sort,
                helper: S.orderInListHelp,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
              ),
            ),
          ],
        ),
        if (ref.watch(adminSettingsProvider).value?.rates.loaded ?? false) ...[
          ShopLocationField(pin: _pin, radiusKm: _radiusValue, onChanged: (p) => _setState(() => _pin = p)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: AppTextField(
                  label: S.shopRadius,
                  controller: _radius,
                  focusNode: _radiusFocus,
                  error: _radiusErr,
                  optional: true,
                  helper: S.shopRadiusHelp(formatKm(ref.watch(adminSettingsProvider).value?.radiusKm ?? 5)),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: decimalOnly,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: Space.l),
              Expanded(
                child: AppTextField(
                  label: S.shopExtraFee,
                  controller: _extraFee,
                  focusNode: _extraFeeFocus,
                  error: _extraFeeErr,
                  optional: true,
                  prefixText: 'Rs ',
                  helper: S.shopExtraFeeHelp,
                  keyboardType: TextInputType.number,
                  inputFormatters: digitsOnly,
                ),
              ),
            ],
          ),
        ],
        SwitchRow(
          label: S.openToday,
          helper: S.openTodayHelp,
          value: _isOpen,
          onChanged: (v) => _setState(() => _isOpen = v),
        ),
        SwitchRow(
          label: S.showInApp,
          helper: S.showInAppHelp,
          value: _isActive,
          onChanged: (v) => _setState(() => _isActive = v),
        ),
      ],
    );
  }
}
