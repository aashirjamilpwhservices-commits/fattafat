import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/layout.dart';
import '../widgets/phone_field.dart';
import '../widgets/states.dart';
import '../widgets/store_banner.dart';
import 'crumbs.dart';
import 'location_bar.dart';
import 'location_text.dart';
import 'order_alerts.dart';
import 'order_parts.dart';
import 'call_us.dart';

/// Field limits match create_order.
const _maxName = 80, _maxAddress = 300, _maxLandmark = 150, _maxNote = 300, _maxWhat = 500;

enum _R {
  what,
  pickup,
  pickAddress,
  pickName,
  pickPhone,
  shopPin,
  limit,
  location,
  address,
  landmark,
  receiverName,
  receiverPhone,
  payer,
  name,
  phone,
  note,
}

/// Rider bulao at /rider (v2.0 section 6): Send a parcel and Buy for me on one page with two tabs.
/// /rider?for=parcel and /rider?for=errand open the right one; switching keeps what was typed.
class RiderPage extends ConsumerStatefulWidget {
  const RiderPage({super.key, this.kind});

  /// parcel or errand.
  final String? kind;

  @override
  ConsumerState<RiderPage> createState() => _RiderPageState();
}

class _RiderPageState extends ConsumerState<RiderPage> {
  final _saved = SavedDetails.load();
  late String _kind = widget.kind == 'errand' ? 'errand' : 'parcel';
  late final _c = {for (final f in _R.values) f: TextEditingController()};
  final _focus = {
    for (final f in _R.values)
      f: FocusNode(skipTraversal: f == _R.pickup || f == _R.shopPin || f == _R.location || f == _R.payer),
  };
  final _errors = <_R, String?>{};
  final _touched = <_R>{};

  /// Parcel: where it is picked up. Errand: the shop chosen on the map (empty for Any shop).
  DeliveryLocation? _pick;
  DeliveryLocation? _shopPin;
  bool _anyShop = true;
  String? _payer;
  late bool _detailsOpen = _saved.name.trim().isEmpty || phoneError(_saved.phone) != null;

  bool _busy = false;
  String _clientRef = const Uuid().v4();
  String? _banner;
  bool _bannerContact = false;
  final _bannerKey = GlobalKey();

  bool get _parcel => _kind == 'parcel';

  @override
  void initState() {
    super.initState();
    _c[_R.name]!.text = _saved.name;
    _c[_R.phone]!.text = _saved.phone;
    _c[_R.address]!.text = _saved.address;
    _c[_R.landmark]!.text = _saved.landmark;
    for (final f in _focus.keys) {
      _focus[f]!.addListener(() {
        if (!_focus[f]!.hasFocus && mounted && _fields.contains(f)) {
          _touched.add(f);
          setState(() => _errors[f] = _validate(f));
        }
      });
    }
    _buy.addListener(() {
      if (mounted && !_parcel && _errors[_R.what] != null && _validate(_R.what) == null) {
        setState(() => _errors[_R.what] = null);
      }
    });
    for (final e in _c.entries) {
      e.value.addListener(() {
        if (mounted && _errors[e.key] != null && _validate(e.key) == null) setState(() => _errors[e.key] = null);
      });
    }
  }

  @override
  void didUpdateWidget(RiderPage old) {
    super.didUpdateWidget(old);
    if (widget.kind != old.kind && widget.kind != null) _kind = widget.kind == 'errand' ? 'errand' : 'parcel';
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    _buy.dispose();
    super.dispose();
  }

  /// The fields of the open tab, top to bottom.
  List<_R> get _fields => _parcel
      ? const [
          _R.what,
          _R.pickup,
          _R.pickAddress,
          _R.pickName,
          _R.pickPhone,
          _R.location,
          _R.address,
          _R.landmark,
          _R.receiverName,
          _R.receiverPhone,
          _R.payer,
          _R.name,
          _R.phone,
          _R.note,
        ]
      : [
          _R.what,
          if (!_anyShop) _R.shopPin,
          _R.limit,
          _R.location,
          _R.address,
          _R.landmark,
          _R.name,
          _R.phone,
          _R.note,
        ];

