import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../data/find_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/search_field.dart';
import '../widgets/states.dart';
import 'crumbs.dart';
import 'item_card.dart';

const _page = 24;

/// What a visit to the list had loaded and how far down it was, so Back returns to the same
/// place (v2.0 section 2). Kept for this visit only.
final _kept = <String, ({List<FoundItem> items, bool more, double offset})>{};

/// `/items`: search, category chips, All, Popular, Deals, 24 items at a time with Show more.
class ItemsPage extends ConsumerStatefulWidget {
  const ItemsPage({super.key, this.section, this.type, this.query});
  final String? section;
  final String? type;
  final String? query;

  @override
  ConsumerState<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends ConsumerState<ItemsPage> {
  final _scroll = ScrollController();
  late final _search = TextEditingController(text: widget.query ?? '');
  Timer? _debounce;
  int _ask = 0;
  List<FoundItem>? _items;
  bool _more = false;
  bool _loading = false;
  bool _loadingMore = false;
  bool _failed = false;
  ProviderSubscription<Object?>? _live;

  String get _section => switch (widget.section) {
    'popular' => 'popular',
    'deals' => 'deals',
    _ => 'all',
  };

  String get _key {
    final loc = ref.read(deliveryLocationProvider);
    return '$_section|${widget.type}|${widget.query}|${loc?.lat},${loc?.lng}';
  }

  @override
  void initState() {
    super.initState();
    final kept = _kept[_key];
    if (kept != null) {
      _items = kept.items;
      _more = kept.more;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(kept.offset.clamp(0, _scroll.position.maxScrollExtent));
      });
    } else {
      _load(reset: true);
    }
    _scroll.addListener(_remember);
    // A changed location or catalogue loads the list again.
    _live = ref.listenManual(deliveryLocationProvider, (_, _) => _load(reset: true));
  }

  @override
  void didUpdateWidget(ItemsPage old) {
    super.didUpdateWidget(old);
    if (old.section != widget.section || old.type != widget.type || old.query != widget.query) {
      _load(reset: true);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _live?.close();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _remember() {
    final items = _items;
    if (items != null && _scroll.hasClients) _kept[_key] = (items: items, more: _more, offset: _scroll.offset);
  }

  Future<void> _load({required bool reset}) async {
    final ask = ++_ask;
    final loc = ref.read(deliveryLocationProvider);
    setState(() {
      _loading = true;
      _loadingMore = !reset;
      _failed = false;
      if (reset) _more = false;
    });
    try {
      final got = await ref
          .read(findRepoProvider)
          .findItems(
            section: _section,
            lat: loc?.lat,
            lng: loc?.lng,
            type: widget.type,
            query: widget.query,
            offset: reset ? 0 : (_items?.length ?? 0),
            limit: _page,
          );
      if (!mounted || ask != _ask) return;
      setState(() {
        _items = reset ? got : [...?_items, ...got];
        _more = got.length == _page;
        _loading = false;
      });
      _remember();
    } catch (_) {
      if (!mounted || ask != _ask) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// Filters live in the address, replaced so Back leaves the list instead of stepping through them.
  void _set({String? section, String? type, String? query, bool clearType = false}) {
    final s = section ?? _section;
    final t = clearType ? null : (type ?? widget.type);
    final q = query ?? widget.query ?? '';
    context.replace(
      Uri(
        path: '/items',
        queryParameters: {if (s != 'all') 's': s, 'type': ?t, if (q.trim().isNotEmpty) 'q': q.trim()},
      ).toString(),
    );
  }

  void _typed(String v) {
    _debounce?.cancel();
    _debounce = Timer(Motion.filterDelay, () => _set(query: v));
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cols = width >= Breakpoints.large
        ? 5
        : width >= Breakpoints.expanded
        ? 4
        : width >= Breakpoints.medium
        ? 3
        : 2;
    final types = ref.watch(storeTypesProvider).value ?? const <StoreType>[];
    final items = _items;

    final chips = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (final (id, label) in [('all', S.sectionAll), ('popular', S.sectionPopular), ('deals', S.deals)]) ...[
            ChoiceChip(
              label: Text(label),
              selected: _section == id,
              showCheckmark: false,
              onSelected: (_) => _set(section: id),
            ),
            const SizedBox(width: Space.s),
          ],
          if (types.isNotEmpty) ...[
            const SizedBox(height: Sizes.touch, child: VerticalDivider()),
            const SizedBox(width: Space.s),
            ChoiceChip(
              avatar: const Icon(AppIcons.grid, size: Sizes.iconSmall - 2),
              label: const Text(S.allTypes),
              selected: widget.type == null,
              showCheckmark: false,
              onSelected: (_) => _set(clearType: true),
            ),
            for (final t in types) ...[
              const SizedBox(width: Space.s),
              ChoiceChip(
                avatar: Icon(AppIcons.shopType(t.icon), size: Sizes.iconSmall - 2),
                label: Text(t.name),
                selected: widget.type == t.id,
                showCheckmark: false,
                onSelected: (_) => _set(type: t.id),
              ),
            ],
          ],
        ],
      ),
    );

    final Widget list;
    if (_failed && items == null) {
      list = ErrorState(onRetry: () => _load(reset: true));
    } else if (items == null) {
      list = ResponsiveGrid(
        columns: cols,
        gap: Space.m,
        children: List.generate(cols * 2, (_) => const ItemCardSkeleton()),
      );
    } else if (items.isEmpty) {
      list = EmptyState(
        icon: AppIcons.search,
        message: (widget.query ?? '').trim().isEmpty ? S.noItemsHere : S.searchNoMatchItems(widget.query!.trim()),
        helper: S.noItemsHereHelp,
      );
    } else {
      list = AnimatedOpacity(
        opacity: _loading && !_loadingMore ? 0.5 : 1,
        duration: Motion.of(context, Motion.fast),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ResponsiveGrid(
              columns: cols,
              gap: Space.m,
              children: [for (final i in items) ItemCard(item: i)],
            ),
            if (_more || _failed) ...[
              const SizedBox(height: Space.xl),
              Center(
                child: AppButton.outlined(
                  label: _failed ? S.tryAgain : S.showMore,
                  icon: _failed ? AppIcons.refresh : null,
                  loading: _loading && _loadingMore,
                  onPressed: () => _load(reset: false),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return PageScaffold(
      controller: _scroll,
      title: S.allItemsTitle,
      breadcrumbs: const [Crumbs.home, (S.allItemsTitle, null)],
      onRefresh: () => _load(reset: true),
      children: [
        SearchField(controller: _search, hint: S.searchHome, onChanged: _typed),
        const SizedBox(height: Space.m),
        chips,
        const SizedBox(height: Space.xl),
        list,
      ],
    );
  }
}
