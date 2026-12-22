import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/qty_stepper.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'cart_view.dart';

class MenuPage extends ConsumerWidget {
  const MenuPage({super.key, required this.restaurantId});
  final String restaurantId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(restaurantMenuProvider(restaurantId));
    if (async.hasValue) {
      final menu = async.requireValue;
      if (menu == null) {
        return PageScaffold(
          children: [
            EmptyState(
              icon: AppIcons.restaurant,
              message: S.restaurantNotFound,
              actionLabel: S.goHome,
              onAction: () => context.go('/'),
            ),
          ],
        );
      }
      return _MenuView(menu: menu);
    }
    if (async.hasError) {
      return PageScaffold(children: [ErrorState(onRetry: () => ref.invalidate(restaurantMenuProvider(restaurantId)))]);
    }
    return const _MenuSkeleton();
  }
}

class _MenuView extends ConsumerStatefulWidget {
  const _MenuView({required this.menu});
  final RestaurantMenu menu;

  @override
  ConsumerState<_MenuView> createState() => _MenuViewState();
}

class _MenuViewState extends ConsumerState<_MenuView> {
  final _scroll = ScrollController();
  late final _keys = {for (final c in widget.menu.categories) c.id: GlobalKey()};
  final _chipKeys = <String, GlobalKey>{};
  String? _active;
  bool _jumping = false;

  static const _chipBarHeight = Sizes.touch + Space.l;

  List<Category> get _cats => widget.menu.categories.where((c) => widget.menu.itemsIn(c.id).isNotEmpty).toList();

  @override
  void initState() {
    super.initState();
    _active = _cats.firstOrNull?.id;
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_jumping) return;
    String? current = _cats.firstOrNull?.id;
    for (final c in _cats) {
      final ctx = _keys[c.id]?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y <= _chipBarHeight * 3) current = c.id;
    }
    if (current != _active) {
      setState(() => _active = current);
      final chip = _chipKeys[current]?.currentContext;
      if (chip != null) {
        Scrollable.ensureVisible(chip, alignment: 0.5, duration: Motion.of(context, Motion.normal));
      }
    }
  }

  Future<void> _jumpTo(String id) async {
    final ctx = _keys[id]?.currentContext;
    setState(() => _active = id);
    if (ctx == null) return;
    _jumping = true;
    await Scrollable.ensureVisible(
      ctx,
      duration: Motion.of(context, Motion.slow),
      curve: Motion.standard,
      alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      alignment: 0,
    );
    // Leave room for the pinned chip bar.
    final target = math.max(0.0, _scroll.offset - _chipBarHeight - Space.s);
    _scroll.jumpTo(target);
    _jumping = false;
  }

  Future<void> _add(MenuItem item) async {
    final r = widget.menu.restaurant;
    final n = ref.read(cartProvider.notifier);
    if (n.conflictsWith(r.id)) {
      final other = ref.read(cartProvider).restaurantName ?? '';
      final start = await AppDialog.confirm(
        context,
        title: S.startNewCartTitle,
        body: S.startNewCartBody(other),
        confirmLabel: S.startNewCart,
        cancelLabel: S.keepCart,
      );
      if (!start) return;
    }
    n.add(item, restaurantId: r.id, restaurantName: r.name);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.expanded;
    final r = widget.menu.restaurant;
    final cart = ref.watch(cartProvider);
    final cartHere = cart.restaurantId == r.id && !cart.isEmpty;
    final store = ref.watch(storeStatusProvider).value;
    final canAdd = r.openNow;

    return LayoutBuilder(
      builder: (context, c) {
        final contentWidth = wide ? c.maxWidth - Sizes.cartPanelWidth - Space.xl : c.maxWidth;
        final maxW = wide
            ? Sizes.customerMaxWidth - Sizes.cartPanelWidth - Space.xl
            : Sizes.readingMaxWidth + Space.xxxl;
        final insets = pageInsets(contentWidth, maxW);
        final side = wide ? pageInsets(c.maxWidth, Sizes.customerMaxWidth).left : insets.left;

        final scroll = CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, insets.top, wide ? Space.xl : insets.right, 0),
              sliver: SliverToBoxAdapter(
                child: _Header(restaurant: r, store: store),
              ),
            ),
            if (_cats.length > 1)
              SliverPersistentHeader(
                pinned: true,
                delegate: _ChipBar(
                  height: _chipBarHeight,
                  padding: EdgeInsets.only(left: side, right: wide ? Space.xl : insets.right),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.only(left: side, right: wide ? Space.xl : insets.right),
                    children: [
                      for (final cat in _cats) ...[
                        Padding(
                          key: _chipKeys.putIfAbsent(cat.id, GlobalKey.new),
                          padding: const EdgeInsets.only(right: Space.s),
                          child: Center(
                            child: ChoiceChip(
                              label: Text(cat.name),
                              selected: _active == cat.id,
                              showCheckmark: false,
                              onSelected: (_) => _jumpTo(cat.id),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            if (_cats.isEmpty)
              const SliverToBoxAdapter(
                child: EmptyState(icon: AppIcons.menuBook, message: S.noMenu),
              ),
            for (final cat in _cats)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, Space.xl, wide ? Space.xl : insets.right, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    key: _keys[cat.id],
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SectionHeader(title: cat.name),
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: Column(
                          children: [
                            for (final (i, item) in widget.menu.itemsIn(cat.id).indexed) ...[
                              if (i > 0) const Divider(),
                              _ItemRow(
                                item: item,
                                quantity: cartHere ? cart.quantityOf(item.id) : 0,
                                canAdd: canAdd,
                                onAdd: () => _add(item),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            SliverToBoxAdapter(child: SizedBox(height: insets.bottom + (wide ? 0 : Space.xxxl))),
          ],
        );

        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: scroll),
              SizedBox(
                width: Sizes.cartPanelWidth + side,
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(0, insets.top, side, insets.bottom),
                  child: AppCard(
                    child: cart.isEmpty
                        ? const EmptyState(icon: AppIcons.cart, message: S.cartEmpty)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader(title: S.cartTitle),
                              if (!cartHere) ...[
                                Text(S.startNewCartBody(cart.restaurantName ?? ''), style: AppText.bodySmall),
                                const SizedBox(height: Space.l),
                              ],
                              const CartContents(),
                            ],
                          ),
                  ),
                ),
              ),
            ],
          );
        }

        return Column(
          children: [
            Expanded(child: scroll),
            if (!cart.isEmpty)
              StickyBottomBar(
                maxWidth: Sizes.readingMaxWidth + Space.xxxl,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        S.itemsAndTotal(cart.count, formatPrice(cart.subtotal)),
                        style: AppText.tabular(AppText.itemTitle),
                      ),
                    ),
                    const SizedBox(width: Space.m),
                    AppButton(
                      label: S.viewCart,
                      icon: AppIcons.cart,
                      large: true,
                      onPressed: () => context.go('/cart'),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.restaurant, required this.store});
  final RestaurantSummary restaurant;
  final StoreStatus? store;

  @override
  Widget build(BuildContext context) {
    final r = restaurant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FoodImage(
          url: r.imageUrl,
          semanticLabel: r.name,
          aspectRatio: Sizes.headerImageAspect,
          radius: Radii.card,
          greyed: !r.openNow,
        ),
        const SizedBox(height: Space.l),
        Semantics(header: true, container: true, child: Text(r.name, style: AppText.headline)),
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.m,
          runSpacing: Space.s,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OpenChip(open: r.openNow),
            IconText(icon: AppIcons.schedule, text: S.hours(formatTimeOfDay(r.opensAt), formatTimeOfDay(r.closesAt))),
            IconText(icon: AppIcons.outForDelivery, text: S.aboutMinutes(r.etaMinutes)),
          ],
        ),
        if (!r.openNow) ...[
          const SizedBox(height: Space.l),
          const InfoBanner(text: S.closedBrowseOnly, icon: AppIcons.schedule),
        ] else if (store != null && !store!.openNow) ...[
          const SizedBox(height: Space.l),
          InfoBanner(
            text: S.errStoreClosed(formatTimeOfDay(store!.opensAt), formatTimeOfDay(store!.closesAt)),
            icon: AppIcons.schedule,
          ),
        ],
      ],
    );
  }
}