  Rates get _rates => (ref.read(storeStatusProvider).value ?? StoreStatus.fallback).rates;

  String? _validate(_R f) {
    final v = f == _R.what ? _whatController.text.trim() : (_c[f]?.text.trim() ?? '');
    return switch (f) {
      _R.what =>
        v.isEmpty ? (_parcel ? S.enterWhat : S.enterWhatBuy) : (v.length > _maxWhat ? S.tooLong(_maxWhat) : null),
      _R.pickup => _pick == null ? S.errPickupRequired : null,
      _R.pickAddress => v.isEmpty ? S.enterAddress : (v.length > _maxAddress ? S.tooLong(_maxAddress) : null),
      _R.pickName => v.isEmpty ? S.enterSenderName : (v.length > _maxName ? S.tooLong(_maxName) : null),
      _R.pickPhone => phoneError(v),
      _R.shopPin => _shopPin == null ? S.locationRequired : null,
      _R.limit => _limitError(v),
      _R.location => ref.read(deliveryLocationProvider) == null ? S.locationRequired : null,
      _R.address => v.isEmpty ? S.enterAddress : (v.length > _maxAddress ? S.tooLong(_maxAddress) : null),
      _R.landmark => v.length > _maxLandmark ? S.tooLong(_maxLandmark) : null,
      _R.receiverName => v.isEmpty ? S.enterReceiverNameShort : (v.length > _maxName ? S.tooLong(_maxName) : null),
      _R.receiverPhone => phoneError(v),
      _R.payer => _payer == null ? S.choosePayer : null,
      _R.name => v.isEmpty ? S.enterName : (v.length > _maxName ? S.tooLong(_maxName) : null),
      _R.phone => phoneError(v),
      _R.note => v.length > _maxNote ? S.tooLong(_maxNote) : null,
    };
  }

  /// The parcel's "What is it?" and the errand's list are two fields, so switching keeps both.
  final _buy = TextEditingController();
  TextEditingController get _whatController => _parcel ? _c[_R.what]! : _buy;

  num? get _limit => num.tryParse(_c[_R.limit]!.text.trim());

  String? _limitError(String v) {
    final n = num.tryParse(v);
    if (n == null || n <= 0) return S.enterAmount;
    if (n > _rates.errandMax) return S.amountTooHigh(formatPrice(_rates.errandMax));
    return null;
  }

  String? _err(_R f) => _touched.contains(f) ? _errors[f] : null;

