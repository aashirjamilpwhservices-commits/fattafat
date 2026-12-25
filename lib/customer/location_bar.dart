import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/layout.dart';
import '../widgets/osm_map.dart' deferred as osm;
import 'location_picker.dart' deferred as picker;
import 'location_text.dart';

/// Opens the map picker (downloading the map code the first time) and saves
/// the chosen location. Returns it, or null if the customer closed it.
Future<DeliveryLocation?> openLocationPicker(BuildContext context, WidgetRef ref) async {
  await picker.loadLibrary();
  if (!context.mounted) return null;
  final l = await picker.showLocationPicker(context, initial: ref.read(deliveryLocationProvider));
  if (l != null) ref.read(deliveryLocationProvider.notifier).set(l);
  return l;
}

/// Picks a point on the map without changing the saved delivery location, such as where a
/// parcel is picked up (v2.0 Rider bulao).
Future<DeliveryLocation?> pickPlace(BuildContext context, {DeliveryLocation? initial, required String title}) async {
  await picker.loadLibrary();
  if (!context.mounted) return null;
  return picker.showLocationPicker(context, initial: initial, title: title);
}

/// Short name for a saved location.
String placeName(DeliveryLocation l) =>
    l.areaName.isNotEmpty ? l.areaName : (l.line.isNotEmpty ? l.line : S.pinnedLocation);

/// One line about the saved location: without one, "Set your location to see delivery fees";
/// outside the delivery area, why. Fees are each shop's own (v2.0).
String? locationStatusLine(WidgetRef ref) {
  final loc = ref.watch(deliveryLocationProvider);
  if (loc == null) return S.setLocationForFees;
  final c = ref.watch(locationCheckProvider).value;
  if (c == null || c.ok) return null;
  final s = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
  return quoteMessage(DeliveryQuote(ok: false, reason: c.reason, distanceKm: c.distanceKm, radiusKm: c.radiusKm), s);
}

/// Phones: the delivery location under the hero, with Change.
class LocationBar extends ConsumerWidget {
  const LocationBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(deliveryLocationProvider);
    final check = ref.watch(locationCheckProvider).value;
    final line = locationStatusLine(ref);
    final bad = loc != null && check != null && !check.ok;
    return AppCard(
      onTap: () => openLocationPicker(context, ref),
      semanticLabel: [loc == null ? S.setYourLocation : S.deliverToPlace(placeName(loc)), ?line].join(', '),
      padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.xs, Space.xs),
      child: Row(
        children: [
          const Icon(AppIcons.locationOn, color: AppColors.primary, size: Sizes.iconSmall, fill: 1),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loc != null)
                  Text(placeName(loc), style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (line != null)
                  Text(
                    line,
                    style: (loc == null ? AppText.body : AppText.bodySmall).copyWith(
                      color: bad ? AppColors.primary : AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          AppButton.text(
            label: loc == null ? S.setLocationShort : S.change,
            onPressed: () => openLocationPicker(context, ref),
          ),
        ],
      ),
    );
  }
}

/// A small map of a point. Downloads the map code only when shown, and shows
/// an empty box if it can't.
class LazyMapPreview extends StatefulWidget {
  const LazyMapPreview({super.key, required this.lat, required this.lng, this.height = 160});
  final double lat;
  final double lng;
  final double height;

  @override
  State<LazyMapPreview> createState() => _LazyMapPreviewState();
}

class _LazyMapPreviewState extends State<LazyMapPreview> {
  late final Future<void> _load = osm.loadLibrary();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _load,
    builder: (context, snap) {
      if (snap.connectionState == ConnectionState.done && !snap.hasError) {
        return osm.MapPreview(
          key: ValueKey('${widget.lat},${widget.lng}'),
          lat: widget.lat,
          lng: widget.lng,
          height: widget.height,
        );
      }
      return Container(
        height: widget.height,
        decoration: const BoxDecoration(color: AppColors.surfaceDim, borderRadius: Radii.cardAll),
      );
    },
  );
}
