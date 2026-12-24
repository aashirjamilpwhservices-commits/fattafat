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
import '../widgets/breadcrumbs.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import 'quantity.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'cart_view.dart';
import 'crumbs.dart';
import '../widgets/shop_image.dart';
import 'add_to_cart.dart';

class MenuPage extends ConsumerWidget {
  const MenuPage({super.key, required this.restaurantId, this.category});
  final String restaurantId;

  /// The chosen category chip (`?c=`); null shows All.
  final String? category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(restaurantMenuProvider(restaurantId));
    if (async.hasValue) {
      final menu = async.requireValue;
      if (menu == null) {
        return PageScaffold(
          children: [
            EmptyState(
              icon: AppIcons.store,
              message: S.restaurantNotFound,
              actionLabel: S.goHome,
              onAction: () => context.go('/'),
            ),
          ],
        );
      }
      return _MenuView(menu: menu, category: category);
    }
    if (async.hasError) {
      return PageScaffold(children: [ErrorState(onRetry: () => ref.invalidate(restaurantMenuProvider(restaurantId)))]);
    }
    return const _MenuSkeleton();
  }
}

class _MenuView extends ConsumerStatefulWidget {
  const _MenuView({required this.menu, this.category});
  final RestaurantMenu menu;
  final String? category;

  @override
  ConsumerState<_MenuView> createState() => _MenuViewState();
}

class _MenuViewState extends ConsumerState<_MenuView> {
  final _scroll = ScrollController();
  final _chipKeys = <String, GlobalKey>{};
  final _headerKey = GlobalKey();
  final _footerKey = GlobalKey();

  static const _chipBarHeight = Sizes.touch + Space.m;
  static const _all = '';

  List<Category> get _cats => widget.menu.categories.where((c) => widget.menu.itemsIn(c.id).isNotEmpty).toList();

  /// The chosen category, or null for All (also when the address names one
  /// that no longer exists).
  String? get _active => _cats.any((c) => c.id == widget.category) ? widget.category : null;

  @override
  void didUpdateWidget(_MenuView old) {
    super.didUpdateWidget(old);
    if (old.category != widget.category) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _toListTop());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// After a chip change: the top of the list, with the chip row in view.
  void _toListTop() {
    if (!mounted || !_scroll.hasClients) return;
    final header = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    final listTop = header == null || !header.attached
        ? 0.0
        : header.size.height + (_scroll.offset + header.localToGlobal(Offset.zero).dy - _scrollTop());
    final target = math.min(_scroll.offset, math.max(0.0, listTop));
    if (target != _scroll.offset) _scroll.jumpTo(target);
    final chip = _chipKeys[_active ?? _all]?.currentContext;
    if (chip != null) Scrollable.ensureVisible(chip, alignment: 0.5, duration: Motion.of(context, Motion.normal));
  }

  double _scrollTop() {
    final box = context.findRenderObject() as RenderBox?;
    return box == null || !box.attached ? 0 : box.localToGlobal(Offset.zero).dy;
  }

