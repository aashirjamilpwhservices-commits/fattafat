import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/live.dart';
import '../data/models.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';
import '../widgets/phone_field.dart';
import '../widgets/states.dart';
import '../widgets/status_chip.dart';
import 'admin_widgets.dart';

// v2.0 admin order cards: the rider's link (section 7), the parcel or errand and its money
// steps, and giving back an advance (section 9).

/// Asks for an amount in rupees. Null when cancelled.
Future<num?> askAmount(
  BuildContext context, {
  required String title,
  required String label,
  required String confirmLabel,
  num? initial,
  String? helper,
  String? Function(num)? check,
}) => AppDialog.form<num>(
  context,
  title: title,
  builder: (c) => _AmountForm(label: label, confirmLabel: confirmLabel, initial: initial, helper: helper, check: check),
);

class _AmountForm extends StatefulWidget {
  const _AmountForm({required this.label, required this.confirmLabel, this.initial, this.helper, this.check});
  final String label;
  final String confirmLabel;
  final num? initial;
  final String? helper;
  final String? Function(num)? check;

  @override
  State<_AmountForm> createState() => _AmountFormState();
}

class _AmountFormState extends State<_AmountForm> {
  late final _c = TextEditingController(text: widget.initial == null ? '' : '${widget.initial!.round()}');
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final n = num.tryParse(_c.text.trim());
    final e = n == null ? S.enterAmount : widget.check?.call(n);
    if (e != null) return setState(() => _error = e);
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppTextField(
        label: widget.label,
        controller: _c,
        prefixText: 'Rs ',
        error: _error,
        helper: widget.helper,
        autofocus: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
        onSubmitted: (_) => _ok(),
      ),
      const SizedBox(height: Space.l),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          AppButton.text(label: S.cancel, onPressed: () => Navigator.pop(context)),
          const SizedBox(width: Space.s),
          AppButton(label: widget.confirmLabel, onPressed: _ok),
        ],
      ),
    ],
  );
}

/// The rider: name and phone (earlier riders suggested), then the private link with WhatsApp and
/// Copy link. Change rider makes a new link and stops the old one.
class RiderLinkCard extends ConsumerStatefulWidget {
  const RiderLinkCard({super.key, required this.order});
  final Order order;

  @override
  ConsumerState<RiderLinkCard> createState() => _RiderLinkCardState();
}

