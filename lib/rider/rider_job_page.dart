import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../core/formatters.dart';
import '../core/icons.dart';
import '../core/links.dart';
import '../core/receipt_image.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/rider_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart';
import '../widgets/layout.dart';
import '../widgets/logo.dart';
import '../widgets/states.dart';

/// The rider's private link at `/rider-job/<token>` (v2.0 section 7). No sign-in, no admin code:
/// it reads rider_job and sends rider_step. A tap without internet stays "Not sent yet" and is
/// sent again when the phone is back online; doing a step twice is safe.
class RiderJobPage extends StatefulWidget {
  const RiderJobPage({super.key, required this.token});
  final String token;

  @override
  State<RiderJobPage> createState() => _RiderJobPageState();
}

class _RiderJobPageState extends State<RiderJobPage> {
  static const _repo = RiderRepo();
  Map<String, dynamic>? _job;
  bool _failed = false;
  late List<PendingStep> _pending = _repo.pending(widget.token);
  bool _sending = false;
  Timer? _timer;
  final _undo = <String, Timer>{}; // store id (or 'pickup') → 10 s Undo window
  // Keeps the errand card (and a receipt photo not sent yet) when the cards around it change.
  final _errandKey = GlobalKey();
  final _listeners = <(web.EventTarget, String, JSFunction)>[];

