import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    this.shiftStarted = false,
    this.muted = false,
    this.placedIds = const {},
    this.acked = const {},
  });

  final bool shiftStarted;
  final bool muted;

  /// Orders currently in `placed`, and `nr:<id>` for each order the customer
  /// says didn't arrive. Both ring until the order is opened.
  final Set<String> placedIds;

  /// Placed orders the admin has opened.
  final Set<String> acked;

  Set<String> get newIds => placedIds.difference(acked);
  int get newCount => newIds.length;
  bool get ringing => shiftStarted && !muted && newCount > 0;

  OrderWatchState copyWith({bool? shiftStarted, bool? muted, Set<String>? placedIds, Set<String>? acked}) =>
      OrderWatchState(
        shiftStarted: shiftStarted ?? this.shiftStarted,
        muted: muted ?? this.muted,
        placedIds: placedIds ?? this.placedIds,
        acked: acked ?? this.acked,
      );
}

/// Never miss an order. Follows the shared live service (Realtime plus the
/// 20 second backup), rings until a new order is opened or muted, and plays
/// the tone once when a customer confirms delivery or leaves a review.
class OrderWatch extends Notifier<OrderWatchState> {
  static const _ackKey = 'ff_acked_orders';
  late final AdminRepo _repo = ref.read(adminRepoProvider);
  final _tone = Tone.instance;
  JSObject? _wakeLock;
  StreamSubscription<LiveChange>? _changes;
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
    Future.microtask(_start);
    return OrderWatchState(acked: acked);
  }

  void _start() {
    _changes = ref.read(liveProvider.notifier).changes.listen(_onChange);
    _unlisten = listenPageEvents(
      onVisible: () {
        if (state.shiftStarted) _requestWakeLock();
      },
    );
    refresh();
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
    if (state.shiftStarted && !state.muted) _tone.playOnce();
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

  /// Must be called from a tap: unlocks audio, plays a test sound and
  /// keeps the screen awake where supported.
  Future<void> startShift() async {
    await _tone.unlock();
    _tone.test();
    state = state.copyWith(shiftStarted: true, muted: false);
    ref.read(liveProvider.notifier).keepOpen('admin-shift', true);
    _requestWakeLock();
    _sync();
  }

  void toggleMute() {
    state = state.copyWith(muted: !state.muted);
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
    try {
      final nav = web.window.navigator as JSObject;
      if (!nav.has('wakeLock')) return;
      final wl = nav.getProperty<JSObject>('wakeLock'.toJS);
      final p = wl.callMethod<JSPromise<JSObject>>('request'.toJS, 'screen'.toJS);
      _wakeLock = await p.toDart;
    } catch (_) {}
  }

  void _dispose() {
    _tone.stopLoop();
    _changes?.cancel();
    _unlisten?.call();
    try {
      _wakeLock?.callMethod<JSAny?>('release'.toJS);
    } catch (_) {}
    web.document.title = S.appName;
  }
}

final orderWatchProvider = NotifierProvider<OrderWatch, OrderWatchState>(OrderWatch.new);

/// Sound-off bar, connection-lost bar and the Start shift button.
class OrderWatchBars extends ConsumerWidget {
  const OrderWatchBars({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(orderWatchProvider);
    final connected = ref.watch(liveProvider.select((l) => l.connected));
    final n = ref.read(orderWatchProvider.notifier);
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
        if (!s.shiftStarted)
          Padding(
            padding: pad,
            child: InfoBanner.warning(
              text: S.soundOff,
              icon: AppIcons.volumeOff,
              action: AppButton(
                label: S.startShift,
                icon: AppIcons.play,
                onPressed: () async {
                  await n.startShift();
                  if (context.mounted) AppSnackbar.show(context, S.shiftStarted);
                },
              ),
            ),
          )
        else if (s.newCount > 0)
          Padding(
            padding: pad,
            child: InfoBanner.error(
              text: S.newOrdersTitle(s.newCount),
              icon: AppIcons.volumeOn,
              action: AppButton.tonal(
                label: s.muted ? S.unmute : S.mute,
                icon: s.muted ? AppIcons.volumeOn : AppIcons.volumeOff,
                onPressed: n.toggleMute,
              ),
            ),
          ),
      ],
    );
  }
}
