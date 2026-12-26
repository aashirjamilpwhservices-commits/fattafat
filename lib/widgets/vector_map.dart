// The map (v2.0): OpenFreeMap vector tiles drawn by MapLibre GL JS, free and
// without a key. MapLibre is shipped with the app and loaded only when a map
// opens. Screens import this file through a deferred import, or from the admin
// panel, which is deferred too, so Home never downloads it.
//
// Pins are Flutter widgets in the middle of the map (the map moves under them),
// so every icon stays a Material Symbol. Circles and small points are drawn by
// the map itself.
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:ui_web' as ui_web;

import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../core/icons.dart';
import '../core/map_config.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import 'app_button.dart';

export 'package:latlong2/latlong.dart' show LatLng;

/// A circle on the map, such as the city or a shop's delivery area.
class MapCircle {
  const MapCircle(this.center, this.radiusKm, {this.color = AppColors.primary, this.strong = true});
  final LatLng center;
  final num radiusKm;
  final Color color;

  /// False: a thin grey outline, for the outer border.
  final bool strong;

  @override
  bool operator ==(Object other) =>
      other is MapCircle &&
      other.center == center &&
      other.radiusKm == radiusKm &&
      other.color == color &&
      other.strong == strong;
  @override
  int get hashCode => Object.hash(center, radiusKm, color, strong);
}

/// A small dot on the map, such as the office.
class MapDot {
  const MapDot(this.point, {this.color = AppColors.outline});
  final LatLng point;
  final Color color;

  @override
  bool operator ==(Object other) => other is MapDot && other.point == point && other.color == color;
  @override
  int get hashCode => Object.hash(point, color);
}

/// Moves the map from outside.
class VectorMapController {
  _VectorMapState? _state;

  /// The point in the middle of the map.
  LatLng? get center => _state?._center();

  void moveTo(LatLng p, {double? zoom}) => _state?._moveTo(p, zoom);
}

// ---------- MapLibre, loaded once ----------
extension type _MlMap._(JSObject _) implements JSObject {
  external void on(String type, JSFunction f);
  external JSObject getCenter();
  external JSNumber getZoom();
  external void jumpTo(JSObject options);
  external void easeTo(JSObject options);
  external void remove();
  external void resize();
  external JSObject? getSource(String id);
  external void addSource(String id, JSObject source);
  external void addLayer(JSObject layer);
  external JSObject get touchZoomRotate;
}

Future<void>? _loading;

