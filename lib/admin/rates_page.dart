import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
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
import '../widgets/states.dart';
import 'admin_widgets.dart';

/// Rates: what customers pay, what the rider gets, and the limits (v2.0).
class RatesPage extends ConsumerStatefulWidget {
  const RatesPage({super.key});

  @override
  ConsumerState<RatesPage> createState() => _RatesPageState();
}

class _RatesPageState extends ConsumerState<RatesPage> {
  final _form = GlobalKey<_RatesFormState>();
  final _bar = FormBarController();

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(adminSettingsProvider);
    final rider = ref.watch(adminRiderRatesProvider);
    final both = settings.hasError
        ? AsyncValue<(StoreStatus, RiderRates)>.error(settings.error!, settings.stackTrace ?? StackTrace.empty)
        : rider.hasError
        ? AsyncValue<(StoreStatus, RiderRates)>.error(rider.error!, rider.stackTrace ?? StackTrace.empty)
        : settings.hasValue && rider.hasValue
        ? AsyncValue.data((settings.value!, rider.value!))
        : const AsyncValue<(StoreStatus, RiderRates)>.loading();
    return AdminPage(
      title: S.ratesTitle,
      subtitle: S.ratesNewOnly,
      bottomBar: both.hasValue
          ? ListenableBuilder(
              listenable: _bar,
              builder: (context, _) => FormBar(
                error: _bar.error,
                buttons: [
                  AppButton(
                    label: S.save,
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
        ref.invalidate(adminRiderRatesProvider);
        await ref.read(adminRiderRatesProvider.future);
      },
      children: [
        AsyncView(
          value: both,
          onRetry: () {
            ref.invalidate(adminSettingsProvider);
            ref.invalidate(adminRiderRatesProvider);
          },
          loading: const AppCard(child: SkeletonLines(lines: 10)),
          // One form for the visit: a refresh never wipes what is typed.
          data: (v) => _RatesForm(key: _form, rates: v.$1.rates, rider: v.$2, bar: _bar),
        ),
      ],
    );
  }
}

/// One number field: its limits, its focus and its error.
class _Field {
  _Field(this.label, num value, {this.helper, this.prefix = 'Rs ', this.min = 0, this.max = 100000, this.decimals = 0})
    : text = TextEditingController(text: _plain(value));
  final String label;
  final String? helper;
  final String prefix;
  final num min, max;
  final int decimals;
  final TextEditingController text;
  final focus = FocusNode();
  String? error;

  static String _plain(num n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

  num? get value {
    final v = num.tryParse(text.text.trim().replaceAll(',', ''));
    if (v == null || v < min || v > max) return null;
    return v;
  }

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

class _RatesForm extends ConsumerStatefulWidget {
  const _RatesForm({super.key, required this.rates, required this.rider, required this.bar});
  final Rates rates;
  final RiderRates rider;
  final FormBarController bar;

  @override
  ConsumerState<_RatesForm> createState() => _RatesFormState();
}

class _RatesFormState extends ConsumerState<_RatesForm> {
  late Rates r = widget.rates;
  late RiderRates rr = widget.rider;

  late final feeBase = _Field(S.ratesBaseFee, r.feeBase);
  late final feeKm = _Field(S.ratesPerKm, r.feePerKm, helper: S.ratesShopToCustomer);
  late final extraShop = _Field(S.ratesSecondShop, r.extraShopFee, helper: S.ratesEachExtraShopHelp);
  late final maxShops = _Field(S.ratesMaxShops, r.maxShops, prefix: '', min: 1, max: 5);
  late final gap = _Field(S.ratesMaxGap, r.maxShopGapKm, prefix: '', min: 0.1, max: 50, decimals: 2);
  late final road = _Field(
    S.ratesRoad,
    r.roadFactor,
    helper: S.ratesRoadHelp,
    prefix: 'x ',
    min: 1,
    max: 3,
    decimals: 2,
  );
  late final riderOrder = _Field(S.ratesEachOrder, rr.perOrder);
  late final riderKm = _Field(S.ratesPerKm, rr.perKm, helper: S.ratesWholeTrip);
  late final riderShop = _Field(S.ratesEachExtraShop, rr.extraShop);
  late final parcelBase = _Field(S.ratesBaseFee, r.parcelBase);
  late final parcelKm = _Field(S.ratesPerKm, r.parcelPerKm);
  late final errandBase = _Field(S.ratesBaseFee, r.errandBase);
  late final errandKm = _Field(S.ratesPerKm, r.errandPerKm);
  late final errandService = _Field(S.ratesServiceFee, r.errandServiceFee);
  late final errandMax = _Field(S.ratesMostForItems, r.errandMax, min: 1);
  late final errandAdvance = _Field(S.ratesPaidFirstAbove, r.errandAdvanceOver);
  late bool parcelOn = r.parcelOn, errandOn = r.errandOn;

  late final List<_Field> _all = [
    feeBase,
    feeKm,
    extraShop,
    maxShops,
    gap,
    road,
    riderOrder,
    riderKm,
    riderShop,
    parcelBase,
    parcelKm,
    errandBase,
    errandKm,
    errandService,
    errandMax,
    errandAdvance,
  ];

  List<Object?> get _values => [for (final f in _all) f.text.text.trim(), parcelOn, errandOn];
  late List<Object?> _start = [..._values];

  // Examples, worked out by the database while the admin types.
  static const _shopExamples = [(1.3, 1.3), (3.9, 2.6), (5.2, 1.3)];
  List<RatePreview?> _previews = List.filled(5, null);
  bool _previewFailed = false;
  Timer? _debounce;
  int _ask = 0;

  @override
  void initState() {
    super.initState();
    _start;
    for (final f in _all) {
      f.text.addListener(_changed);
    }
    _preview();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    Unsaved.mark(this, false);
    for (final f in _all) {
      f.dispose();
    }
    super.dispose();
  }

  void _changed() {
    final now = _values;
    var dirty = false;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _start[i]) dirty = true;
    }
    Unsaved.mark(this, dirty);
    _debounce?.cancel();
    _debounce = Timer(Motion.filterDelay, _preview);
  }

  /// Asks preview_rates for every example. An older answer never replaces a newer one.
  Future<void> _preview() async {
    final ask = ++_ask;
    final base = feeBase.value, km = feeKm.value, ro = riderOrder.value, rk = riderKm.value;
    final roadOk = road.value != null;
    if (base == null || km == null || ro == null || rk == null || !roadOk) {
      setState(() => _previews = List.filled(5, null));
      return;
    }
    final repo = ref.read(adminRepoProvider);
    Map<String, Object?> p(num b, num k, num office, num trip, [num service = 0]) => {
      'base': b,
      'per_km': k,
      'trip_km': trip,
      'office_km': office,
      'service': service,
      'rider_order': ro,
      'rider_km': rk,
    };
    try {
      final asks = <Future<RatePreview?>>[
        for (final (office, trip) in _shopExamples) repo.previewRates(p(base, km, office, trip)),
        if (parcelBase.value != null && parcelKm.value != null)
          repo.previewRates(p(parcelBase.value!, parcelKm.value!, 1.3, 2.6))
        else
          Future.value(null),
        if (errandBase.value != null && errandKm.value != null && errandService.value != null)
          repo.previewRates(p(errandBase.value!, errandKm.value!, 0, 2.6, errandService.value!))
        else
          Future.value(null),
      ];
      final out = await Future.wait(asks);
      if (!mounted || ask != _ask) return;
      setState(() {
        _previews = out;
        _previewFailed = false;
      });
    } catch (_) {
      if (!mounted || ask != _ask) return;
      setState(() => _previewFailed = true);
    }
  }

  String? _check(_Field f) {
    if (f.value != null) return null;
    if (identical(f, road)) return S.enterRoadFactor;
    if (identical(f, maxShops)) return S.enterMaxShops;
    if (identical(f, gap)) return S.enterGapKm;
    if (f.min > 0) return S.enterAmountAboveZero;
    return S.enterRupees;
  }

  Future<void> _save() async {
    setState(() {
      for (final f in _all) {
        f.error = _check(f);
      }
      if (maxShops.error == null && maxShops.value != maxShops.value!.roundToDouble()) maxShops.error = S.enterMaxShops;
    });
    final first = _all.where((f) => f.error != null).firstOrNull;
    if (first != null) {
      widget.bar.error = S.checkMarkedFields;
      return focusField(first.focus);
    }
    widget.bar.error = null;
    if (widget.bar.busy) return;
    widget.bar.busy = true;
    final repo = ref.read(adminRepoProvider);
    final customer = <String, Object?>{
      'fee_base': feeBase.value,
      'fee_per_km': feeKm.value,
      'extra_shop_fee': extraShop.value,
      'max_shops': maxShops.value!.round(),
      'max_shop_gap_km': gap.value,
      'road_factor': road.value,
      'parcel_on': parcelOn,
      'parcel_base': parcelBase.value,
      'parcel_per_km': parcelKm.value,
      'errand_on': errandOn,
      'errand_base': errandBase.value,
      'errand_per_km': errandKm.value,
      'errand_service_fee': errandService.value,
      'errand_max': errandMax.value,
      'errand_advance_over': errandAdvance.value,
    };
    final rider = <String, Object?>{
      'per_order': riderOrder.value,
      'per_km': riderKm.value,
      'extra_shop': riderShop.value,
    };
    final ok = await runSave(context, () => repo.saveRates(customer, rider), done: S.ratesSaved);
    if (!mounted) return;
    widget.bar.busy = false;
    if (ok) {
      _start = [..._values];
      Unsaved.mark(this, false);
      ref.invalidate(adminSettingsProvider);
      ref.invalidate(adminRiderRatesProvider);
      ref.invalidate(storeStatusProvider);
    }
  }

  Widget _grid(List<_Field> fields) => LayoutBuilder(
    builder: (context, c) {
      final cols = c.maxWidth >= 600 ? 3 : (c.maxWidth >= 400 ? 2 : 1);
      final w = (c.maxWidth - Space.l * (cols - 1)) / cols;
      return Wrap(
        spacing: Space.l,
        runSpacing: Space.m,
        children: [
          for (final f in fields)
            SizedBox(
              width: w,
              child: AppTextField(
                label: f.label,
                controller: f.text,
                focusNode: f.focus,
                helper: f.helper,
                error: f.error,
                prefixText: f.prefix.isEmpty ? null : f.prefix,
                keyboardType: TextInputType.numberWithOptions(decimal: f.decimals > 0),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(f.decimals > 0 ? r'[0-9.]' : r'[0-9,]'))],
                maxLength: 9,
                onChanged: (_) {
                  if (f.error != null) setState(() => f.error = null);
                },
              ),
            ),
        ],
      );
    },
  );

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: Space.betweenSections),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppText.title),
        const SizedBox(height: Space.m),
        ...children,
      ],
    ),
  );

  Widget _example(String title, RatePreview? p) => Container(
    margin: const EdgeInsets.only(bottom: Space.m),
    padding: const EdgeInsets.all(Space.m),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(Radii.card),
      border: Border.all(color: AppColors.divider),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppText.bodySmall.copyWith(color: AppColors.textMuted)),
        const SizedBox(height: Space.xs),
        if (p == null)
          Semantics(label: S.ratesExampleWorking, child: const SkeletonLines(lines: 3))
        else ...[
          _line(S.ratesCustomerPays, formatPrice(p.fee)),
          _line(S.ratesRiderGets, formatPrice(p.rider)),
          const SizedBox(height: Space.xs),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.s),
            decoration: BoxDecoration(
              color: p.left < 0 ? AppColors.primaryContainer : AppColors.deliveredBg,
              borderRadius: BorderRadius.circular(Radii.input),
            ),
            child: DefaultTextStyle.merge(
              style: AppText.body.copyWith(
                color: p.left < 0 ? AppColors.primary : AppColors.deliveredFg,
                fontWeight: FontWeight.w500,
              ),
              child: _line(p.left < 0 ? S.ratesLoss : S.ratesLeft, formatPrice(p.left.abs()), plain: true),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _line(String a, String b, {bool plain = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Expanded(child: Text(a, style: plain ? null : AppText.body)),
        Text(b, style: plain ? null : AppText.body),
      ],
    ),
  );

  Widget _examples({required bool shops, required bool parcel, required bool errand}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (shops) ...[
        Text(S.ratesExamples, style: AppText.title),
        const SizedBox(height: Space.xs),
        Text(S.ratesExamplesHelp, style: AppText.bodySmall.copyWith(color: AppColors.textMuted)),
        const SizedBox(height: Space.m),
        if (_previewFailed) ...[
          Text(S.somethingWrong, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
          const SizedBox(height: Space.s),
        ],
        _example(S.ratesNear(formatKm(1.3), formatKm(1.3)), _previews[0]),
        _example(S.ratesMiddle(formatKm(3.9), formatKm(2.6)), _previews[1]),
        _example(S.ratesFar(formatKm(5.2), formatKm(1.3)), _previews[2]),
      ],
      if (parcel) _example(S.ratesParcelExample(formatKm(2.6)), _previews[3]),
      if (errand) _example(S.ratesErrandExample(formatKm(2.6)), _previews[4]),
    ],
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final wide = c.maxWidth >= Sizes.dashboardWide;
      final fields = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _section(S.ratesShops, [
            _grid([feeBase, feeKm, extraShop, maxShops, gap, road]),
          ]),
          _section(S.ratesRider, [
            _grid([riderOrder, riderKm, riderShop]),
            if (!wide) ...[const SizedBox(height: Space.l), _examples(shops: true, parcel: false, errand: false)],
          ]),
          _section(S.ratesParcel, [
            SwitchRow(
              label: S.ratesParcelOn,
              helper: parcelOn ? null : S.ratesServiceOffHelp,
              value: parcelOn,
              onChanged: (v) {
                setState(() => parcelOn = v);
                _changed();
              },
            ),
            const SizedBox(height: Space.m),
            _grid([parcelBase, parcelKm]),
            if (!wide) ...[const SizedBox(height: Space.m), _examples(shops: false, parcel: true, errand: false)],
          ]),
          _section(S.ratesErrand, [
            SwitchRow(
              label: S.ratesErrandOn,
              helper: errandOn ? null : S.ratesServiceOffHelp,
              value: errandOn,
              onChanged: (v) {
                setState(() => errandOn = v);
                _changed();
              },
            ),
            const SizedBox(height: Space.m),
            _grid([errandBase, errandKm, errandService, errandMax, errandAdvance]),
            if (!wide) ...[const SizedBox(height: Space.m), _examples(shops: false, parcel: false, errand: true)],
          ]),
        ],
      );
      if (!wide) return AppCard(child: fields);
      return AppCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: fields),
            const SizedBox(width: Space.xl),
            Expanded(child: _examples(shops: true, parcel: true, errand: true)),
          ],
        ),
      );
    },
  );
}
