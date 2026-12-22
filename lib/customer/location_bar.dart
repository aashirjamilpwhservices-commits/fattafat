import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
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

/// Short name for a saved location.
String placeName(DeliveryLocation l) =>
    l.areaName.isNotEmpty ? l.areaName : (l.line.isNotEmpty ? l.line : S.pinnedLocation);

/// One line about delivery to the saved location: fee, or why not.
String? locationStatusLine(WidgetRef ref) {
  final loc = ref.watch(deliveryLocationProvider);
  final s = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
  if (loc == null) {
    final min = ref.watch(minDeliveryFeeProvider);
    return min == null ? null : S.fromPrice(formatPrice(min));
  }
  final q = ref.watch(deliveryQuoteProvider).value;
  if (q == null) return null;
  return q.ok ? S.deliveryFeeIs(formatPrice(q.fee ?? 0)) : quoteMessage(q, s);
}

/// "Deliver to: Main Bazaar · Delivery Rs 100" with Change.
class LocationBar extends ConsumerWidget {
  const LocationBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(deliveryLocationProvider);
    final quote = ref.watch(deliveryQuoteProvider).value;
    final line = locationStatusLine(ref);
    final bad = loc != null && quote != null && !quote.ok;
    return AppCard(
      onTap: () => openLocationPicker(context, ref),
      padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.m),
      child: Row(
        children: [
          const Icon(AppIcons.locationOn, color: AppColors.primary),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loc == null ? S.setYourLocation : S.deliverToPlace(placeName(loc)),
                  style: AppText.itemTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (line != null)
                  Text(line, style: AppText.bodySmall.copyWith(color: bad ? AppColors.primary : AppColors.textMuted)),
              ],
            ),
          ),
          const SizedBox(width: Space.m),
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