  void _choose(String? id) {
    final r = widget.menu.restaurant;
    // Replace, so Back leaves the shop instead of stepping through chips.
    context.replace(Uri(path: '/r/${r.id}', queryParameters: id == null ? null : {'c': id}).toString());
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
            padding: EdgeInsets.fromLTRB(left, Space.s, right, Space.l),
            sliver: SliverToBoxAdapter(
              child: KeyedSubtree(
                key: _headerKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Breadcrumbs(
                      parts: [
                        Crumbs.home,
                        if (r.storeTypeId != null && (r.storeType ?? '').isNotEmpty)
                          Crumbs.type(r.storeTypeId!, r.storeType!),
                        (r.name, null),
                      ],
                    ),
                    const SizedBox(height: Space.s),
                    _Header(restaurant: r, store: store),
                  ],
                ),
              ),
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
                    for (final cat in [null, ..._cats])
                      Padding(
                        key: _chipKeys.putIfAbsent(cat?.id ?? _all, GlobalKey.new),
                        padding: const EdgeInsets.only(right: Space.s),
                        child: Center(
                          child: _CategoryChip(
                            name: cat?.name ?? S.allCategories,
                            inCart: cat == null || !cartHere
                                ? 0
                                : widget.menu.itemsIn(cat.id).fold(0, (a, m) => a + cart.quantityOf(m.id)),
                            selected: _active == cat?.id,
                            onTap: () => _choose(cat?.id),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (_cats.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(icon: AppIcons.shopType(r.storeTypeIcon), message: S.noMenu),
            ),
          for (final (i, cat) in _cats.where((c) => _active == null || c.id == _active).indexed)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(left, i == 0 ? Space.l : Space.xl, right, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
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
                              typeIcon: widget.menu.restaurant.storeTypeIcon,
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
              : CartContents(
                  panel: true,
                  header: [
                    const SectionHeader(title: S.cartTitle),
                    if (!cartHere) ...[
                      Text(S.startNewCartBody(cart.restaurantName ?? ''), style: AppText.bodySmall),
                      const SizedBox(height: Space.l),
                    ],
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
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;
    // The photo is a square beside the name: 128 px on computers, 88 on phones.
    final side = phone ? Sizes.shopPhotoPhone : Sizes.shopPhoto;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            ShopImage(
              id: r.id,
              name: r.name,
              imageUrl: r.imageUrl,
              typeIcon: r.storeTypeIcon,
              height: side,
              radius: Radii.card,
              greyed: !r.openNow,
            ),
            SizedBox(width: phone ? Space.l : Space.xl),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    container: true,
                    child: Text(r.name, style: phone ? AppText.title : AppText.headline),
                  ),
                  const SizedBox(height: Space.s),
                  Wrap(
                    spacing: Space.m,
                    runSpacing: Space.s,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OpenChip(open: r.openNow),
                      IconText(
                        icon: AppIcons.schedule,
                        text: S.hours(formatTimeOfDay(r.opensAt), formatTimeOfDay(r.closesAt)),
                      ),
                      IconText(icon: AppIcons.outForDelivery, text: S.aboutMinutes(r.etaMinutes)),
                    ],
                  ),
                ],
              ),
            ),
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

/// Name, description and price on the left, then the photo if there is one,
/// and Add (or the stepper) at the right, in the middle of the row's height.
/// Add and the stepper have the same height, so the row never moves.
class _ItemRow extends ConsumerWidget {
  const _ItemRow({
    required this.item,
    required this.quantity,
    required this.canAdd,
    required this.onAdd,
    this.typeIcon,
  });
  final MenuItem item;
  final int quantity;
  final bool canAdd;
  final VoidCallback onAdd;
  final String? typeIcon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = item.isAvailable;
    final muted = !available || !canAdd;
    final desc = item.description?.trim();
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;
    return Padding(
      padding: const EdgeInsets.all(Space.cardPadding),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: AppText.itemTitle.copyWith(color: muted ? AppColors.textMuted : AppColors.text)),
                if (desc != null && desc.isNotEmpty)
                  Text(desc, style: AppText.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: Space.xs),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PriceText(item.price, color: muted ? AppColors.textMuted : AppColors.text, unit: item.unitLabel),
                    if (!available) const AppBadge(label: S.unavailable),
                  ],
                ),
              ],
            ),
          ),
          // No photo: no image box at all, the text uses the full width.
          if ((item.imageUrl ?? '').isNotEmpty) ...[
            const SizedBox(width: Space.m),
            FoodImage.square(
              url: item.imageUrl,
              semanticLabel: item.name,
              greyed: muted,
              typeIcon: typeIcon,
              size: phone ? Sizes.menuItemImagePhone : Sizes.menuItemImage,
            ),
          ],
          const SizedBox(width: Space.m),
          if (quantity > 0 && available)
            CartStepper(id: item.id, name: item.name, quantity: quantity, enabled: canAdd)
          else
            AppButton.tonal(
              label: S.add,
              icon: AppIcons.add,
              size: AppButtonSize.small,
              semanticLabel: S.addItem(item.name),
              onPressed: available && canAdd ? onAdd : null,
            ),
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
      // A thin line only while the row is stuck at the top.
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: overlapsContent || shrinkOffset > 0 ? const Border(bottom: BorderSide(color: AppColors.divider)) : null,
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
      Row(
        children: [
          Skeleton.box(width: Sizes.shopPhoto, height: Sizes.shopPhoto),
          SizedBox(width: Space.xl),
          Expanded(child: SkeletonLines(lines: 2)),
        ],
      ),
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

/// The cart beside the menu: stays in view while the menu scrolls. Its
/// height always ends above the footer, so it never covers it and the bill
/// and Checkout at its bottom stay visible; only the item list scrolls.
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
  /// Below this the panel stops shrinking and moves up with the page.
  static const _minHeight = 360.0;
  double _height = double.infinity;
  double _shift = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_later);
    _later();
  }

  @override
  void didUpdateWidget(_StickyPanel old) {
    super.didUpdateWidget(old);
    _later();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_later);
    super.dispose();
  }

  /// Measures after the next frame: a scroll changes the offset before the
  /// page is laid out again, so measuring at once would use old positions.
  void _later() {
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      _update();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  bool _pending = false;

  void _update() {
    if (!mounted) return;
    final me = context.findRenderObject() as RenderBox?;
    final footer = widget.footerKey.currentContext?.findRenderObject() as RenderBox?;
    var room = widget.maxHeight > 0 ? widget.maxHeight : double.infinity;
    if (me != null && me.attached && footer != null && footer.attached) {
      final top = me.localToGlobal(Offset.zero).dy - _shift;
      final footerTop = footer.localToGlobal(Offset.zero).dy;
      room = math.min(room, footerTop - top - Space.betweenSections);
    }
    final min = math.min(_minHeight, widget.maxHeight > 0 ? widget.maxHeight : _minHeight);
    final height = math.max(room, min);
    final shift = room < min ? room - min : 0.0;
    if (height != _height || shift != _shift) {
      setState(() {
        _height = height;
        _shift = shift;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Transform.translate(
    offset: Offset(0, _shift),
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: _height),
      child: widget.child,
    ),
  );
}

/// A category filter chip with how many of its items are in the cart.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.name, required this.inCart, required this.selected, required this.onTap});
  final String name;
  final int inCart;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: S.inCartCount(name, inCart),
    excludeSemantics: true,
    selected: selected,
    button: true,
    onTap: onTap,
    child: ChoiceChip(
      showCheckmark: false,
      selected: selected,
      onSelected: (_) => onTap(),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(name),
          if (inCart > 0) ...[
            const SizedBox(width: Space.s),
            Container(
              constraints: const BoxConstraints(minWidth: Space.l + Space.xs),
              padding: const EdgeInsets.symmetric(horizontal: Space.xs + 2),
              decoration: BoxDecoration(
                color: selected ? AppColors.surface : AppColors.primary,
                borderRadius: Radii.pillAll,
              ),
              child: Text(
                '$inCart',
                textAlign: TextAlign.center,
                style: AppText.tabular(AppText.caption)
                    .copyWith(color: selected ? AppColors.primary : AppColors.onPrimary, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}
