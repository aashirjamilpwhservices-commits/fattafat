// Admin Shops: one section with three levels.
//   /admin/shops                  shop types, Add type, and a search for any shop
//   /admin/shops/:typeId          that type's shops, Add restaurant / bakery / shop
//   /admin/shops/:typeId/:shopId  one shop: Items and Details tabs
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
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';
import 'menu_page.dart';

/// The id used in addresses for shops that have no type.
const _noType = 'none';

void _catalogChanged(WidgetRef ref) {
  ref.invalidate(adminStoreTypesProvider);
  ref.invalidate(adminRestaurantsProvider);
  ref.invalidate(restaurantsProvider);
}

Future<void> _editType(BuildContext context, WidgetRef ref, StoreType? t, int count) async {
  final saved = await AppDialog.show<bool>(
    context,
    title: t == null ? S.addShopType : S.editShopType,
    builder: (_) => TypeForm(type: t, nextSort: count),
  );
  if (saved == true) _catalogChanged(ref);
}

/// Shops › Restaurants › Hassan Tikka Shop, each part a link, with Back going
/// up one level.
class Breadcrumbs extends StatelessWidget {
  const Breadcrumbs({super.key, required this.parts});

  /// (label, address); the last one is the current page and has no address.
  final List<(String, String?)> parts;

  @override
  Widget build(BuildContext context) {
    final up = parts.length > 1 ? parts[parts.length - 2].$2 : null;
    return Semantics(
      container: true,
      label: S.breadcrumbs,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (up != null) AppIconButton(icon: AppIcons.back, label: S.back, onPressed: () => context.go(up)),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (var i = 0; i < parts.length; i++) ...[
                  if (i > 0)
                    const ExcludeSemantics(
                      child: Icon(AppIcons.chevronRight, size: Sizes.iconSmall, color: AppColors.textMuted),
                    ),
                  if (parts[i].$2 != null)
                    Semantics(
                      link: true,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, Sizes.touch),
                          padding: const EdgeInsets.symmetric(horizontal: Space.s),
                        ),
                        onPressed: () => context.go(parts[i].$2!),
                        child: Text(parts[i].$1),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s),
                      child: Text(parts[i].$1, style: AppText.label, overflow: TextOverflow.ellipsis),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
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
                  const IconText(icon: AppIcons.info, text: S.shopTypeActiveHelp),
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
                          onTap: () => context.go('/admin/shops/$_noType'),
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
    onTap: () => context.go('/admin/shops/${type.id}'),
    semanticLabel: '${type.name}, ${S.shopCount(count)}, ${type.isActive ? S.typeOn : S.typeOff}',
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
            if (!type.isActive) const AppBadge(label: S.typeOff, icon: AppIcons.visibilityOff),
          ],
        ),
        const SizedBox(height: Space.s),
        Row(
          children: [
            AppIconButton(icon: AppIcons.arrowUp, label: S.moveEarlier, onPressed: onUp),
            AppIconButton(icon: AppIcons.arrowDown, label: S.moveLater, onPressed: onDown),
            const Spacer(),
            MergeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(type.isActive ? S.typeOn : S.typeOff, style: AppText.label),
                  const SizedBox(width: Space.s),
                  Switch(value: type.isActive, onChanged: onToggle),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------- level 2

class ShopTypePage extends ConsumerWidget {
  const ShopTypePage({super.key, required this.typeId});
  final String typeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typesAsync = ref.watch(adminStoreTypesProvider);
    final shopsAsync = ref.watch(adminRestaurantsProvider);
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
            message: S.notFound,
            actionLabel: S.shopsTitle,
            onAction: () => context.go('/admin/shops'),
          ),
        ],
      );
    }

    final addLabel = none ? S.addShop : S.addOfType(type!.name);
    final allShops = shopsAsync.value ?? const <Restaurant>[];
    Future<void> menuAction(String v) async {
      switch (v) {
        case 'edit':
          await _editType(context, ref, type, types.length);
        case 'toggle':
          await runSave(context, () => repo.saveStoreType(type!.id, {'is_active': !type.isActive}));
          _catalogChanged(ref);
        case 'delete':
          final yes = await AppDialog.confirm(
            context,
            title: S.deleteShopType,
            body: S.deleteShopTypeBody(type!.name),
            confirmLabel: S.delete,
            destructive: true,
          );
          if (!yes || !context.mounted) return;
          try {
            await repo.deleteStoreType(type.id);
            _catalogChanged(ref);
            if (context.mounted) context.go('/admin/shops');
          } on PostgrestException catch (e) {
            if (context.mounted) AppSnackbar.show(context, e.code == '23503' ? S.shopTypeInUse : S.somethingWrong);
          } catch (_) {
            if (context.mounted) AppSnackbar.show(context, S.somethingWrong);
          }
      }
    }

    return AdminPage(
      title: title,
      subtitle: none ? null : S.shopCount(allShops.where((r) => r.storeTypeId == typeId).length),
      onRefresh: () async {
        _catalogChanged(ref);
        await ref.read(adminRestaurantsProvider.future);
      },
      actions: [
        AppButton(label: addLabel, icon: AppIcons.add, onPressed: () => context.go('/admin/shops/$typeId/new')),
        if (!none)
          PopupMenuButton<String>(
            tooltip: S.moreActions,
            icon: const Icon(AppIcons.moreVert),
            onSelected: menuAction,
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'edit', child: Text(S.editType)),
              PopupMenuItem(value: 'toggle', child: Text(type!.isActive ? S.turnOffType : S.turnOnType)),
              const PopupMenuItem(value: 'delete', child: Text(S.deleteShopType)),
            ],
          ),
      ],
      children: [
        Breadcrumbs(parts: [(S.shopsTitle, '/admin/shops'), (title, null)]),
        const SizedBox(height: Space.m),
        if (!none && !type!.isActive) ...[
          const InfoBanner(icon: AppIcons.visibilityOff, text: S.shopTypeActiveHelp),
          const SizedBox(height: Space.l),
        ],
        AsyncView(
          value: shopsAsync,
          onRetry: () => ref.invalidate(adminRestaurantsProvider),
          loading: const AdminListSkeleton(),
          data: (all) {
            final list = all
                .where(
                  (r) => none
                      ? (r.storeTypeId == null || !types.any((t) => t.id == r.storeTypeId))
                      : r.storeTypeId == typeId,
                )
                .toList();
            if (list.isEmpty) {
              return EmptyState(
                icon: AppIcons.store,
                message: S.noShopsInType(title),
                actionLabel: addLabel,
                actionIcon: AppIcons.add,
                onAction: () => context.go('/admin/shops/$typeId/new'),
              );
            }
            return Spaced(
              gap: Space.betweenCards(MediaQuery.sizeOf(context).width),
              children: [for (final r in list) _ShopRow(shop: r, typeId: typeId)],
            );
          },
        ),
      ],
    );
  }
}

