import 'dart:async';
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
import '../data/catalog_repo.dart';
import '../data/find_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/search_field.dart';
import '../widgets/money.dart';
import '../widgets/shop_image.dart';
import '../widgets/states.dart';
import 'active_orders_bar.dart';
import 'home_hero.dart';
import 'item_card.dart';
import 'location_bar.dart';

/// Home (v2.0 section 1): hero, location bar (phones), three services, search, category chips,
/// Popular near you, Deals, shops, How it works (computers), footer.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key, this.section, this.type});

  /// `shops` or `how`: scroll there once the page is built (footer links).
  final String? section;

  /// A shop type to choose at once (breadcrumbs and footer links).
  final String? type;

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

  // Search: asked 300 ms after typing stops; an older answer never replaces a newer one.
  Timer? _debounce;
  int _ask = 0;
  String _query = '';
  List<FoundItem>? _found;
  bool _searching = false;
  bool _searchFailed = false;

  @override
  void initState() {
    super.initState();
    _pending = widget.section;
    _type = widget.type;
  }

  @override
  void didUpdateWidget(HomePage old) {
    super.didUpdateWidget(old);
    if (widget.section != old.section) _pending = widget.section;
    if (widget.type != old.type && widget.type != null) _type = widget.type;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _typed(String _) {
    _debounce?.cancel();
    final q = _search.text.trim();
    if (q.isEmpty) {
      _ask++;
      setState(() {
        _query = '';
        _found = null;
        _searching = false;
        _searchFailed = false;
      });
      return;
    }
    _debounce = Timer(Motion.filterDelay, _runSearch);
  }

  Future<void> _runSearch() async {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    final ask = ++_ask;
    setState(() {
      _query = q;
      _searching = true;
    });
    final loc = ref.read(deliveryLocationProvider);
    try {
      final r = await ref
          .read(findRepoProvider)
          .findItems(query: q, lat: loc?.lat, lng: loc?.lng, type: _type, limit: 8);
      if (mounted && ask == _ask) {
        setState(() {
          _found = r;
          _searching = false;
          _searchFailed = false;
        });
      }
    } catch (_) {
      if (mounted && ask == _ask) {
        setState(() {
          _searching = false;
          _searchFailed = true;
        });
      }
    }
  }

  void _setType(String? t) {
    setState(() => _type = t);
    if (_search.text.trim().isNotEmpty) _runSearch();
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

  /// See shops and Order from shops only scroll to the shops; they never open the map.
  void _seeShops() => _goTo(_shopsKey);
  void _parcel() => context.go('/rider?for=parcel');
  void _errand() => context.go('/rider?for=errand');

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
      _seeShops();
    } else if (tap.startsWith('type:')) {
      _setType(tap.substring(5));
    }
  }

  Future<void> _reload() async {
    ref.invalidate(storeStatusProvider);
    ref.invalidate(restaurantsProvider);
    ref.invalidate(nearbyShopsProvider);
    ref.invalidate(homeItemsProvider);
    ref.invalidate(storeTypesProvider);
    ref.invalidate(myOrdersProvider);
    await ref.read(restaurantsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(storeStatusProvider).value;
    final restaurants = ref.watch(restaurantsProvider);
    final nearby = ref.watch(nearbyShopsProvider);
    final loc = ref.watch(deliveryLocationProvider);
    final orders = ref.watch(myOrdersProvider).value ?? const <Order>[];
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < Breakpoints.expanded;
    final phone = width < Breakpoints.medium;
    final rates = status?.rates ?? Rates.defaults;

    final all = restaurants.value ?? const <RestaurantSummary>[];
    // Every type that is turned on, in the admin's order, even with no shop
    // yet; until they load, the types of the shops on screen.
    final typeList = ref.watch(storeTypesProvider).value;
    final types = <String, ({String name, String? icon})>{
      if (typeList != null)
        for (final t in typeList) t.id: (name: t.name, icon: t.icon)
      else
        for (final r in all)
          if (r.storeTypeId != null) r.storeTypeId!: (name: r.storeType ?? '', icon: r.storeTypeIcon),
    };
    final type = types.containsKey(_type) ? _type : null;
    // nearby_shops decides which shops show: with a location, only those that deliver there.
    final near = nearby.value;
    final reachable = loc == null || near == null
        ? all
        : [
            for (final r in all)
              if (near.containsKey(r.id)) r,
          ];
    final shops = type == null ? reachable : reachable.where((r) => r.storeTypeId == type).toList();
    final noneDeliver = loc != null && near != null && all.isNotEmpty && reachable.isEmpty;

    final active = [
      for (final o in orders)
        if (!o.status.isFinished) o,
    ];
    final hero = HomeHero(status: status, onSeeShops: _seeShops, onParcel: _parcel, onErrand: _errand);
    final services = _Services(
      wide: !phone,
      onShops: _seeShops,
      onParcel: rates.parcelOn ? _parcel : null,
      onErrand: rates.errandOn ? _errand : null,
    );
    final how = KeyedSubtree(
      key: _howKey,
      child: _HowItWorks(compact: compact),
    );
    // All and every category that is turned on, from the first one (v1.5 section 5).
    final typeChips = types.isNotEmpty
        ? _TypeChips(types: types, selected: type, compact: compact, onSelected: _setType)
        : null;
    final search = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: S.whatDoYouNeed),
        SearchField(controller: _search, hint: S.searchHome, onChanged: _typed),
        if (_search.text.trim().isNotEmpty) ...[
          const SizedBox(height: Space.m),
          _SearchResults(
            query: _query.isEmpty ? _search.text.trim() : _query,
            shops: _query.isEmpty
                ? const []
                : shops.where((r) => r.name.toLowerCase().contains(_query.toLowerCase())).take(5).toList(),
            found: _found,
            loading: _searching || (_debounce?.isActive ?? false),
            failed: _searchFailed,
            store: status,
            onRetry: _runSearch,
          ),
        ],
        if (typeChips != null) ...[const SizedBox(height: Space.m), typeChips],
      ],
    );

    final popular = ref.watch(homeItemsProvider((section: 'popular', type: type)));
    // Nothing popular yet: every item, titled Items near you. Hidden only when there are no items.
    final popularEmpty = popular.value?.isEmpty ?? false;
    final fallback = popularEmpty ? ref.watch(homeItemsProvider((section: 'all', type: type))) : null;
    final itemsRow = ItemRowSection(
      title: popularEmpty ? S.itemsNearYou : S.popularNearYou,
      async: fallback ?? popular,
      onSeeAll: () => context.go(_itemsLink(popularEmpty ? 'all' : 'popular', type)),
      onRetry: () => ref.invalidate(homeItemsProvider),
    );
    final deals = ItemRowSection(
      title: S.deals,
      async: ref.watch(homeItemsProvider((section: 'deals', type: type))),
      onSeeAll: () => context.go(_itemsLink('deals', type)),
      onRetry: () => ref.invalidate(homeItemsProvider),
    );
    final shopList = KeyedSubtree(
      key: _shopsKey,
      child: noneDeliver
          ? EmptyState(
              icon: AppIcons.locationOn,
              message: S.noShopDelivers,
              helper: S.noShopDeliversHelp,
              actionLabel: S.changeLocation,
              actionIcon: AppIcons.locationOn,
              onAction: () => openLocationPicker(context, ref),
              secondary: AppButton.outlined(
                label: S.callUs,
                icon: AppIcons.call,
                onPressed: () => callNumber(ref.read(contactNumberProvider)),
              ),
            )
          : _ShopSections(async: restaurants, shops: shops, onRetry: _reload, typeName: types[type]?.name, fees: near),
    );

    final sections = <Widget>[
      hero,
      if (phone) const LocationBar(),
      services,
      search,
      itemsRow,
      deals,
      shopList,
      if (!phone) how,
    ];

    if (_pending != null && restaurants.hasValue) _scrollToPending();
    if (!_handedOver && (restaurants.hasValue || restaurants.hasError)) {
      _handedOver = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _handOver());
    }

    return PageScaffold(
      controller: _scroll,
      onRefresh: _reload,
      floating: active.isEmpty || orderBarClosed(ref, active) ? null : ActiveOrdersBar(orders: active),
      children: [
        for (final (i, s) in sections.indexed) ...[
          if (i > 0) SizedBox(height: identical(s, services) || (phone && i == 1) ? Space.m : Space.betweenSections),
          s,
        ],
      ],
    );
  }
}

