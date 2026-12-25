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
import '../widgets/form_frame.dart';
import '../widgets/layout.dart';
import '../widgets/vector_map.dart';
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

class DeliveryPage extends ConsumerStatefulWidget {
  const DeliveryPage({super.key});

  @override
  ConsumerState<DeliveryPage> createState() => _DeliveryPageState();
}

class _DeliveryPageState extends ConsumerState<DeliveryPage> {
  final _form = GlobalKey<_AreaFormState>();
  final _bar = FormBarController();

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(adminSettingsProvider);
    return AdminPage(
      title: S.deliveryTitle,
      bottomBar: settings.hasValue
          ? ListenableBuilder(
              listenable: _bar,
              builder: (context, _) => FormBar(
                error: _bar.error,
                buttons: [
                  AppButton(
                    label: S.saveDeliveryArea,
                    icon: AppIcons.check,
                    loading: _bar.busy,
                    onPressed: () => _form.currentState?._save(),
                  ),
                ],
              ),
            )
          : null,
      onRefresh: () async {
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
                // One form for the visit, so the rider switch never wipes what is typed.
                _AreaForm(key: _form, settings: s, bar: _bar),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AreaForm extends ConsumerStatefulWidget {
  const _AreaForm({super.key, required this.settings, required this.bar});
  final StoreStatus settings;
  final FormBarController bar;

  @override
  ConsumerState<_AreaForm> createState() => _AreaFormState();
}

class _AreaFormState extends ConsumerState<_AreaForm> {
  late StoreStatus s = widget.settings;
  late final _radius = TextEditingController(text: _plain(s.radiusKm));
  late final _message = TextEditingController(text: s.riderOffMessage);
  late LatLng _hub = LatLng(s.hubLat, s.hubLng);
  final _hubMap = VectorMapController();
  late num _radiusValue = s.radiusKm;
  String? _radiusErr, _messageErr;
  final _radiusFocus = FocusNode(), _messageFocus = FocusNode();

  List<Object?> get _values => [_radius.text.trim(), _message.text.trim(), _hub.latitude, _hub.longitude];
  late List<Object?> _start = [..._values];

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _changed();
  }

  void _changed() {
    final now = _values;
    var dirty = false;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _start[i]) dirty = true;
    }
    Unsaved.mark(this, dirty);
  }

  @override
  void initState() {
    super.initState();
    _start;
    _radius.addListener(_changed);
    _message.addListener(_changed);
  }

  @override
  void dispose() {
    Unsaved.mark(this, false);
    _radiusFocus.dispose();
    _messageFocus.dispose();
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
    final first = [if (_messageErr != null) _messageFocus, if (_radiusErr != null) _radiusFocus].firstOrNull;
    if (first != null) {
      widget.bar.error = S.checkMarkedFields;
      return focusField(first);
    }
    widget.bar.error = null;
    if (widget.bar.busy) return;
    widget.bar.busy = true;
    final repo = ref.read(adminRepoProvider);
    final now = await repo.settings().then<StoreStatus?>((v) => v, onError: (_) => null);
    if (!mounted) return;
    if (!await okToSaveOver(context, s.areaFields, now?.areaFields)) {
      widget.bar.busy = false;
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
    widget.bar.busy = false;
    if (ok) {
      _start = [..._values];
      Unsaved.mark(this, false);
      s = await repo.settings().catchError((_) => s);
      if (mounted) setState(() {});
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
          focusNode: _messageFocus,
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
          focusNode: _radiusFocus,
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
        ClipRRect(
          borderRadius: Radii.cardAll,
          child: SizedBox(
            height: 360,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The pin stays in the middle and the map moves under it; a tap moves the map there.
                VectorMap(
                  overlay: const MapCenterPin(label: S.hubPin),
                  center: _hub,
                  zoom: MapConfig.zoomArea,
                  controller: _hubMap,
                  cooperative: true,
                  circles: [MapCircle(_hub, _radiusValue)],
                  onIdle: (p) => setState(() => _hub = p),
                  onTap: (p) => _hubMap.moveTo(p),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s),
        const IconText(icon: AppIcons.info, text: S.straightLineNote),
      ],
    );
  }
}
