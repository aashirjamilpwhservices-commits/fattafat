import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/icons.dart';
import '../core/page_events.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../core/tone.dart';
import '../data/cart.dart' show prefs;
import '../data/live.dart';
import '../widgets/feedback.dart';
import '../data/order_repo.dart';
import '../widgets/app_button.dart';
import '../widgets/app_text_field.dart' show SwitchRow;
import '../widgets/layout.dart' show InfoBanner;
import '../widgets/status_chip.dart';

class OrderAlert {
  const OrderAlert(this.orderId, this.number, this.status);
  final String orderId;
  final String number;
  final OrderStatus status;

  String get text => switch (status) {
    OrderStatus.confirmed => S.alertConfirmed(number),
    OrderStatus.outForDelivery => S.alertOut(number),
    OrderStatus.delivered => S.alertDelivered(number),
    OrderStatus.cancelled => S.alertCancelled(number),
    OrderStatus.placed => S.alertPlaced(number),
  };
}

class OrderAlertState {
  const OrderAlertState({this.latest, this.soundOn = true, this.unlocked = false, this.hasActive = false});

  /// The banner to show, until dismissed or replaced.
  final OrderAlert? latest;
  final bool soundOn;

  /// True once a tap has allowed sound in this page.
  final bool unlocked;

  /// True while one of this browser's orders is still on its way.
  final bool hasActive;

  /// Show "Tap to turn on order sounds" only when it matters.
  bool get needsTap => soundOn && hasActive && !unlocked;

  OrderAlertState copyWith({OrderAlert? latest, bool clear = false, bool? soundOn, bool? unlocked, bool? hasActive}) =>
      OrderAlertState(
        latest: clear ? null : (latest ?? this.latest),
        soundOn: soundOn ?? this.soundOn,
        unlocked: unlocked ?? this.unlocked,
        hasActive: hasActive ?? this.hasActive,
      );
}

/// Customer side of section 5: when the admin changes a status, play the
/// tone once, vibrate and show a banner, on every customer page.
///
/// Each order's last seen status is remembered, so a change reported by both
/// Realtime and the backup refetch sounds only once, and nothing sounds for
/// changes that happened before the page opened.
class OrderAlerts extends Notifier<OrderAlertState> {
  static const _soundKey = 'ff_order_sound';
  static const bannerFor = Duration(seconds: 20);

  final _known = <String, OrderStatus>{};
  final _numbers = <String, String>{};
  final _tone = Tone.instance;
  late final OrderRepo _repo = ref.read(orderRepoProvider);
  StreamSubscription<LiveChange>? _changes;
  Timer? _hide;
  bool _seeded = false;

  @override
  OrderAlertState build() {
    ref.onDispose(() {
      _changes?.cancel();
      _hide?.cancel();
    });
    ref.listen(liveOrdersProvider, (_, _) => _refetch());
    Future.microtask(() {
      _changes = ref.read(liveProvider.notifier).changes.listen(_onChange);
      onFirstGesture(unlock);
      _refetch();
    });
    return OrderAlertState(soundOn: prefs.getBool(_soundKey) ?? true);
  }

  /// Call from a tap (Place order, or any first tap after a reload).
  Future<void> unlock() async {
    await _tone.unlock();
    if (_tone.unlocked != state.unlocked) state = state.copyWith(unlocked: _tone.unlocked);
  }

  void setSound(bool on) {
    prefs.setBool(_soundKey, on);
    state = state.copyWith(soundOn: on);
    if (on) unlock();
  }

  void dismiss() {
    _hide?.cancel();
    state = state.copyWith(clear: true);
  }

  /// Remember an order placed in this tab, so its first status change sounds.
  void track(String orderId, String number) {
    _numbers[orderId] = number;
    _known.putIfAbsent(orderId, () => OrderStatus.placed);
    _updateActive();
  }