class _ShopRow extends ConsumerWidget {
  const _ShopRow({required this.shop, required this.typeId});
  final Restaurant shop;
  final String typeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = shop;
    final repo = ref.read(adminRepoProvider);
    return AppCard(
      onTap: () => context.go('/admin/shops/$typeId/${r.id}'),
      semanticLabel: r.name,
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
                  if (!r.isActive) const AppBadge(label: S.hidden, icon: AppIcons.visibilityOff),
                  if ((r.imageUrl ?? '').isEmpty) const AddPhotoBadge(),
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
  const ShopDetailPage({super.key, required this.typeId, this.shopId, this.tab, this.saved = false, this.add = false});
  final String typeId;

  /// Null for a new shop.
  final String? shopId;
  final String? tab;

  /// Just created: show "Add the first item".
  final bool saved;

  /// Open Add item at once (from "Add the first item").
  final bool add;

  @override
  ConsumerState<ShopDetailPage> createState() => _ShopDetailPageState();
}

class _ShopDetailPageState extends ConsumerState<ShopDetailPage> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this, initialIndex: _index);

  int get _index => widget.shopId == null || widget.tab == 'details' ? 1 : 0;

  @override
  void didUpdateWidget(ShopDetailPage old) {
    super.didUpdateWidget(old);
    if (_tabs.index != _index) _tabs.index = _index;
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String get _base => '/admin/shops/${widget.typeId}';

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
              message: S.notFound,
              actionLabel: typeName,
              onAction: () => context.go(_base),
            ),
        ],
      );
    }

    final title = isNew ? S.newShop : shop!.name;
    final nextSort = shops.fold<int>(0, (m, r) => r.sortOrder > m ? r.sortOrder : m) + 1;

    void onDone(String? id, {bool cancelled = false}) {
      _catalogChanged(ref);
      if (cancelled) {
        context.go(isNew ? _base : '$_base/${widget.shopId}');
      } else if (id == null) {
        context.go(_base);
      } else if (isNew) {
        // Back on this shop's type page, then the new shop's Details.
        final saved = shops.where((r) => r.id == id).firstOrNull;
        context.go('/admin/shops/${saved?.storeTypeId ?? widget.typeId}/$id?tab=details&saved=1');
      } else {
        final t = ref.read(adminRestaurantsProvider).value?.where((r) => r.id == id).firstOrNull?.storeTypeId;
        if (t != null && t != widget.typeId) context.go('/admin/shops/$t/$id?tab=details');
      }
    }

    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.saved && !isNew) ...[
          InfoBanner.success(
            text: S.shopSaved,
            icon: AppIcons.check,
            action: AppButton(
              label: S.addFirstItem,
              icon: AppIcons.add,
              onPressed: () => context.go('$_base/${widget.shopId}?tab=items&add=1'),
            ),
          ),
          const SizedBox(height: Space.l),
        ],
        FormWidth(
          child: ShopForm(
            key: ValueKey(widget.shopId ?? 'new'),
            restaurant: shop,
            typeId: widget.typeId == _noType ? null : widget.typeId,
            nextSort: nextSort,
            onDone: onDone,
          ),
        ),
      ],
    );

    return AdminPage(
      title: title,
      children: [
        Breadcrumbs(parts: [(S.shopsTitle, '/admin/shops'), (typeName, _base), (title, null)]),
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
              onTap: (i) => context.go('$_base/${widget.shopId}?tab=${i == 0 ? 'items' : 'details'}'),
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
              startAdding: widget.add,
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

class TypeForm extends ConsumerStatefulWidget {
  const TypeForm({super.key, this.type, required this.nextSort});
  final StoreType? type;
  final int nextSort;

  @override
  ConsumerState<TypeForm> createState() => TypeFormState();
}

class TypeFormState extends ConsumerState<TypeForm> {
  late final _name = TextEditingController(text: widget.type?.name ?? '');
  late String _icon = widget.type?.icon ?? 'storefront';
  late bool _active = widget.type?.isActive ?? true;
  String? _nameErr;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    setState(() => _nameErr = name.isEmpty ? S.required : null);
    if (_nameErr != null) return;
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
      await ref.read(adminRepoProvider).saveStoreType(widget.type?.id, {
        'name': name,
        'icon': _icon,
        'is_active': _active,
        if (widget.type == null) 'sort_order': widget.nextSort,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (!mounted) return;
      if (e.code == '23505') {
        setState(() => _nameErr = S.nameTaken);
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
    final yes = await AppDialog.confirm(
      context,
      title: S.deleteShopType,
      body: S.deleteShopTypeBody(t.name),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!yes || !mounted) return;
    try {
      await ref.read(adminRepoProvider).deleteStoreType(t.id);
      if (mounted) Navigator.of(context).pop(true);
    } on PostgrestException catch (e) {
      if (mounted) AppSnackbar.show(context, e.code == '23503' ? S.shopTypeInUse : S.somethingWrong);
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    }
  }

  @override
  Widget build(BuildContext context) => Spaced(
    gap: Space.fieldToField,
    children: [
      AppTextField(
        label: S.shopTypeName,
        hint: S.shopTypeNameHint,
        controller: _name,
        error: _nameErr,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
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
        label: S.active,
        helper: S.shopTypeActiveHelp,
        value: _active,
        onChanged: (v) => setState(() => _active = v),
      ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          if (widget.type != null) AppButton.text(label: S.deleteShopType, icon: AppIcons.delete, onPressed: _delete),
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

class ShopForm extends ConsumerStatefulWidget {
  const ShopForm({super.key, this.restaurant, this.typeId, this.nextSort = 1, required this.onDone});
  final Restaurant? restaurant;

  /// The type the new shop belongs to (already chosen from the type's page).
  final String? typeId;
  final int nextSort;

  /// Called after saving (with the shop's id), deleting or hiding (null),
  /// and Cancel (null).
  final void Function(String? savedId, {bool cancelled}) onDone;

  @override
  ConsumerState<ShopForm> createState() => ShopFormState();
}

class ShopFormState extends ConsumerState<ShopForm> {
  late final r = widget.restaurant;
  late final _name = TextEditingController(text: r?.name ?? '');
  late final _phone = TextEditingController(text: r?.phone ?? '');
  late final _eta = TextEditingController(text: '${r?.etaMinutes ?? 40}');
  late final _sort = TextEditingController(text: '${r?.sortOrder ?? widget.nextSort}');
  late String _opens = (r?.opensAt ?? '12:00').substring(0, 5);
  late String _closes = (r?.closesAt ?? '23:00').substring(0, 5);
  late bool _isOpen = r?.isOpen ?? true;
  late bool _isActive = r?.isActive ?? true;
  late String? _image = r?.imageUrl;
  late String? _typeId = r?.storeTypeId ?? widget.typeId;
  String? _typeErr;
  final _uploaded = <String>[];
  String? _nameErr, _etaErr, _phoneErr;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _eta, _sort]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final eta = int.tryParse(_eta.text);
    setState(() {
      _nameErr = _name.text.trim().isEmpty ? S.required : null;
      _etaErr = eta == null || eta <= 0 ? S.enterNumber : null;
      _phoneErr = _phone.text.trim().isNotEmpty && !isValidPhone(_phone.text) ? S.badContact : null;
      _typeErr = _typeId == null ? S.chooseShopType : null;
    });
    if (_nameErr != null || _etaErr != null || _phoneErr != null || _typeErr != null) return;
    setState(() => _busy = true);
    final repo = ref.read(adminRepoProvider);
    if (r != null) {
      final now = await repo.current('restaurants', r!.id, Restaurant.fromJson).catchError((_) => null);
      if (!mounted) return;
      if (!await okToSaveOver(context, r!.editFields, now?.editFields)) {
        setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
    }
    String? id;
    final ok = await runSave(context, () async {
      id = await repo.saveRestaurant(r?.id, {
        'name': _name.text.trim(),
        'store_type_id': _typeId,
        'phone': _phone.text.trim().isEmpty ? null : normalizePhone(_phone.text),
        'image_url': _image,
        'opens_at': _opens,
        'closes_at': _closes,
        'eta_minutes': eta,
        'is_open': _isOpen,
        'is_active': _isActive,
        'sort_order': int.tryParse(_sort.text) ?? 0,
      });
      // Delete replaced photos only after a successful save.
      if (r?.imageUrl != null && r!.imageUrl != _image) await repo.deleteImageByUrl(r!.imageUrl);
      for (final u in _uploaded) {
        if (u != _image) await repo.deleteImageByUrl(u);
      }
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) widget.onDone(id ?? r?.id);
  }

  Future<void> _delete() async {
    final repo = ref.read(adminRepoProvider);
    final hasOrders = await repo.restaurantHasOrders(r!.id);
    if (!mounted) return;
    if (hasOrders) {
      final hide = await AppDialog.confirm(
        context,
        title: S.deleteRestaurant,
        body: S.hasOrdersCantDelete,
        confirmLabel: S.hideFromApp,
      );
      if (hide && mounted) {
        final ok = await runSave(context, () => repo.saveRestaurant(r!.id, {'is_active': false}));
        if (ok && mounted) widget.onDone(null);
      }
      return;
    }
    final yes = await AppDialog.confirm(
      context,
      title: S.deleteRestaurant,
      body: S.deleteRestaurantBody(r!.name),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final ok = await runSave(context, () async {
      await repo.deleteRestaurant(r!.id);
      await repo.deleteImageByUrl(r!.imageUrl);
    });
    if (ok && mounted) widget.onDone(null);
  }

  @override
  Widget build(BuildContext context) {
    return Spaced(
      gap: Space.fieldToField,
      children: [
        AppTextField(
          label: S.name,
          controller: _name,
          error: _nameErr,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
        ),
        Builder(
          builder: (context) {
            final types = ref.watch(adminStoreTypesProvider).value ?? const <StoreType>[];
            if (_typeId == null && types.isNotEmpty && r == null) _typeId = types.first.id;
            return AppDropdown<String>(
              label: S.shopType,
              hint: S.chooseShopType,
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
              onChanged: (v) => setState(() {
                _typeId = v;
                _typeErr = null;
              }),
            );
          },
        ),
        AppTextField(
          label: S.restaurantPhone,
          controller: _phone,
          error: _phoneErr,
          optional: true,
          helper: S.restaurantPhoneHelp,
          hint: S.phoneHint,
          keyboardType: TextInputType.phone,
        ),
        PhotoField(
          url: _image,
          label: _name.text,
          onChanged: (u) => setState(() {
            if (u != null) _uploaded.add(u);
            _image = u;
          }),
        ),
        Row(
          children: [
            Expanded(
              child: TimeField(label: S.opensAt, value: _opens, onChanged: (v) => setState(() => _opens = v)),
            ),
            const SizedBox(width: Space.l),
            Expanded(
              child: TimeField(label: S.closesAt, value: _closes, onChanged: (v) => setState(() => _closes = v)),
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
        SwitchRow(
          label: S.openToday,
          helper: S.openTodayHelp,
          value: _isOpen,
          onChanged: (v) => setState(() => _isOpen = v),
        ),
        SwitchRow(
          label: S.showInApp,
          helper: S.showInAppHelp,
          value: _isActive,
          onChanged: (v) => setState(() => _isActive = v),
        ),
        const SizedBox(height: Space.s),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            if (r != null) AppButton.text(label: S.deleteRestaurant, icon: AppIcons.delete, onPressed: _delete),
            Wrap(
              spacing: Space.s,
              children: [
                AppButton.text(label: S.cancel, onPressed: () => widget.onDone(null, cancelled: true)),
                AppButton(label: S.save, loading: _busy, onPressed: _save),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
