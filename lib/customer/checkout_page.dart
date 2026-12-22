import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../core/formatters.dart';
import '../core/geo.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/cart.dart';
import '../data/catalog_repo.dart';
import '../data/models.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/layout.dart';
import '../widgets/money.dart';
import '../widgets/states.dart';
import 'cart_page.dart';

/// Field limits match place_order.
const _maxName = 80, _maxAddress = 300, _maxLandmark = 150, _maxNote = 300;

enum _F { name, phone, area, address, landmark, note }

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
  };
  final _focus = {for (final f in _F.values) f: FocusNode()};
  final _touched = <_F>{};
  final _errors = <_F, String?>{};
  late String? _areaId = _saved.areaId;
  ({double lat, double lng})? _loc;
  bool _locating = false;
  String? _locMessage;
  bool _busy = false;

  /// One client_ref per attempt; reused on retry so a weak signal or a
  /// double tap can't create two orders.
  String _clientRef = const Uuid().v4();
  int _cartVersion = -1;

  ({String text, String? action, String? route, bool contact})? _banner;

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
    // Reload prices and fees when checkout opens.
    Future.microtask(() => refreshCart(ref));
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
      _F.phone => isValidPhone(v) ? null : S.enterPhone,
      _F.area => _areaId == null ? S.chooseAreaError : null,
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

  Future<void> _shareLocation() async {
    setState(() {
      _locating = true;
      _locMessage = null;
    });
    final l = await currentLocation();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _loc = l;
      _locMessage = l == null ? S.locationDenied : null;
    });
  }

  Future<void> _saveDetails() => SavedDetails(
        name: _c[_F.name]!.text.trim(),
        phone: _c[_F.phone]!.text.trim(),
        areaId: _areaId,
        address: _c[_F.address]!.text.trim(),
        landmark: _c[_F.landmark]!.text.trim(),
      ).save();

  Future<void> _place(Area area) async {
    // Validate everything and jump to the first error.
    _touched.addAll(_F.values);
    for (final f in _F.values) {
      _errors[f] = _validate(f);
    }
    setState(() => _banner = null);
    final first = _F.values.where((f) => _errors[f] != null).firstOrNull;
    if (first != null) return _focusField(first);

    final cart = ref.read(cartProvider);
    if (cart.version != _cartVersion) {
      _clientRef = const Uuid().v4();
      _cartVersion = cart.version;
    }
    setState(() => _busy = true);
    await _saveDetails();
    try {
      final placed = await ref.read(orderRepoProvider).placeOrder(
            clientRef: _clientRef,
            restaurantId: cart.restaurantId!,
            areaId: area.id,
            name: _c[_F.name]!.text.trim(),
            phone: _c[_F.phone]!.text.trim(),
            address: _c[_F.address]!.text.trim(),
            landmark: _c[_F.landmark]!.text.trim(),
            lat: _loc?.lat,
            lng: _loc?.lng,
            note: _c[_F.note]!.text.trim(),
            items: [for (final l in cart.lines) (menuItemId: l.menuItemId, quantity: l.quantity)],
            expectedTotal: cart.subtotal + area.deliveryFee,
          );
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
      return;
    }
    switch (e.code) {
      case 'STORE_CLOSED':
        ref.invalidate(storeStatusProvider);
        _setBanner(S.errStoreClosed(formatTimeOfDay(status.opensAt), formatTimeOfDay(status.closesAt)));
      case 'RESTAURANT_CLOSED':
        ref.invalidate(restaurantsProvider);
        _setBanner(S.errRestaurantClosed, action: S.chooseAnother, route: '/');
      case 'ITEM_UNAVAILABLE':
        refreshCart(ref);
        _setBanner(S.errItemUnavailable, action: S.goToCart, route: '/cart');
      case 'PRICE_CHANGED':
        refreshCart(ref);
        ref.invalidate(activeAreasProvider);
        _setBanner(S.errPriceChanged);
      case 'BELOW_MIN_ORDER':
        ref.invalidate(storeStatusProvider);
        _setBanner(S.errBelowMin(formatPrice(status.minOrder)), action: S.goToCart, route: '/cart');
      case 'AREA_NOT_SERVED':
        ref.invalidate(activeAreasProvider);
        field(_F.area, S.errAreaNotServed);
      case 'BAD_PHONE':
        field(_F.phone, S.errBadPhone);
      case 'MISSING_DETAILS':
        _setBanner(S.errMissingDetails);
        final f = [_F.name, _F.address].firstWhere((f) => _c[f]!.text.trim().isEmpty, orElse: () => _F.name);
        field(f, f == _F.name ? S.enterName : S.enterAddress);
      case 'TEXT_TOO_LONG':
        _setBanner(S.errTooLong);
        final f = [_F.address, _F.note, _F.landmark, _F.name].firstWhere((f) => _validate(f) != null, orElse: () => _F.address);
        _focusField(f);
      case 'BAD_QUANTITY':
        _setBanner(S.errBadQuantity, action: S.goToCart, route: '/cart');
      case 'EMPTY_CART':
        _setBanner(S.errEmptyCart, action: S.goHome, route: '/');
      case 'TOO_MANY_OPEN_ORDERS':
        _setBanner(S.errTooManyOpen, action: S.seeMyOrders, route: '/orders');
      case 'NOT_SIGNED_IN':
        _setBanner(S.errNotSignedIn);
      default:
        setState(() => _banner = (text: S.errUnknown, action: null, route: null, contact: true));
    }
  }

  void _setBanner(String text, {String? action, String? route}) =>
      setState(() => _banner = (text: text, action: action, route: route, contact: false));

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final areasAsync = ref.watch(activeAreasProvider);
    final phone = ref.watch(contactNumberProvider);

    if (cart.isEmpty) {
      return PageScaffold(title: S.checkoutTitle, children: [
        EmptyState(
          icon: AppIcons.cart,
          message: S.cartEmpty,
          actionLabel: S.cartEmptyAction,
          onAction: () => context.go('/'),
        ),
      ]);
    }
    if (!areasAsync.hasValue) {
      return PageScaffold(
        title: S.checkoutTitle,
        maxWidth: Sizes.formMaxWidth,
        children: [
          if (areasAsync.hasError)
            ErrorState(onRetry: () => ref.invalidate(activeAreasProvider))
          else
            const AppCard(child: SkeletonLines(lines: 6)),
        ],
      );
    }
    final areas = areasAsync.requireValue;
    final area = areas.where((a) => a.id == _areaId).firstOrNull;
    if (_areaId != null && area == null && areas.isNotEmpty) _areaId = null;
    final total = cart.subtotal + (area?.deliveryFee ?? 0);
    final hasProblems = cart.hasProblems;

    return PageScaffold(
      title: S.checkoutTitle,
      maxWidth: Sizes.formMaxWidth,
      bottomBar: Builder(
        builder: (context) => AppButton(
          label: _banner?.text == S.networkFail
              ? S.tryAgain
              : S.placeOrder(formatPrice(area == null ? cart.subtotal : total)),
          large: true,
          expand: true,
          loading: _busy,
          onPressed: areas.isEmpty || hasProblems ? null : () {
            if (area == null) {
              _touched.add(_F.area);
              setState(() => _errors[_F.area] = S.chooseAreaError);
              _place(Area(id: '', name: '', deliveryFee: 0));
              return;
            }
            _place(area);
          },
        ),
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
              AppTextField(
                label: S.phone,
                controller: _c[_F.phone],
                focusNode: _focus[_F.phone],
                error: _err(_F.phone),
                hint: S.phoneHint,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 +\-]'))],
                maxLength: 20,
              ),
              const SizedBox(height: Space.fieldToField),
              if (areas.isEmpty)
                InfoBanner(
                  text: S.noAreas,
                  icon: AppIcons.info,
                  action: AppButton.tonal(label: S.callUs, icon: AppIcons.call, onPressed: () => callNumber(phone)),
                )
              else
                AppDropdown<String>(
                  label: S.area,
                  hint: S.chooseArea,
                  value: area?.id,
                  focusNode: _focus[_F.area],
                  error: _err(_F.area),
                  items: [
                    for (final a in areas)
                      DropdownMenuItem(
                        value: a.id,
                        child: Text(S.areaWithFee(a.name, formatPrice(a.deliveryFee)), overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) {
                    setState(() {
                      _areaId = v;
                      _touched.add(_F.area);
                      _errors[_F.area] = _validate(_F.area);
                    });
                    ref.read(savedAreaIdProvider.notifier).set(v);
                  },
                ),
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
              const FieldLabel(label: S.shareLocation, optional: true),
              const SizedBox(height: Space.s),
              if (_loc == null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: AppButton.outlined(
                    label: _locating ? S.gettingLocation : S.shareLocation,
                    icon: AppIcons.location,
                    loading: _locating,
                    onPressed: _shareLocation,
                  ),
                ),
                const SizedBox(height: Space.xs),
                Text(_locMessage ?? S.shareLocationHelp, style: AppText.bodySmall),
              ] else
                InfoBanner.success(
                  text: S.locationAdded,
                  icon: AppIcons.locationOn,
                  action: AppButton.text(label: S.removeLocation, onPressed: () => setState(() => _loc = null)),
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
                    const IconText(icon: AppIcons.cash, text: S.cashOnDeliveryHelp, style: AppText.body, color: AppColors.text),
                    BillSummary(
                      subtotal: cart.subtotal,
                      deliveryFee: area?.deliveryFee,
                      deliveryFeeText: S.chooseArea,
                    ),
                  ],
                ),
              ),
              if (_banner != null) ...[
                const SizedBox(height: Space.l),
                InfoBanner.error(
                  text: _banner!.text,
                  icon: AppIcons.error,
                  action: _banner!.contact
                      ? Wrap(spacing: Space.s, children: [
                          AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(phone)),
                          AppButton.tonal(label: S.whatsapp, icon: AppIcons.whatsapp, onPressed: () => whatsappNumber(phone)),
                        ])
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
