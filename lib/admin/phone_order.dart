import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/admin_path.dart';
import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../customer/location_bar.dart' show pickPlace;
import '../data/admin_repo.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/phone_field.dart';
import '../widgets/form_frame.dart';
import '../widgets/qty_stepper.dart';
import '../widgets/search_field.dart';
import 'admin_widgets.dart';

/// Phone order (v2.0 section 9), loaded only when opened: the admin types in an order from a
/// call. It is saved through create_order with source 'phone', starts as Confirmed and makes no alert.
Future<void> showPhoneOrder(BuildContext context) => showItemSheetLike(context, const _PhoneOrder());

/// Full page on phones, a side sheet on computers, like the item form.
Future<void> showItemSheetLike(BuildContext context, Widget child) {
  final phone = MediaQuery.sizeOf(context).width < Breakpoints.medium;
  if (phone) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog.fullscreen(child: SafeArea(child: child)),
    );
  }
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: S.close,
    barrierColor: AppColors.scrim,
    pageBuilder: (context, _, _) => Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: AppColors.surface,
        elevation: Shadows.elevation,
        child: SizedBox(
          width: Sizes.sideSheetWidth,
          height: double.infinity,
          child: SafeArea(child: child),
        ),
      ),
    ),
  );
}

class _Line {
  _Line(this.item, this.shop);
  final MenuItem item;
  final Restaurant shop;
  int quantity = 1;
}

class _PhoneOrder extends ConsumerStatefulWidget {
  const _PhoneOrder();

  @override
  ConsumerState<_PhoneOrder> createState() => _PhoneOrderState();
}

class _PhoneOrderState extends ConsumerState<_PhoneOrder> {
  String _kind = 'shop';
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _landmark = TextEditingController();
  final _note = TextEditingController();
  final _what = TextEditingController();
  final _limit = TextEditingController();
  final _pickName = TextEditingController();
  final _pickPhone = TextEditingController();
  final _pickAddress = TextEditingController();
  final _fee = TextEditingController();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _lines = <_Line>[];
  String _payer = 'sender';
  DeliveryLocation? _drop;
  DeliveryLocation? _pick;
  bool _byHand = false;
  String? _lookedUp;
  String? _known;
  String? _error;
  final _errs = <String, String>{};
  bool _busy = false;
  num? _quoteFee;
  String? _quoteReason;
  bool _quoting = false;
  int _quoteSeq = 0;

  // One id per form, so a double tap or a retry never makes two orders.
  final _ref = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    _phone.addListener(_phoneChanged);
    for (final c in [_name, _address, _what, _limit, _pickName, _pickPhone, _pickAddress, _fee, _search]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _phone,
      _name,
      _address,
      _landmark,
      _note,
      _what,
      _limit,
      _pickName,
      _pickPhone,
      _pickAddress,
      _fee,
      _search,
    ]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _lines.isNotEmpty ||
      [_phone, _name, _address, _what, _pickName, _pickAddress].any((c) => c.text.trim().isNotEmpty);

  /// A known number fills in the last name and address, only where nothing is typed yet.
  Future<void> _phoneChanged() async {
    final p = normalizePhone(_phone.text);
    if (!isValidPhone(p) || p == _lookedUp) return;
    _lookedUp = p;
    try {
      final last = await ref.read(adminRepoProvider).lastOrderFor(p);
      if (!mounted || last == null || normalizePhone(_phone.text) != p) return;
      setState(() {
        _known = S.knownCustomer(last.orderNumber);
        if (_name.text.trim().isEmpty) _name.text = last.customerName;
        if (_address.text.trim().isEmpty) _address.text = last.address;
        if (_landmark.text.trim().isEmpty) _landmark.text = last.landmark ?? '';
        if (_drop == null && last.lat != null && last.lng != null) {
          _drop = DeliveryLocation(lat: last.lat!, lng: last.lng!, areaName: last.areaName);
        }
      });
      _requote();
    } catch (_) {
      // Filling in is a help only; the admin types the details.
    }
  }