class _RiderLinkCardState extends ConsumerState<RiderLinkCard> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _editing = false;
  bool _busy = false;
  String? _error;
  List<({String name, String phone})> _riders = const [];

  @override
  void initState() {
    super.initState();
    ref
        .read(adminRepoProvider)
        .recentRiders()
        .then((r) {
          if (mounted) setState(() => _riders = r);
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _make() async {
    final name = _name.text.trim(), phone = _phone.text.trim();
    if (name.isEmpty || phoneError(phone) != null) return setState(() => _error = S.riderMissing);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final token = await ref.read(adminRepoProvider).makeRiderLink(widget.order.id, name, phone);
      ref.invalidate(riderLinkProvider(widget.order.id));
      if (!mounted) return;
      setState(() => _editing = false);
      _send(token, name, phone);
    } on AdminCodeException catch (e) {
      if (mounted) {
        setState(
          () => _error = switch (e.code) {
            'NOT_CONFIRMED' => S.riderNotConfirmed,
            'ADVANCE_NOT_PAID' => S.riderAdvanceNotPaid,
            _ => S.riderMissing,
          },
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = S.somethingWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _send(String token, String name, String phone) =>
      whatsappNumber(phone, S.riderLinkMessage(name, widget.order.orderNumber, riderJobLink(token)));

  Future<void> _copy(String token) async {
    await Clipboard.setData(ClipboardData(text: riderJobLink(token)));
    if (mounted) AppSnackbar.show(context, S.copied);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final link = ref.watch(riderLinkProvider(o.id));
    final l = link.value;
    final active = o.status == OrderStatus.confirmed || o.status == OrderStatus.outForDelivery;
    final form = l == null || _editing;

    Widget fields() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Autocomplete<({String name, String phone})>(
          optionsBuilder: (v) {
            final q = v.text.trim().toLowerCase();
            return _riders.where((r) => q.isEmpty || r.name.toLowerCase().contains(q) || r.phone.contains(q)).take(6);
          },
          displayStringForOption: (r) => r.name,
          onSelected: (r) {
            _name.text = r.name;
            _phone.text = r.phone;
          },
          fieldViewBuilder: (context, c, focus, submit) {
            if (c.text.isEmpty && _name.text.isNotEmpty) c.text = _name.text;
            c.addListener(() => _name.text = c.text);
            return AppTextField(
              label: S.riderNameLabel,
              controller: c,
              focusNode: focus,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
            );
          },
        ),
        const SizedBox(height: Space.fieldToField),
        PhoneField(label: S.riderPhoneLabel, controller: _phone, autofill: false),
        if (_error != null) ...[const SizedBox(height: Space.s), InfoBanner.error(text: _error!, icon: AppIcons.error)],
        const SizedBox(height: Space.m),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.s,
          children: [
            AppButton(
              label: l == null ? S.makeRiderLink : S.saveNewRider,
              icon: AppIcons.whatsapp,
              loading: _busy,
              onPressed: active ? _make : null,
            ),
            if (_editing) AppButton.text(label: S.cancel, onPressed: () => setState(() => _editing = false)),
          ],
        ),
        if (!active) ...[const SizedBox(height: Space.xs), const Text(S.riderNotConfirmed, style: AppText.bodySmall)],
      ],
    );

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: S.riderCardTitle),
          if (link.isLoading && !link.hasValue)
            const SkeletonLines(lines: 2)
          else if (form)
            fields()
          else ...[
            Row(
              children: [
                const Icon(AppIcons.rider, color: AppColors.textMuted),
                const SizedBox(width: Space.s),
                Expanded(child: Text('${l.riderName} · ${displayPhone(l.riderPhone)}', style: AppText.itemTitle)),
              ],
            ),
            const SizedBox(height: Space.xs),
            _Progress(order: o),
            const SizedBox(height: Space.m),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                AppButton.tonal(
                  label: S.whatsapp,
                  icon: AppIcons.whatsapp,
                  onPressed: () => _send(l.token, l.riderName, l.riderPhone),
                ),
                AppButton.outlined(label: S.copyLink, icon: AppIcons.copy, onPressed: () => _copy(l.token)),
                if (active)
                  AppButton.text(
                    label: S.changeRider,
                    onPressed: () => setState(() {
                      _editing = true;
                      _name.clear();
                      _phone.clear();
                    }),
                  ),
              ],
            ),
            if (active) ...[const SizedBox(height: Space.xs), const Text(S.changeRiderHelp, style: AppText.bodySmall)],
          ],
        ],
      ),
    );
  }
}

/// What the rider has done so far, live from the order.
class _Progress extends StatelessWidget {
  const _Progress({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final lines = <String>[
      if (o.run.isShop)
        for (final st in o.stores)
          if (!st.cancelled) '${st.name}: ${st.picked ? S.shopPicked : S.notPicked}',
      if (o.run.isParcel) o.run.pickedAt == null ? S.notPicked : S.stepPickedUp,
      if (o.run.isErrand) o.run.goodsActual == null ? S.notBoughtYet : S.stepItemsBought,
      if (o.status == OrderStatus.delivered) S.delivered,
    ];
    return Text(lines.join(' · '), style: AppText.bodySmall);
  }
}

/// A parcel or an errand: what it is, the pick-up, and for an errand the money steps.
class RunCard extends ConsumerStatefulWidget {
  const RunCard({super.key, required this.order});
  final Order order;

  @override
  ConsumerState<RunCard> createState() => _RunCardState();
}

class _RunCardState extends ConsumerState<RunCard> {
  bool _busy = false;

  Order get o => widget.order;