  void _focusField(_R f) {
    if ((f == _R.name || f == _R.phone) && !_detailsOpen) setState(() => _detailsOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final node = _focus[f]!;
      node.requestFocus();
      final ctx = node.context;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3, duration: Motion.of(context, Motion.normal));
    });
  }

  /// What point_quote is asked, or null while a needed pin is missing.
  PointAsk? _ask(DeliveryLocation? loc) {
    if (loc == null) return null;
    if (_parcel) {
      if (_pick == null) return null;
      return (kind: 'parcel', pickLat: _pick!.lat, pickLng: _pick!.lng, lat: loc.lat, lng: loc.lng);
    }
    final p = _anyShop ? null : _shopPin;
    return (kind: 'errand', pickLat: p?.lat, pickLng: p?.lng, lat: loc.lat, lng: loc.lng);
  }

  String? _quoteRefusal(PointQuote q, StoreStatus s) => switch (q.reason) {
    null => null,
    'SERVICE_OFF' => S.errServiceOff,
    'PICKUP_REQUIRED' => S.errPickupRequired,
    'PICKUP_OUT_OF_RANGE' => S.errPickupOutOfRange,
    'RIDER_UNAVAILABLE' => null, // the box above the button says it
    _ => quoteMessage(DeliveryQuote(ok: false, reason: q.reason), s),
  };

  Future<void> _setPickup() async {
    final l = await pickPlace(context, initial: _pick ?? ref.read(deliveryLocationProvider), title: S.pickupPoint);
    if (!mounted || l == null) return;
    setState(() {
      _pick = l;
      _errors[_R.pickup] = null;
      if (_c[_R.pickAddress]!.text.trim().isEmpty && l.line.isNotEmpty) _c[_R.pickAddress]!.text = l.line;
    });
  }

  Future<void> _setShopPin() async {
    final l = await pickPlace(context, initial: _shopPin ?? ref.read(deliveryLocationProvider), title: S.shopOnMap);
    if (!mounted || l == null) return;
    setState(() {
      _shopPin = l;
      _errors[_R.shopPin] = null;
    });
  }

  Future<void> _setDrop() async {
    final l = await openLocationPicker(context, ref);
    if (!mounted || l == null) return;
    if (_c[_R.address]!.text.trim().isEmpty && l.line.isNotEmpty) _c[_R.address]!.text = l.line;
    setState(() => _errors[_R.location] = null);
  }

  /// "I am the sender" or "I am the receiver": the customer's own name and number.
  void _me(_R name, _R phone) {
    setState(() {
      _c[name]!.text = _c[_R.name]!.text.trim();
      _c[phone]!.text = _c[_R.phone]!.text.trim();
      _errors[name] = null;
      _errors[phone] = null;
    });
    if (_c[name]!.text.isEmpty || phoneError(_c[phone]!.text) != null) _focusField(_R.name);
  }

  void _setBanner(String text, {bool contact = false}) {
    setState(() {
      _banner = text;
      _bannerContact = contact;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _bannerKey.currentContext;
      if (mounted && ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.5, duration: Motion.of(context, Motion.normal));
      }
    });
  }

  Future<void> _place() async {
    ref.read(orderAlertsProvider.notifier).unlock();
    final fields = _fields;
    _touched.addAll(fields);
    for (final f in _R.values) {
      _errors[f] = fields.contains(f) ? _validate(f) : null;
    }
    setState(() => _banner = null);
    final first = fields.where((f) => _errors[f] != null).firstOrNull;
    if (first != null) return _focusField(first);

    final loc = ref.read(deliveryLocationProvider)!;
    final ask = _ask(loc)!;
    setState(() => _busy = true);
    final PointQuote q;
    try {
      q = await ref.read(pointQuoteProvider(ask).future);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        _setBanner(S.networkFail);
      }
      return;
    }
    if (!mounted) return;
    final status = ref.read(storeStatusProvider).value ?? StoreStatus.fallback;
    if (!q.ok) {
      setState(() => _busy = false);
      final why = _quoteRefusal(q, status);
      if (why != null) _setBanner(why);
      return;
    }
    final name = _c[_R.name]!.text.trim(), phone = _c[_R.phone]!.text.trim();
    await SavedDetails(
      name: name,
      phone: phone,
      address: _c[_R.address]!.text.trim(),
      landmark: _c[_R.landmark]!.text.trim(),
    ).save();
    try {
      final placed = await ref.read(orderRepoProvider).createOrder({
        'client_ref': _clientRef,
        'kind': _kind,
        'name': name,
        'phone': phone,
        'area_name': loc.areaName,
        'address': _c[_R.address]!.text.trim(),
        'landmark': _c[_R.landmark]!.text.trim(),
        'lat': loc.lat,
        'lng': loc.lng,
        'note': _c[_R.note]!.text.trim(),
        'what': _whatController.text.trim(),
        // Customers pay only the rider's fee here; the database refuses if it changed meanwhile.
        'expected_total': q.fee,
        if (_parcel) ...{
          'pickup_lat': _pick!.lat,
          'pickup_lng': _pick!.lng,
          'pickup_address': _c[_R.pickAddress]!.text.trim(),
          'pickup_name': _c[_R.pickName]!.text.trim(),
          'pickup_phone': _c[_R.pickPhone]!.text.trim(),
          'receiver_name': _c[_R.receiverName]!.text.trim(),
          'receiver_phone': _c[_R.receiverPhone]!.text.trim(),
          'payer': _payer,
        } else ...{
          'goods_limit': _limit,
          if (!_anyShop && _shopPin != null) ...{
            'pickup_lat': _shopPin!.lat,
            'pickup_lng': _shopPin!.lng,
            'pickup_name': _c[_R.pickName]!.text.trim().isEmpty ? null : _c[_R.pickName]!.text.trim(),
          },
        },
      });
      ref.read(orderAlertsProvider.notifier).track(placed.id, placed.orderNumber);
      ref.invalidate(myOrdersProvider);
      _clientRef = const Uuid().v4();
      if (!mounted) return;
      final router = GoRouter.of(context);
      router.go('/');
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(Motion.fast);
      router.go('/order/${placed.id}/confirmed');
    } on PlaceOrderException catch (e) {
      if (mounted) _handleError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _handleError(PlaceOrderException e) {
    void field(_R f, String msg) {
      setState(() {
        _errors[f] = msg;
        _touched.add(f);
      });
      _focusField(f);
    }

    if (e.network) return _setBanner(S.networkFail);
    final status = ref.read(storeStatusProvider).value ?? StoreStatus.fallback;
    switch (e.code) {
      case 'STORE_CLOSED' || 'RIDER_UNAVAILABLE':
        ref.invalidate(storeStatusProvider);
      case 'SERVICE_OFF':
        ref.invalidate(storeStatusProvider);
        _setBanner(S.errServiceOff, contact: true);
      case 'PICKUP_REQUIRED':
        field(_R.pickup, S.errPickupRequired);
      case 'PICKUP_OUT_OF_RANGE':
        _setBanner(S.errPickupOutOfRange, contact: true);
      case 'BAD_PICKUP_PHONE':
        field(_R.pickPhone, S.errBadPickupPhone);
      case 'BAD_AMOUNT':
        field(_R.limit, S.errBadAmount);
      case 'AMOUNT_TOO_HIGH':
        ref.invalidate(storeStatusProvider);
        field(_R.limit, S.amountTooHigh(formatPrice(status.rates.errandMax)));
      case 'PRICE_CHANGED':
        // The fee shown is asked again; the next tap orders at it.
        final loc = ref.read(deliveryLocationProvider);
        final ask = _ask(loc);
        if (ask != null) ref.invalidate(pointQuoteProvider(ask));
        _setBanner(S.errPriceChanged);
      case 'LOCATION_REQUIRED':
        field(_R.location, S.locationRequired);
      case 'OUT_OF_RANGE':
        _setBanner(quoteMessage(const DeliveryQuote(ok: false, reason: 'OUT_OF_RANGE'), status));
      case 'BAD_PHONE':
        field(_R.phone, S.errBadPhone);
      case 'RECEIVER_DETAILS':
        field(_c[_R.receiverName]!.text.trim().isEmpty ? _R.receiverName : _R.receiverPhone, S.errReceiverDetails);
      case 'BAD_RECEIVER_PHONE':
        field(_R.receiverPhone, S.errBadReceiverPhone);
      case 'MISSING_DETAILS':
        final f = _fields.firstWhere((f) => _validate(f) != null, orElse: () => _R.name);
        field(f, _validate(f) ?? S.enterName);
      case 'TEXT_TOO_LONG':
        _setBanner(S.errTooLong);
      case 'TOO_MANY_OPEN_ORDERS':
        _setBanner(S.errTooManyOpen);
      case 'NOT_SIGNED_IN':
        _setBanner(S.errNotSignedIn);
      default:
        _setBanner(S.errUnknown, contact: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
    final rates = status.rates;
    final loc = ref.watch(deliveryLocationProvider);

    // A service the admin switched off isn't offered; with both off, say so.
    if (!rates.parcelOn && !rates.errandOn) {
      return PageScaffold(
        breadcrumbs: const [Crumbs.home, (S.riderTitle, null)],
        title: S.riderTitle,
        children: [
          EmptyState(
            icon: AppIcons.rider,
            message: S.errServiceOff,
            actionLabel: S.callUs,
            actionIcon: AppIcons.call,
            onAction: () => callUs(context),
          ),
        ],
      );
    }
    if (_parcel && !rates.parcelOn) _kind = 'errand';
    if (!_parcel && !rates.errandOn) _kind = 'parcel';

    final ask = _ask(loc);
    final quoteAsync = ask == null ? null : ref.watch(pointQuoteProvider(ask));
    final q = quoteAsync?.value;
    final loading = quoteAsync?.isLoading ?? false;
    final refusal = q == null ? null : _quoteRefusal(q, status);
    final limit = _limit;
    final payFirst = !_parcel && limit != null && limit > rates.errandAdvanceOver && limit <= rates.errandMax;

    final button = AppButton(
      label: _banner == S.networkFail ? S.tryAgain : S.callARider,
      large: true,
      expand: true,
      loading: _busy || loading,
      onPressed: status.ordering.canOrder && !loading ? _place : null,
    );

    Widget gap([double h = Space.fieldToField]) => SizedBox(height: h);
    Widget errorText(_R f) => _err(f) == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: Space.xs),
            child: Text(_err(f)!, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
          );
    Widget text(
      _R f,
      String label, {
      String? hint,
      String? helper,
      bool optional = false,
      int maxLength = _maxName,
      int lines = 1,
      int minLines = 1,
      TextCapitalization caps = TextCapitalization.none,
      TextEditingController? controller,
    }) => AppTextField(
      label: label,
      controller: controller ?? _c[f],
      focusNode: _focus[f],
      error: _err(f),
      hint: hint,
      helper: helper,
      optional: optional,
      maxLength: maxLength,
      maxLines: lines,
      minLines: minLines,
      textCapitalization: caps,
      keyboardType: lines > 1 ? TextInputType.multiline : null,
    );
    Widget place(_R f, DeliveryLocation? l, String setLabel, VoidCallback onTap) => Focus(
      focusNode: _focus[f],
      includeSemantics: false,
      child: l == null
          ? Align(
              alignment: Alignment.centerLeft,
              child: AppButton.outlined(label: setLabel, icon: AppIcons.locationOn, onPressed: onTap),
            )
          : DeliverToCard(location: l, error: _err(f) != null, onChange: onTap),
    );

    final tabs = SizedBox(
      width: double.infinity,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          if (rates.parcelOn)
            const ButtonSegment(value: 'parcel', label: Text(S.sendParcel), icon: Icon(AppIcons.parcel)),
          if (rates.errandOn)
            const ButtonSegment(value: 'errand', label: Text(S.buyForMe), icon: Icon(AppIcons.errand)),
        ],
        selected: {_kind},
        onSelectionChanged: (v) {
          setState(() {
            _kind = v.first;
            _banner = null;
          });
        },
      ),
    );

    final parcel = <Widget>[
      text(_R.what, S.whatIsIt, hint: S.whatIsItHint, maxLength: _maxWhat, lines: 4, minLines: 3),
      const SizedBox(height: Space.s),
      const IconText(icon: AppIcons.info, text: S.parcelRules),
      gap(Space.betweenSections),
      const SectionHeader(title: S.pickUpFrom),
      place(_R.pickup, _pick, S.setPickup, _setPickup),
      errorText(_R.pickup),
      gap(),
      text(_R.pickAddress, S.pickupAddress, hint: S.houseStreetShopHint, maxLength: _maxAddress, lines: 2),
      gap(),
      text(_R.pickName, S.senderName, caps: TextCapitalization.words),
      gap(),
      PhoneField(
        label: S.senderPhone,
        controller: _c[_R.pickPhone]!,
        focusNode: _focus[_R.pickPhone],
        error: _err(_R.pickPhone),
        autofill: false,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: AppButton.text(
          label: S.iAmSender,
          icon: AppIcons.person,
          onPressed: () => _me(_R.pickName, _R.pickPhone),
        ),
      ),
    ];

    final errand = <Widget>[
      text(_R.what, S.whatToBuy, hint: S.whatToBuyHint, maxLength: _maxWhat, lines: 4, minLines: 3, controller: _buy),
      gap(),
      Text(S.fromWhichShop, style: AppText.label),
      const SizedBox(height: Space.s),
      Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          ChoiceChip(
            label: const Text(S.anyShop),
            selected: _anyShop,
            onSelected: (_) => setState(() => _anyShop = true),
          ),
          ChoiceChip(
            avatar: const Icon(AppIcons.locationOn, size: Sizes.iconSmall),
            label: const Text(S.chooseOnMap),
            selected: !_anyShop,
            onSelected: (_) {
              setState(() => _anyShop = false);
              if (_shopPin == null) _setShopPin();
            },
          ),
        ],
      ),
      if (!_anyShop) ...[
        gap(),
        place(_R.shopPin, _shopPin, S.chooseOnMap, _setShopPin),
        errorText(_R.shopPin),
        gap(),
        text(_R.pickName, S.shopNameOptional, optional: true, caps: TextCapitalization.words),
      ],
      gap(),
      AppTextField(
        label: S.spendAtMost,
        controller: _c[_R.limit],
        focusNode: _focus[_R.limit],
        error: _err(_R.limit),
        prefixText: 'Rs ',
        hint: '1000',
        helper: S.spendHelp(formatPrice(rates.errandMax), formatPrice(rates.errandAdvanceOver)),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
        onChanged: (_) => setState(() {}),
      ),
      if (payFirst) ...[gap(Space.m), InfoBanner(text: S.payFirst(formatPrice(limit)), icon: AppIcons.info)],
    ];

    final drop = <Widget>[
      gap(Space.betweenSections),
      const SectionHeader(title: S.deliverTo),
      place(_R.location, loc, S.setYourLocation, _setDrop),
      errorText(_R.location),
      gap(),
      text(_R.address, S.houseStreetShop, hint: S.houseStreetShopHint, maxLength: _maxAddress, lines: 2),
      gap(),
      text(_R.landmark, S.nearbyLandmark, hint: S.nearbyLandmarkHint, optional: true, maxLength: _maxLandmark),
      if (_parcel) ...[
        gap(),
        text(_R.receiverName, S.receiverNameField, caps: TextCapitalization.words),
        gap(),
        PhoneField(
          label: S.receiverPhoneField,
          controller: _c[_R.receiverPhone]!,
          focusNode: _focus[_R.receiverPhone],
          error: _err(_R.receiverPhone),
          autofill: false,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: AppButton.text(
            label: S.iAmReceiver,
            icon: AppIcons.person,
            onPressed: () => _me(_R.receiverName, _R.receiverPhone),
          ),
        ),
        gap(Space.betweenSections),
        const SectionHeader(title: S.whoPays),
        Focus(
          focusNode: _focus[_R.payer],
          includeSemantics: false,
          child: Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final (v, label) in const [('sender', S.payerSender), ('receiver', S.payerReceiver)])
                ChoiceChip(
                  label: Text(label),
                  selected: _payer == v,
                  onSelected: (_) => setState(() {
                    _payer = v;
                    _errors[_R.payer] = null;
                  }),
                ),
            ],
          ),
        ),
        errorText(_R.payer),
      ],
    ];

    final details = <Widget>[
      gap(Space.betweenSections),
      const SectionHeader(title: S.yourDetails, subtitle: S.riderDetailsHelp),
      if (!_detailsOpen)
        AppCard(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.s, Space.m),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_c[_R.name]!.text.trim(), style: AppText.itemTitle),
                    Text(_c[_R.phone]!.text.trim(), style: AppText.bodySmall),
                  ],
                ),
              ),
              AppButton.text(
                label: S.change,
                onPressed: () {
                  setState(() => _detailsOpen = true);
                  _focusField(_R.name);
                },
              ),
            ],
          ),
        )
      else ...[
        AppTextField(
          label: S.name,
          controller: _c[_R.name],
          focusNode: _focus[_R.name],
          error: _err(_R.name),
          autofillHints: const [AutofillHints.name],
          textCapitalization: TextCapitalization.words,
          maxLength: _maxName,
        ),
        gap(),
        PhoneField(label: S.phone, controller: _c[_R.phone]!, focusNode: _focus[_R.phone], error: _err(_R.phone)),
      ],
      gap(),
      text(_R.note, S.note, optional: true, helper: S.noteHelp, maxLength: _maxNote, lines: 3),
    ];

    final payment = <Widget>[
      gap(Space.betweenSections),
      const SectionHeader(title: S.payment),
      AppCard(
        child: _RiderBill(
          errand: !_parcel,
          quote: q,
          loading: loading,
          refusal: loc == null ? S.setLocationForFee : (ask == null ? S.errPickupRequired : refusal),
          limit: limit,
          payer: _payer,
        ),
      ),
      if (!_parcel) ...[
        const SizedBox(height: Space.m),
        const Text(S.errandReceipt, style: AppText.bodySmall),
        const SizedBox(height: Space.xs),
        const Text(S.errandNotAllowed, style: AppText.bodySmall),
      ],
      if (_banner != null) ...[
        gap(Space.l),
        InfoBanner.error(
          key: _bannerKey,
          text: _banner!,
          icon: AppIcons.error,
          action: _bannerContact
              ? AppButton.tonal(
                  label: S.call,
                  icon: AppIcons.call,
                  onPressed: () => callUs(context, screen: CallScreen.error),
                )
              : null,
        ),
        if (!_bannerContact) ...[gap(Space.xs), const OrderByPhone()],
      ],
    ];

    return PageScaffold(
      breadcrumbs: const [Crumbs.home, (S.riderTitle, null)],
      title: S.riderTitle,
      maxWidth: Sizes.formMaxWidth,
      bottomBar: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!status.ordering.canOrder) ...[
            OrderingBanner(status: status, cart: true),
            const SizedBox(height: Space.m),
          ],
          button,
          const SizedBox(height: Space.xs),
          HelpLine(onCall: () => callUs(context)),
        ],
      ),
      children: [
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [tabs, gap(Space.l), ...(_parcel ? parcel : errand), ...drop, ...details, ...payment],
          ),
        ),
      ],
    );
  }
}