  @override
  void initState() {
    super.initState();
    _privateHead();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (web.document.visibilityState == 'visible') _load();
    });
    _listen(web.document, 'visibilitychange', () {
      if (web.document.visibilityState == 'visible') _load();
    });
    _listen(web.window, 'online', _load);
  }

  void _listen(web.EventTarget t, String type, void Function() f) {
    final js = ((web.Event _) => f()).toJS;
    t.addEventListener(type, js);
    _listeners.add((t, type, js));
  }

  /// Never in search results, and the link isn't passed on to the sites the rider opens.
  void _privateHead() {
    for (final (name, content) in const [('robots', 'noindex, nofollow'), ('referrer', 'no-referrer')]) {
      final old = web.document.head?.querySelector('meta[name="$name"]');
      if (old != null) {
        old.setAttribute('content', content);
      } else {
        web.document.head?.append(
          web.HTMLMetaElement()
            ..name = name
            ..content = content,
        );
      }
    }
    web.document.title = 'FattaFat rider';
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final t in _undo.values) {
      t.cancel();
    }
    for (final (t, type, f) in _listeners) {
      t.removeEventListener(type, f);
    }
    super.dispose();
  }

  /// Sends what is waiting, then reads the job again.
  Future<void> _load() async {
    await _flush();
    try {
      final j = await _repo.job(widget.token);
      if (mounted) {
        setState(() {
          _job = j;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted && _job == null) setState(() => _failed = true);
    }
  }

  Future<void> _flush() async {
    if (_sending || _pending.isEmpty) return;
    _sending = true;
    try {
      while (_pending.isNotEmpty) {
        final s = _pending.first;
        try {
          final j = await _repo.step(widget.token, s);
          _pending = _pending.skip(1).toList();
          if (mounted) setState(() => _job = j);
        } on RiderStepException catch (e) {
          // The database said no: drop the tap and show what it says now.
          _pending = _pending.skip(1).toList();
          if (mounted && !e.closed) _snack(_stepError(e.code));
        }
        await _repo.savePending(widget.token, _pending);
      }
    } catch (_) {
      // Still offline: keep the taps for later.
    } finally {
      _sending = false;
      if (mounted) setState(() {});
    }
  }

  String _stepError(String code) => switch (code) {
    'PICK_UP_FIRST' => S.pickUpEverythingFirst,
    'OVER_LIMIT' => S.overLimit(formatPrice(_job?['goods_limit'] as num? ?? 0)),
    'BAD_AMOUNT' => S.enterAmount,
    _ => S.errUnknown,
  };

  void _snack(String text) =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));

  /// Keeps the tap (only the last one for the same shop) and tries to send it at once.
  Future<void> _tap(PendingStep s) async {
    setState(() => _pending = [..._pending.where((p) => !p.sameTarget(s)), s]);
    await _repo.savePending(widget.token, _pending);
    await _flush();
    if (_pending.isNotEmpty && mounted) _snack(S.sendingAgain);
  }

  void _picked(String key, String? storeId) {
    _tap(PendingStep('picked', storeId: storeId));
    _undo[key]?.cancel();
    _undo[key] = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _undo.remove(key));
    });
  }

  void _unpick(String key, String? storeId) {
    _undo.remove(key)?.cancel();
    _tap(PendingStep('not_picked', storeId: storeId));
  }

  /// What the screen shows for a shop or the pickup: the database's answer, unless a tap is waiting.
  bool _isPicked(String? storeId, bool fromDb) {
    final p = _pending.where((s) => s.sameTarget(PendingStep('picked', storeId: storeId))).lastOrNull;
    return p == null ? fromDb : p.step == 'picked';
  }

  bool _waiting(String? storeId) => _pending.any((s) => s.sameTarget(PendingStep('picked', storeId: storeId)));

  Future<void> _delivered(num collect, num giveBack) async {
    final question = giveBack > 0
        ? S.didYouGiveBack(formatPrice(giveBack))
        : collect > 0
        ? S.didYouCollect(formatPrice(collect))
        : S.didYouHandOver;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(question),
        actions: [
          AppButton.text(label: S.notYet, onPressed: () => Navigator.pop(c, false)),
          AppButton(label: S.yesDelivered, onPressed: () => Navigator.pop(c, true)),
        ],
      ),
    );
    if (yes == true) await _tap(const PendingStep('delivered'));
  }

  @override
  Widget build(BuildContext context) {
    final j = _job;
    Widget body;
    if (j == null) {
      body = _failed
          ? ErrorState(message: S.networkFail, onRetry: _load)
          : const Padding(padding: EdgeInsets.all(Space.l), child: SkeletonLines(lines: 6));
    } else {
      body = switch (j['state']) {
        'active' => _active(j),
        'done' => _end(AppIcons.check, S.deliveredThanks),
        'cancelled' => _end(AppIcons.cancelled, S.jobCancelled(j['order_number'] as String? ?? '')),
        _ => _end(AppIcons.error, S.linkNotWorking),
      };
    }
    return Scaffold(
      backgroundColor: AppColors.surfaceDim,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Sizes.formMaxWidth),
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _end(IconData icon, String text) => EmptyState(icon: icon, message: text);

  Widget _active(Map<String, dynamic> j) {
    final kind = j['kind'] as String? ?? 'shop';
    final stores = [for (final s in (j['stores'] as List? ?? const [])) Map<String, dynamic>.from(s as Map)];
    final pickup = j['pickup'] is Map ? Map<String, dynamic>.from(j['pickup'] as Map) : null;
    final drop = Map<String, dynamic>.from(j['drop'] as Map);
    final collect = (j['collect'] as num?) ?? 0;
    final giveBack = (j['give_back'] as num?) ?? 0;
    final pay = j['your_pay'] as num?;
    final office = j['office_phone'] as String? ?? '';
    final senderPays = kind == 'parcel' && j['payer'] == 'sender';
    final bought = j['goods_actual'] != null;
    final deliverPending = _pending.any((p) => p.step == 'delivered');

    final allPicked = switch (kind) {
      'shop' => stores.every((s) => _isPicked(s['id'] as String?, s['picked'] == true)),
      'parcel' => _isPicked(null, pickup?['picked'] == true),
      _ => bought,
    };

    final cash = kind == 'errand' && !bought
        ? _CashBox(text: S.collectAfterBuying, muted: true)
        : giveBack > 0
        ? _CashBox(text: S.giveBackLabel, amount: giveBack)
        : collect <= 0
        ? _CashBox(text: S.nothingToCollect, muted: true)
        : _CashBox(text: senderPays ? S.collectFromSenderLabel : S.collectFromCustomerLabel, amount: collect);

    final pickupSection = <Widget>[
      if (kind == 'shop')
        for (final s in stores)
          _PickCard(
            title: s['name'] as String? ?? '',
            lines: [
              for (final i in (s['items'] as List? ?? const []))
                '${(i as Map)['quantity']} × ${i['name']}${(i['unit'] as String? ?? '').isEmpty ? '' : ' (${i['unit']})'}',
            ],
            phone: s['phone'] as String?,
            lat: s['lat'] as num?,
            lng: s['lng'] as num?,
            picked: _isPicked(s['id'] as String?, s['picked'] == true),
            waiting: _waiting(s['id'] as String?),
            canUndo: _undo.containsKey(s['id']),
            onPicked: () => _picked(s['id'] as String, s['id'] as String),
            onUnpick: () => _unpick(s['id'] as String, s['id'] as String),
          )
      else if (kind == 'parcel' && pickup != null)
        _PickCard(
          title: pickup['name'] as String? ?? '',
          lines: [
            if ((pickup['address'] as String? ?? '').isNotEmpty) pickup['address'] as String,
            if ((j['what'] as String? ?? '').isNotEmpty) j['what'] as String,
          ],
          phone: pickup['phone'] as String?,
          lat: pickup['lat'] as num?,
          lng: pickup['lng'] as num?,
          picked: _isPicked(null, pickup['picked'] == true),
          waiting: _waiting(null),
          canUndo: _undo.containsKey('pickup'),
          onPicked: () => _picked('pickup', null),
          onUnpick: () => _unpick('pickup', null),
        )
      else if (kind == 'errand')
        _ErrandCard(
          key: _errandKey,
          job: j,
          pickup: pickup,
          token: widget.token,
          uploadKey: j['upload_key']?.toString() ?? '',
          onBought: (amount, receipt) => _tap(PendingStep('bought', amount: amount, receipt: receipt)),
          waiting: _pending.any((p) => p.step == 'bought'),
        ),
      if (senderPays) ...[const SizedBox(height: Space.m), cash],
    ];

    final deliver = AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(drop['name'] as String? ?? '', style: AppText.itemTitle)),
              ?_callDot(drop['phone'] as String?),
            ],
          ),
          Text(
            [drop['address'], drop['area']].whereType<String>().where((s) => s.trim().isNotEmpty).join(', '),
            style: AppText.body,
          ),
          if ((drop['landmark'] as String? ?? '').trim().isNotEmpty)
            Text('${S.landmarkLabel}: ${drop['landmark']}', style: AppText.bodySmall),
          if ((j['note'] as String? ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: Space.s),
            IconText(icon: AppIcons.note, text: j['note'] as String),
          ],
          if (drop['lat'] != null && drop['lng'] != null) ...[
            const SizedBox(height: Space.m),
            _MapButton(lat: drop['lat'] as num, lng: drop['lng'] as num),
          ],
        ],
      ),
    );

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.xxl),
        children: [
          Row(
            children: [
              const LogoIcon(size: Sizes.icon + Space.s),
              const SizedBox(width: Space.s),
              Expanded(child: Text(j['order_number'] as String? ?? '', style: AppText.title)),
              _Chip(
                text: switch (kind) {
                  'parcel' => S.parcelLabel,
                  'errand' => S.errandLabel,
                  _ => S.nPickups(stores.length),
                },
              ),
            ],
          ),
          if (_pending.isNotEmpty) ...[
            const SizedBox(height: Space.m),
            const InfoBanner.warning(text: S.sendingAgain, icon: AppIcons.wifiOff),
          ],
          const SizedBox(height: Space.betweenSections),
          SectionHeader(title: kind == 'errand' ? S.riderBuy : S.riderPickUp),
          ...pickupSection.expand((w) => [w, const SizedBox(height: Space.m)]),
          const SizedBox(height: Space.m),
          const SectionHeader(title: S.riderDeliver),
          deliver,
          if (!senderPays) ...[const SizedBox(height: Space.m), cash],
          const SizedBox(height: Space.l),
          AppButton(
            label: deliverPending ? '${S.delivered} · ${S.notSentYet}' : S.delivered,
            icon: AppIcons.check,
            large: true,
            expand: true,
            onPressed: allPicked && !deliverPending ? () => _delivered(collect, giveBack) : null,
          ),
          if (!allPicked) ...[
            const SizedBox(height: Space.xs),
            Text(
              kind == 'errand' ? S.buyFirst : S.pickUpEverythingFirst,
              style: AppText.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: Space.l),
          if (office.isNotEmpty)
            Center(
              child: AppButton.text(label: S.callOffice, icon: AppIcons.call, onPressed: () => callNumber(office)),
            ),
          if (pay != null) Text(S.yourPay(formatPrice(pay)), style: AppText.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

/// Google Maps directions by motorbike; hidden when there is no pin.
String _mapLink(num lat, num lng) =>
    'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=two-wheeler';

/// Call as a round tonal button at the top right of a card; nothing without a number.
Widget? _callDot(String? phone) => (phone ?? '').isEmpty
    ? null
    : IconButton.filledTonal(
        tooltip: S.call,
        style: IconButton.styleFrom(
          backgroundColor: AppColors.primaryContainer,
          foregroundColor: AppColors.primary,
          minimumSize: const Size.square(Sizes.touch),
        ),
        icon: const Icon(AppIcons.call),
        onPressed: () => callNumber(phone!),
      );

/// Directions by motorbike, as a full-width outlined button.
class _MapButton extends StatelessWidget {
  const _MapButton({required this.lat, required this.lng});
  final num lat, lng;

  @override
  Widget build(BuildContext context) =>
      AppButton.outlined(label: S.map, icon: AppIcons.map, expand: true, onPressed: () => openUrl(_mapLink(lat, lng)));
}

class _PickCard extends StatelessWidget {
  const _PickCard({
    required this.title,
    required this.lines,
    required this.phone,
    required this.lat,
    required this.lng,
    required this.picked,
    required this.waiting,
    required this.canUndo,
    required this.onPicked,
    required this.onUnpick,
  });
  final String title;
  final List<String> lines;
  final String? phone;
  final num? lat, lng;
  final bool picked, waiting, canUndo;
  final VoidCallback onPicked, onUnpick;

  @override
  Widget build(BuildContext context) {
    final hasPin = lat != null && lng != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (picked) ...[
                const Icon(AppIcons.checkCircle, color: AppColors.deliveredFg, size: Sizes.icon),
                const SizedBox(width: Space.s),
              ],
              Expanded(child: Text(title, style: AppText.itemTitle)),
              if (picked)
                Text(S.picked, style: AppText.label.copyWith(color: AppColors.deliveredFg))
              else
                ?_callDot(phone),
            ],
          ),
          const SizedBox(height: Space.xs),
          for (final l in lines) Text(l, style: AppText.body),
          if (waiting) ...[
            const SizedBox(height: Space.xs),
            Text(S.notSentYet, style: AppText.bodySmall.copyWith(color: AppColors.placedFg)),
          ],
          if (!picked) ...[
            const SizedBox(height: Space.m),
            Row(
              children: [
                if (hasPin) ...[
                  Expanded(
                    child: _MapButton(lat: lat!, lng: lng!),
                  ),
                  const SizedBox(width: Space.m),
                ],
                Expanded(
                  child: AppButton(label: S.picked, icon: AppIcons.check, expand: true, onPressed: onPicked),
                ),
              ],
            ),
          ] else
            // Undo for 10 seconds, then a small "Not picked" for a mistake found later.
            Align(
              alignment: Alignment.centerRight,
              child: canUndo
                  ? AppButton.tonal(label: S.undo, onPressed: onUnpick)
                  : AppButton.text(label: S.notPicked, size: AppButtonSize.small, onPressed: onUnpick),
            ),
        ],
      ),
    );
  }
}