  num get _subtotal => _lines.fold<num>(0, (s, l) => s + l.item.price * l.quantity);

  /// The fee from shop_quote or point_quote for the pins, unless it is set by hand.
  Future<void> _requote() async {
    final seq = ++_quoteSeq;
    final drop = _drop;
    if (_byHand || drop == null || (_kind == 'shop' && _lines.isEmpty)) {
      setState(() {
        _quoteFee = null;
        _quoteReason = null;
        _quoting = false;
      });
      return;
    }
    setState(() => _quoting = true);
    try {
      final repo = ref.read(locationRepoProvider);
      num? fee;
      String? reason;
      if (_kind == 'shop') {
        final q = await repo.shopQuote({for (final l in _lines) l.shop.id}.toList(), drop.lat, drop.lng);
        fee = q.ok ? q.fee : null;
        reason = q.ok ? null : q.reason;
      } else {
        final q = await repo.pointQuote((
          kind: _kind,
          pickLat: _pick?.lat,
          pickLng: _pick?.lng,
          lat: drop.lat,
          lng: drop.lng,
        ));
        fee = q.ok ? q.fee : null;
        reason = q.ok ? null : q.reason;
      }
      if (!mounted || seq != _quoteSeq) return;
      setState(() {
        _quoteFee = fee;
        _quoteReason = reason;
        _quoting = false;
      });
    } catch (_) {
      if (!mounted || seq != _quoteSeq) return;
      setState(() {
        _quoteFee = null;
        _quoteReason = 'NETWORK';
        _quoting = false;
      });
    }
  }

  Future<void> _setPin({required bool pickup}) async {
    final l = await pickPlace(
      context,
      initial: pickup ? _pick : _drop,
      title: pickup ? (_kind == 'errand' ? S.shopOnMap : S.pickupPoint) : S.deliverTo,
    );
    if (l == null || !mounted) return;
    setState(() => pickup ? _pick = l : _drop = l);
    _requote();
  }

  void _add(MenuItem item, Restaurant shop) {
    setState(() {
      final have = _lines.where((l) => l.item.id == item.id).firstOrNull;
      if (have != null) {
        have.quantity++;
      } else {
        _lines.add(_Line(item, shop));
      }
      _search.clear();
      _errs.remove('items');
    });
    _requote();
  }

