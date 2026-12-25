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
import '../widgets/phone_field.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/layout.dart';
import '../widgets/store_banner.dart';
import '../widgets/money.dart';
import '../widgets/states.dart';
import 'cart_page.dart';
import 'location_bar.dart';
import 'location_text.dart';
import 'order_alerts.dart';
import 'crumbs.dart';

/// Field limits match place_order.
const _maxName = 80, _maxAddress = 300, _maxLandmark = 150, _maxNote = 300;

enum _F { name, phone, receiverName, receiverPhone, location, address, landmark, note }

class CheckoutPage extends ConsumerStatefulWidget {
  const CheckoutPage({super.key});

  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage> {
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

  /// Ordering for someone else. Off by default, for this order only.
  late bool _forOther = ref.read(receiverDraftProvider).on;

  /// Fields that are in use: the receiver's only while the switch is on.
  Iterable<_F> get _fields => _F.values.where((f) => _forOther || (f != _F.receiverName && f != _F.receiverPhone));

  void _keepDraft() => ref
      .read(receiverDraftProvider.notifier)
      .set(ReceiverDraft(on: _forOther, name: _c[_F.receiverName]!.text, phone: _c[_F.receiverPhone]!.text));
  // The location node only lets errors scroll to the map card; it is not a Tab stop.
  final _focus = {for (final f in _F.values) f: FocusNode(skipTraversal: f == _F.location)};
  final _touched = <_F>{};
  final _errors = <_F, String?>{};
  bool _busy = false;

  /// One client_ref per attempt; reused on retry so a weak signal or a
  /// double tap can't create two orders.
  String _clientRef = const Uuid().v4();
  int _cartVersion = -1;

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
    // Reload prices and fees when checkout opens.
    Future.microtask(() {
      refreshCart(ref);
      ref.invalidate(deliveryQuoteProvider);
    });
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

  String? _validate(_F f) {
    final v = _c[f]?.text.trim() ?? '';
    return switch (f) {
      _F.name => v.isEmpty ? S.enterName : (v.length > _maxName ? S.tooLong(_maxName) : null),
      _F.phone => phoneError(v),
      _F.receiverName => v.isEmpty ? S.enterReceiverName : (v.length > _maxName ? S.tooLong(_maxName) : null),
      _F.receiverPhone => phoneError(v),
      _F.location => _locationError(),
      _F.address => v.isEmpty ? S.enterAddress : (v.length > _maxAddress ? S.tooLong(_maxAddress) : null),
      _F.landmark => v.length > _maxLandmark ? S.tooLong(_maxLandmark) : null,
      _F.note => v.length > _maxNote ? S.tooLong(_maxNote) : null,
    };
  }

  String? _err(_F f) => _touched.contains(f) ? _errors[f] : null;

  void _focusField(_F f) {
    _focus[f]!.requestFocus();
    final ctx = _focus[f]!.context;
    if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.3, duration: Motion.of(context, Motion.normal));
  }

  String? _locationError() {
    if (ref.read(deliveryLocationProvider) == null) return S.locationRequired;
    final q = ref.read(deliveryQuoteProvider).value;
    if (q != null && !q.ok) return quoteMessage(q, ref.read(storeStatusProvider).value ?? StoreStatus.fallback);
    return null;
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
    _touched.add(_F.location);
    // The quote reloads for the new pin; check again once it arrives.
    final q = await ref.read(deliveryQuoteProvider.future);
    if (!mounted) return;
    setState(() => _errors[_F.location] = q != null && !q.ok ? _locationError() : null);
  }

  Future<void> _saveDetails() => SavedDetails(
    name: _c[_F.name]!.text.trim(),
    phone: _c[_F.phone]!.text.trim(),
    address: _c[_F.address]!.text.trim(),
    landmark: _c[_F.landmark]!.text.trim(),
  ).save();

