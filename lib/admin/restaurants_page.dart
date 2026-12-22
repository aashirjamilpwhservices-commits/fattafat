import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/async_view.dart';
import '../widgets/feedback.dart';
import '../widgets/food_image.dart';
import '../widgets/layout.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';

class RestaurantsPage extends ConsumerWidget {
  const RestaurantsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminRestaurantsProvider);
    final repo = ref.read(adminRepoProvider);
    Future<void> reload() => ref.refresh(adminRestaurantsProvider.future);

    return AdminPage(
      title: S.restaurantsTitle,
      onRefresh: reload,
      actions: [AppButton(label: S.addRestaurant, icon: AppIcons.add, onPressed: () => _edit(context, ref, null))],
      children: [
        const InfoBanner(
          icon: AppIcons.info,
          text: '${S.openToday}: ${S.openTodayHelp}. ${S.showInApp}: ${S.showInAppHelp}.',
        ),
        const SizedBox(height: Space.l),
        AsyncView(
          value: async,
          onRetry: () => ref.invalidate(adminRestaurantsProvider),
          loading: const AdminListSkeleton(),
          data: (list) => list.isEmpty
              ? EmptyState(
                  icon: AppIcons.store,
                  message: S.noRestaurants,
                  actionLabel: S.addRestaurant,
                  actionIcon: AppIcons.add,
                  onAction: () => _edit(context, ref, null),
                )
              : Spaced(
                  gap: Space.betweenCards(MediaQuery.sizeOf(context).width),
                  children: [
                    for (final r in list)
                      AppCard(
                        onTap: () => _edit(context, ref, r),
                        semanticLabel: r.name,
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final narrow = c.maxWidth < Breakpoints.medium - Space.xxxl;
                            final switches = Wrap(
                              spacing: Space.l,
                              runSpacing: Space.s,
                              children: [
                                _MiniSwitch(
                                  label: S.openToday,
                                  value: r.isOpen,
                                  onChanged: (v) async {
                                    await runSave(context, () => repo.saveRestaurant(r.id, {'is_open': v}));
                                    ref.invalidate(adminRestaurantsProvider);
                                  },
                                ),
                                _MiniSwitch(
                                  label: S.showInApp,
                                  value: r.isActive,
                                  onChanged: (v) async {
                                    await runSave(context, () => repo.saveRestaurant(r.id, {'is_active': v}));
                                    ref.invalidate(adminRestaurantsProvider);
                                  },
                                ),
                              ],
                            );
                            final info = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.name, style: AppText.title),
                                const SizedBox(height: Space.xs),
                                Wrap(
                                  spacing: Space.s,
                                  runSpacing: Space.xs,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (!r.isActive) const AppBadge(label: S.hidden, icon: AppIcons.visibilityOff),
                                    IconText(
                                      icon: AppIcons.schedule,
                                      text: S.hours(formatTimeOfDay(r.opensAt), formatTimeOfDay(r.closesAt)),
                                    ),
                                    IconText(icon: AppIcons.outForDelivery, text: S.aboutMinutes(r.etaMinutes)),
                                  ],
                                ),
                              ],
                            );
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FoodImage.square(
                                      url: r.imageUrl,
                                      semanticLabel: r.name,
                                      size: Sizes.touch + Space.l,
                                    ),
                                    const SizedBox(width: Space.l),
                                    Expanded(child: info),
                                    if (!narrow) ...[const SizedBox(width: Space.l), switches],
                                    AppIconButton(
                                      icon: AppIcons.menuBook,
                                      label: S.navMenu,
                                      onPressed: () => context.go('/admin/menu?r=${r.id}'),
                                    ),
                                  ],
                                ),
                                if (narrow) ...[const SizedBox(height: Space.s), switches],
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, WidgetRef ref, Restaurant? r) async {
    final saved = await AppDialog.show<bool>(
      context,
      title: r == null ? S.addRestaurant : S.editRestaurant,
      builder: (_) => _RestaurantForm(restaurant: r),
    );
    if (saved == true) ref.invalidate(adminRestaurantsProvider);
  }
}

class _MiniSwitch extends StatelessWidget {
  const _MiniSwitch({required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: AppText.label),
        const SizedBox(width: Space.s),
        Switch(value: value, onChanged: onChanged),
      ],
    ),
  );
}

class _RestaurantForm extends ConsumerStatefulWidget {
  const _RestaurantForm({this.restaurant});
  final Restaurant? restaurant;

  @override
  ConsumerState<_RestaurantForm> createState() => _RestaurantFormState();
}