  Future<void> _save() async {
    final errs = <String, String>{};
    final phoneErr = phoneError(_phone.text);
    if (phoneErr != null) errs['phone'] = phoneErr;
    if (_name.text.trim().isEmpty) errs['name'] = S.required;
    if (_address.text.trim().isEmpty) errs['address'] = S.required;
    if (_kind == 'shop' && _lines.isEmpty) errs['items'] = S.phoneOrderNoItems;
    if (_kind != 'shop' && _what.text.trim().isEmpty) errs['what'] = S.required;
    if (_kind == 'parcel') {
      if (_pickAddress.text.trim().isEmpty) errs['pickAddress'] = S.required;
      if (_pickName.text.trim().isEmpty) errs['pickName'] = S.required;
      final pe = phoneError(_pickPhone.text);
      if (pe != null) errs['pickPhone'] = pe;
    }
    num? limit;
    if (_kind == 'errand') {
      limit = num.tryParse(_limit.text.trim());
      if (limit == null || limit <= 0) errs['limit'] = S.enterNumber;
    }
    num? fee;
    if (_byHand) {
      fee = num.tryParse(_fee.text.trim());
      if (fee == null || fee < 0) errs['fee'] = S.enterNumber;
    } else if (_drop == null) {
      errs['pin'] = S.phoneOrderPinOrHand;
    }
    setState(() {
      _errs
        ..clear()
        ..addAll(errs);
      _error = errs.isEmpty ? null : S.checkMarkedFields;
    });
    if (errs.isNotEmpty) return;

    setState(() => _busy = true);
    final drop = _drop;
    final order = <String, Object?>{
      'client_ref': _ref,
      'kind': _kind,
      'name': _name.text.trim(),
      'phone': normalizePhone(_phone.text),
      'address': _address.text.trim(),
      'landmark': _landmark.text.trim(),
      'note': _note.text.trim(),
      'area_name': drop?.areaName ?? '',
      'lat': drop?.lat,
      'lng': drop?.lng,
      if (_byHand) 'fee_override': fee,
      if (_kind == 'shop')
        'items': [
          for (final l in _lines) {'menu_item_id': l.item.id, 'quantity': l.quantity},
        ],
      if (_kind != 'shop') 'what': _what.text.trim(),
      if (_kind == 'parcel') ...{
        'pickup_name': _pickName.text.trim(),
        'pickup_phone': normalizePhone(_pickPhone.text),
        'pickup_address': _pickAddress.text.trim(),
        'payer': _payer,
        // The person called in, so the one at the door is the receiver they named.
        'receiver_name': _name.text.trim(),
        'receiver_phone': normalizePhone(_phone.text),
      },
      if (_kind != 'shop') 'pickup_lat': _pick?.lat,
      if (_kind != 'shop') 'pickup_lng': _pick?.lng,
      if (_kind == 'errand') 'goods_limit': limit,
    };
    try {
      final placed = await ref.read(adminRepoProvider).createPhoneOrder(order);
      if (!mounted) return;
      final router = GoRouter.of(context);
      AppSnackbar.show(context, S.phoneOrderSaved(placed.orderNumber, formatPrice(placed.total)));
      Navigator.of(context).pop();
      router.go('$adminRoot/orders/${placed.id}');
    } on AdminCodeException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = S.phoneOrderError(e.code);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = S.somethingWrong;
      });
    }
  }

  Future<void> _close() async {
    if (!_dirty ||
        await AppDialog.confirm(
          context,
          title: S.leaveWithoutSaving,
          confirmLabel: S.leave,
          cancelLabel: S.keepEditing,
        )) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(storeStatusProvider).value;
    final closed = status != null && status.ordering != Ordering.open;
    Widget gap([double h = Space.fieldToField]) => SizedBox(height: h);

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(Space.xl, Space.l, Space.s, Space.s),
      child: Row(
        children: [
          Expanded(
            child: Semantics(header: true, child: Text(S.phoneOrder, style: AppText.title)),
          ),
          AppIconButton(icon: AppIcons.close, label: S.close, onPressed: _busy ? null : _close),
        ],
      ),
    );

    final kinds = SegmentedButton<String>(
      segments: const [
        ButtonSegment(value: 'shop', label: Text(S.kindShopItems)),
        ButtonSegment(value: 'parcel', label: Text(S.kindParcel)),
        ButtonSegment(value: 'errand', label: Text(S.kindErrand)),
      ],
      selected: {_kind},
      showSelectedIcon: false,
      onSelectionChanged: (v) {
        setState(() {
          _kind = v.first;
          _errs.clear();
          _error = null;
        });
        _requote();
      },
    );

    final fields = <Widget>[
      if (closed) ...[InfoBanner.warning(text: S.phoneOrderClosedNote, icon: AppIcons.info), gap()],
      kinds,
      gap(),
      PhoneField(label: S.customerPhone, controller: _phone, error: _errs['phone'], autofill: false),
      if (_known != null) ...[gap(Space.xs), Text(_known!, style: AppText.bodySmall)],
      gap(),
      AppTextField(
        label: S.customerName,
        controller: _name,
        error: _errs['name'],
        maxLength: 80,
        textCapitalization: TextCapitalization.words,
      ),
      gap(Space.betweenSections),
      if (_kind == 'shop') ..._itemFields(),
      if (_kind == 'parcel') ..._parcelFields(gap),
      if (_kind == 'errand') ..._errandFields(gap),
      gap(Space.betweenSections),
      const SectionHeader(title: S.deliverTo),
      AppTextField(
        label: S.houseStreetShop,
        controller: _address,
        error: _errs['address'],
        maxLength: 300,
        maxLines: 2,
        minLines: 1,
      ),
      gap(),
      AppTextField(label: S.landmarkLabel, controller: _landmark, optional: true, maxLength: 150),
      gap(),
      ..._pinFields(gap),
      gap(),
      AppTextField(label: S.noteLabel, controller: _note, optional: true, maxLength: 300, maxLines: 2, minLines: 1),
      gap(Space.betweenSections),
      _totals(),
    ];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _close();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const Divider(),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.all(Space.xl),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: fields),
            ),
          ),
          FormBar(
            error: _error,
            buttons: [
              AppButton.text(label: S.cancel, onPressed: _busy ? null : _close),
              AppButton(label: S.savePhoneOrder, loading: _busy, onPressed: _save),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _itemFields() {
    final menu = ref.watch(adminAllItemsProvider).value;
    final shops = ref.watch(adminRestaurantsProvider).value ?? const <Restaurant>[];
    final q = _search.text.trim().toLowerCase();
    final shopById = {for (final s in shops) s.id: s};
    final catShop = {for (final c in menu?.categories ?? const <Category>[]) c.id: c.restaurantId};
    final found = q.isEmpty || menu == null
        ? const <(MenuItem, Restaurant)>[]
        : [
            for (final i in menu.items)
              if (i.isAvailable && !i.isDraft && i.name.toLowerCase().contains(q))
                if (shopById[catShop[i.categoryId]] case final s? when s.isActive) (i, s),
          ].take(8).toList();
    return [
      const SectionHeader(title: S.itemsTitle),
      SearchField(controller: _search, hint: S.searchItemsAnyShop, onChanged: (_) {}),
      if (menu == null && ref.watch(adminAllItemsProvider).isLoading) ...[
        const SizedBox(height: Space.s),
        const LinearProgressIndicator(),
      ],
      for (final (i, s) in found)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(i.name),
          subtitle: Text('${s.name} · ${formatPrice(i.price)}'),
          trailing: const Icon(AppIcons.add),
          onTap: () => _add(i, s),
        ),
      if (q.isNotEmpty && menu != null && found.isEmpty) ...[
        const SizedBox(height: Space.s),
        const Text(S.noItemsMatch, style: AppText.bodySmall),
      ],
      const SizedBox(height: Space.m),
      for (final l in _lines)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.item.name, style: AppText.itemTitle),
                    Text('${l.shop.name} · ${formatPrice(l.item.price)}', style: AppText.bodySmall),
                  ],
                ),
              ),
              QtyStepper(
                quantity: l.quantity,
                itemName: l.item.name,
                onChanged: (n) {
                  setState(() => l.quantity = n);
                },
                onRemove: () {
                  setState(() => _lines.remove(l));
                  _requote();
                },
              ),
            ],
          ),
        ),
      if (_errs['items'] != null) Text(_errs['items']!, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
    ];
  }

  List<Widget> _parcelFields(Widget Function([double]) gap) => [
    const SectionHeader(title: S.kindParcel),
    AppTextField(label: S.whatIsIt, controller: _what, error: _errs['what'], maxLength: 500),
    gap(),
    AppTextField(
      label: S.pickupAddress,
      controller: _pickAddress,
      error: _errs['pickAddress'],
      maxLength: 300,
      maxLines: 2,
      minLines: 1,
    ),
    gap(),
    AppTextField(label: S.senderName, controller: _pickName, error: _errs['pickName'], maxLength: 80),
    gap(),
    PhoneField(label: S.senderPhone, controller: _pickPhone, error: _errs['pickPhone'], autofill: false),
    gap(),
    _pinRow(pickup: true),
    gap(),
    Text(S.whoPays, style: AppText.label),
    const SizedBox(height: Space.s),
    Wrap(
      spacing: Space.s,
      children: [
        for (final (v, label) in const [('sender', S.payerSender), ('receiver', S.payerReceiver)])
          ChoiceChip(label: Text(label), selected: _payer == v, onSelected: (_) => setState(() => _payer = v)),
      ],
    ),
  ];

  List<Widget> _errandFields(Widget Function([double]) gap) => [
    const SectionHeader(title: S.kindErrand),
    AppTextField(label: S.whatToBuy, controller: _what, error: _errs['what'], maxLength: 500, maxLines: 4, minLines: 2),
    gap(),
    AppTextField(
      label: S.dontSpendMore,
      controller: _limit,
      error: _errs['limit'],
      prefixText: 'Rs ',
      keyboardType: TextInputType.number,
      inputFormatters: digitsOnly,
    ),
    gap(),
    _pinRow(pickup: true),
  ];

  Widget _pinRow({required bool pickup}) {
    final l = pickup ? _pick : _drop;
    final label = pickup ? (_kind == 'errand' ? S.shopOnMapOptional : S.pickupPin) : S.deliveryPin;
    return Row(
      children: [
        Icon(AppIcons.locationOn, color: l == null ? AppColors.textMuted : AppColors.primary),
        const SizedBox(width: Space.s),
        Expanded(child: Text(l == null ? label : (l.areaName.isEmpty ? S.pinSet : l.areaName), style: AppText.body)),
        AppButton.text(
          label: l == null ? S.setPin : S.change,
          size: AppButtonSize.small,
          onPressed: () => _setPin(pickup: pickup),
        ),
      ],
    );
  }

  List<Widget> _pinFields(Widget Function([double]) gap) => [
    if (!_byHand) _pinRow(pickup: false),
    if (_errs['pin'] != null) Text(_errs['pin']!, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
    SwitchRow(
      label: S.noPinByHand,
      value: _byHand,
      onChanged: (v) {
        setState(() {
          _byHand = v;
          _errs.remove('pin');
        });
        _requote();
      },
    ),
    if (_byHand)
      AppTextField(
        label: S.deliveryFee,
        controller: _fee,
        error: _errs['fee'],
        prefixText: 'Rs ',
        keyboardType: TextInputType.number,
        inputFormatters: digitsOnly,
      ),
  ];

  Widget _totals() {
    final fee = _byHand ? num.tryParse(_fee.text.trim()) : _quoteFee;
    final sub = _kind == 'shop' ? _subtotal : null;
    final feeText = _byHand
        ? (fee == null ? '—' : formatPrice(fee))
        : _quoting
        ? S.working
        : _drop == null
        ? S.phoneOrderPinOrHand
        : _quoteReason != null
        ? S.phoneOrderError(_quoteReason!)
        : (fee == null ? '—' : formatPrice(fee));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sub != null) _row(S.itemsLabel, formatPrice(sub)),
          if (_kind == 'errand') _row(S.itemsLabel, S.priceOnReceipt),
          _row(S.deliveryFee, feeText),
          const Divider(),
          _row(
            _kind == 'errand' ? S.youPayAtMostAdmin : S.total,
            fee == null
                ? '—'
                : formatPrice((sub ?? 0) + fee + (_kind == 'errand' ? (num.tryParse(_limit.text.trim()) ?? 0) : 0)),
            bold: true,
          ),
          const SizedBox(height: Space.xs),
          const Text(S.phoneOrderTotalNote, style: AppText.bodySmall),
        ],
      ),
    );
  }

  Widget _row(String a, String b, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.xs),
    child: Row(
      children: [
        Expanded(child: Text(a, style: bold ? AppText.itemTitle : AppText.body)),
        Flexible(
          child: Text(b, textAlign: TextAlign.end, style: AppText.tabular(bold ? AppText.itemTitle : AppText.body)),
        ),
      ],
    ),
  );
}