  void _refresh() {
    ref.read(liveProvider.notifier).catchUp();
  }

  /// Runs one step; shows "Saved" or the reason it was refused.
  Future<void> _run(Future<String?> Function() action, {String done = S.saved}) async {
    setState(() => _busy = true);
    try {
      final code = await action();
      if (!mounted) return;
      AppSnackbar.show(context, switch (code) {
        null => done,
        'ADVANCE_TOO_LOW' => S.advanceTooLow(formatPrice(o.run.goodsLimit ?? 0)),
        'ADVANCE_NOT_PAID' => S.riderAdvanceNotPaid,
        'OVER_LIMIT' => S.overLimitAdmin(formatPrice(o.run.goodsLimit ?? 0)),
        'AMOUNT_TOO_HIGH' => S.limitTooHigh,
        'NOT_ALLOWED' => S.cantChangeNow,
        _ => S.enterAmount,
      });
      _refresh();
    } catch (_) {
      if (mounted) AppSnackbar.show(context, S.somethingWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeLimit() async {
    final n = await askAmount(
      context,
      title: S.changeLimitTitle,
      label: S.mostToSpend,
      confirmLabel: S.save,
      initial: o.run.goodsLimit,
      helper: S.changeLimitHelp,
    );
    if (n != null) await _run(() => ref.read(adminRepoProvider).setGoodsLimit(o.id, n));
  }

  Future<void> _received() async {
    final n = await askAmount(
      context,
      title: S.paymentFirst,
      label: S.amountReceived,
      confirmLabel: S.markReceived,
      initial: o.run.goodsLimit,
      check: (n) => n < (o.run.goodsLimit ?? 0) ? S.advanceTooLow(formatPrice(o.run.goodsLimit ?? 0)) : null,
    );
    if (n != null) await _run(() => ref.read(adminRepoProvider).setAdvancePaid(o.id, n));
  }

  Future<void> _price() async {
    final n = await askAmount(
      context,
      title: S.receiptPrice,
      label: S.receiptPrice,
      confirmLabel: S.save,
      initial: o.run.goodsActual,
      check: (n) => n <= 0
          ? S.enterAmount
          : n > (o.run.goodsLimit ?? 0)
          ? S.overLimitAdmin(formatPrice(o.run.goodsLimit ?? 0))
          : null,
    );
    if (n != null) await _run(() => ref.read(adminRepoProvider).setGoodsCost(o.id, n));
  }

  Future<void> _cashGiven() async {
    final n = await askAmount(
      context,
      title: S.officeCash,
      label: S.officeCash,
      confirmLabel: S.save,
      initial: o.admin?.cashGiven ?? o.run.goodsLimit,
    );
    if (n == null) return;
    await _run(() async {
      await ref.read(adminRepoProvider).saveOrderAdmin(o.id, {'cash_given': n, 'cash_returned_at': null});
      return null;
    });
  }

  Future<void> _cashReturned() => _run(() async {
    await ref.read(adminRepoProvider).saveOrderAdmin(o.id, {
      'cash_returned_at': DateTime.now().toUtc().toIso8601String(),
    });
    return null;
  });

  Future<void> _didntTake() async {
    final repo = ref.read(adminRepoProvider);
    final flagged = await repo.advanceOnly(o.customerPhone).catchError((_) => false);
    if (!mounted) return;
    final r = await AppDialog.form<(num, bool)>(
      context,
      title: S.didntTakeTitle,
      builder: (c) => _DidntTakeForm(loss: (o.run.goodsActual ?? 0) + (o.admin?.riderCost ?? 0), flagged: flagged),
    );
    if (r == null || !mounted) return;
    await _run(() async {
      await repo.customerDidntTake(o.id, reason: S.didntTakeReason, loss: r.$1);
      if (r.$2 != flagged) await repo.setAdvanceOnly(o.customerPhone, r.$2);
      return null;
    }, done: S.didntTakeSaved);
  }

  @override
  Widget build(BuildContext context) {
    final run = o.run;
    final open = o.status == OrderStatus.placed || o.status == OrderStatus.confirmed;
    final running = open || o.status == OrderStatus.outForDelivery;
    final adm = o.admin;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: run.isParcel ? S.parcelLabel : S.errandLabel),
          Text(run.what ?? '', style: AppText.body),
          if (run.isParcel) ...[
            const SizedBox(height: Space.m),
            Text(S.pickUpFrom, style: AppText.label),
            const SizedBox(height: Space.xs),
            Text('${o.pickupName ?? ''} · ${displayPhone(o.pickupPhone ?? '')}', style: AppText.itemTitle),
            if ((o.pickupAddress ?? '').isNotEmpty) Text(o.pickupAddress!, style: AppText.body),
            const SizedBox(height: Space.xs),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                if ((o.pickupPhone ?? '').isNotEmpty)
                  AppButton.tonal(label: S.call, icon: AppIcons.call, onPressed: () => callNumber(o.pickupPhone!)),
                if (o.pickupLat != null && o.pickupLng != null)
                  AppButton.tonal(
                    label: S.openInGoogleMaps,
                    icon: AppIcons.map,
                    onPressed: () => openUrl(mapLink(o.pickupLat!, o.pickupLng!)),
                  ),
              ],
            ),
            const SizedBox(height: Space.s),
            IconText(icon: AppIcons.cash, text: o.payer == 'sender' ? S.payerSender : S.payerReceiver),
          ],
          if (run.isErrand) ...[
            if (o.pickupLat != null && o.pickupLng != null) ...[
              const SizedBox(height: Space.s),
              Row(
                children: [
                  Expanded(child: Text('${S.pickupFrom}: ${o.pickupName ?? S.shopOnMap}', style: AppText.body)),
                  AppButton.text(
                    label: S.map,
                    icon: AppIcons.map,
                    onPressed: () => openUrl(mapLink(o.pickupLat!, o.pickupLng!)),
                  ),
                ],
              ),
            ],
            const Divider(height: Space.xl),
            Row(
              children: [
                Expanded(
                  child: KeyValueRow(label: S.mostToSpend, value: formatPrice(run.goodsLimit ?? 0)),
                ),
                if (open && run.goodsActual == null)
                  AppButton.text(label: S.change, onPressed: _busy ? null : _changeLimit),
              ],
            ),
            if (run.advanceRequired) ...[
              const SizedBox(height: Space.s),
              if (run.advancePaid)
                IconText(
                  icon: AppIcons.check,
                  text: S.receivedAmount(formatPrice(run.advanceAmount)),
                  color: AppColors.deliveredFg,
                  style: AppText.label,
                )
              else ...[
                IconText(
                  icon: AppIcons.warning,
                  text: S.waitingForAmount(formatPrice(run.goodsLimit ?? 0)),
                  color: AppColors.placedFg,
                  style: AppText.label,
                ),
                if (open) ...[
                  const SizedBox(height: Space.s),
                  AppButton(label: S.markReceived, icon: AppIcons.check, loading: _busy, onPressed: _received),
                ],
              ],
            ],
            const SizedBox(height: Space.s),
            Row(
              children: [
                Expanded(
                  child: KeyValueRow(
                    label: S.receiptPrice,
                    value: run.goodsActual == null ? '–' : formatPrice(run.goodsActual!),
                  ),
                ),
                if (running && (!run.advanceRequired || run.advancePaid))
                  AppButton.text(label: run.goodsActual == null ? S.enter : S.change, onPressed: _busy ? null : _price),
              ],
            ),
            if ((run.receiptUrl ?? '').isNotEmpty) ...[
              const SizedBox(height: Space.s),
              InkWell(
                onTap: () => openUrl(run.receiptUrl!),
                borderRadius: Radii.smallImageAll,
                child: ClipRRect(
                  borderRadius: Radii.smallImageAll,
                  child: Image.network(
                    run.receiptUrl!,
                    height: Sizes.receiptThumb,
                    fit: BoxFit.cover,
                    semanticLabel: S.receipt,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
            const Divider(height: Space.xl),
            Row(
              children: [
                Expanded(
                  child: KeyValueRow(
                    label: S.officeCash,
                    value: adm?.cashGiven == null ? '–' : formatPrice(adm!.cashGiven!),
                  ),
                ),
                AppButton.text(
                  label: adm?.cashGiven == null ? S.enter : S.change,
                  onPressed: _busy ? null : _cashGiven,
                ),
              ],
            ),
            if (adm?.cashGiven != null) ...[
              const SizedBox(height: Space.xs),
              adm!.cashReturnedAt != null
                  ? IconText(icon: AppIcons.check, text: S.cashReturnedAt(formatWhen(adm.cashReturnedAt!)))
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: AppButton.outlined(
                        label: S.cashReturned,
                        icon: AppIcons.check,
                        onPressed: _busy ? null : _cashReturned,
                      ),
                    ),
            ],
            if (running) ...[
              const SizedBox(height: Space.m),
              Align(
                alignment: Alignment.centerLeft,
                child: AppButton.text(label: S.didntTake, icon: AppIcons.blocked, onPressed: _busy ? null : _didntTake),
              ),
            ],
            if ((adm?.loss ?? 0) > 0) ...[
              const SizedBox(height: Space.s),
              KeyValueRow(label: S.lossLabel, value: formatPrice(adm!.loss!)),
            ],
          ],
        ],
      ),
    );
  }
}

class _DidntTakeForm extends StatefulWidget {
  const _DidntTakeForm({required this.loss, required this.flagged});
  final num loss;
  final bool flagged;