  /// The customer is about to change this order themselves (I received my
  /// order): remember the new status so their own action makes no alert.
  void expect(String orderId, OrderStatus status) {
    _known[orderId] = status;
    _updateActive();
  }

  void _onChange(LiveChange c) {
    if (c.table != 'orders') return;
    final r = c.record;
    // An admin signed in on this browser receives every order; only their own count here.
    if (r['user_id'] == null || r['user_id'] != _repo.userId) return;
    final id = r['id'] as String?;
    final status = r['status'] as String?;
    if (id == null || status == null) return;
    if (r['order_number'] is String) _numbers[id] = r['order_number'] as String;
    _see(id, OrderStatus.parse(status), quiet: !_seeded);
  }

  Future<void> _refetch() async {
    try {
      final rows = await _repo.myRecentStatuses();
      for (final r in rows) {
        _numbers[r.id] = r.number;
        _see(r.id, OrderStatus.parse(r.status), quiet: !_seeded);
      }
      _seeded = true;
    } catch (_) {}
  }

  void _see(String id, OrderStatus status, {required bool quiet}) {
    final before = _known[id];
    _known[id] = status;
    if (!quiet && before != null && before != status) _announce(id, status);
    _updateActive();
  }

  void _announce(String id, OrderStatus status) {
    if (state.soundOn) _tone.playOnce();
    vibrate();
    _hide?.cancel();
    _hide = Timer(bannerFor, dismiss);
    state = state.copyWith(latest: OrderAlert(id, _numbers[id] ?? '', status));
  }

  void _updateActive() {
    final active = _known.values.any((s) => !s.isFinished);
    ref.read(liveProvider.notifier).keepOpen('active-order', active);
    if (active != state.hasActive) state = state.copyWith(hasActive: active);
  }
}

final orderAlertsProvider = NotifierProvider<OrderAlerts, OrderAlertState>(OrderAlerts.new);

/// Shown under the customer top bar: the latest order change and the
/// tap-for-sound note. A real loss of internet floats instead ([CustomerOfflineNotice]).
class CustomerLiveBars extends ConsumerWidget {
  const CustomerLiveBars({super.key, required this.padding, this.showAlert = true});
  final EdgeInsets padding;

  /// False on Home, where the floating order bar shows the change and the
  /// sound hint, so nothing pushes the hero down.
  final bool showAlert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(orderAlertsProvider);
    final n = ref.read(orderAlertsProvider.notifier);
    final alert = showAlert ? a.latest : null;
    final children = [
      if (alert != null)
        InfoBanner(
          text: alert.text,
          icon: alert.status.icon,
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppButton.text(
                label: S.viewOrder,
                onPressed: () {
                  n.dismiss();
                  context.go('/order/${alert.orderId}');
                },
              ),
              IconButton(tooltip: S.dismiss, icon: const Icon(AppIcons.close), onPressed: n.dismiss),
            ],
          ),
        ),
      if (a.needsTap && showAlert) const InfoBanner(text: S.tapForSounds, icon: AppIcons.volumeOn),
    ];
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in children)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s),
              child: c,
            ),
        ],
      ),
    );
  }
}

/// Sound on/off for the tracking page.
class OrderSoundSwitch extends ConsumerWidget {
  const OrderSoundSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(orderAlertsProvider.select((s) => s.soundOn));
    return SwitchRow(
      label: S.orderSounds,
      helper: on ? S.orderSoundsOn : S.orderSoundsOff,
      value: on,
      onChanged: ref.read(orderAlertsProvider.notifier).setSound,
    );
  }
}

/// Floats over customer pages only when the internet is really gone.
class CustomerOfflineNotice extends ConsumerWidget {
  const CustomerOfflineNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(liveProvider.select((s) => s.offline));
    return offline
        ? const FloatingNotice(text: S.offlineCustomer, icon: AppIcons.wifiOff)
        : const Positioned(left: 0, bottom: 0, child: SizedBox.shrink());
  }
}
