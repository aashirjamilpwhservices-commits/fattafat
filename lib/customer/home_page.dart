import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/boot.dart';
import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/account_repo.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/shop_image.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'add_to_cart.dart';
import 'location_bar.dart';

/// Home: hero, active order, how it works, shop types, search, picks, shops.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key, this.section});

  /// `shops` or `how`: scroll there once the page is built (footer links).
  final String? section;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final _scroll = ScrollController();
  final _shopsKey = GlobalKey();
  final _howKey = GlobalKey();
  final _search = TextEditingController();
  String? _type;
  String? _pending;
  bool _handedOver = false;

  @override
  void initState() {
    super.initState();
    _pending = widget.section;
  }

  @override
  void didUpdateWidget(HomePage old) {
    super.didUpdateWidget(old);
    if (widget.section != old.section) _pending = widget.section;
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Scrolls a section into view. Sections far down the page are built only
  /// when near the screen, so step down until it exists, then reveal it.
  void _goTo(GlobalKey key, [int tries = 0]) {
    if (!mounted) return;
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx, duration: Motion.of(context, Motion.slow), curve: Motion.standard);
      return;
    }
    if (tries >= 20 || !_scroll.hasClients) return;
    final pos = _scroll.position;
    _scroll.jumpTo(math.min(pos.maxScrollExtent, pos.pixels + pos.viewportDimension));
    WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(key, tries + 1));
  }

  void _scrollToPending() {
    final key = switch (_pending) {
      'shops' => _shopsKey,
      'how' => _howKey,
      _ => null,
    };
    if (key == null) return;
    _pending = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _goTo(key));
  }

  Future<void> _findFood() async {
    if (ref.read(deliveryLocationProvider) == null) {
      final l = await openLocationPicker(context, ref);
      if (l == null || !mounted) return;
    }
    _goTo(_shopsKey);
  }

  /// Replaces the HTML first screen once the shops are drawn, then does what
  /// the customer tapped there before Flutter was ready.
  void _handOver() {
    if (!mounted) return;
    firstScreenDone();
    final tap = takePendingTap();
    if (tap == null) return;
    if (tap.startsWith('/')) {
      context.go(tap);
    } else if (tap == 'action:location') {
      openLocationPicker(context, ref);
    } else if (tap == 'action:find') {
      _findFood();
    } else if (tap.startsWith('type:')) {
      setState(() => _type = tap.substring(5));
    }
  }

  Future<void> _reload() async {
    ref.invalidate(storeStatusProvider);
    ref.invalidate(restaurantsProvider);
    ref.invalidate(shopItemsProvider);
    await ref.read(restaurantsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(storeStatusProvider).value;
    final restaurants = ref.watch(restaurantsProvider);
    final items = ref.watch(shopItemsProvider).value ?? const <ShopItem>[];
    final orders = ref.watch(myOrdersProvider).value ?? const <Order>[];
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < Breakpoints.expanded;

    final all = restaurants.value ?? const <RestaurantSummary>[];
    final types = <String, ({String name, String? icon})>{
      for (final r in all)
        if (r.storeTypeId != null) r.storeTypeId!: (name: r.storeType ?? '', icon: r.storeTypeIcon),
    };
    final type = types.containsKey(_type) ? _type : null;
    final shops = type == null ? all : all.where((r) => r.storeTypeId == type).toList();
    final byId = {for (final r in all) r.id: r};
    final visibleItems = [
      for (final i in items)
        if (byId[i.restaurantId] case final r? when type == null || r.storeTypeId == type) i,
    ];
    final picks = [
      for (final i in visibleItems)
        if (i.item.isFeatured && i.item.isAvailable) i,
    ];

    final active = [
      for (final o in orders)
        if (!o.status.isFinished) o,
    ];
    final lastDelivered = active.isNotEmpty
        ? null
        : orders.where((o) => o.status == OrderStatus.delivered && byId.containsKey(o.restaurantId)).firstOrNull;

    final hero = _Hero(status: status, onFindFood: _findFood);
    final activeCards = <Widget>[
      for (final o in active) _ActiveOrderCard(order: o),
      if (lastDelivered != null) _OrderAgainCard(order: lastDelivered),
    ];
    final how = KeyedSubtree(
      key: _howKey,
      child: _HowItWorks(compact: compact),
    );
    final typeChips = types.length > 1
        ? _TypeChips(types: types, selected: type, compact: compact, onSelected: (t) => setState(() => _type = t))
        : null;
    final search = _HomeSearch(
      store: status,
      controller: _search,
      shops: shops,
      items: visibleItems,
      byId: byId,
      onChanged: () => setState(() {}),
    );
    final pickRow = picks.isEmpty ? null : _Picks(picks: picks, byId: byId, storeOpen: status?.openNow ?? true);
    final shopList = KeyedSubtree(
      key: _shopsKey,
      child: _ShopSections(async: restaurants, shops: shops, onRetry: _reload, typeName: types[type]?.name),
    );

    // A returning customer who signed in is greeted by first name.
    final signedIn = ref.watch(accountProvider.select((a) => a.signedIn));
    final first = signedIn ? SavedDetails.load().name.trim().split(RegExp(r'\s+')).first : '';
    final greeting = first.isEmpty
        ? null
        : Semantics(header: true, child: Text(S.welcomeBack(first), style: AppText.title));

    final sections = compact
        ? <Widget>[?greeting, hero, ...activeCards, ?typeChips, search, ?pickRow, shopList, how]
        : <Widget>[?greeting, ...activeCards, hero, how, ?typeChips, search, ?pickRow, shopList];

    if (_pending != null && restaurants.hasValue) _scrollToPending();
    if (!_handedOver && (restaurants.hasValue || restaurants.hasError)) {
      _handedOver = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _handOver());
    }

    return PageScaffold(
      controller: _scroll,
      onRefresh: _reload,
      children: [
        for (final (i, s) in sections.indexed) ...[
          if (i > 0) SizedBox(height: identical(s, how) && !compact ? Space.xl : Space.betweenSections),
          s,
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- Hero

class _Hero extends StatelessWidget {
  const _Hero({required this.status, required this.onFindFood});
  final StoreStatus? status;
  final VoidCallback onFindFood;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.expanded;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (status != null) _StatusPill(status: status!),
        SizedBox(height: wide ? Space.xl : Space.l),
        Semantics(header: true, container: true, child: Text(S.heroTitle, style: AppText.hero(width))),
        SizedBox(height: wide ? Space.m : Space.s),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth - Space.xxxl),
          child: Text(
            // When closed, the owner's own closed message takes the tagline's place.
            status != null && !status!.openNow && status!.closedMessage.trim().isNotEmpty
                ? status!.closedMessage.trim()
                : S.heroText,
            style: (wide ? AppText.body : AppText.bodySmall).copyWith(color: AppColors.onPrimary),
          ),
        ),
        SizedBox(height: wide ? Space.xl : Space.l),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth - Space.xl),
          child: _FindFoodBar(onFindFood: onFindFood),
        ),
      ],
    );
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.all(Radius.circular(Radii.hero)),
      ),
      padding: EdgeInsets.all(wide ? Space.xxxl : Space.l),
      child: wide
          ? Row(
              children: [
                Expanded(flex: 11, child: text),
                const SizedBox(width: Space.xl),
                const Expanded(flex: 9, child: _Mosaic(compact: false)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                text,
                const SizedBox(height: Space.l),
                const _Mosaic(compact: true),
              ],
            ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final StoreStatus status;

  @override
  Widget build(BuildContext context) {
    final open = status.openNow;
    final allDay = status.opensAt == status.closesAt;
    final opens = formatTimeOfDay(status.opensAt);
    final label = open ? (allDay ? S.openNow : S.heroOpen(formatTimeOfDay(status.closesAt))) : S.heroClosed(opens);
    final fg = open ? AppColors.deliveredFg : AppColors.text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.xs + 2),
      decoration: const BoxDecoration(color: AppColors.surface, borderRadius: Radii.pillAll),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.schedule, fill: 1, size: Sizes.iconSmall - 4, color: fg),
          const SizedBox(width: Space.s),
          Flexible(
            child: Text(label, style: AppText.caption.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}

/// "Set your location" with Find food, in a white pill.
class _FindFoodBar extends ConsumerWidget {
  const _FindFoodBar({required this.onFindFood});
  final VoidCallback onFindFood;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(deliveryLocationProvider);
    final line = loc == null ? null : locationStatusLine(ref);
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final title = loc == null ? (narrow ? S.setLocationMid : S.setYourLocation) : placeName(loc);
    return Container(
      constraints: const BoxConstraints(minHeight: Sizes.touch + Space.s),
      decoration: const BoxDecoration(color: AppColors.surface, borderRadius: Radii.pillAll),
      padding: const EdgeInsets.all(Space.xs),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              label: loc == null ? S.setYourLocation : '${S.deliverToPlace(title)}${line == null ? '' : ', $line'}',
              onTap: () => openLocationPicker(context, ref),
              excludeSemantics: true,
              child: InkWell(
                borderRadius: Radii.pillAll,
                onTap: () => openLocationPicker(context, ref),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Sizes.touch),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.m),
                    child: Row(
                      children: [
                        const Icon(AppIcons.locationOn, color: AppColors.primary, size: Sizes.iconSmall),
                        const SizedBox(width: Space.s),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                style: loc == null ? AppText.body.copyWith(color: AppColors.textMuted) : AppText.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (line != null)
                                Text(line, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          AppButton(label: S.findFood, onPressed: onFindFood),
        ],
      ),
    );
  }
}

/// Rounded tiles with large filled symbols. They appear one after another
/// once (under 600 ms); with reduced motion they are simply there.
class _Mosaic extends StatefulWidget {
  const _Mosaic({required this.compact});
  final bool compact;

  @override
  State<_Mosaic> createState() => _MosaicState();
}

class _MosaicState extends State<_Mosaic> with SingleTickerProviderStateMixin {
  static const _total = Duration(milliseconds: 540);
  static const _step = 0.12;
  late final _c = AnimationController(vsync: this, duration: _total);

  // Background and symbol colors, in the order of AppIcons.heroTiles.
  static const _colors = [
    (AppColors.accent, AppColors.onAccent),
    (AppColors.surface, AppColors.primary),
    (AppColors.primaryPressed, AppColors.onPrimary),
    (AppColors.primaryPressed, AppColors.onPrimary),
    (AppColors.primaryContainer, AppColors.primaryPressed),
    (AppColors.accent, AppColors.onAccent),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status == AnimationStatus.dismissed) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _c.value = 1;
      } else {
        _c.forward();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _tile(int i, {int flex = 1}) {
    final (bg, fg) = _colors[i];
    final start = i * _step;
    final anim = CurvedAnimation(
      parent: _c,
      curve: Interval(start, (start + 0.4).clamp(0.0, 1.0), curve: Motion.standard),
    );
    final h = widget.compact ? Sizes.heroTilePhone : Sizes.heroTile;
    return Expanded(
      flex: flex,
      child: FadeTransition(
        opacity: anim,
        child: ScaleTransition(
          scale: Tween(begin: 0.85, end: 1.0).animate(anim),
          child: Container(
            height: h,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(widget.compact ? Radii.input : Radii.tile),
            ),
            child: Icon(
              AppIcons.heroTiles[i],
              fill: 1,
              color: fg,
              size: widget.compact ? Sizes.heroTileIconPhone : Sizes.heroTileIcon,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(width: Space.m, height: Space.m);
    return ExcludeSemantics(
      child: widget.compact
          ? (MediaQuery.sizeOf(context).width >= Breakpoints.medium
                // Tablets: all six tiles in one row instead of three stretched ones.
                ? Row(
                    children: [
                      for (var i = 0; i < AppIcons.heroTiles.length; i++) ...[if (i > 0) gap, _tile(i)],
                    ],
                  )
                : Row(children: [_tile(0), gap, _tile(1, flex: 2), gap, _tile(2)]))
          : Column(
              children: [
                Row(children: [_tile(0), gap, _tile(1, flex: 2), gap, _tile(2)]),
                gap,
                Row(children: [_tile(3), gap, _tile(4), gap, _tile(5, flex: 2)]),
              ],
            ),
    );
  }
}

// ---------------------------------------------------------------- Orders

class _ActiveOrderCard extends StatelessWidget {
  const _ActiveOrderCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    return AppCard(
      color: AppColors.primaryContainer,
      borderColor: AppColors.primaryContainer,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${S.activeOrder} ${o.orderNumber}', style: AppText.itemTitle),
                const SizedBox(height: Space.xs),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusChip(status: o.status),
                    Text(o.restaurantName, style: AppText.bodySmall),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: Space.m),
          AppButton(
            label: S.track,
            semanticLabel: '${S.track} ${o.orderNumber}',
            onPressed: () => context.go('/order/${o.id}'),
          ),
        ],
      ),
    );
  }
}

class _OrderAgainCard extends ConsumerWidget {
  const _OrderAgainCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppCard(
    child: Row(
      children: [
        const Icon(AppIcons.repeat, color: AppColors.primary),
        const SizedBox(width: Space.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(S.orderAgainFrom(order.restaurantName), style: AppText.itemTitle),
              Text(
                order.items.map((i) => S.qtyName(i.quantity, i.name)).join(', '),
                style: AppText.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: Space.m),
        AppButton.tonal(label: S.orderAgain, onPressed: () => orderAgain(context, ref, order)),
      ],
    ),
  );
}

// ---------------------------------------------------------------- How it works

class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const steps = [
      (AppIcons.pickFood, S.step1, S.step1Help, AppColors.primaryContainer, AppColors.primary),
      (AppIcons.call, S.step2, S.step2Help, AppColors.accent, AppColors.onAccent),
      (AppIcons.cash, S.step3, S.step3Help, AppColors.primaryContainer, AppColors.primary),
    ];
    final tiles = [
      for (final (icon, title, help, bg, fg) in steps)
        Container(
          padding: const EdgeInsets.all(Space.l),
          decoration: const BoxDecoration(color: AppColors.surfaceDim, borderRadius: Radii.cardAll),
          child: Row(
            children: [
              Container(
                width: Sizes.stepIcon,
                height: Sizes.stepIcon,
                decoration: BoxDecoration(color: bg, borderRadius: Radii.inputAll),
                child: Icon(icon, color: fg, size: Sizes.iconSmall),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.label),
                    Text(help, style: AppText.caption),
                  ],
                ),
              ),
            ],
          ),
        ),
    ];
    return Semantics(
      container: true,
      label: S.howItWorks,
      explicitChildNodes: true,
      child: compact
          ? Spaced(gap: Space.m, children: tiles)
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, t) in tiles.indexed) ...[
                    if (i > 0) const SizedBox(width: Space.l),
                    Expanded(child: t),
                  ],
                ],
              ),
            ),
    );
  }
}

