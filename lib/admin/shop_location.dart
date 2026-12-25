import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/map_config.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/vector_map.dart';
import '../widgets/layout.dart';

/// The shop's pin with the circle it delivers in (v2.0). Tap the map or drag the pin.
/// No pin: the office is used. The city circle stays the outer border.
class ShopLocationField extends ConsumerStatefulWidget {
  const ShopLocationField({super.key, required this.pin, required this.radiusKm, required this.onChanged});

  /// Null: no pin yet.
  final LatLng? pin;

  /// Null: the city radius.
  final num? radiusKm;
  final ValueChanged<LatLng?> onChanged;

  @override
  ConsumerState<ShopLocationField> createState() => _ShopLocationFieldState();
}

class _ShopLocationFieldState extends ConsumerState<ShopLocationField> {
  final _map = VectorMapController();
  Timer? _debounce;
  LocationCheck? _check;
  LatLng? _checked;

  @override
  void initState() {
    super.initState();
    _askLater();
  }

  @override
  void didUpdateWidget(ShopLocationField old) {
    super.didUpdateWidget(old);
    if (old.pin != widget.pin) _askLater();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Distance and the city check come from location_check, after the pin stops moving.
  void _askLater() {
    _debounce?.cancel();
    final p = widget.pin;
    if (p == null) {
      setState(() => _check = null);
      return;
    }
    _debounce = Timer(Motion.filterDelay, () async {
      try {
        final c = await ref.read(locationRepoProvider).check(p.latitude, p.longitude);
        if (!mounted || widget.pin != p) return;
        setState(() {
          _check = c;
          _checked = p;
        });
      } catch (_) {
        if (mounted) setState(() => _check = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(adminSettingsProvider).value ?? StoreStatus.fallback;
    final office = LatLng(s.hubLat, s.hubLng);
    final pin = widget.pin;
    final center = pin ?? office;
    final radius = widget.radiusKm ?? s.radiusKm;
    final check = pin != null && _checked == pin ? _check : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(S.shopLocation, style: AppText.label),
        const SizedBox(height: Space.xs),
        Text(S.shopLocationHelp, style: AppText.bodySmall),
        const SizedBox(height: Space.s),
        ClipRRect(
          borderRadius: Radii.cardAll,
          child: SizedBox(
            height: 300,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // With a pin, the pin stays in the middle and the map moves under it.
                VectorMap(
                  overlay: pin == null ? null : const MapCenterPin(label: S.shopLocation),
                  center: center,
                  zoom: MapConfig.zoomArea + 1,
                  controller: _map,
                  cooperative: true,
                  circles: [MapCircle(office, s.radiusKm, strong: false), MapCircle(center, radius)],
                  dots: [MapDot(office)],
                  onIdle: (p) {
                    if (widget.pin != null) widget.onChanged(p);
                  },
                  onTap: (p) {
                    if (widget.pin == null) widget.onChanged(p);
                    _map.moveTo(p);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s),
        if (pin == null)
          const IconText(icon: AppIcons.info, text: S.shopNoPinHelp)
        else if (check != null && check.distanceKm != null)
          IconText(icon: AppIcons.info, text: S.shopRoadToOffice(formatKm(check.distanceKm! * s.rates.roadFactor))),
        if (check != null && !check.ok) ...[
          const SizedBox(height: Space.s),
          const InfoBanner.warning(text: S.shopOutsideCity, icon: AppIcons.warning),
        ],
        const SizedBox(height: Space.s),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            if (pin == null)
              AppButton.outlined(
                label: S.shopSetPin,
                icon: AppIcons.areas,
                onPressed: () => widget.onChanged(_map.center ?? office),
              )
            else
              AppButton.text(label: S.shopClearPin, onPressed: () => widget.onChanged(null)),
          ],
        ),
      ],
    );
  }
}