  Future<void> _place() async {
    // Browsers allow sound only from a tap: unlock it now for order alerts.
    ref.read(orderAlertsProvider.notifier).unlock();
    // Validate everything and jump to the first error.
    _touched.addAll(_fields);
    for (final f in _F.values) {
      _errors[f] = _fields.contains(f) ? _validate(f) : null;
    }
    setState(() => _banner = null);
    final first = _fields.where((f) => _errors[f] != null).firstOrNull;
    if (first != null) return _focusField(first);

    final loc = ref.read(deliveryLocationProvider)!;
    final DeliveryQuote? quote;
    try {
      setState(() => _busy = true);
      quote = await ref.read(deliveryQuoteProvider.future);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _banner = (text: S.networkFail, action: null, route: null, contact: false);
        });
        _showBanner();
      }
      return;
    }
    if (!mounted) return;
    if (quote == null || !quote.ok) {
      setState(() {
        _busy = false;
        _errors[_F.location] = _locationError();
      });
      return _focusField(_F.location);
    }

    final cart = ref.read(cartProvider);
    if (cart.version != _cartVersion) {
      _clientRef = const Uuid().v4();
      _cartVersion = cart.version;
    }
    setState(() => _busy = true);
    await _saveDetails();
    try {
      final placed = await ref
          .read(orderRepoProvider)
          .placeOrder(
            clientRef: _clientRef,
            restaurantId: cart.restaurantId!,
            areaName: loc.areaName,
            name: _c[_F.name]!.text.trim(),
            phone: _c[_F.phone]!.text.trim(),
            address: _c[_F.address]!.text.trim(),
            landmark: _c[_F.landmark]!.text.trim(),
            lat: loc.lat,
            lng: loc.lng,
            note: _c[_F.note]!.text.trim(),
            items: [for (final l in cart.lines) (menuItemId: l.menuItemId, quantity: l.quantity)],
            expectedTotal: cart.subtotal + (quote.fee ?? 0),
            receiverName: _forOther ? _c[_F.receiverName]!.text.trim() : null,
            receiverPhone: _forOther ? _c[_F.receiverPhone]!.text.trim() : null,
          );
      ref.read(receiverDraftProvider.notifier).clear();
      ref.read(orderAlertsProvider.notifier).track(placed.id, placed.orderNumber);
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(myOrdersProvider);
      _clientRef = const Uuid().v4();
      if (!mounted) return;
      // Back from the confirmation goes Home, not to checkout: put Home in
      // the browser history first, then the confirmation on top.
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
    final status = ref.read(storeStatusProvider).value ?? StoreStatus.fallback;
    void field(_F f, String msg) {
      setState(() {
        _errors[f] = msg;
        _touched.add(f);
      });
      _focusField(f);
    }

    if (e.network) {
      setState(() => _banner = (text: S.networkFail, action: null, route: null, contact: false));
      _showBanner();
      return;
    }
    switch (e.code) {
      case 'STORE_CLOSED':
        // The box above Place order says why, from the fresh state.
        ref.invalidate(storeStatusProvider);
      case 'RESTAURANT_CLOSED':
        ref.invalidate(restaurantsProvider);
        _setBanner(S.errRestaurantClosed, action: S.chooseAnother, route: '/');
      case 'ITEM_UNAVAILABLE':
        refreshCart(ref);
        _setBanner(S.errItemUnavailable, action: S.goToCart, route: '/cart');
      case 'PRICE_CHANGED':
        refreshCart(ref);
        ref.invalidate(deliveryBandsProvider);
        _setBanner(S.errPriceChanged);
      case 'BELOW_MIN_ORDER':
        ref.invalidate(storeStatusProvider);
        _setBanner(S.errBelowMin(formatPrice(status.minOrder)), action: S.goToCart, route: '/cart');
      case 'LOCATION_REQUIRED':
        field(_F.location, S.locationRequired);
      case 'RIDER_UNAVAILABLE':
        ref.invalidate(storeStatusProvider);
        ref.invalidate(deliveryQuoteProvider);
      case 'OUT_OF_RANGE':
        ref.invalidate(storeStatusProvider);
        ref.read(deliveryQuoteProvider.future).then((_) {
          if (mounted) field(_F.location, _locationError() ?? S.locationRequired);
        });
      case 'BAD_PHONE':
        field(_F.phone, S.errBadPhone);
      case 'RECEIVER_DETAILS':
        _setBanner(S.errReceiverDetails);
        field(_c[_F.receiverName]!.text.trim().isEmpty ? _F.receiverName : _F.receiverPhone, S.errReceiverDetails);
      case 'BAD_RECEIVER_PHONE':
        field(_F.receiverPhone, S.errBadReceiverPhone);
      case 'MISSING_DETAILS':
        _setBanner(S.errMissingDetails);
        final f = [_F.name, _F.address].firstWhere((f) => _c[f]!.text.trim().isEmpty, orElse: () => _F.name);
        field(f, f == _F.name ? S.enterName : S.enterAddress);
      case 'TEXT_TOO_LONG':
        _setBanner(S.errTooLong);
        final f = [
          _F.address,
          _F.note,
          _F.landmark,
          _F.name,
        ].firstWhere((f) => _validate(f) != null, orElse: () => _F.address);
        _focusField(f);
      case 'BAD_QUANTITY':
        _setBanner(S.errBadQuantity(ref.read(cartProvider.notifier).maxQuantity), action: S.goToCart, route: '/cart');
      case 'EMPTY_CART':
        _setBanner(S.errEmptyCart, action: S.goHome, route: '/');
      case 'TOO_MANY_OPEN_ORDERS':
        _setBanner(S.errTooManyOpen, action: S.seeMyOrders, route: '/orders');
      case 'NOT_SIGNED_IN':
        _setBanner(S.errNotSignedIn);
      default:
        setState(() => _banner = (text: S.errUnknown, action: null, route: null, contact: true));
        _showBanner();
    }
  }

  void _setBanner(String text, {String? action, String? route}) {
    setState(() => _banner = (text: text, action: action, route: route, contact: false));
    _showBanner();
  }

  /// The banner sits under the bill, near the button; bring it into view so a
  /// refused order never looks like nothing happened.
  void _showBanner() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _bannerKey.currentContext;
      if (mounted && ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.5, duration: Motion.of(context, Motion.normal));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final phone = ref.watch(contactNumberProvider);
    final loc = ref.watch(deliveryLocationProvider);
    final quoteAsync = ref.watch(deliveryQuoteProvider);
    final quote = quoteAsync.value;
    final status = ref.watch(storeStatusProvider).value ?? StoreStatus.fallback;
    final fee = quote != null && quote.ok ? quote.fee : null;

    if (cart.isEmpty) {
      return PageScaffold(
        breadcrumbs: [...Crumbs.cart(), (S.checkoutTitle, null)],
        title: S.checkoutTitle,
        children: [
          EmptyState(
            icon: AppIcons.cart,
            message: S.cartEmpty,
            actionLabel: S.cartEmptyAction,
            actionIcon: AppIcons.store,
            onAction: () => context.go('/'),
          ),
        ],
      );
    }
    final total = cart.subtotal + (fee ?? 0);
    final hasProblems = cart.hasProblems;
    final locError = _err(_F.location);

    return PageScaffold(
      breadcrumbs: [
        ...Crumbs.cart(shopId: cart.restaurantId, shopName: cart.restaurantName),
        (S.checkoutTitle, null),
      ],
      title: S.checkoutTitle,
      maxWidth: Sizes.formMaxWidth,
      bottomBar: Builder(
        builder: (context) {
          final button = AppButton(
            label: _banner?.text == S.networkFail
                ? S.tryAgain
                : (fee == null ? S.placeOrderNoTotal : S.placeOrder(formatPrice(total))),
            large: true,
            expand: true,
            loading: _busy,
            onPressed: hasProblems || !status.ordering.canOrder ? null : _place,
          );
          if (status.ordering.canOrder) return button;
          // Closed or no rider: say so directly above Place order. Everything typed stays.
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OrderingBanner(status: status, cart: true),
              const SizedBox(height: Space.m),
              button,
            ],
          );
        },
      ),
      children: [
        AutofillGroup(
          child: Spaced(
            gap: 0,
            children: [
              if (hasProblems) ...[
                InfoBanner.warning(
                  text: S.cartChanged,
                  icon: AppIcons.warning,
                  action: AppButton.tonal(label: S.goToCart, onPressed: () => context.go('/cart')),
                ),
                const SizedBox(height: Space.l),
              ],
              const SectionHeader(title: S.yourDetails),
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
              PhoneField(label: S.phone, controller: _c[_F.phone]!, focusNode: _focus[_F.phone], error: _err(_F.phone)),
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
                  if (v) WidgetsBinding.instance.addPostFrameCallback((_) => _focusField(_F.receiverName));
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
              const FieldLabel(label: S.deliverTo),
              const SizedBox(height: Space.s),
              Focus(
                focusNode: _focus[_F.location],
                includeSemantics: false,
                child: loc == null
                    ? Align(
                        alignment: Alignment.centerLeft,
                        child: AppButton.outlined(
                          label: S.setYourLocation,
                          icon: AppIcons.locationOn,
                          onPressed: _changeLocation,
                        ),
                      )
                    : AppCard(
                        padding: EdgeInsets.zero,
                        borderColor: locError != null ? AppColors.primary : AppColors.divider,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            LazyMapPreview(lat: loc.lat, lng: loc.lng, height: 140),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.s, Space.m),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(placeName(loc), style: AppText.itemTitle),
                                        Text(
                                          quoteAsync.isLoading && quote == null
                                              ? S.checkingDelivery
                                              : (quote == null ? '' : quoteMessage(quote, status)),
                                          style: AppText.bodySmall.copyWith(
                                            color: quote != null && !quote.ok ? AppColors.primary : AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  AppButton.text(label: S.change, onPressed: _changeLocation),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              if (locError != null) ...[
                const SizedBox(height: Space.xs),
                Text(locError, style: AppText.bodySmall.copyWith(color: AppColors.primary)),
              ],
              const SizedBox(height: Space.fieldToField),
              AppTextField(
                label: S.address,
                controller: _c[_F.address],
                focusNode: _focus[_F.address],
                error: _err(_F.address),
                hint: S.addressHint,
                autofillHints: const [AutofillHints.fullStreetAddress],
                keyboardType: TextInputType.multiline,
                maxLines: 4,
                minLines: 2,
                maxLength: _maxAddress,
              ),
              const SizedBox(height: Space.fieldToField),
              AppTextField(
                label: S.landmark,
                optional: true,
                controller: _c[_F.landmark],
                focusNode: _focus[_F.landmark],
                error: _err(_F.landmark),
                helper: S.landmarkHelp,
                textInputAction: TextInputAction.next,
                maxLength: _maxLandmark,
              ),
              const SizedBox(height: Space.fieldToField),
              AppTextField(
                label: S.note,
                optional: true,
                controller: _c[_F.note],
                focusNode: _focus[_F.note],
                error: _err(_F.note),
                helper: S.noteHelp,
                maxLines: 3,
                minLines: 2,
                maxLength: _maxNote,
              ),
              const SizedBox(height: Space.betweenSections),
              const SectionHeader(title: S.payment),
              AppCard(
                child: Spaced(
                  gap: Space.l,
                  children: [
                    const IconText(
                      icon: AppIcons.cash,
                      text: S.cashOnDeliveryHelp,
                      style: AppText.body,
                      color: AppColors.text,
                    ),
                    BillSummary(subtotal: cart.subtotal, deliveryFee: fee, deliveryFeeText: S.setLocationForFee),
                  ],
                ),
              ),
              if (_banner != null) ...[
                const SizedBox(height: Space.l),
                InfoBanner.error(
                  key: _bannerKey,
                  text: _banner!.text,
                  icon: AppIcons.error,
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
    );
  }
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