// ---------------------------------------------------------------- Types

class _TypeChips extends StatelessWidget {
  const _TypeChips({required this.types, required this.selected, required this.compact, required this.onSelected});
  final Map<String, ({String name, String? icon})> types;
  final String? selected;
  final bool compact;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget chip(String? id, String label, IconData icon) => ChoiceChip(
      avatar: Icon(icon, size: Sizes.iconSmall - 2),
      label: Text(label),
      selected: selected == id,
      showCheckmark: false,
      onSelected: (_) => onSelected(id),
    );
    final chips = [
      chip(null, S.allTypes, AppIcons.grid),
      for (final e in types.entries) chip(e.key, e.value.name, AppIcons.shopType(e.value.icon)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: S.whatDoYouNeed),
        if (compact)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final (i, c) in chips.indexed) ...[if (i > 0) const SizedBox(width: Space.s), c],
              ],
            ),
          )
        else
          Wrap(spacing: Space.s, runSpacing: Space.s, children: chips),
      ],
    );
  }
}

// ---------------------------------------------------------------- Search

class _HomeSearch extends StatelessWidget {
  const _HomeSearch({
    required this.controller,
    required this.shops,
    required this.items,
    required this.byId,
    required this.onChanged,
    this.store,
  });
  final TextEditingController controller;
  final List<RestaurantSummary> shops;
  final List<ShopItem> items;
  final Map<String, RestaurantSummary> byId;
  final VoidCallback onChanged;
  final StoreStatus? store;