String _itemsLink(String section, String? type) =>
    Uri(path: '/items', queryParameters: {if (section != 'all') 's': section, 'type': ?type}).toString();

// ---------------------------------------------------------------- Services

/// Order from shops, Send a parcel, Buy for me: always visible. A service switched off in
/// Rates loses its tile.
class _Services extends StatelessWidget {
  const _Services({required this.wide, required this.onShops, this.onParcel, this.onErrand});
  final bool wide;
  final VoidCallback onShops;
  final VoidCallback? onParcel;
  final VoidCallback? onErrand;

  @override
  Widget build(BuildContext context) {
    final tiles = [
      (AppIcons.store, S.orderFromShops, S.orderFromShopsHelp, AppColors.primaryContainer, AppColors.primary, onShops),
      if (onParcel != null)
        (AppIcons.parcel, S.sendParcel, S.sendParcelHelp, AppColors.accent, AppColors.onAccent, onParcel!),
      if (onErrand != null)
        (AppIcons.errand, S.buyForMe, S.buyForMeHelp, AppColors.primaryContainer, AppColors.primary, onErrand!),
    ];
    Widget tile((IconData, String, String, Color, Color, VoidCallback) t) {
      final (icon, title, help, bg, fg, onTap) = t;
      final badge = Container(
        width: Sizes.stepIcon,
        height: Sizes.stepIcon,
        decoration: BoxDecoration(color: bg, borderRadius: Radii.inputAll),
        child: Icon(icon, color: fg, fill: 1, size: Sizes.iconSmall),
      );
      return Semantics(
        container: true,
        button: true,
        label: wide ? '$title, $help' : title,
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          color: AppColors.surfaceDim,
          borderRadius: Radii.cardAll,
          child: InkWell(
            borderRadius: Radii.cardAll,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.touch + Space.l),
              child: Padding(
                padding: EdgeInsets.all(wide ? Space.l : Space.m),
                child: wide
                    ? Row(
                        children: [
                          badge,
                          const SizedBox(width: Space.m),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(title, style: AppText.label),
                                Text(help, style: AppText.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          badge,
                          const SizedBox(height: Space.s),
                          Text(
                            title,
                            style: AppText.caption.copyWith(color: AppColors.text),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, t) in tiles.indexed) ...[
            if (i > 0) SizedBox(width: wide ? Space.l : Space.s),
            Expanded(child: tile(t)),
          ],
        ],
      ),
    );
  }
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

/// Shops and items that match, from the database, under the search field.
class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.query,
    required this.shops,
    required this.found,
    required this.loading,
    required this.failed,
    required this.onRetry,
    this.store,
  });
  final String query;
  final List<RestaurantSummary> shops;

