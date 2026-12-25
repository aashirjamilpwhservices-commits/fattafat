// Small map building blocks on top of the vector map. Customer screens import
// this file through a deferred import, so Home never downloads the map code.
import 'package:material_ui/material_ui.dart';

import '../core/map_config.dart';
import '../core/tokens.dart';
import 'vector_map.dart';

export 'vector_map.dart';

/// A small map that can't be moved, with a pin. For Your order and order detail.
class MapPreview extends StatelessWidget {
  const MapPreview({super.key, required this.lat, required this.lng, this.height = 160});
  final double lat;
  final double lng;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: Radii.cardAll,
    child: SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          VectorMap(
            overlay: const MapCenterPin(),
            center: LatLng(lat, lng),
            zoom: MapConfig.zoomPreview,
            interactive: false,
          ),
        ],
      ),
    ),
  );
}