class _RestaurantFormState extends ConsumerState<_RestaurantForm> {
  late final r = widget.restaurant;
  late final _name = TextEditingController(text: r?.name ?? '');
  late final _phone = TextEditingController(text: r?.phone ?? '');
  late final _eta = TextEditingController(text: '${r?.etaMinutes ?? 40}');
  late final _sort = TextEditingController(text: '${r?.sortOrder ?? 0}');
  late String _opens = (r?.opensAt ?? '12:00').substring(0, 5);
  late String _closes = (r?.closesAt ?? '23:00').substring(0, 5);
  late bool _isOpen = r?.isOpen ?? true;
  late bool _isActive = r?.isActive ?? true;
  late String? _image = r?.imageUrl;
  late String? _typeId = r?.storeTypeId;
  String? _typeErr;
  final _uploaded = <String>[];
  String? _nameErr, _etaErr, _phoneErr;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _eta, _sort]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final eta = int.tryParse(_eta.text);
    setState(() {
      _nameErr = _name.text.trim().isEmpty ? S.required : null;
      _etaErr = eta == null || eta <= 0 ? S.enterNumber : null;
      _phoneErr = _phone.text.trim().isNotEmpty && !isValidPhone(_phone.text) ? S.badContact : null;
      _typeErr = _typeId == null ? S.chooseShopType : null;
    });
    if (_nameErr != null || _etaErr != null || _phoneErr != null || _typeErr != null) return;
    setState(() => _busy = true);
    final repo = ref.read(adminRepoProvider);
    if (r != null) {
      final now = await repo.current('restaurants', r!.id, Restaurant.fromJson).catchError((_) => null);
      if (!mounted) return;
      if (!await okToSaveOver(context, r!.editFields, now?.editFields)) {
        setState(() => _busy = false);
        return;
      }
      if (!mounted) return;
    }
    final ok = await runSave(context, () async {
      await repo.saveRestaurant(r?.id, {
        'name': _name.text.trim(),
        'store_type_id': _typeId,
        'phone': _phone.text.trim().isEmpty ? null : normalizePhone(_phone.text),
        'image_url': _image,
        'opens_at': _opens,
        'closes_at': _closes,
        'eta_minutes': eta,
        'is_open': _isOpen,
        'is_active': _isActive,
        'sort_order': int.tryParse(_sort.text) ?? 0,
      });
      // Delete replaced photos only after a successful save.
      if (r?.imageUrl != null && r!.imageUrl != _image) await repo.deleteImageByUrl(r!.imageUrl);
      for (final u in _uploaded) {
        if (u != _image) await repo.deleteImageByUrl(u);
      }
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final repo = ref.read(adminRepoProvider);
    final hasOrders = await repo.restaurantHasOrders(r!.id);
    if (!mounted) return;
    if (hasOrders) {
      final hide = await AppDialog.confirm(
        context,
        title: S.deleteRestaurant,
        body: S.hasOrdersCantDelete,
        confirmLabel: S.hideFromApp,
      );
      if (hide && mounted) {
        final ok = await runSave(context, () => repo.saveRestaurant(r!.id, {'is_active': false}));
        if (ok && mounted) Navigator.of(context).pop(true);
      }
      return;
    }
    final yes = await AppDialog.confirm(
      context,
      title: S.deleteRestaurant,
      body: S.deleteRestaurantBody(r!.name),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!yes || !mounted) return;
    final ok = await runSave(context, () async {
      await repo.deleteRestaurant(r!.id);
      await repo.deleteImageByUrl(r!.imageUrl);
    });
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Spaced(
      gap: Space.fieldToField,
      children: [
        AppTextField(
          label: S.name,
          controller: _name,
          error: _nameErr,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
        ),
        Builder(
          builder: (context) {
            final types = ref.watch(adminStoreTypesProvider).value ?? const <StoreType>[];
            if (_typeId == null && types.isNotEmpty && r == null) _typeId = types.first.id;
            return AppDropdown<String>(
              label: S.shopType,
              hint: S.chooseShopType,
              value: types.any((t) => t.id == _typeId) ? _typeId : null,
              error: _typeErr,
              items: [
                for (final t in types)
                  DropdownMenuItem(
                    value: t.id,
                    child: Row(
                      children: [
                        Icon(AppIcons.shopType(t.icon), size: Sizes.iconInButton),
                        const SizedBox(width: Space.s),
                        Text(t.name),
                      ],
                    ),
                  ),
              ],
              onChanged: (v) => setState(() {
                _typeId = v;
                _typeErr = null;
              }),
            );
          },
        ),
        AppTextField(
          label: S.restaurantPhone,
          controller: _phone,
          error: _phoneErr,
          optional: true,
          helper: S.restaurantPhoneHelp,
          hint: S.phoneHint,
          keyboardType: TextInputType.phone,
        ),
        PhotoField(
          url: _image,
          label: _name.text,
          onChanged: (u) => setState(() {
            if (u != null) _uploaded.add(u);
            _image = u;
          }),
        ),
        Row(
          children: [
            Expanded(
              child: TimeField(label: S.opensAt, value: _opens, onChanged: (v) => setState(() => _opens = v)),
            ),
            const SizedBox(width: Space.l),
            Expanded(
              child: TimeField(label: S.closesAt, value: _closes, onChanged: (v) => setState(() => _closes = v)),
            ),
          ],
        ),
        const Text(S.sameTime24h, style: AppText.bodySmall),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: S.deliveryMinutes,
                controller: _eta,
                error: _etaErr,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
              ),
            ),
            const SizedBox(width: Space.l),
            Expanded(
              child: AppTextField(
                label: S.orderInList,
                controller: _sort,
                helper: S.orderInListHelp,
                keyboardType: TextInputType.number,
                inputFormatters: digitsOnly,
              ),
            ),
          ],
        ),
        SwitchRow(
          label: S.openToday,
          helper: S.openTodayHelp,
          value: _isOpen,
          onChanged: (v) => setState(() => _isOpen = v),
        ),
        SwitchRow(
          label: S.showInApp,
          helper: S.showInAppHelp,
          value: _isActive,
          onChanged: (v) => setState(() => _isActive = v),
        ),
        const SizedBox(height: Space.s),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            if (r != null) AppButton.text(label: S.deleteRestaurant, icon: AppIcons.delete, onPressed: _delete),
            Wrap(
              spacing: Space.s,
              children: [
                AppButton.text(label: S.cancel, onPressed: () => Navigator.of(context).pop(false)),
                AppButton(label: S.save, loading: _busy, onPressed: _save),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