  @override
  Widget build(BuildContext context) {
    final q = controller.text.trim().toLowerCase();
    final shopHits = q.isEmpty
        ? const <RestaurantSummary>[]
        : shops.where((r) => r.name.toLowerCase().contains(q)).take(5).toList();
    final itemHits = q.isEmpty
        ? const <ShopItem>[]
        : items.where((i) => i.item.name.toLowerCase().contains(q)).take(8).toList();

    Widget row({
      required Widget leading,
      required String title,
      required String subtitle,
      required String to,
      Widget? trailing,
    }) => InkWell(
      onTap: () => context.go(to),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touch + Space.l),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.s),
          child: Row(
            children: [
              leading,
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: AppText.itemTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(subtitle, style: AppText.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              ?trailing,
              const SizedBox(width: Space.s),
              const Icon(AppIcons.chevronRight, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );

    Widget thumb(String id, String name, String? url, String? icon) => SizedBox.square(
      dimension: Sizes.touch,
      child: (url ?? '').isNotEmpty
          ? FoodImage.fill(url: url, semanticLabel: name)
          : ShopImage(
              id: id,
              name: name,
              imageUrl: null,
              typeIcon: icon,
              height: Sizes.touch,
              radius: Radii.smallImage,
              small: true,
            ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: S.searchHome,
          controller: controller,
          textInputAction: TextInputAction.search,
          suffix: q.isEmpty
              ? const Icon(AppIcons.search, color: AppColors.textMuted)
              : IconButton(
                  tooltip: S.clearSearch,
                  icon: const Icon(AppIcons.close),
                  onPressed: () {
                    controller.clear();
                    onChanged();
                  },
                ),
          onChanged: (_) => onChanged(),
        ),
        if (q.isNotEmpty) ...[
          const SizedBox(height: Space.m),
          Semantics(
            liveRegion: true,
            container: true,
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: Space.s),
              child: shopHits.isEmpty && itemHits.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(Space.l),
                      child: Text(S.searchNoMatch(controller.text.trim()), style: AppText.body),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (shopHits.isNotEmpty) ...[
                          const _ResultsLabel(S.searchShops),
                          for (final r in shopHits)
                            row(
                              leading: thumb(r.id, r.name, r.imageUrl, r.storeTypeIcon),
                              title: r.name,
                              subtitle: shopStatusLabel(r, store),
                              to: '/r/${r.id}',
                            ),
                        ],
                        if (itemHits.isNotEmpty) ...[
                          const _ResultsLabel(S.searchItems),
                          for (final i in itemHits)
                            row(
                              leading: thumb(
                                i.item.id,
                                i.item.name,
                                i.item.imageUrl,
                                byId[i.restaurantId]?.storeTypeIcon,
                              ),
                              title: i.item.name,
                              subtitle: S.inShop(byId[i.restaurantId]?.name ?? ''),
                              to: '/r/${i.restaurantId}',
                              trailing: PriceText(i.item.price, unit: i.item.unitLabel),
                            ),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ResultsLabel extends StatelessWidget {
  const _ResultsLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.xs),
    child: Semantics(header: true, container: true, child: Text(text, style: AppText.caption)),
  );
}

// ---------------------------------------------------------------- Picks

class _Picks extends ConsumerWidget {
  const _Picks({required this.picks, required this.byId, required this.storeOpen});
  final List<ShopItem> picks;
  final Map<String, RestaurantSummary> byId;
  final bool storeOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: S.picks),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, p) in picks.indexed) ...[
                  if (i > 0) const SizedBox(width: Space.l),
                  SizedBox(
                    width: Sizes.pickCardWidth,
                    child: _PickCard(
                      pick: p,
                      shop: byId[p.restaurantId]!,
                      canAdd: storeOpen && byId[p.restaurantId]!.openNow,
                      inCart: cart.restaurantId == p.restaurantId ? cart.quantityOf(p.item.id) : 0,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PickCard extends ConsumerWidget {
  const _PickCard({required this.pick, required this.shop, required this.canAdd, required this.inCart});
  final ShopItem pick;
  final RestaurantSummary shop;
  final bool canAdd;
  final int inCart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = pick.item;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: Sizes.pickImage,
            child: (m.imageUrl ?? '').isNotEmpty
                ? FoodImage.fill(url: m.imageUrl, semanticLabel: m.name, radius: 0)
                : ShopImage(
                    id: m.id,
                    name: m.name,
                    imageUrl: null,
                    typeIcon: shop.storeTypeIcon,
                    height: Sizes.pickImage,
                  ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(Space.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.name, style: AppText.itemTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(S.inShop(shop.name), style: AppText.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const Spacer(),
                  const SizedBox(height: Space.s),
                  Row(
                    children: [
                      Expanded(child: PriceText(m.price, unit: m.unitLabel)),
                      AppButton.tonal(
                        label: inCart > 0 ? '$inCart' : S.add,
                        icon: AppIcons.add,
                        semanticLabel: S.addItem(m.name),
                        onPressed: canAdd
                            ? () => addToCart(context, ref, m, restaurantId: shop.id, restaurantName: shop.name)
                            : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Shops

/// A shop takes orders only while both FattaFat and the shop are open.
bool shopOpen(RestaurantSummary r, StoreStatus? store) => r.openNow && (store?.openNow ?? true);

/// When ordering from the shop starts: the later of the store's and the shop's opening time.
String shopOpensAt(RestaurantSummary r, StoreStatus? store) {
  final s = store?.opensAt;
  return s == null || r.opensAt.compareTo(s) >= 0 ? r.opensAt : s;
}

String shopStatusLabel(RestaurantSummary r, StoreStatus? store) =>
    shopOpen(r, store) ? S.open : S.opensAtTime(formatTimeOfDay(shopOpensAt(r, store)));

class _ShopSections extends ConsumerWidget {
  const _ShopSections({required this.async, required this.shops, required this.onRetry, this.typeName});
  final AsyncValue<List<RestaurantSummary>> async;
  final List<RestaurantSummary> shops;
  final Future<void> Function() onRetry;
  final String? typeName;

  static int columns(double width) => width >= 1024
      ? 4
      : width >= Breakpoints.expanded
      ? 3
      : width >= Breakpoints.medium
      ? 2
      : 1;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = columns(width);
    final gap = Space.betweenCards(width);
    final phone = ref.watch(contactNumberProvider);

    if (async.hasError && !async.hasValue) return ErrorState(onRetry: onRetry);
    if (!async.hasValue) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: S.openNearYou),
          ResponsiveGrid(columns: cols, gap: gap, children: List.generate(cols, (_) => const _CardSkeleton())),
        ],
      );
    }
    if (async.requireValue.isEmpty) {
      return EmptyState(
        icon: AppIcons.store,
        message: S.comingSoon,
        helper: S.comingSoonHelp,
        actionLabel: S.whatsappUs,
        actionIcon: AppIcons.whatsapp,
        onAction: () => whatsappNumber(phone),
      );
    }
    final store = ref.watch(storeStatusProvider).value;
    final open = [
      for (final r in shops)
        if (shopOpen(r, store)) r,
    ];
    final later = [
      for (final r in shops)
        if (!shopOpen(r, store)) r,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: S.openNearYou),
        if (open.isEmpty)
          Text(typeName == null ? S.noShopsOpen : S.noShopsOfType(typeName!), style: AppText.body)
        else
          ResponsiveGrid(
            columns: cols,
            gap: gap,
            children: [for (final r in open) RestaurantCard(restaurant: r)],
          ),
        if (later.isNotEmpty) ...[
          const SizedBox(height: Space.betweenSections),
          const SectionHeader(title: S.openingLater),
          ResponsiveGrid(
            columns: cols,
            gap: gap,
            children: [for (final r in later) RestaurantCard(restaurant: r)],
          ),
        ],
      ],
    );
  }
}

class RestaurantCard extends ConsumerWidget {
  const RestaurantCard({super.key, required this.restaurant});
  final RestaurantSummary restaurant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = restaurant;
    final store = ref.watch(storeStatusProvider).value;
    final isOpen = shopOpen(r, store);
    final muted = !isOpen;
    final loc = ref.watch(deliveryLocationProvider);
    final quote = ref.watch(deliveryQuoteProvider).value;
    final min = ref.watch(minDeliveryFeeProvider);
    final fee = loc != null && quote != null
        ? (quote.ok ? S.deliveryShort(formatPrice(quote.fee ?? 0)) : null)
        : (min == null ? null : S.fromDelivery(formatPrice(min)));
    final first = shopStatusLabel(r, store);
    final rest = [S.aboutMinutes(r.etaMinutes), ?fee].join(' · ');
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => context.go('/r/${r.id}'),
      semanticLabel: '${r.name}, $first, $rest',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShopImage(
            id: r.id,
            name: r.name,
            imageUrl: r.imageUrl,
            typeIcon: r.storeTypeIcon,
            height: Sizes.shopCardImage,
            greyed: muted,
          ),
          Padding(
            padding: const EdgeInsets.all(Space.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.name,
                  style: AppText.itemTitle.copyWith(
                    fontWeight: FontWeight.w700,
                    color: muted ? AppColors.textMuted : AppColors.text,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: Space.xs),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: first,
                        style: TextStyle(
                          color: isOpen ? AppColors.deliveredFg : AppColors.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(text: ' · $rest'),
                    ],
                  ),
                  style: AppText.caption,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) => const AppCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Skeleton.box(height: Sizes.shopCardImage),
        Padding(padding: EdgeInsets.all(Space.m), child: SkeletonLines(lines: 2)),
      ],
    ),
  );
}

/// Shown for any address that isn't a page.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) => PageScaffold(
    children: [
      EmptyState(
        icon: AppIcons.search,
        message: S.pageNotFound,
        helper: S.pageNotFoundHelp,
        actionLabel: S.goHome,
        actionIcon: AppIcons.home,
        onAction: () => context.go('/'),
      ),
    ],
  );
}