class _ItemRow extends ConsumerWidget {
  const _ItemRow({required this.item, required this.quantity, required this.canAdd, required this.onAdd});
  final MenuItem item;
  final int quantity;
  final bool canAdd;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = item.isAvailable;
    final muted = !available || !canAdd;
    final desc = item.description?.trim();
    return Padding(
      padding: const EdgeInsets.all(Space.cardPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: AppText.itemTitle.copyWith(color: muted ? AppColors.textMuted : AppColors.text)),
                if (desc != null && desc.isNotEmpty)
                  Text(desc, style: AppText.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: Space.s),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PriceText(item.price, color: muted ? AppColors.textMuted : AppColors.text, unit: item.unitLabel),
                    if (!available) const AppBadge(label: S.unavailable),
                  ],
                ),
                const SizedBox(height: Space.m),
                if (quantity > 0 && available)
                  QtyStepper(
                    quantity: quantity,
                    itemName: item.name,
                    enabled: canAdd,
                    onChanged: (q) => ref.read(cartProvider.notifier).setQuantity(item.id, q),
                    onRemove: () => removeWithUndo(context, ref, item.id),
                  )
                else
                  AppButton.tonal(
                    label: S.add,
                    icon: AppIcons.add,
                    semanticLabel: S.addItem(item.name),
                    onPressed: available && canAdd ? onAdd : null,
                  ),
              ],
            ),
          ),
          const SizedBox(width: Space.l),
          FoodImage.square(url: item.imageUrl, semanticLabel: item.name, greyed: muted),
        ],
      ),
    );
  }
}

class _ChipBar extends SliverPersistentHeaderDelegate {
  _ChipBar({required this.height, required this.padding, required this.child});
  final double height;
  final EdgeInsets padding;
  final Widget child;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Semantics(
    label: S.categories,
    container: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: overlapsContent || shrinkOffset > 0 ? Shadows.soft : null,
      ),
      child: child,
    ),
  );

  @override
  bool shouldRebuild(covariant _ChipBar old) => true;
}

class _MenuSkeleton extends StatelessWidget {
  const _MenuSkeleton();

  @override
  Widget build(BuildContext context) => const PageScaffold(
    maxWidth: Sizes.readingMaxWidth + Space.xxxl,
    children: [
      SkeletonImage(aspectRatio: Sizes.headerImageAspect),
      SizedBox(height: Space.l),
      SkeletonLines(lines: 2),
      SizedBox(height: Space.betweenSections),
      AppCard(
        child: Row(
          children: [
            Expanded(child: SkeletonLines(lines: 3)),
            SizedBox(width: Space.l),
            Skeleton.box(width: Sizes.menuItemImage, height: Sizes.menuItemImage),
          ],
        ),
      ),
      SizedBox(height: Space.m),
      AppCard(
        child: Row(
          children: [
            Expanded(child: SkeletonLines(lines: 3)),
            SizedBox(width: Space.l),
            Skeleton.box(width: Sizes.menuItemImage, height: Sizes.menuItemImage),
          ],
        ),
      ),
    ],
  );
}
