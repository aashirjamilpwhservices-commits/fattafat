// Loaded through a deferred import: only when a customer opens the picker.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/geo.dart';
import '../core/icons.dart';
import '../core/map_config.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/layout.dart';
import '../widgets/osm_map.dart';
import 'location_text.dart';

/// Full-screen page on phones, a dialog on larger screens.
Future<DeliveryLocation?> showLocationPicker(BuildContext context, {DeliveryLocation? initial}) {
  final wide = MediaQuery.sizeOf(context).width >= Breakpoints.medium;
  if (!wide) {
    return Navigator.of(context).push<DeliveryLocation>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => _LocationPicker(initial: initial, asPage: true)),
    );
  }
  return showDialog<DeliveryLocation>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(Space.xl),
      shape: const RoundedRectangleBorder(borderRadius: Radii.dialogAll),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Sizes.readingMaxWidth + Space.xxxl, maxHeight: 720),
        child: _LocationPicker(initial: initial, asPage: false),
      ),
    ),
  );
}

class _LocationPicker extends ConsumerStatefulWidget {
  const _LocationPicker({required this.initial, required this.asPage});
  final DeliveryLocation? initial;
  final bool asPage;

  @override
  ConsumerState<_LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends ConsumerState<_LocationPicker> {
  final _map = MapController();
  final _search = TextEditingController();
  late LatLng _center;
  Timer? _quoteTimer, _lookupTimer;

  FoundPlace? _place;
  bool _lookingUp = false;
  bool _lookupFailed = false;
  DeliveryQuote? _quote;
  bool _quoting = false;
  bool _quoteFailed = false;
  bool _locating = false;
  String? _locMessage;
  bool _tilesFailed = false;
  bool _searching = false;
  String? _searchMessage;
  List<FoundPlace> _results = const [];

  /// Ignores answers for a pin position that has since moved.
  int _seq = 0;

  @override
  void initState() {
    super.initState();
    final s = ref.read(storeStatusProvider).value ?? StoreStatus.fallback;
    final i = widget.initial;
    _center = i == null ? LatLng(s.hubLat, s.hubLng) : LatLng(i.lat, i.lng);
    if (i != null && (i.areaName.isNotEmpty || i.line.isNotEmpty)) {
      _place = FoundPlace(lat: i.lat, lng: i.lng, areaName: i.areaName, line: i.line, label: i.line);
    }
    _settled(lookup: _place == null);
  }

  @override
  void dispose() {
    _quoteTimer?.cancel();
    _lookupTimer?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _moved(MapCamera camera, bool _) {
    _center = camera.center;
    _seq++;
    _quoteTimer?.cancel();
    _lookupTimer?.cancel();
    setState(() {
      _quoting = true;
      _lookingUp = true;
    });
    _settled();
  }

  /// Quote after a short pause, address only after the pin is still for 1 s.
  void _settled({bool lookup = true}) {
    final seq = _seq;
    final p = _center;
    _quoteTimer = Timer(Motion.slow, () async {
      setState(() => _quoting = true);
      try {
        final q = await ref.read(locationRepoProvider).quote(p.latitude, p.longitude);
        if (mounted && seq == _seq) {
          setState(() {
            _quote = q;
            _quoting = false;
            _quoteFailed = false;
          });
        }
      } catch (_) {
        if (mounted && seq == _seq) {
          setState(() {
            _quoting = false;
            _quoteFailed = true;
          });
        }
      }
    });
    if (!lookup) {
      _lookingUp = false;
      return;
    }
    _lookupTimer = Timer(MapConfig.lookupAfterStill, () async {
      try {
        final f = await ref.read(locationRepoProvider).reverse(p.latitude, p.longitude);
        if (mounted && seq == _seq) {
          setState(() {
            _place = f;
            _lookingUp = false;
            _lookupFailed = f == null;
          });
        }
      } catch (_) {
        if (mounted && seq == _seq) {
          setState(() {
            _place = null;
            _lookingUp = false;
            _lookupFailed = true;
          });
        }
      }
    });
  }

  void _goTo(LatLng p, {double zoom = MapConfig.zoomPick}) {
    try {
      _map.move(p, zoom);
    } catch (_) {
      // The map isn't ready yet; use the point directly.
      _center = p;
      _seq++;
      _settled();
    }
  }

  Future<void> _useMine() async {
    setState(() {
      _locating = true;
      _locMessage = null;
    });
    final l = await currentLocation();
    if (!mounted) return;
    setState(() => _locating = false);
    if (l == null) {
      setState(() => _locMessage = S.locationPermissionHelp);
      return;
    }
    _goTo(LatLng(l.lat, l.lng));
  }

  Future<void> _doSearch() async {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    final s = ref.read(storeStatusProvider).value ?? StoreStatus.fallback;
    setState(() {
      _searching = true;
      _searchMessage = null;
      _results = const [];
    });
    try {
      final r = await ref.read(locationRepoProvider).search(q, s.hubLat, s.hubLng);
      if (!mounted) return;
      setState(() {
        _searching = false;
        _results = r;
        _searchMessage = r.isEmpty ? S.noPlacesFound : null;
      });
      if (r.length == 1) _pick(r.first);
    } catch (_) {
      if (mounted) {
        setState(() {
          _searching = false;
          _searchMessage = S.searchFailed;
        });
      }
    }
  }

  void _pick(FoundPlace f) {
    setState(() => _results = const []);
    _goTo(LatLng(f.lat, f.lng));
  }

  void _confirm() => Navigator.of(context).pop(
    DeliveryLocation(
      lat: _center.latitude,
      lng: _center.longitude,
      areaName: _place?.areaName ?? '',
      line: _place?.line ?? '',
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
    final hub = LatLng(s.hubLat, s.hubLng);
    final canConfirm = _quote?.ok == true && !_quoting;

    final searchRow = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: AppTextField(
            label: S.searchPlace,
            hint: S.searchHint,
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _doSearch(),
          ),
        ),
        const SizedBox(width: Space.s),
        AppButton.tonal(label: S.search, icon: AppIcons.search, loading: _searching, onPressed: _doSearch),
      ],
    );

    final map = Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _center,
            initialZoom: widget.initial == null ? MapConfig.zoomArea + 1 : MapConfig.zoomPick,
            minZoom: MapConfig.minZoom,
            maxZoom: MapConfig.maxZoom,
            backgroundColor: AppColors.surfaceDim,
            interactionOptions: mapGestures,
            onPositionChanged: _moved,
          ),
          children: [
            OsmTiles(
              onError: () {
                if (!_tilesFailed && mounted) setState(() => _tilesFailed = true);
              },
            ),
            DeliveryCircle(center: hub, radiusKm: s.radiusKm),
          ],
        ),
        const CenterPin(),
        // Outside the map widget, which hides its children from screen readers.
        const OsmCredit(),
        Positioned(
          left: Space.m,
          right: Space.m,
          top: Space.m,
          child: Align(
            alignment: Alignment.topLeft,
            child: Material(
              color: AppColors.surface,
              shape: const StadiumBorder(),
              elevation: Shadows.elevation,
              shadowColor: AppColors.shadow,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
                child: Text(S.moveMapHint, style: AppText.label),
              ),
            ),
          ),
        ),
        if (_results.isNotEmpty)
          Positioned(
            left: Space.m,
            right: Space.m,
            top: Space.m,
            child: Material(
              color: AppColors.surface,
              borderRadius: Radii.cardAll,
              elevation: Shadows.elevation,
              shadowColor: AppColors.shadow,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final r in _results)
                    ListTile(
                      leading: const Icon(AppIcons.locationOn),
                      title: Text(r.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppText.body),
                      onTap: () => _pick(r),
                    ),
                ],
              ),
            ),
          ),
      ],
    );

    final String status;
    if (_quoting && _quote == null) {
      status = S.checkingDelivery;
    } else if (_quoteFailed) {
      status = S.loadError;
    } else if (_quote != null) {
      status = quoteMessage(_quote!, s);
    } else {
      status = S.checkingDelivery;
    }
    final bad = _quote != null && !_quote!.ok && !_quoting;
    final address = _lookingUp
        ? S.findingAddress
        : (_place == null
              ? (_lookupFailed ? S.addressUnknown : S.findingAddress)
              : [_place!.line, _place!.areaName].where((x) => x.isNotEmpty).join(', '));

    final panel = Padding(
      padding: const EdgeInsets.all(Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          IconText(
            icon: AppIcons.locationOn,
            text: address.isEmpty ? S.pinnedLocation : address,
            style: AppText.itemTitle,
            color: AppColors.text,
          ),
          const SizedBox(height: Space.s),
          IconText(
            icon: bad ? AppIcons.error : AppIcons.rider,
            text: status,
            style: AppText.bodySmall,
            color: bad ? AppColors.primary : AppColors.textMuted,
          ),
          if (_tilesFailed || _locMessage != null || _searchMessage != null) ...[
            const SizedBox(height: Space.m),
            InfoBanner(text: _locMessage ?? _searchMessage ?? S.mapUnavailable, icon: AppIcons.info),
          ],
          const SizedBox(height: Space.l),
          Wrap(
            spacing: Space.m,
            runSpacing: Space.s,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppButton.outlined(
                label: S.useMyLocation,
                icon: AppIcons.location,
                loading: _locating,
                onPressed: _useMine,
              ),
              AppButton(
                label: S.confirmLocation,
                icon: AppIcons.check,
                large: true,
                onPressed: canConfirm ? _confirm : null,
              ),
            ],
          ),
        ],
      ),
    );

    final search = Padding(padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.m), child: searchRow);
    // On short screens the map keeps a usable height and the sheet scrolls instead.
    final body = LayoutBuilder(
      builder: (context, c) => c.maxHeight >= Sizes.pickerMinHeight
          ? Column(
              children: [
                search,
                Expanded(child: map),
                const Divider(height: Sizes.border),
                panel,
              ],
            )
          : SingleChildScrollView(
              child: Column(
                children: [
                  search,
                  SizedBox(height: Sizes.pickerMapMin, child: map),
                  const Divider(height: Sizes.border),
                  panel,
                ],
              ),
            ),
    );

    if (widget.asPage) {
      return Scaffold(
        appBar: AppBar(
          title: const Text(S.locationTitle, style: AppText.title),
          leading: IconButton(
            icon: const Icon(AppIcons.close),
            tooltip: S.close,
            onPressed: () => Navigator.of(context).pop(),
          ),
          bottom: const PreferredSize(preferredSize: Size.fromHeight(Sizes.border), child: Divider()),
        ),
        body: SafeArea(top: false, child: body),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.s, 0),
          child: Row(
            children: [
              const Expanded(child: Text(S.locationTitle, style: AppText.headline)),
              IconButton(
                icon: const Icon(AppIcons.close),
                tooltip: S.close,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
        Expanded(child: body),
      ],
    );
  }
}