/// Buy for me: the list, the most to spend, then "I bought it" with the receipt price and photo.
class _ErrandCard extends StatefulWidget {
  const _ErrandCard({
    super.key,
    required this.job,
    required this.pickup,
    required this.token,
    required this.uploadKey,
    required this.onBought,
    required this.waiting,
  });
  final Map<String, dynamic> job;
  final Map<String, dynamic>? pickup;
  final String token;
  final String uploadKey;
  final Future<void> Function(num amount, String? receipt) onBought;
  final bool waiting;

  @override
  State<_ErrandCard> createState() => _ErrandCardState();
}

class _ErrandCardState extends State<_ErrandCard> {
  final _price = TextEditingController();
  String? _error;
  bool _busy = false;
  bool _photoFailed = false;
  web.File? _photo;
  String? _uploaded;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  num get _limit => (widget.job['goods_limit'] as num?) ?? 0;

  Future<void> _takePhoto() async {
    final f = await pickReceiptPhoto();
    if (f == null || !mounted) return;
    setState(() {
      _photo = f;
      _uploaded = null;
      _photoFailed = false;
    });
  }

  Future<String?> _upload() async {
    if (_uploaded != null) return _uploaded;
    final f = _photo;
    if (f == null) return null;
    final bytes = await compressReceipt(f);
    return _uploaded = await const RiderRepo().uploadReceipt(widget.uploadKey, bytes);
  }