  @override
  State<_DidntTakeForm> createState() => _DidntTakeFormState();
}

class _DidntTakeFormState extends State<_DidntTakeForm> {
  late final _c = TextEditingController(text: '${widget.loss.round()}');
  late bool _flag = true;
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(S.didntTakeBody, style: AppText.body),
      const SizedBox(height: Space.l),
      AppTextField(
        label: S.lossLabel,
        controller: _c,
        prefixText: 'Rs ',
        error: _error,
        helper: S.lossHelp,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
      ),
      const SizedBox(height: Space.s),
      SwitchRow(label: S.advanceOnlyNext, value: _flag, onChanged: (v) => setState(() => _flag = v)),
      const SizedBox(height: Space.l),
      Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          AppButton.text(label: S.keepOrder, onPressed: () => Navigator.pop(context)),
          const SizedBox(width: Space.s),
          AppButton(
            label: S.cancelOrder,
            onPressed: () {
              final n = num.tryParse(_c.text.trim());
              if (n == null) return setState(() => _error = S.enterAmount);
              Navigator.pop(context, (n, _flag));
            },
          ),
        ],
      ),
    ],
  );
}

/// A cancelled errand whose advance was paid: "Return Rs X to the customer" until it is given back.
class ReturnAdvanceCard extends ConsumerWidget {
  const ReturnAdvanceCard({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    final returned = o.admin?.advanceReturnedAt;
    return InfoBanner.warning(
      text: returned == null
          ? S.returnAdvance(formatPrice(o.run.advanceAmount))
          : S.advanceReturnedAt(formatPrice(o.run.advanceAmount), formatWhen(returned)),
      icon: AppIcons.cash,
      action: returned != null
          ? null
          : AppButton.tonal(
              label: S.advanceReturned,
              onPressed: () async {
                final ok = await runSave(
                  context,
                  () => ref.read(adminRepoProvider).saveOrderAdmin(o.id, {
                    'advance_returned_at': DateTime.now().toUtc().toIso8601String(),
                  }),
                );
                if (ok) ref.read(liveProvider.notifier).catchUp();
              },
            ),
    );
  }
}

/// Should the order show "Return Rs X to the customer"?
bool needsAdvanceBack(Order o) => o.status == OrderStatus.cancelled && o.run.advancePaid && o.run.advanceAmount > 0;
