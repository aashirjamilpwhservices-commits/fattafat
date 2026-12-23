import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../core/icons.dart';
import '../core/page_events.dart';
import '../core/tone.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/cart.dart' show prefs;
import '../data/live.dart';
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';

class OrderWatchState {
  const OrderWatchState({
    this.soundOn = true,
    this.unlocked = false,
    this.storeOpen = false,
    this.placedIds = const {},
    this.acked = const {},
  });

  /// The bell: the admin's choice, remembered on this device.
  final bool soundOn;

  /// The browser allows sound (after the first tap or key press).
  final bool unlocked;

  /// Customers can order. The live line and the screen stay awake meanwhile.
  final bool storeOpen;

  /// Orders currently in `placed`, and `nr:<id>` for each order the customer
  /// says didn't arrive. Both ring until the order is opened.
  final Set<String> placedIds;

  /// Placed orders the admin has opened.
  final Set<String> acked;

  Set<String> get newIds => placedIds.difference(acked);
  int get newCount => newIds.length;
  bool get ringing => soundOn && unlocked && newCount > 0;

  /// Only when sound is wanted, the browser still blocks it, and orders can come in.
  bool get needsTap => soundOn && !unlocked && storeOpen;

  OrderWatchState copyWith({
    bool? soundOn,
    bool? unlocked,
    bool? storeOpen,
    Set<String>? placedIds,
    Set<String>? acked,
  }) => OrderWatchState(
    soundOn: soundOn ?? this.soundOn,
    unlocked: unlocked ?? this.unlocked,
    storeOpen: storeOpen ?? this.storeOpen,
    placedIds: placedIds ?? this.placedIds,
    acked: acked ?? this.acked,
  );
}

/// Never miss an order. Follows the shared live service (Realtime plus the
/// 20 second backup), rings until a new order is opened or muted, and plays
/// the tone once when a customer confirms delivery or leaves a review.
class OrderWatch extends Notifier<OrderWatchState> {
  static const _ackKey = 'ff_acked_orders';
  static const _soundKey = 'ff_admin_sound';
  late final AdminRepo _repo = ref.read(adminRepoProvider);
  final _tone = Tone.instance;
  JSObject? _wakeLock;
  StreamSubscription<LiveChange>? _changes;
  StreamSubscription<void>? _unlocks;
  void Function()? _unlisten;

  /// Customer confirmations and reviews already announced.
  final _announced = <String>{};

  /// Only events after the admin panel opened make a sound.
  final DateTime _since = DateTime.now().toUtc();

  @override
  OrderWatchState build() {
    final acked = <String>{};
    try {
      acked.addAll((jsonDecode(prefs.getString(_ackKey) ?? '[]') as List).cast<String>());
    } catch (_) {}
    ref.onDispose(_dispose);
    ref.listen(liveOrdersProvider, (_, _) => refresh());
    ref.listen(liveReviewsProvider, (_, _) => _checkCustomerEvents());
    ref.listen(adminSettingsProvider, (_, next) {
      final open = next.value?.isOpen;
      if (open != null && open != state.storeOpen) {
        state = state.copyWith(storeOpen: open);
        _syncShift();
      }
    });
    Future.microtask(_start);
    return OrderWatchState(acked: acked, soundOn: prefs.getBool(_soundKey) ?? true, unlocked: _tone.unlocked);
  }

  void _start() {
    _changes = ref.read(liveProvider.notifier).changes.listen(_onChange);
    // The first tap or key press anywhere in admin turns the sound on.
    _unlocks = _tone.onUnlocked.listen((_) {
      state = state.copyWith(unlocked: true);
      _sync();
    });
    _tone.unlockOnTaps();
    if (_tone.unlocked != state.unlocked) state = state.copyWith(unlocked: _tone.unlocked);
    _unlisten = listenPageEvents(
      onVisible: () {
        if (state.storeOpen) _requestWakeLock();
      },
    );
    final open = ref.read(adminSettingsProvider).value?.isOpen;
    if (open != null) state = state.copyWith(storeOpen: open);
    _syncShift();
    refresh();
  }

  /// While the store is open: keep the live line open in the background and
  /// the screen awake, as Start shift used to.
  void _syncShift() {
    ref.read(liveProvider.notifier).keepOpen('admin-shift', state.storeOpen);
    if (state.storeOpen) {
      _requestWakeLock();
    } else {
      _releaseWakeLock();
    }
  }

  void _onChange(LiveChange c) {
    final r = c.record;
    if (c.table == 'orders' && r['customer_received_at'] != null) {
      _announce('received:${r['id']}', r['customer_received_at']);
    } else if (c.table == 'order_reviews' && r['created_at'] != null) {
      _announce('review:${r['order_id']}', r['created_at']);
    }
  }

  /// Plays the tone once for a customer action that happened after the panel opened.
  void _announce(String key, Object? at) {
    final when = DateTime.tryParse('$at');
    if (when == null || when.isBefore(_since) || !_announced.add(key)) return;
    if (state.soundOn && state.unlocked) _tone.playOnce();
  }