  /// The newest answer; an older one stays, faded, while a newer one comes.
  final List<FoundItem>? found;
  final bool loading;
  final bool failed;
  final VoidCallback onRetry;
  final StoreStatus? store;

  @override
  Widget build(BuildContext context) {
    Widget row({
      required Widget leading,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      Widget? trailing,
    }) => InkWell(
      onTap: onTap,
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

    final found = this.found;
    final Widget body;
    if (failed && !loading) {
      body = ErrorState(onRetry: onRetry);
    } else if (found == null) {
      body = const Padding(padding: EdgeInsets.all(Space.l), child: SkeletonLines(lines: 3));
    } else if (shops.isEmpty && found.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.all(Space.l),
        child: Text(S.searchNoMatch(query), style: AppText.body),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shops.isNotEmpty) ...[
            const _ResultsLabel(S.searchShops),
            for (final r in shops)
              row(
                leading: thumb(r.id, r.name, r.imageUrl, r.storeTypeIcon),
                title: r.name,
                subtitle: shopStatusLabel(r, store),
                onTap: () => context.go('/r/${r.id}'),
              ),
          ],
          if (found.isNotEmpty) ...[
            const _ResultsLabel(S.searchItems),
            for (final i in found)
              row(
                leading: thumb(i.id, i.name, i.imageUrl, i.storeTypeIcon),
                title: i.name,
                subtitle: S.inShop(i.shopName),
                onTap: () => openItem(context, i.id),
                trailing: PriceText(i.price, unit: i.unitLabel),
              ),
          ],
        ],
      );
    }
    return Semantics(
      liveRegion: true,
      container: true,
      child: AnimatedOpacity(
        // An older list stays, faded, while the newer answer comes.
        opacity: loading && found != null ? 0.5 : 1,
        duration: Motion.of(context, Motion.fast),
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: Space.s),
          child: body,
        ),
      ),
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

