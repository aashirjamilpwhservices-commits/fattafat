import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:web/web.dart' as web;

import '../core/icons.dart';
import '../core/strings.dart';
import '../core/tokens.dart';
import '../data/admin_repo.dart';
import '../data/cart.dart' show prefs;
import '../widgets/app_button.dart';
import '../widgets/feedback.dart';
import '../widgets/layout.dart';

class OrderWatchState {
  const OrderWatchState({
    this.shiftStarted = false,
    this.muted = false,
    this.connected = true,
    this.placedIds = const {},
    this.acked = const {},
    this.version = 0,
  });

  final bool shiftStarted;
  final bool muted;
  final bool connected;

  /// Orders currently in `placed`.
  final Set<String> placedIds;

  /// Placed orders the admin has opened.
  final Set<String> acked;

  /// Increases on every change, so lists know to refetch.
  final int version;

  Set<String> get newIds => placedIds.difference(acked);
  int get newCount => newIds.length;
  bool get ringing => shiftStarted && !muted && newCount > 0;

  OrderWatchState copyWith({
    bool? shiftStarted, bool? muted, bool? connected, Set<String>? placedIds, Set<String>? acked, int? version,
  }) =>
      OrderWatchState(
        shiftStarted: shiftStarted ?? this.shiftStarted,
        muted: muted ?? this.muted,
        connected: connected ?? this.connected,
        placedIds: placedIds ?? this.placedIds,
        acked: acked ?? this.acked,
        version: version ?? this.version,
      );
}

/// Never miss an order: Realtime, plus a refetch every 20 seconds and
/// whenever the connection or tab returns. Rings until opened or muted.
class OrderWatch extends Notifier<OrderWatchState> {
  static const _ackKey = 'ff_acked_orders';
  RealtimeChannel? _channel;
  late final AdminRepo _repo = ref.read(adminRepoProvider);
  Timer? _poll;
  web.AudioContext? _audio;
  web.AudioBufferSourceNode? _loop;
  JSObject? _wakeLock;
  final _listeners = <(String, JSFunction, web.EventTarget)>[];

  @override
  OrderWatchState build() {
    final acked = <String>{};
    try {
      acked.addAll((jsonDecode(prefs.getString(_ackKey) ?? '[]') as List).cast<String>());
    } catch (_) {}
    ref.onDispose(_dispose);
    Future.microtask(_start);
    return OrderWatchState(acked: acked);
  }

  void _start() {
    _channel = _repo.watchOrders(
      (_) => refresh(),
      (status, _) {
        final ok = status == RealtimeSubscribeStatus.subscribed;
        if (ok != state.connected) state = state.copyWith(connected: ok);
        if (ok) refresh();
      },
    );
    _poll = Timer.periodic(const Duration(seconds: 20), (_) => refresh());
    _on('visibilitychange', web.document, () {
      if (web.document.visibilityState == 'visible') {
        refresh();
        if (state.shiftStarted) _requestWakeLock();
      }
    });
    _on('online', web.window, () {
      state = state.copyWith(connected: true);
      refresh();
    });
    _on('offline', web.window, () => state = state.copyWith(connected: false));
    refresh();
  }

  void _on(String type, web.EventTarget target, void Function() f) {
    final js = ((web.Event _) => f()).toJS;
    target.addEventListener(type, js);
    _listeners.add((type, js, target));
  }

  bool _refreshing = false;

  Future<void> refresh() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final placed = await _repo.placedOrders();
      final ids = placed.map((o) => o.id).toSet();
      // Keep acks only for orders still waiting.
      final acked = state.acked.intersection(ids);
      state = state.copyWith(
        placedIds: ids,
        acked: acked,
        version: state.version + 1,
        connected: web.window.navigator.onLine ? state.connected : false,
      );
      _saveAcks();
      _sync();
    } catch (_) {
      if (!web.window.navigator.onLine) state = state.copyWith(connected: false);
    } finally {
      _refreshing = false;
    }
  }

  void ack(String orderId) {
    if (state.acked.contains(orderId)) return;
    state = state.copyWith(acked: {...state.acked, orderId});
    _saveAcks();
    _sync();
  }

  void _saveAcks() => prefs.setString(_ackKey, jsonEncode(state.acked.toList()));

  /// Must be called from a tap: unlocks audio, plays a test sound and
  /// keeps the screen awake where supported.
  Future<void> startShift() async {
    _audio ??= web.AudioContext();
    await _audio!.resume().toDart;
    _beepOnce();
    state = state.copyWith(shiftStarted: true, muted: false);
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
      _startLoop();
    } else {
      _stopLoop();
    }
  }

  web.AudioBuffer _pattern(double seconds, List<double> beepStarts) {
    final ctx = _audio!;
    final rate = ctx.sampleRate;
    final buf = ctx.createBuffer(1, (rate * seconds).round(), rate);
    final data = buf.getChannelData(0).toDart;
    for (final start in beepStarts) {
      final s0 = (start * rate).round();
      final len = (0.18 * rate).round();
      for (var i = 0; i < len && s0 + i < data.length; i++) {
        final t = i / rate;
        final env = math.min(1.0, math.min(i, len - i) / (0.01 * rate));
        data[s0 + i] = 0.6 * env * math.sin(2 * math.pi * (i < len / 2 ? 880 : 1175) * t);
      }
    }
    return buf;
  }

  void _beepOnce() {
    final ctx = _audio;
    if (ctx == null) return;
    final src = ctx.createBufferSource()..buffer = _pattern(0.5, [0]);
    src.connect(ctx.destination);
    src.start();
  }

  /// A looping buffer keeps ringing even when the tab is in the background,
  /// because it doesn't depend on timers.
  void _startLoop() {
    final ctx = _audio;
    if (ctx == null || _loop != null) return;
    final src = ctx.createBufferSource()
      ..buffer = _pattern(3, [0, 0.3, 0.6])
      ..loop = true;
    src.connect(ctx.destination);
    src.start();
    _loop = src;
  }

  void _stopLoop() {
    try {
      _loop?.stop();
    } catch (_) {}
    _loop = null;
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
    _poll?.cancel();
    _stopLoop();
    if (_channel != null) _repo.unwatch(_channel!);
    for (final (type, f, target) in _listeners) {
      target.removeEventListener(type, f);
    }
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
    final n = ref.read(orderWatchProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;
    final pad = EdgeInsets.fromLTRB(Space.pageMargin(width), Space.s, Space.pageMargin(width), 0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!s.connected)
          Padding(
            padding: pad,
            child: const InfoBanner.error(text: S.connectionLost, icon: AppIcons.wifiOff),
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
