import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/location_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/phone_field.dart';
import '../widgets/states.dart';
import '../widgets/store_banner.dart';
import 'cart_view.dart';
import 'crumbs.dart';
import 'location_bar.dart';
import 'order_alerts.dart';

/// Field limits match create_order.
const _maxName = 80, _maxAddress = 300, _maxLandmark = 150, _maxNote = 300;

enum _F { location, address, landmark, name, phone, receiverName, receiverPhone, note }

/// Your order (v2.0 section 3): items by shop, Deliver to, Your details, note, payment and
/// Place order, all on one page. /cart and /checkout lead here.
class OrderPage extends ConsumerStatefulWidget {
  const OrderPage({super.key});

  @override
  ConsumerState<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends ConsumerState<OrderPage> {
  final _saved = SavedDetails.load();
  late final _c = {
    _F.name: TextEditingController(text: _saved.name),
    _F.phone: TextEditingController(text: _saved.phone),
    _F.address: TextEditingController(text: _saved.address),
    _F.landmark: TextEditingController(text: _saved.landmark),
    _F.note: TextEditingController(),
    _F.receiverName: TextEditingController(text: ref.read(receiverDraftProvider).name),
    _F.receiverPhone: TextEditingController(text: ref.read(receiverDraftProvider).phone),
  };

  /// A returning customer sees their name and number as one card with Change.
  late bool _detailsOpen = _saved.name.trim().isEmpty || phoneError(_saved.phone) != null;

  /// Ordering for someone else. Off by default, for this order only.
  late bool _forOther = ref.read(receiverDraftProvider).on;

  Iterable<_F> get _fields => _F.values.where((f) => _forOther || (f != _F.receiverName && f != _F.receiverPhone));

  // The location node only lets errors scroll to the Deliver to card; it is not a Tab stop.
  final _focus = {for (final f in _F.values) f: FocusNode(skipTraversal: f == _F.location)};
  final _touched = <_F>{};
  final _errors = <_F, String?>{};
  bool _busy = false;
  late Future<void> _refresh;

  /// One client_ref per attempt; reused on retry so a weak signal or a double tap can't
  /// create two orders. A changed cart gets a new one.
  String _clientRef = const Uuid().v4();
  int _cartVersion = -1;

  /// After PRICE_CHANGED: the new total was shown, the next tap orders at it.
  bool _priceSeen = false;

  ({String text, String? action, String? route, bool contact})? _banner;
  final _bannerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _cartVersion = ref.read(cartProvider).version;
    for (final f in _focus.keys) {
      _focus[f]!.addListener(() {
        if (!_focus[f]!.hasFocus && mounted) {
          _touched.add(f);
          setState(() => _errors[f] = _validate(f));
        }
      });
    }
    // A message under a field goes away while typing, as soon as the value is right.
    for (final e in _c.entries) {
      e.value.addListener(() {
        if (mounted && _errors[e.key] != null && _validate(e.key) == null) setState(() => _errors[e.key] = null);
      });
    }
    // Prices and the fee are checked again each time the page opens.
    _refresh = refreshCart(ref).then((gone) {
      if (gone && mounted) AppSnackbar.show(context, S.shopGone);
    });
    Future.microtask(() => ref.invalidate(cartQuoteProvider));
    final loc = ref.read(deliveryLocationProvider);
    if (loc != null) _fillAddress(loc);
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _keepDraft() => ref
      .read(receiverDraftProvider.notifier)
      .set(ReceiverDraft(on: _forOther, name: _c[_F.receiverName]!.text, phone: _c[_F.receiverPhone]!.text));

  String? _validate(_F f) {
    final v = _c[f]?.text.trim() ?? '';
    return switch (f) {
      _F.name => v.isEmpty ? S.enterName : (v.length > _maxName ? S.tooLong(_maxName) : null),
      _F.phone => phoneError(v),
      _F.receiverName => v.isEmpty ? S.enterReceiverName : (v.length > _maxName ? S.tooLong(_maxName) : null),
      _F.receiverPhone => phoneError(v),
      _F.location => ref.read(deliveryLocationProvider) == null ? S.locationRequired : null,
      _F.address => v.isEmpty ? S.enterAddress : (v.length > _maxAddress ? S.tooLong(_maxAddress) : null),
      _F.landmark => v.length > _maxLandmark ? S.tooLong(_maxLandmark) : null,
      _F.note => v.length > _maxNote ? S.tooLong(_maxNote) : null,
    };
  }

  String? _err(_F f) => _touched.contains(f) ? _errors[f] : null;

  void _focusField(_F f) {
    // A field inside the closed details card opens it first.
    if ((f == _F.name || f == _F.phone) && !_detailsOpen) setState(() => _detailsOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus[f]!.requestFocus();
      final ctx = _focus[f]!.context;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3, duration: Motion.of(context, Motion.normal));
    });
  }

  /// Fills the address from the map lookup, but never over what was typed.
  void _fillAddress(DeliveryLocation l) {
    final c = _c[_F.address]!;
    if (c.text.trim().isEmpty && l.line.isNotEmpty) c.text = l.line;
  }

  Future<void> _changeLocation() async {
    final l = await openLocationPicker(context, ref);
    if (!mounted || l == null) return;
    _fillAddress(l);
    setState(() => _errors[_F.location] = null);
  }

  Future<void> _saveDetails() => SavedDetails(
    name: _c[_F.name]!.text.trim(),
    phone: _c[_F.phone]!.text.trim(),
    address: _c[_F.address]!.text.trim(),
    landmark: _c[_F.landmark]!.text.trim(),
  ).save();

  void _setBanner(String text, {String? action, String? route, bool contact = false}) {
    setState(() => _banner = (text: text, action: action, route: route, contact: contact));
    // The banner sits near the button; bring it into view so a refused order never looks
    // like nothing happened.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _bannerKey.currentContext;
      if (mounted && ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.5, duration: Motion.of(context, Motion.normal));
      }
    });
  }

  Future<void> _place() async {
    // Browsers allow sound only from a tap: unlock it now for order alerts.
    ref.read(orderAlertsProvider.notifier).unlock();
    _touched.addAll(_fields);
    for (final f in _F.values) {
      _errors[f] = _fields.contains(f) ? _validate(f) : null;
    }
    setState(() => _banner = null);
    final first = _fields.where((f) => _errors[f] != null).firstOrNull;
    if (first != null) return _focusField(first);

    final loc = ref.read(deliveryLocationProvider)!;
    setState(() => _busy = true);
    final ShopQuote? quote;
    try {
      quote = await ref.read(cartQuoteProvider.future);
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        _setBanner(S.networkFail);
      }
      return;
    }
    if (!mounted) return;
    final cart = ref.read(cartProvider);
    if (quote == null || !quote.ok) {
      setState(() => _busy = false);
      final status = ref.read(storeStatusProvider).value ?? StoreStatus.fallback;
      if (quote != null && quote.reason != 'RIDER_UNAVAILABLE') _setBanner(quoteRefusal(quote, cart, status));
      return;
    }
    if (cart.version != _cartVersion) {
      _clientRef = const Uuid().v4();
      _cartVersion = cart.version;
    }
    await _saveDetails();
    try {
      final placed = await ref.read(orderRepoProvider).createOrder({
        'client_ref': _clientRef,
        'kind': 'shop',
        'area_name': loc.areaName,
        'name': _c[_F.name]!.text.trim(),
        'phone': _c[_F.phone]!.text.trim(),
        'address': _c[_F.address]!.text.trim(),
        'landmark': _c[_F.landmark]!.text.trim(),
        'lat': loc.lat,
        'lng': loc.lng,
        'note': _c[_F.note]!.text.trim(),
        'items': [
          for (final l in cart.lines) {'menu_item_id': l.menuItemId, 'quantity': l.quantity},
        ],
        // The total shown on the button; the database refuses if it changed meanwhile.
        'expected_total': cart.subtotal + (quote.fee ?? 0),
        if (_forOther) 'receiver_name': _c[_F.receiverName]!.text.trim(),
        if (_forOther) 'receiver_phone': _c[_F.receiverPhone]!.text.trim(),
      });
      ref.read(receiverDraftProvider.notifier).clear();
      ref.read(orderAlertsProvider.notifier).track(placed.id, placed.orderNumber);
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(myOrdersProvider);
      _clientRef = const Uuid().v4();
      _priceSeen = false;
      if (!mounted) return;
      // Back from the confirmation goes Home, not here: put Home in the browser history
      // first, then the confirmation on top.
      final router = GoRouter.of(context);
      router.go('/');
      await WidgetsBinding.instance.endOfFrame;
      await Future<void>.delayed(Motion.fast);
      router.go('/order/${placed.id}/confirmed');
    } on PlaceOrderException catch (e) {
      if (mounted) await _handleError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleError(PlaceOrderException e) async {
    final status = ref.read(storeStatusProvider).value ?? StoreStatus.fallback;
    final cart = ref.read(cartProvider);
    void field(_F f, String msg) {
      setState(() {
        _errors[f] = msg;
        _touched.add(f);
      });
      _focusField(f);
    }

    if (e.network) return _setBanner(S.networkFail);
    switch (e.code) {
      case 'STORE_CLOSED' || 'RIDER_UNAVAILABLE':
        // The box above Place order says why, from the fresh state.
        ref.invalidate(storeStatusProvider);
        ref.invalidate(cartQuoteProvider);
      case 'RESTAURANT_CLOSED':
        ref.invalidate(restaurantsProvider);
        ref.invalidate(cartQuoteProvider);
        _setBanner(S.errRestaurantClosed);
      case 'ITEM_UNAVAILABLE':
        await refreshCart(ref);
        _setBanner(S.errItemUnavailable);
      case 'PRICE_CHANGED':
        // Show the new total once; the next tap orders at it.
        await refreshCart(ref);
        ref.invalidate(cartQuoteProvider);
        final q = await ref.read(cartQuoteProvider.future).catchError((_) => null);
        if (!mounted) return;
        _priceSeen = true;
        final total = ref.read(cartProvider).subtotal + (q?.fee ?? 0);
        _setBanner(S.priceChangedTotal(formatPrice(total)));
      case 'BELOW_MIN_ORDER':
        ref.invalidate(storeStatusProvider);
        _setBanner(S.errBelowMin(formatPrice(status.minOrder)));
      case 'LOCATION_REQUIRED':
        field(_F.location, S.locationRequired);
      case 'OUT_OF_RANGE' || 'SHOP_OUT_OF_RANGE' || 'SHOPS_TOO_FAR' || 'TOO_MANY_SHOPS':
        // The fee line and the shop it is about say why, with a way to fix it.
        ref.invalidate(cartQuoteProvider);
        final q = await ref.read(cartQuoteProvider.future).catchError((_) => null);
        if (!mounted) return;
        _setBanner(q != null && !q.ok ? quoteRefusal(q, cart, status) : S.errUnknown);
      case 'BAD_PHONE':
        field(_F.phone, S.errBadPhone);
      case 'RECEIVER_DETAILS':
        field(_c[_F.receiverName]!.text.trim().isEmpty ? _F.receiverName : _F.receiverPhone, S.errReceiverDetails);
      case 'BAD_RECEIVER_PHONE':
        field(_F.receiverPhone, S.errBadReceiverPhone);
      case 'MISSING_DETAILS':
        final f = [_F.name, _F.address].firstWhere((f) => _c[f]!.text.trim().isEmpty, orElse: () => _F.name);
        field(f, f == _F.name ? S.enterName : S.enterAddress);
      case 'TEXT_TOO_LONG':
        _setBanner(S.errTooLong);
        _focusField(
          [_F.address, _F.note, _F.landmark, _F.name].firstWhere((f) => _validate(f) != null, orElse: () => _F.address),
        );
      case 'BAD_QUANTITY':
        _setBanner(S.errBadQuantity(ref.read(cartProvider.notifier).maxQuantity));
      case 'EMPTY_CART':
        _setBanner(S.errEmptyCart, action: S.goHome, route: '/');
      case 'TOO_MANY_OPEN_ORDERS':
        _setBanner(S.errTooManyOpen, action: S.seeMyOrders, route: '/orders');
      case 'NOT_SIGNED_IN':
        _setBanner(S.errNotSignedIn);
      default:
        _setBanner(S.errUnknown, contact: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final phone = ref.watch(contactNumberProvider);
    final loc = ref.watch(deliveryLocationProvider);
    final quoteAsync = ref.watch(cartQuoteProvider);
    final quote = quoteAsync.value;
    final status = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
    final shops = ref.watch(restaurantsProvider).value;

    if (cart.isEmpty) {
      return PageScaffold(
        breadcrumbs: const [Crumbs.home, (S.cartTitle, null)],
        title: S.cartTitle,
        children: [
          EmptyState(
            icon: AppIcons.cart,
            message: S.cartEmpty,
            helper: S.cartEmptyPanel,
            actionLabel: S.cartEmptyAction,
            actionIcon: AppIcons.store,
            onAction: () => context.go('/'),
          ),
        ],
      );
    }

    final fee = quote != null && quote.ok ? quote.fee : null;
    final total = cart.subtotal + (fee ?? 0);
    final short = status.minOrder - cart.subtotal;
    // Each shop's own problem: closed now, or it doesn't deliver to the saved location.
    String? problemOf(String id, String name) {
      final r = shops?.where((x) => x.id == id).firstOrNull;
      if (shops != null && (r == null || !r.openNow)) return S.shopClosedRemove(name);
      if (quote != null && quote.reason == 'SHOP_OUT_OF_RANGE' && quote.shopId == id) return S.shopDoesntDeliver(name);
      return null;
    }

    final problems = {for (final s in cart.shops) s.id: problemOf(s.id, s.name)};
    final shopProblem = problems.values.any((p) => p != null);
    // A refusal about the whole cart: shops too far apart, too many shops, outside the city.
    final cartRefusal = quote != null && !quote.ok && quote.reason != 'SHOP_OUT_OF_RANGE'
        ? quoteRefusal(quote, cart, status)
        : null;
    final canPlace =
        status.ordering.canOrder && !cart.hasProblems && !shopProblem && short <= 0 && !quoteAsync.isLoading;
    final locError = _err(_F.location);

    final button = AppButton(
      label: _banner?.text == S.networkFail
          ? S.tryAgain
          : (fee == null ? S.placeOrderNoTotal : S.placeOrder(formatPrice(total))),
      large: true,
      expand: true,
      loading: _busy || (quoteAsync.isLoading && loc != null),
      onPressed: canPlace ? _place : null,
    );

    return FutureBuilder(
      future: _refresh,
      builder: (context, snap) => PageScaffold(
        breadcrumbs: const [Crumbs.home, (S.cartTitle, null)],
        title: S.cartTitle,
        maxWidth: Sizes.formMaxWidth,
        onRefresh: () async {
          setState(() => _refresh = refreshCart(ref));
          ref.invalidate(cartQuoteProvider);
          await _refresh;
        },
        bottomBar: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Closed or no rider: say so directly above Place order. Everything typed stays.
            if (!status.ordering.canOrder) ...[
              OrderingBanner(status: status, cart: true),
              const SizedBox(height: Space.m),
            ],
            button,
            const SizedBox(height: Space.xs),
            _HelpLine(onCall: () => callNumber(phone)),
          ],
        ),
        children: [
          AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (snap.hasError) ...[
                  InfoBanner.error(
                    text: S.loadError,
                    icon: AppIcons.wifiOff,
                    action: AppButton.tonal(
                      label: S.tryAgain,
                      onPressed: () => setState(() => _refresh = refreshCart(ref)),
                    ),
                  ),
                  const SizedBox(height: Space.l),
                ],
                if (cart.hasChanges) ...[
                  const InfoBanner.warning(text: S.cartChanged, icon: AppIcons.warning),
                  const SizedBox(height: Space.l),
                ],
                for (final (i, s) in cart.shops.indexed) ...[
                  if (i > 0) const SizedBox(height: Space.xl),
                  ShopGroup(
                    shopId: s.id,
                    shopName: s.name,
                    problem: problems[s.id],
                    onChangeLocation: quote?.reason == 'SHOP_OUT_OF_RANGE' && quote?.shopId == s.id
                        ? _changeLocation
                        : null,
                    compact: true,
                  ),
                ],
                if (short > 0) ...[
                  const SizedBox(height: Space.l),
                  InfoBanner(text: S.addMore(formatPrice(short)), icon: AppIcons.info),
                ],
                const SizedBox(height: Space.betweenSections),
                const SectionHeader(title: S.deliverTo),
                Focus(
                  focusNode: _focus[_F.location],
                  includeSemantics: false,
                  child: _DeliverTo(location: loc, error: locError != null, onChange: _changeLocation),
                ),
                if (locError != null) ...[
                  const SizedBox(height: Space.xs),
                  Text(locError, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
                ],
                if (cartRefusal != null && quote?.reason != 'RIDER_UNAVAILABLE') ...[
                  const SizedBox(height: Space.m),
                  InfoBanner.warning(
                    text: cartRefusal,
                    icon: AppIcons.warning,
                    action: switch (quote?.reason) {
                      'SHOPS_TOO_FAR' || 'TOO_MANY_SHOPS' => AppButton.text(
                        label: S.removeShop(cart.shops.last.name),
                        onPressed: () => removeShopWithUndo(context, ref, cart.shops.last.id),
                      ),
                      _ => AppButton.text(label: S.changeLocation, onPressed: _changeLocation),
                    },
                  ),
                ],
                const SizedBox(height: Space.fieldToField),
                AppTextField(
                  label: S.houseStreetShop,
                  controller: _c[_F.address],
                  focusNode: _focus[_F.address],
                  error: _err(_F.address),
                  hint: S.houseStreetShopHint,
                  autofillHints: const [AutofillHints.fullStreetAddress],
                  keyboardType: TextInputType.multiline,
                  maxLines: 3,
                  minLines: 1,
                  maxLength: _maxAddress,
                ),
                const SizedBox(height: Space.fieldToField),
                AppTextField(
                  label: S.nearbyLandmark,
                  optional: true,
                  controller: _c[_F.landmark],
                  focusNode: _focus[_F.landmark],
                  error: _err(_F.landmark),
                  hint: S.nearbyLandmarkHint,
                  textInputAction: TextInputAction.next,
                  maxLength: _maxLandmark,
                ),
                const SizedBox(height: Space.betweenSections),
                const SectionHeader(title: S.yourDetails),
                if (!_detailsOpen)
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.s, Space.m),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_c[_F.name]!.text.trim(), style: AppText.itemTitle),
                              Text(_c[_F.phone]!.text.trim(), style: AppText.bodySmall),
                            ],
                          ),
                        ),
                        AppButton.text(
                          label: S.change,
                          onPressed: () {
                            setState(() => _detailsOpen = true);
                            _focusField(_F.name);
                          },
                        ),
                      ],
                    ),
                  )
                else ...[
                  AppTextField(
                    label: S.name,
                    controller: _c[_F.name],
                    focusNode: _focus[_F.name],
                    error: _err(_F.name),
                    autofillHints: const [AutofillHints.name],
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    maxLength: _maxName,
                  ),
                  const SizedBox(height: Space.fieldToField),
                  PhoneField(
                    label: S.phone,
                    controller: _c[_F.phone]!,
                    focusNode: _focus[_F.phone],
                    error: _err(_F.phone),
                  ),
                ],
                const SizedBox(height: Space.s),
                _SwitchRow(
                  label: S.forSomeoneElse,
                  value: _forOther,
                  onChanged: (v) {
                    setState(() {
                      _forOther = v;
                      if (!v) {
                        for (final f in [_F.receiverName, _F.receiverPhone]) {
                          _errors[f] = null;
                          _touched.remove(f);
                        }
                      }
                    });
                    _keepDraft();
                    if (v) _focusField(_F.receiverName);
                  },
                ),
                if (_forOther) ...[
                  const SizedBox(height: Space.s),
                  AppTextField(
                    label: S.receiverName,
                    controller: _c[_F.receiverName],
                    focusNode: _focus[_F.receiverName],
                    error: _err(_F.receiverName),
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    maxLength: _maxName,
                    onChanged: (_) => _keepDraft(),
                  ),
                  const SizedBox(height: Space.fieldToField),
                  PhoneField(
                    label: S.receiverPhone,
                    controller: _c[_F.receiverPhone]!,
                    focusNode: _focus[_F.receiverPhone],
                    error: _err(_F.receiverPhone),
                    autofill: false,
                    onChanged: (_) => _keepDraft(),
                  ),
                  const SizedBox(height: Space.s),
                  IconText(
                    icon: AppIcons.cash,
                    text: fee == null ? S.receiverPaysCash : S.receiverPays(formatPrice(total)),
                  ),
                ],
                const SizedBox(height: Space.fieldToField),
                AppTextField(
                  label: S.note,
                  optional: true,
                  controller: _c[_F.note],
                  focusNode: _focus[_F.note],
                  error: _err(_F.note),
                  helper: S.noteHelp,
                  maxLines: 3,
                  minLines: 1,
                  maxLength: _maxNote,
                ),
                const SizedBox(height: Space.betweenSections),
                const SectionHeader(title: S.payment),
                AppCard(
                  child: CartBill(
                    subtotal: cart.subtotal,
                    quote: quote,
                    loading: quoteAsync.isLoading && loc != null,
                    feeText: loc == null
                        ? S.setLocationForFee
                        : (quote == null ? null : quoteRefusal(quote, cart, status)),
                    showCash: true,
                  ),
                ),
                if (_banner != null) ...[
                  const SizedBox(height: Space.l),
                  InfoBanner.error(
                    key: _bannerKey,
                    text: _banner!.text,
                    icon: _priceSeen ? AppIcons.info : AppIcons.error,
                    action: _banner!.contact
                        ? Wrap(
                            spacing: Space.s,
                            children: [
                              AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(phone)),
                              AppButton.tonal(
                                label: S.whatsapp,
                                icon: AppIcons.whatsapp,
                                onPressed: () => whatsappNumber(phone),
                              ),
                            ],
                          )
                        : _banner!.action == null
                        ? null
                        : AppButton.tonal(label: _banner!.action!, onPressed: () => context.go(_banner!.route!)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The saved location as one card with Change, or a button to set one.
class _DeliverTo extends StatelessWidget {
  const _DeliverTo({required this.location, required this.error, required this.onChange});
  final DeliveryLocation? location;
  final bool error;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final loc = location;
    if (loc == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: AppButton.outlined(label: S.setYourLocation, icon: AppIcons.locationOn, onPressed: onChange),
      );
    }
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.xs, Space.s, Space.xs),
      borderColor: error ? AppColors.primary : AppColors.divider,
      child: Row(
        children: [
          const Icon(AppIcons.locationOn, fill: 1, color: AppColors.primary, size: Sizes.iconSmall),
          const SizedBox(width: Space.m),
          Expanded(
            child: Text(placeName(loc), style: AppText.label, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
          AppButton.text(label: S.change, onPressed: onChange),
        ],
      ),
    );
  }
}

/// "Need help? Call us" under Place order.
class _HelpLine extends StatelessWidget {
  const _HelpLine({required this.onCall});
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(S.needHelpShort, style: AppText.bodySmall.copyWith(color: AppColors.textMuted)),
      AppButton.text(label: S.callUs, onPressed: onCall),
    ],
  );
}

/// A label with a switch, as one 48 px row that toggles on a tap anywhere.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      borderRadius: Radii.inputAll,
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touch),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppText.label)),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}
