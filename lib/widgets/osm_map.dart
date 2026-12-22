// OpenStreetMap building blocks. Customer screens import this file through a
// deferred import, so Home never downloads the map code.
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/links.dart';
import '../core/map_config.dart';
import '../core/strings.dart';
import '../core/tokens.dart';

export 'package:flutter_map/flutter_map.dart' show MapController, MapCamera, FlutterMap, MapOptions;
export 'package:latlong2/latlong.dart' show LatLng;

/// No rotation: people expect north up.
const mapGestures = InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate);

/// Map pictures from OpenStreetMap. Failed tiles stay empty, so the pin and
/// the buttons keep working if the map is blocked.
class OsmTiles extends StatelessWidget {
  const OsmTiles({super.key, this.onError});
  final VoidCallback? onError;

  @override
  Widget build(BuildContext context) => TileLayer(
    urlTemplate: MapConfig.tileUrl,
    userAgentPackageName: 'tech.pwhservices.fattafat',
    maxNativeZoom: MapConfig.maxZoom.toInt(),
    errorTileCallback: onError == null ? null : (_, _, _) => onError!(),
  );
}

/// "© OpenStreetMap contributors", linked to the copyright page. On every map.
class OsmCredit extends StatelessWidget {
  const OsmCredit({super.key});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomRight,
    child: Padding(
      padding: const EdgeInsets.all(Space.xs),
      child: Semantics(
        container: true,
        link: true,
        label: S.openStreetMapCredit,
        onTap: () => openUrl(MapConfig.copyrightUrl),
        excludeSemantics: true,
        child: Material(
          color: AppColors.surface.withValues(alpha: 0.9),
          borderRadius: Radii.inputAll,
          child: InkWell(
            borderRadius: Radii.inputAll,
            onTap: () => openUrl(MapConfig.copyrightUrl),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs),
              child: Text(MapConfig.attribution, style: AppText.caption),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The delivery circle, drawn lightly.
class DeliveryCircle extends StatelessWidget {
  const DeliveryCircle({super.key, required this.center, required this.radiusKm});
  final LatLng center;
  final num radiusKm;

  @override
  Widget build(BuildContext context) => CircleLayer(
    circles: [
      CircleMarker(
        point: center,
        radius: radiusKm * 1000,
        useRadiusInMeter: true,
        color: AppColors.primary.withValues(alpha: 0.08),
        borderColor: AppColors.primary.withValues(alpha: 0.6),
        borderStrokeWidth: Sizes.focusRing,
      ),
    ],
  );
}

/// A filled location pin whose tip is at the bottom center.
class MapPin extends StatelessWidget {
  const MapPin({super.key, this.color = AppColors.primary, this.label = S.deliveryPin});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Icon(
      AppIcons.locationOn,
      size: Sizes.iconLarge,
      color: color,
      fill: 1,
      shadows: const [Shadow(color: AppColors.shadow, blurRadius: 8, offset: Offset(0, 2))],
    ),
  );
}

/// Pin fixed in the middle of the map; the map moves under it.
class CenterPin extends StatelessWidget {
  const CenterPin({super.key});

  @override
  Widget build(BuildContext context) => const IgnorePointer(
    child: Center(
      // Lift the pin so its tip, not its middle, marks the center.
      child: Padding(
        padding: EdgeInsets.only(bottom: Sizes.iconLarge),
        child: MapPin(),
      ),
    ),
  );
}

/// Marker for a point, tip on the point.
Marker pinMarker(LatLng p, {Color color = AppColors.primary, String label = S.deliveryPin, Widget? child}) => Marker(
  point: p,
  width: Sizes.iconLarge,
  height: Sizes.iconLarge,
  alignment: Alignment.topCenter,
  child: child ?? MapPin(color: color, label: label),
);

/// A small map that can't be moved, with a pin. For checkout and order detail.
class MapPreview extends StatelessWidget {
  const MapPreview({super.key, required this.lat, required this.lng, this.height = 160});
  final double lat;
  final double lng;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = LatLng(lat, lng);
    return Semantics(
      container: true,
      label: S.mapLabel,
      child: ClipRRect(
        borderRadius: Radii.cardAll,
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: p,
                  initialZoom: MapConfig.zoomPreview,
                  backgroundColor: AppColors.surfaceDim,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  const OsmTiles(),
                  MarkerLayer(markers: [pinMarker(p)]),
                ],
              ),
              // Outside the map widget, which hides its children from screen readers.
              const OsmCredit(),
            ],
          ),
        ),
      ),
    );
  }
}