  /// Uploads the photo, then saves the price with it. If the photo fails, the price can still be
  /// saved without it and the photo added later.
  Future<void> _save({bool withoutPhoto = false, num? amount}) async {
    final n = amount ?? num.tryParse(_price.text.trim());
    if (n == null || n <= 0) return setState(() => _error = S.enterAmount);
    if (n > _limit) return setState(() => _error = S.overLimit(formatPrice(_limit)));
    setState(() {
      _error = null;
      _busy = true;
    });
    String? receipt;
    if (!withoutPhoto && _photo != null) {
      try {
        receipt = await _upload();
      } catch (_) {
        if (mounted) {
          setState(() {
            _busy = false;
            _photoFailed = true;
          });
        }
        return;
      }
    }
    await widget.onBought(n, receipt);
    if (mounted) {
      setState(() {
        _busy = false;
        _photoFailed = false;
        if (receipt != null) _photo = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.job;
    final bought = j['goods_actual'] as num?;
    final p = widget.pickup;
    final hasPin = p != null && p['lat'] != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(S.whatToBuyLabel, style: AppText.label),
          const SizedBox(height: Space.xs),
          Text(j['what'] as String? ?? '', style: AppText.body),
          const SizedBox(height: Space.s),
          Text(S.spendUpTo(formatPrice(_limit)), style: AppText.itemTitle),
          if (hasPin) ...[
            const SizedBox(height: Space.s),
            if ((p['name'] as String? ?? '').isNotEmpty) Text('${S.pickupFrom}: ${p['name']}', style: AppText.body),
            const SizedBox(height: Space.s),
            _MapButton(lat: p['lat'] as num, lng: p['lng'] as num),
          ],
          const Divider(height: Space.xl),
          if (bought != null && !widget.waiting) ...[
            Row(
              children: [
                const Icon(AppIcons.checkCircle, color: AppColors.deliveredFg, size: Sizes.icon),
                const SizedBox(width: Space.s),
                Expanded(child: Text('${S.receiptPrice}: ${formatPrice(bought)}', style: AppText.itemTitle)),
              ],
            ),
            if (_photo == null && (j['receipt_url'] == null)) ...[
              const SizedBox(height: Space.s),
              Align(
                alignment: Alignment.centerLeft,
                child: AppButton.outlined(label: S.addReceiptPhoto, icon: AppIcons.camera, onPressed: _takePhoto),
              ),
            ],
            if (_photo != null) ...[
              const SizedBox(height: Space.s),
              if (_photoFailed) ...[
                const Text(S.receiptPhotoFailed, style: AppText.bodySmall),
                const SizedBox(height: Space.xs),
              ],
              AppButton(
                label: _photoFailed ? S.tryAgain : S.addReceiptPhoto,
                icon: AppIcons.upload,
                loading: _busy,
                onPressed: () => _save(amount: bought),
              ),
            ],
          ] else ...[
            AppTextField(
              label: S.receiptPrice,
              controller: _price,
              prefixText: 'Rs ',
              error: _error,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
            ),
            const SizedBox(height: Space.m),
            Row(
              children: [
                Expanded(child: Text(_photo == null ? S.receiptPhoto : '${S.receiptPhoto} ✓', style: AppText.body)),
                AppButton.outlined(
                  label: _photo == null ? S.takePhoto : S.retakePhoto,
                  icon: AppIcons.camera,
                  onPressed: _busy ? null : _takePhoto,
                ),
              ],
            ),
            if (_photoFailed) ...[
              const SizedBox(height: Space.s),
              const Text(S.receiptPhotoFailed, style: AppText.bodySmall),
              Align(
                alignment: Alignment.centerLeft,
                child: AppButton.text(
                  label: S.savePriceOnly,
                  onPressed: _busy ? null : () => _save(withoutPhoto: true),
                ),
              ),
            ],
            if (widget.waiting) ...[
              const SizedBox(height: Space.xs),
              Text(S.notSentYet, style: AppText.bodySmall.copyWith(color: AppColors.placedFg)),
            ],
            const SizedBox(height: Space.m),
            AppButton(
              label: _photoFailed ? S.tryAgain : S.iBoughtIt,
              icon: AppIcons.check,
              expand: true,
              loading: _busy,
              onPressed: () => _save(),
            ),
          ],
        ],
      ),
    );
  }
}

/// The yellow box: what to do with the cash on the left, the amount large on the right.
class _CashBox extends StatelessWidget {
  const _CashBox({required this.text, this.amount, this.muted = false});
  final String text;
  final num? amount;
  final bool muted;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: amount == null ? text : '$text ${formatPrice(amount!)}',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.all(Space.l),
      decoration: BoxDecoration(color: muted ? AppColors.surfaceDim : AppColors.placedBg, borderRadius: Radii.cardAll),
      child: Row(
        children: [
          Icon(AppIcons.cash, color: muted ? AppColors.textMuted : AppColors.placedFg),
          const SizedBox(width: Space.m),
          Expanded(
            child: Text(text, style: AppText.body.copyWith(color: muted ? AppColors.textMuted : AppColors.placedFg)),
          ),
          if (amount != null) ...[
            const SizedBox(width: Space.m),
            Text(formatPrice(amount!), style: AppText.tabular(AppText.headline.copyWith(color: AppColors.placedFg))),
          ],
        ],
      ),
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.xs),
    decoration: BoxDecoration(color: AppColors.outBg, borderRadius: Radii.pillAll),
    child: Text(text, style: AppText.label.copyWith(color: AppColors.outFg)),
  );
}