// ---------------------------------------------------------------- Shops

/// A shop takes orders only while both FattaFat and the shop are open.
bool shopOpen(RestaurantSummary r, StoreStatus? store) => r.openNow && (store?.openNow ?? true);

/// When ordering from the shop starts: the later of the store's and the shop's opening time.
String shopOpensAt(RestaurantSummary r, StoreStatus? store) {
  final s = store?.opensAt;
  return s == null || r.opensAt.compareTo(s) >= 0 ? r.opensAt : s;
}

/// Open, or when it opens. With the store switched off nobody knows when, so just Closed.
String shopStatusLabel(RestaurantSummary r, StoreStatus? store) => shopOpen(r, store)
    ? S.open
    : store?.ordering == Ordering.closedByHand
    ? S.closed
    : S.opensAtTime(formatTimeOfDay(shopOpensAt(r, store)));

class _ShopSections extends ConsumerWidget {
  const _ShopSections({required this.async, required this.shops, required this.onRetry, this.typeName, this.fees});
  final AsyncValue<List<RestaurantSummary>> async;
  final List<RestaurantSummary> shops;
  final Future<void> Function() onRetry;
  final String? typeName;

  /// From nearby_shops: each shop's own fee to the saved location.
  final Map<String, NearbyShop>? fees;

  /// Two square cards in a row on phones, three from 600 px, four from 1200 px.
  static int columns(double width) => width >= Breakpoints.large
      ? 4
      : width >= Breakpoints.medium
      ? 3
      : 2;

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
    if (shops.isEmpty && typeName != null) {
      return EmptyState(
        icon: AppIcons.store,
        message: S.typeComingSoon(typeName!),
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
            children: [for (final r in open) RestaurantCard(restaurant: r, fee: fees?[r.id]?.fee)],
          ),
        if (later.isNotEmpty) ...[
          const SizedBox(height: Space.betweenSections),
          const SectionHeader(title: S.openingLater),
          ResponsiveGrid(
            columns: cols,
            gap: gap,
            children: [for (final r in later) RestaurantCard(restaurant: r, fee: fees?[r.id]?.fee)],
          ),
        ],
      ],
    );
  }
}

class RestaurantCard extends ConsumerWidget {
  const RestaurantCard({super.key, required this.restaurant, this.fee});
  final RestaurantSummary restaurant;

  /// This shop's fee to the saved location; none without a location.
  final num? fee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = restaurant;
    final store = ref.watch(storeStatusProvider).value;
    final isOpen = shopOpen(r, store);
    final muted = !isOpen;
    final fee = this.fee == null ? null : S.deliveryShort(formatPrice(this.fee!));
    final first = shopStatusLabel(r, store);
    final rest = [S.aboutMinutes(r.etaMinutes), ?fee].join(' · ');
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: () => context.go('/r/${r.id}'),
      semanticLabel: '${r.name}, $first, $rest',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ShopImage(id: r.id, name: r.name, imageUrl: r.imageUrl, typeIcon: r.storeTypeIcon, greyed: muted),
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
        AspectRatio(aspectRatio: 1, child: Skeleton.box(height: double.infinity)),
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