/// Adds MapLibre's script and style to the page once. A failure can be tried again.
Future<void> _loadMapLibre() {
  if (globalContext.has('maplibregl')) return Future.value();
  return _loading ??= () async {
    final done = Completer<void>();
    final css = web.document.createElement('link') as web.HTMLLinkElement
      ..rel = 'stylesheet'
      ..href = ui_web.assetManager.getAssetUrl(MapConfig.mapLibreCss)
      // Tells index.html not to reload the app from plain/: the map shows its own failure.
      ..setAttribute('data-ff-own-error', '');
    web.document.head!.append(css);
    final js = web.document.createElement('script') as web.HTMLScriptElement
      ..src = ui_web.assetManager.getAssetUrl(MapConfig.mapLibreJs)
      ..async = true
      ..setAttribute('data-ff-own-error', '');
    js.onload = ((web.Event _) => done.complete()).toJS;
    js.onerror = ((web.Event _) {
      js.remove();
      css.remove();
      done.completeError(StateError('MAP_SCRIPT'));
    }).toJS;
    web.document.head!.append(js);
    try {
      await done.future.timeout(MapConfig.loadTimeout);
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }();
}

/// MapConfig zoom levels are for 256 px map pictures; the vector map draws 512 px tiles,
/// so the same view is one level lower.
double _ml(double zoom) => zoom - 1;

String _css(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// A circle as a 64-sided polygon, close enough to the straight-line check in the database.
List<List<double>> _ring(LatLng c, num km) {
  final out = <List<double>>[];
  final cosLat = math.cos(c.latitude * math.pi / 180);
  for (var i = 0; i <= 64; i++) {
    final a = 2 * math.pi * i / 64;
    out.add([c.longitude + km / (111.32 * cosLat) * math.sin(a), c.latitude + km / 110.574 * math.cos(a)]);
  }
  return out;
}

int _views = 0;

/// The map. [onMove] runs while the map moves (also when moved by code), [onIdle] once it stops.
class VectorMap extends StatefulWidget {
  const VectorMap({
    super.key,
    required this.center,
    this.zoom = MapConfig.zoomPick,
    this.interactive = true,
    this.circles = const [],
    this.dots = const [],
    this.onMove,
    this.onIdle,
    this.onTap,
    this.controller,
    this.onCall,
    this.label = S.mapLabel,
    this.cooperative = false,
    this.overlay,
  });
  final LatLng center;
  final double zoom;
  final bool interactive;
  final List<MapCircle> circles;
  final List<MapDot> dots;
  final ValueChanged<LatLng>? onMove;
  final ValueChanged<LatLng>? onIdle;
  final ValueChanged<LatLng>? onTap;
  final VectorMapController? controller;

  /// For "Call us" when the map doesn't load.
  final VoidCallback? onCall;
  final String label;

  /// Inside a page that scrolls: Ctrl + scroll (or two fingers) moves the map, so the page still scrolls.
  final bool cooperative;

  /// Drawn over the map, such as the middle pin; hidden when the map didn't load.
  final Widget? overlay;

  @override
  State<VectorMap> createState() => _VectorMapState();
}

enum _Phase { loading, ready, failed }

class _VectorMapState extends State<VectorMap> {
  late final String _viewType = 'ff-map-${_views++}';
  final web.HTMLDivElement _div = web.document.createElement('div') as web.HTMLDivElement;
  _MlMap? _map;
  _Phase _phase = _Phase.loading;
  bool _styleReady = false;
  Timer? _timeout;
  int _try = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _div.style
      ..width = '100%'
      ..height = '100%';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) => _div);
    _start();
  }

  @override
  void didUpdateWidget(VectorMap old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
    if (!_sameShapes(old)) _drawShapes();
  }

  bool _sameShapes(VectorMap old) => _listEq(old.circles, widget.circles) && _listEq(old.dots, widget.dots);

  static bool _listEq(List a, List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _timeout?.cancel();
    if (widget.controller?._state == this) widget.controller?._state = null;
    try {
      _map?.remove();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _start() async {
    final attempt = ++_try;
    _timeout?.cancel();
    _timeout = Timer(MapConfig.loadTimeout, () {
      if (mounted && attempt == _try && !_styleReady) _fail();
    });
    try {
      await _loadMapLibre();
      // MapLibre needs its box in the page to know its size.
      while (mounted && !_div.isConnected) {
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      if (!mounted || attempt != _try) return;
      _create();
    } catch (_) {
      if (mounted && attempt == _try) _fail();
    }
  }

  void _fail() {
    try {
      _map?.remove();
    } catch (_) {}
    _map = null;
    setState(() => _phase = _Phase.failed);
  }

  void _retry() {
    setState(() {
      _phase = _Phase.loading;
      _styleReady = false;
    });
    _start();
  }

  void _create() {
    final c = widget.center;
    final options =
        <String, Object?>{
              'style': MapConfig.styleUrl,
              'center': [c.longitude, c.latitude],
              'zoom': _ml(widget.zoom),
              'minZoom': _ml(MapConfig.minZoom),
              'maxZoom': _ml(MapConfig.maxZoom),
              'interactive': widget.interactive,
              'dragRotate': false,
              'pitchWithRotate': false,
              'touchPitch': false,
              'keyboard': false,
              'attributionControl': {'compact': false},
              'fadeDuration': 0,
              'cooperativeGestures': widget.cooperative,
              'locale': {
                'CooperativeGesturesHandler.WindowsHelpText': S.mapCtrlScroll,
                'CooperativeGesturesHandler.MacHelpText': S.mapCmdScroll,
                'CooperativeGesturesHandler.MobileHelpText': S.mapTwoFingers,
              },
            }.jsify()!
            as JSObject;
    options['container'] = _div;
    final ctor = (globalContext['maplibregl'] as JSObject)['Map'] as JSFunction;
    final m = _MlMap._(ctor.callAsConstructor<JSObject>(options));
    _map = m;
    if (widget.interactive) {
      try {
        m.touchZoomRotate.callMethod('disableRotation'.toJS);
      } catch (_) {}
    }
    m.on(
      'load',
      ((JSAny? _) {
        _styleReady = true;
        _timeout?.cancel();
        _addShapeLayers();
        if (mounted) setState(() => _phase = _Phase.ready);
      }).toJS,
    );
    m.on(
      'error',
      ((JSAny? _) {
        // A missing tile is no reason to give up, but a style that never arrives is.
        if (!_styleReady && mounted) _fail();
      }).toJS,
    );
    m.on('move', ((JSAny? _) => widget.onMove?.call(_center()!)).toJS);
    m.on('moveend', ((JSAny? _) => widget.onIdle?.call(_center()!)).toJS);
    m.on(
      'click',
      ((JSObject e) {
        final ll = e['lngLat'] as JSObject;
        widget.onTap?.call(LatLng((ll['lat'] as JSNumber).toDartDouble, (ll['lng'] as JSNumber).toDartDouble));
      }).toJS,
    );
  }

  LatLng? _center() {
    final m = _map;
    if (m == null) return null;
    final c = m.getCenter();
    return LatLng((c['lat'] as JSNumber).toDartDouble, (c['lng'] as JSNumber).toDartDouble);
  }

  void _moveTo(LatLng p, double? zoom) {
    final m = _map;
    if (m == null) return;
    m.easeTo(
      {
            'center': [p.longitude, p.latitude],
            'zoom': ?(zoom == null ? null : _ml(zoom)),
            'duration': MediaQuery.maybeDisableAnimationsOf(context) ?? false ? 0 : 400,
          }.jsify()!
          as JSObject,
    );
  }

  Map<String, Object?> get _shapes => {
    'type': 'FeatureCollection',
    'features': [
      for (final c in widget.circles)
        {
          'type': 'Feature',
          'properties': {
            'line': _css(c.strong ? c.color : AppColors.outline),
            'fill': _css(c.color),
            'fillOpacity': c.strong ? 0.08 : 0.0,
            'width': c.strong ? 2 : 1,
          },
          'geometry': {
            'type': 'Polygon',
            'coordinates': [_ring(c.center, c.radiusKm)],
          },
        },
      for (final d in widget.dots)
        {
          'type': 'Feature',
          'properties': {'fill': _css(d.color)},
          'geometry': {
            'type': 'Point',
            'coordinates': [d.point.longitude, d.point.latitude],
          },
        },
    ],
  };

  void _addShapeLayers() {
    final m = _map;
    if (m == null) return;
    m.addSource('ff-shapes', {'type': 'geojson', 'data': _shapes}.jsify()! as JSObject);
    m.addLayer(
      {
            'id': 'ff-fill',
            'type': 'fill',
            'source': 'ff-shapes',
            'filter': ['==', '\$type', 'Polygon'],
            'paint': {
              'fill-color': ['get', 'fill'],
              'fill-opacity': ['get', 'fillOpacity'],
            },
          }.jsify()!
          as JSObject,
    );
    m.addLayer(
      {
            'id': 'ff-line',
            'type': 'line',
            'source': 'ff-shapes',
            'filter': ['==', '\$type', 'Polygon'],
            'paint': {
              'line-color': ['get', 'line'],
              'line-width': ['get', 'width'],
            },
          }.jsify()!
          as JSObject,
    );
    m.addLayer(
      {
            'id': 'ff-dots',
            'type': 'circle',
            'source': 'ff-shapes',
            'filter': ['==', '\$type', 'Point'],
            'paint': {
              'circle-radius': 7,
              'circle-color': ['get', 'fill'],
              'circle-stroke-color': '#ffffff',
              'circle-stroke-width': 2,
            },
          }.jsify()!
          as JSObject,
    );
  }

  void _drawShapes() {
    final src = _styleReady ? _map?.getSource('ff-shapes') : null;
    src?.callMethod('setData'.toJS, _shapes.jsify());
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.failed) {
      return ColoredBox(
        color: AppColors.surfaceDim,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.l),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(AppIcons.map, size: Sizes.iconLarge, color: AppColors.textMuted),
                const SizedBox(height: Space.s),
                Semantics(
                  liveRegion: true,
                  child: const Text(S.mapDidntLoad, style: AppText.itemTitle, textAlign: TextAlign.center),
                ),
                const SizedBox(height: Space.m),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  alignment: WrapAlignment.center,
                  children: [
                    AppButton.tonal(label: S.tryAgain, icon: AppIcons.refresh, onPressed: _retry),
                    if (widget.onCall != null)
                      AppButton.outlined(label: S.callUs, icon: AppIcons.call, onPressed: widget.onCall),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      label: widget.label,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: AppColors.surfaceDim),
          HtmlElementView(viewType: _viewType),
          ?widget.overlay,
          if (_phase == _Phase.loading)
            const IgnorePointer(
              child: Center(child: CircularProgressIndicator(strokeWidth: Sizes.focusRing)),
            ),
        ],
      ),
    );
  }
}

/// The pin in the middle of the map: the map moves under it. Its tip marks the point.
class MapCenterPin extends StatelessWidget {
  const MapCenterPin({super.key, this.label = S.deliveryPin, this.color = AppColors.primary});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: Sizes.iconLarge),
        child: Semantics(
          label: label,
          child: Icon(
            AppIcons.locationOn,
            size: Sizes.iconLarge,
            color: color,
            fill: 1,
            shadows: const [Shadow(color: AppColors.shadow, blurRadius: 8, offset: Offset(0, 2))],
          ),
        ),
      ),
    ),
  );
}