  /// Backup for missed Realtime messages.
  Future<void> _checkCustomerEvents() async {
    try {
      final events = await _repo.customerEventsSince(_since);
      for (final (key, at) in events) {
        _announce(key, at);
      }
    } catch (_) {}
  }

  bool _refreshing = false;

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final placed = await _repo.placedOrders();
      final reported = await _repo.reportedOrders();
      final ids = {...placed.map((o) => o.id), ...reported.map((o) => 'nr:${o.id}')};
      // Keep acks only for orders still waiting.
      final acked = state.acked.intersection(ids);
      state = state.copyWith(placedIds: ids, acked: acked);
      _saveAcks();
      _sync();
    } catch (_) {
    } finally {
      _refreshing = false;
    }
    _checkCustomerEvents();
  }

  /// Opening an order stops its alarm, for a new order and for a report.
  void ack(String orderId) {
    final keys = {orderId, 'nr:$orderId'}.intersection(state.placedIds).difference(state.acked);
    if (keys.isEmpty && state.acked.contains(orderId)) return;
    state = state.copyWith(acked: {...state.acked, orderId, ...keys});
    _saveAcks();
    _sync();
  }

  void _saveAcks() => prefs.setString(_ackKey, jsonEncode(state.acked.toList()));

  /// The bell. Turning it on is a tap, so it also unlocks sound, and plays
  /// a test tone to show it works.
  Future<void> setSound(bool on) async {
    prefs.setBool(_soundKey, on);
    state = state.copyWith(soundOn: on);
    if (on) {
      await _tone.unlock();
      _tone.test();
      state = state.copyWith(unlocked: _tone.unlocked);
    }
    _sync();
  }

  /// Title count and alarm loop follow the state.
  void _sync() {
    final n = state.newCount;
    web.document.title = n > 0 ? S.newOrdersTitle(n) : '${S.appName} admin';
    if (state.ringing) {
      _tone.startLoop();
    } else {
      _tone.stopLoop();
    }
  }

  Future<void> _requestWakeLock() async {
    if (_wakeLock != null && !(_wakeLock!.getProperty<JSBoolean?>('released'.toJS)?.toDart ?? true)) return;
    try {
      final nav = web.window.navigator as JSObject;
      if (!nav.has('wakeLock')) return;
      final wl = nav.getProperty<JSObject>('wakeLock'.toJS);
      final p = wl.callMethod<JSPromise<JSObject>>('request'.toJS, 'screen'.toJS);
      _wakeLock = await p.toDart;
    } catch (_) {}
  }

  void _releaseWakeLock() {
    try {
      _wakeLock?.callMethod<JSAny?>('release'.toJS);
    } catch (_) {}
    _wakeLock = null;
  }

  void _dispose() {
    _tone.stopLoop();
    _changes?.cancel();
    _unlocks?.cancel();
    _unlisten?.call();
    _releaseWakeLock();
    web.document.title = S.appName;
  }
}

final orderWatchProvider = NotifierProvider<OrderWatch, OrderWatchState>(OrderWatch.new);

/// Connection lost, "Tap anywhere to hear new orders" (only when sound is
/// really blocked and the store is open), and the new orders count.
class OrderWatchBars extends ConsumerWidget {
  const OrderWatchBars({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(orderWatchProvider);
    final connected = ref.watch(liveProvider.select((l) => l.connected));
    final width = MediaQuery.sizeOf(context).width;
    final pad = EdgeInsets.fromLTRB(Space.pageMargin(width), Space.s, Space.pageMargin(width), 0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!connected)
          Padding(
            padding: pad,
            child: const InfoBanner.warning(text: S.reconnecting, icon: AppIcons.wifiOff),
          ),
        if (s.needsTap)
          Padding(
            padding: pad,
            child: const IconText(
              icon: AppIcons.volumeOff,
              text: S.tapToHear,
              color: AppColors.placedFg,
              style: AppText.label,
            ),
          ),
        if (s.newCount > 0)
          Padding(
            padding: pad,
            child: InfoBanner.error(
              text: S.newOrdersTitle(s.newCount),
              icon: s.soundOn ? AppIcons.volumeOn : AppIcons.volumeOff,
              action: AppButton.tonal(label: S.openOrders, onPressed: () => context.go('/admin/orders')),
            ),
          ),
      ],
    );
  }
}

/// The bell in the top bar: Sound on or Sound off, remembered on this device.
class SoundButton extends ConsumerWidget {
  const SoundButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(orderWatchProvider.select((s) => s.soundOn));
    return IconButton(
      tooltip: on ? S.soundOnLabel : S.soundOffLabel,
      icon: Icon(on ? AppIcons.notifications : AppIcons.notificationsOff, fill: on ? 1 : 0),
      color: on ? AppColors.primary : AppColors.textMuted,
      onPressed: () async {
        await ref.read(orderWatchProvider.notifier).setSound(!on);
        if (context.mounted) AppSnackbar.show(context, on ? S.soundTurnedOff : S.soundTurnedOn);
      },
    );
  }
}
