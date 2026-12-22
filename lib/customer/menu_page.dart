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
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/qty_stepper.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'cart_view.dart';
import '../widgets/shop_image.dart';
import 'add_to_cart.dart';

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
  final _footerKey = GlobalKey();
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

  Future<void> _add(MenuItem item) {
    final r = widget.menu.restaurant;
    return addToCart(context, ref, item, restaurantId: r.id, restaurantName: r.name);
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

        // Wide: menu and cart side by side in one scroll view, the cart pinned
        // while the menu scrolls, and the footer full width at the end.
        final left = wide ? 0.0 : side;
        final right = wide ? 0.0 : insets.right;
        final footer = FooterScope.of(context);
        final menuSlivers = <Widget>[
          SliverPadding(
            padding: EdgeInsets.fromLTRB(left, insets.top, right, 0),
            sliver: SliverToBoxAdapter(
              child: _Header(restaurant: r, store: store),
            ),
          ),
          if (_cats.length > 1)
            SliverPersistentHeader(
              pinned: true,
              delegate: _ChipBar(
                height: _chipBarHeight,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.only(left: left, right: right),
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
              padding: EdgeInsets.fromLTRB(left, Space.xl, right, 0),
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
          SliverToBoxAdapter(child: SizedBox(height: insets.bottom + (wide || footer != null ? 0 : Space.xxxl))),
        ];

        final cartPanel = AppCard(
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
        );

        final scroll = CustomScrollView(
          controller: _scroll,
          slivers: [
            if (wide)
              SliverPadding(
                padding: EdgeInsets.only(left: side, right: side + Sizes.cartPanelWidth + Space.xl),
                sliver: SliverMainAxisGroup(slivers: menuSlivers),
              )
            else
              ...menuSlivers,
            if (footer != null)
              SliverFooter(
                footer: KeyedSubtree(key: _footerKey, child: footer),
                gap: wide ? Space.betweenSections : 0,
              ),
          ],
        );

        if (wide) {
          return Stack(
            children: [
              Positioned.fill(child: scroll),
              Positioned(
                top: insets.top,
                right: side,
                width: Sizes.cartPanelWidth,
                child: _StickyPanel(
                  controller: _scroll,
                  footerKey: _footerKey,
                  maxHeight: c.maxHeight - insets.top * 2,
                  child: cartPanel,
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
        if ((r.imageUrl ?? '').isNotEmpty)
          FoodImage(
            url: r.imageUrl,
            semanticLabel: r.name,
            aspectRatio: Sizes.headerImageAspect,
            radius: Radii.card,
            greyed: !r.openNow,
          )
        else
          ShopImage(
            id: r.id,
            name: r.name,
            imageUrl: null,
            typeIcon: r.storeTypeIcon,
            height: MediaQuery.sizeOf(context).width < Breakpoints.medium ? Sizes.shopHeaderPhone : Sizes.shopHeaderMax,
            radius: Radii.card,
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
          // No photo: no image box at all, the text uses the full width.
          if ((item.imageUrl ?? '').isNotEmpty) ...[
            const SizedBox(width: Space.l),
            FoodImage.square(url: item.imageUrl, semanticLabel: item.name, greyed: muted),
          ],
        ],
      ),
    );
  }
}

class _ChipBar extends SliverPersistentHeaderDelegate {
  _ChipBar({required this.height, required this.child});
  final double height;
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

/// The cart beside the menu: stays in view while the menu scrolls, and moves
/// up with the page when the footer arrives, so it never covers it.
class _StickyPanel extends StatefulWidget {
  const _StickyPanel({required this.controller, required this.footerKey, required this.maxHeight, required this.child});
  final ScrollController controller;
  final GlobalKey footerKey;
  final double maxHeight;
  final Widget child;

  @override
  State<_StickyPanel> createState() => _StickyPanelState();
}

class _StickyPanelState extends State<_StickyPanel> {
  final _panel = GlobalKey();
  double _shift = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_update);
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void didUpdateWidget(_StickyPanel old) {
    super.didUpdateWidget(old);
    // The cart may have grown or shrunk.
    WidgetsBinding.instance.addPostFrameCallback((_) => _update());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_update);
    super.dispose();
  }

  void _update() {
    if (!mounted) return;
    final me = context.findRenderObject() as RenderBox?;
    final panel = _panel.currentContext?.findRenderObject() as RenderBox?;
    final footer = widget.footerKey.currentContext?.findRenderObject() as RenderBox?;
    var shift = 0.0;
    if (me != null && panel != null && footer != null && me.attached && footer.attached) {
      final top = me.localToGlobal(Offset.zero).dy;
      final footerTop = footer.localToGlobal(Offset.zero).dy;
      final overlap = top + panel.size.height + Space.betweenSections - footerTop;
      if (overlap > 0) shift = -overlap;
    }
    if (shift != _shift) setState(() => _shift = shift);
  }

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: Offset(0, _shift),
    child: ConstrainedBox(
      // A long cart scrolls inside the panel.
      constraints: BoxConstraints(maxHeight: widget.maxHeight > 0 ? widget.maxHeight : double.infinity),
      child: SingleChildScrollView(key: _panel, child: widget.child),
    ),
  );
}
