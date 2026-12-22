import 'package:flutter_map/flutter_map.dart' show MarkerLayer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/map_config.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/osm_map.dart';
import '../widgets/states.dart';
import 'admin_widgets.dart';

const _radiusChips = [1, 2, 3, 5, 10];
const _maxRadius = 50;

String _plain(num n) => formatKm(n);

/// Rider available switch. Also shown on the Dashboard.
class RiderSwitch extends ConsumerWidget {
  const RiderSwitch({super.key, required this.settings});
  final StoreStatus settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SwitchRow(
    label: S.riderAvailable,
    helper: settings.riderAvailable ? S.riderOnHelp : S.riderOffHelp,
    value: settings.riderAvailable,
    onChanged: (v) async {
      await runSave(context, () => ref.read(adminRepoProvider).updateSettings({'rider_available': v}));
      ref.invalidate(adminSettingsProvider);
      ref.invalidate(storeStatusProvider);
    },
  );
}

class DeliveryPage extends ConsumerWidget {
  const DeliveryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(adminSettingsProvider);
    return AdminPage(
      title: S.deliveryTitle,
      onRefresh: () async {
        ref.invalidate(adminBandsProvider);
        ref.invalidate(adminSettingsProvider);
        await ref.read(adminSettingsProvider.future);
      },
      children: [
        AsyncView(
          value: settings,
          onRetry: () => ref.invalidate(adminSettingsProvider),
          loading: const FormWidth(
            maxWidth: Sizes.readingMaxWidth,
            child: AppCard(child: SkeletonLines(lines: 8)),
          ),
          data: (s) => FormWidth(
            maxWidth: Sizes.readingMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(child: RiderSwitch(settings: s)),
                const SizedBox(height: Space.betweenSections),
                _AreaForm(key: ValueKey('${s.hubLat},${s.hubLng},${s.radiusKm},${s.riderOffMessage}'), settings: s),
                const SizedBox(height: Space.betweenSections),
                const _Bands(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AreaForm extends ConsumerStatefulWidget {
  const _AreaForm({super.key, required this.settings});
  final StoreStatus settings;

  @override
  ConsumerState<_AreaForm> createState() => _AreaFormState();
}

class _AreaFormState extends ConsumerState<_AreaForm> {
  late StoreStatus s = widget.settings;
  late final _radius = TextEditingController(text: _plain(s.radiusKm));
  late final _message = TextEditingController(text: s.riderOffMessage);
  late LatLng _hub = LatLng(s.hubLat, s.hubLng);
  late num _radiusValue = s.radiusKm;
  String? _radiusErr, _messageErr;
  bool _busy = false;

  @override
  void dispose() {
    _radius.dispose();
    _message.dispose();
    super.dispose();
  }

  void _setRadius(num km) {
    setState(() {
      _radiusValue = km;
      _radius.text = _plain(km);
      _radiusErr = null;
    });
  }

  Future<void> _save() async {
    final r = num.tryParse(_radius.text);
    setState(() {
      _radiusErr = r == null || r < 0.5 || r > _maxRadius ? S.radiusTooBig(_maxRadius) : null;
      _messageErr = _message.text.trim().isEmpty ? S.required : null;
    });
    if (_radiusErr != null || _messageErr != null) return;
    setState(() => _busy = true);
    final repo = ref.read(adminRepoProvider);
    final now = await repo.settings().then<StoreStatus?>((v) => v, onError: (_) => null);
    if (!mounted) return;
    if (!await okToSaveOver(context, s.areaFields, now?.areaFields)) {
      setState(() => _busy = false);
      return;
    }
    if (!mounted) return;
    final ok = await runSave(
      context,
      () => ref.read(adminRepoProvider).updateSettings({
        'delivery_radius_km': r,
        'hub_lat': double.parse(_hub.latitude.toStringAsFixed(6)),
        'hub_lng': double.parse(_hub.longitude.toStringAsFixed(6)),
        'rider_off_message': _message.text.trim(),
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      s = await repo.settings().catchError((_) => s);
      ref.invalidate(adminSettingsProvider);
      ref.invalidate(storeStatusProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final atDefault = s.hubLat == StoreStatus.defaultHubLat && s.hubLng == StoreStatus.defaultHubLng;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          label: S.riderOffMessage,
          controller: _message,
          error: _messageErr,
          maxLines: 3,
          minLines: 2,
          maxLength: 200,
        ),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: S.radiusToday),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            for (final km in _radiusChips)
              ChoiceChip(label: Text(S.kmChip(km)), selected: _radiusValue == km, onSelected: (_) => _setRadius(km)),
          ],
        ),
        const SizedBox(height: Space.l),
        AppTextField(
          label: S.radiusKm,
          controller: _radius,
          error: _radiusErr,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: decimalOnly,
          onChanged: (v) {
            final n = num.tryParse(v);
            if (n != null && n > 0 && n <= _maxRadius) setState(() => _radiusValue = n);
          },
        ),
        const SizedBox(height: Space.betweenSections),
        const SectionHeader(title: S.hub, subtitle: S.hubHelp),
        if (atDefault) ...[
          const InfoBanner.warning(text: S.hubDefaultNote, icon: AppIcons.warning),
          const SizedBox(height: Space.m),
        ],
        Semantics(
          label: S.mapLabel,
          child: ClipRRect(
            borderRadius: Radii.cardAll,
            child: SizedBox(
              height: 360,
              child: Stack(
                children: [
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: _hub,
                      initialZoom: MapConfig.zoomArea,
                      minZoom: MapConfig.minZoom,
                      maxZoom: MapConfig.maxZoom,
                      backgroundColor: AppColors.surfaceDim,
                      interactionOptions: mapGestures,
                      onTap: (_, p) => setState(() => _hub = p),
                    ),
                    children: [
                      const OsmTiles(),
                      DeliveryCircle(center: _hub, radiusKm: _radiusValue),
                      MarkerLayer(
                        markers: [
                          pinMarker(
                            _hub,
                            child: Builder(
                              builder: (ctx) => GestureDetector(
                                onPanUpdate: (d) {
                                  final cam = MapCamera.of(ctx);
                                  final p = cam.latLngToScreenOffset(_hub) + d.delta;
                                  setState(() => _hub = cam.screenOffsetToLatLng(p));
                                },
                                child: const MouseRegion(
                                  cursor: SystemMouseCursors.grab,
                                  child: MapPin(label: S.hubPin),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const OsmCredit(),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.s),
        const IconText(icon: AppIcons.info, text: S.straightLineNote),
        const SizedBox(height: Space.xl),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton(label: S.saveDeliveryArea, icon: AppIcons.check, loading: _busy, onPressed: _save),
        ),
      ],
    );
  }
}

class _Bands extends ConsumerWidget {
  const _Bands();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminBandsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: S.feesByDistance,
          subtitle: S.lastFeeNote,
          trailing: AppButton.tonal(
            label: S.addFee,
            icon: AppIcons.add,
            onPressed: () => _edit(context, ref, null, async.value ?? const []),
          ),
        ),
        AsyncView(
          value: async,
          onRetry: () => ref.invalidate(adminBandsProvider),
          loading: const AdminListSkeleton(),
          data: (list) => Spaced(
            gap: Space.m,
            children: [
              for (final b in list)
                AppCard(
                  onTap: () => _edit(context, ref, b, list),
                  padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.s, Space.s),
                  child: AdminListRow(
                    content: Text(
                      S.bandLine(formatKm(b.upToKm), formatPrice(b.fee)),
                      style: AppText.tabular(AppText.itemTitle),
                    ),
                    controls: [
                      AppIconButton(
                        icon: AppIcons.edit,
                        label: S.editFee,
                        onPressed: () => _edit(context, ref, b, list),
                      ),
                      AppIconButton(
                        icon: AppIcons.delete,
                        label: S.deleteFee,
                        onPressed: () => _delete(context, ref, b, list),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, DeliveryBand? b, List<DeliveryBand> all) async {
    final saved = await AppDialog.show<bool>(
      context,
      title: b == null ? S.addFee : S.editFee,
      builder: (_) => _BandForm(band: b, others: all.where((x) => x.id != b?.id).toList()),
    );
    if (saved == true) {
      ref.invalidate(adminBandsProvider);
      ref.invalidate(storeStatusProvider);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, DeliveryBand b, List<DeliveryBand> all) async {
    if (all.length <= 1) {
      AppSnackbar.show(context, S.keepOneFee);
      return;
    }
    final yes = await AppDialog.confirm(
      context,
      title: S.deleteFee,
      body: S.bandLine(formatKm(b.upToKm), formatPrice(b.fee)),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    await runSave(context, () => ref.read(adminRepoProvider).deleteBand(b.id!));
    ref.invalidate(adminBandsProvider);
    ref.invalidate(storeStatusProvider);
  }
}

class _BandForm extends ConsumerStatefulWidget {
  const _BandForm({this.band, required this.others});
  final DeliveryBand? band;
  final List<DeliveryBand> others;

  @override
  ConsumerState<_BandForm> createState() => _BandFormState();
}

class _BandFormState extends ConsumerState<_BandForm> {
  late final _km = TextEditingController(text: widget.band == null ? '' : formatKm(widget.band!.upToKm));
  late final _fee = TextEditingController(text: widget.band == null ? '' : formatKm(widget.band!.fee));
  String? _kmErr, _feeErr;
  bool _busy = false;

  @override
  void dispose() {
    _km.dispose();
    _fee.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final km = num.tryParse(_km.text);
    final fee = num.tryParse(_fee.text);
    setState(() {
      _kmErr = km == null || km <= 0 || km > 999
          ? S.enterNumber
          : (widget.others.any((o) => o.upToKm == km) ? S.bandExists : null);
      _feeErr = fee == null || fee < 0 ? S.enterNumber : null;
    });
    if (_kmErr != null || _feeErr != null) return;
    setState(() => _busy = true);
    final b = widget.band;
    if (b?.id != null) {
      final now = await ref
          .read(adminRepoProvider)
          .current('delivery_bands', b!.id!, DeliveryBand.fromJson)
          .catchError((_) => null);
      if (!mounted) return;
      if (!await okToSaveOver(context, b.editFields, now?.editFields)) {
        setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
    }
    final ok = await runSave(context, () => ref.read(adminRepoProvider).saveBand(widget.band?.id, km!, fee!));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Spaced(
    gap: Space.fieldToField,
    children: [
      AppTextField(
        label: S.upToKm,
        controller: _km,
        error: _kmErr,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: decimalOnly,
        autofocus: true,
      ),
      AppTextField(
        label: S.feeRs,
        controller: _fee,
        error: _feeErr,
        prefixText: 'Rs ',
        keyboardType: TextInputType.number,
        inputFormatters: decimalOnly,
        onSubmitted: (_) => _save(),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: Wrap(
          spacing: Space.s,
          children: [
            AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).pop(false)),
            AppButton(label: S.save, loading: _busy, onPressed: _save),
          ],
        ),
      ),
    ],
  );
}
