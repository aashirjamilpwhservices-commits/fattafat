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
import '../widgets/store_banner.dart';
import '../widgets/money.dart';
import 'quantity.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'cart_view.dart';
import 'crumbs.dart';
import '../widgets/shop_image.dart';
import '../widgets/sliver_side_panel.dart';
import 'add_to_cart.dart';
import 'item_card.dart' show openItem, OldPrice;
import 'location_bar.dart' show openLocationPicker;
import '../data/find_repo.dart';
import '../data/location_repo.dart';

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

  Future<void> _add(MenuItem item) async {
    final r = widget.menu.restaurant;
    await addToCart(context, ref, item, restaurantId: r.id, restaurantName: r.name);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.menu.restaurant;
    final cart = ref.watch(cartProvider);
    final store = ref.watch(storeStatusProvider).value;
    // A shop that doesn't deliver to the saved location opens from a link, but Add is off (v2.0).
    final loc = ref.watch(deliveryLocationProvider);
    final near = ref.watch(nearbyShopsProvider).value;
    final outOfRange = loc != null && near != null && !near.containsKey(r.id);
    final canAdd = r.openNow && !outOfRange;
    final panelTop = Space.s + (isTouchPlatform(context) ? Sizes.touch : Sizes.breadcrumb) + Space.s;

    // How tall the cart panel gets with at most 2 items, and each notice it
    // may show (changed items, closed, minimum order, a second shop).
    final short = (store?.minOrder ?? 0) > cart.subtotal;
    final closed = store != null && !store.ordering.canOrder;
    final notices = [cart.hasChanges, closed, short, cart.shops.length > 1].where((x) => x).length;
    final panelNeeds = cart.isEmpty
        ? 0.0
        : Sizes.cartPanelFixed +
              math.min(cart.lines.length, 2) * Sizes.cartLineEstimate +
              notices * Sizes.noticeEstimate;

    return LayoutBuilder(
      builder: (context, c) {
        // The cart panel needs room for at least 2 full items beside the menu;
        // a window too low for that gets the phone layout with View cart.
        final wide = c.maxWidth >= Breakpoints.expanded && c.maxHeight - panelTop - Space.l >= panelNeeds;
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
                    if (outOfRange) ...[
                      const SizedBox(height: Space.l),
                      InfoBanner.warning(
                        text: S.shopNoDeliver,
                        icon: AppIcons.locationOn,
                        action: AppButton.text(
                          label: S.changeLocation,
                          onPressed: () => openLocationPicker(context, ref),
                        ),
                      ),
                    ],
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
                            inCart: cat == null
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
                              quantity: cart.quantityOf(item.id),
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
              ? const EmptyState(icon: AppIcons.cart, message: S.cartEmpty, helper: S.cartEmptyPanel)
              : const CartContents(header: [SectionHeader(title: S.cartTitle)]),
        );

        // Phones: the floating Call button, as on the other customer pages (PageScaffold).
        final shellBar = MediaQuery.sizeOf(context).width < Breakpoints.medium;
        final call = shellBar ? CallButtonScope.of(context) : null;
        final scroll = CustomScrollView(
          controller: _scroll,
          slivers: [
            if (wide)
              SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: side),
                sliver: SliverSidePanel(
                  panelWidth: Sizes.cartPanelWidth,
                  gap: Space.xl,
                  // Level with the shop's picture, under the breadcrumbs.
                  panelTop: panelTop,
                  stick: Space.l,
                  bottomRoom: Space.l,
                  menu: SliverMainAxisGroup(slivers: menuSlivers),
                  panel: AnimatedSize(
                    duration: Motion.of(context, Motion.normal),
                    curve: Motion.standard,
                    alignment: Alignment.topCenter,
                    child: cartPanel,
                  ),
                ),
              )
            else
              ...menuSlivers,
            if (footer != null) SliverFooter(footer: footer, gap: wide ? Space.betweenSections : 0),
            // Room under the last line so the Call button never covers it.
            if (call != null)
              SliverToBoxAdapter(
                child: ColoredBox(
                  color: footer != null ? AppColors.footer : Colors.transparent,
                  child: const SizedBox(height: Sizes.callFab + Space.m * 2),
                ),
              ),
          ],
        );
        if (call != null) {
          return Stack(
            children: [
              Positioned.fill(child: FocusTraversalGroup(child: scroll)),
              Positioned(
                right: insets.right,
                bottom: Space.m,
                child: SafeArea(top: false, child: call),
              ),
            ],
          );
        }

        // Phones get the order bar from the page frame; between phone and computer sizes
        // the shop page shows it here, under the menu.
        if (wide || shellBar || cart.isEmpty) return scroll;
        return Column(
          children: [
            Expanded(child: scroll),
            LayoutBuilder(
              builder: (context, c) {
                final insets = pageInsets(c.maxWidth, Sizes.readingMaxWidth + Space.xxxl, top: 0, bottom: 0);
                return Padding(
                  padding: EdgeInsets.fromLTRB(insets.left, Space.s, insets.right, Space.m),
                  child: const CartBar(),
                );
              },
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
    // Switched off by hand: no opening time anywhere, and the shop reads Closed
    // like its card on Home (v1.5 section 1).
    final offByHand = store?.ordering == Ordering.closedByHand;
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
                      OpenChip(open: r.openNow && !offByHand),
                      if (!offByHand)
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
        // The store's state comes first: closed, then no rider (v1.5 section 3).
        if (store != null && store!.ordering.closed) ...[
          const SizedBox(height: Space.l),
          OrderingBanner(status: store),
        ] else if (!r.openNow) ...[
          const SizedBox(height: Space.l),
          const InfoBanner(text: S.closedBrowseOnly, icon: AppIcons.schedule),
        ] else if (store?.ordering == Ordering.noRider) ...[
          const SizedBox(height: Space.l),
          OrderingBanner(status: store),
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
    final old = item.dealPrice;
    return Padding(
      padding: const EdgeInsets.all(Space.cardPadding),
      child: Row(
        children: [
          Expanded(
            // The name, price and photo open the item sheet.
            child: InkWell(
              borderRadius: Radii.inputAll,
              onTap: () => openItem(context, item.id),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: AppText.itemTitle.copyWith(color: muted ? AppColors.textMuted : AppColors.text),
                        ),
                        if (desc != null && desc.isNotEmpty)
                          Text(desc, style: AppText.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: Space.xs),
                        Wrap(
                          spacing: Space.s,
                          runSpacing: Space.s,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            PriceText(
                              item.price,
                              color: muted ? AppColors.textMuted : AppColors.text,
                              unit: item.unitLabel,
                            ),
                            if (old != null) OldPrice(old),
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
                ],
              ),
            ),
          ),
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

/// A category filter chip with how many of its items are in the cart.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({required this.name, required this.inCart, required this.selected, required this.onTap});
  final String name;
  final int inCart;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    showCheckmark: false,
    selected: selected,
    onSelected: (_) => onTap(),
    label: Semantics(
      label: S.inCartCount(name, inCart),
      excludeSemantics: true,
      child: Row(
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