/// The rider's fee, and for Buy for me "You pay at most", from point_quote. Shimmers while it loads.
class _RiderBill extends StatelessWidget {
  const _RiderBill({
    required this.errand,
    required this.quote,
    required this.loading,
    required this.refusal,
    required this.limit,
    required this.payer,
  });
  final bool errand;
  final PointQuote? quote;
  final bool loading;
  final String? refusal;
  final num? limit;
  final String? payer;

  @override
  Widget build(BuildContext context) {
    final q = quote != null && quote!.ok ? quote : null;
    final muted = AppText.body.copyWith(color: AppColors.textMuted);
    Widget row(String label, Widget value) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: muted)),
        const SizedBox(width: Space.l),
        Flexible(
          child: Align(alignment: AlignmentDirectional.centerEnd, child: value),
        ),
      ],
    );
    Widget money(num v) => Text(formatPrice(v), style: AppText.tabular(AppText.body));
    final fee = q?.fee;
    final total = errand ? (limit == null || fee == null ? null : limit! + fee) : fee;
    return Spaced(
      gap: Space.s,
      children: [
        if (errand) row(S.itemsLabel, Text(S.priceOnReceipt, style: AppText.body, textAlign: TextAlign.end)),
        if (loading && q == null)
          row(S.riderFee, const Skeleton(width: Sizes.touch + Space.l))
        else if (q != null)
          row(q.tripKm == null ? S.riderFee : S.riderFeeKm(formatKm(q.tripKm!)), money(fee ?? 0))
        else
          row(S.riderFee, Text(refusal ?? S.setLocationForFee, style: AppText.body, textAlign: TextAlign.end)),
        const Divider(),
        Semantics(
          liveRegion: true,
          child: loading && q == null
              ? row(errand ? S.youPayAtMostLabel : S.youPay, const Skeleton(width: Sizes.touch + Space.xl))
              : KeyValueRow(
                  label: errand ? S.youPayAtMostLabel : S.youPay,
                  value: total == null ? '–' : formatPrice(total),
                  strong: true,
                ),
        ),
        IconText(
          icon: AppIcons.cash,
          text: !errand && payer == 'sender'
              ? S.payerSender
              : !errand && payer == 'receiver'
              ? S.payerReceiver
              : S.payCashAtDoor,
        ),
      ],
    );
  }
}
