import 'alerts.dart';
import '../core/admin_path.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/semantics.dart';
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

/// The banner that slides in for new orders: shown once, then gone.
class WatchBanner {
  const WatchBanner({required this.seq, required this.text, this.orderId});

  /// Goes up with each new message, so the banner restarts its 8 seconds.
  final int seq;
  final String text;

  /// Open goes to this order; without one the button is Open orders.
  final String? orderId;
}

class OrderWatchState {
  const OrderWatchState({
    this.soundOn = true,
    this.unlocked = false,
    this.storeOpen = false,
    this.placed = const {},
    this.acked = const {},
    this.banner,
    this.arrivedIds = const {},
  });

  /// Orders that arrived while the panel was open: their card pulses once.
  final Set<String> arrivedIds;

  /// The bell: the admin's choice, remembered on this device.
  final bool soundOn;

  /// The browser allows sound (after the first tap or key press).
  final bool unlocked;

  /// Customers can order. The live line and the screen stay awake meanwhile.
  final bool storeOpen;

  /// Orders still at Placed (New in admin), with their numbers.
  final Map<String, String> placed;

  /// Orders the admin has opened, on this device.
  final Set<String> acked;

  final WatchBanner? banner;

  /// The red count beside Orders and in the tab title.
  int get newCount => placed.length;
  Set<String> get newIds => placed.keys.toSet();

  /// Only when sound is wanted, the browser still blocks it, and orders can come in.
  bool get needsTap => soundOn && !unlocked && storeOpen;

  OrderWatchState copyWith({
    bool? soundOn,
    bool? unlocked,
    bool? storeOpen,
    Map<String, String>? placed,
    Set<String>? acked,
    WatchBanner? banner,
    Set<String>? arrivedIds,
  }) => OrderWatchState(
    soundOn: soundOn ?? this.soundOn,
    unlocked: unlocked ?? this.unlocked,
    storeOpen: storeOpen ?? this.storeOpen,
    placed: placed ?? this.placed,
    acked: acked ?? this.acked,
    banner: banner ?? this.banner,
    arrivedIds: arrivedIds ?? this.arrivedIds,
  );
}

/// Never miss an order, never a sound that goes on by itself. Follows the
/// shared live service (Realtime plus the 20 second backup). Plays the tone
/// once for each thing that happens after the panel was opened: a new
/// order, a customer who cancels, says "I didn't get it", confirms delivery
/// or leaves a review. Several within 5 seconds make one tone.
class OrderWatch extends Notifier<OrderWatchState> {
  static const _ackKey = 'ff_acked_orders';
  static const _soundKey = 'ff_admin_sound';
  static const remindKey = 'ff_admin_remind_minutes';
  static const _together = Duration(seconds: 5);
  late final AdminRepo _repo = ref.read(adminRepoProvider);
  final _tone = Tone.instance;
  JSObject? _wakeLock;
  StreamSubscription<LiveChange>? _changes;
  StreamSubscription<void>? _unlocks;
  Timer? _remindTimer;
  void Function()? _unlisten;

  /// Customer actions already announced.
  final _announced = <String>{};

  /// Placed orders already known, so only new ones make a sound. Null
  /// until the first load: orders waiting at login make none.
  Set<String>? _known;

  /// When each new order of this session arrived, for the reminder.
  final _arrived = <String, DateTime>{};
  final _reminded = <String>{};

  DateTime? _lastTone;
  var _seq = 0;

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
    _unlocks = _tone.onUnlocked.listen((_) => state = state.copyWith(unlocked: true));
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
    _remindTimer = Timer.periodic(const Duration(seconds: 15), (_) => _remind());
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

  /// The admin turned Store open on: three short beeps, then silence.
  void storeTurnedOn() {
    if (state.soundOn && state.unlocked) _tone.playOpened();
  }

  void _onChange(LiveChange c) {
    final r = c.record;
    if (c.table == 'orders') {
      if (r['customer_received_at'] != null) _announce('received:${r['id']}', r['customer_received_at']);
      if (r['not_received_at'] != null) _announce('nr:${r['id']}', r['not_received_at']);
      if (r['status'] == 'cancelled' && r['cancelled_by'] == 'customer') {
        _announce('cancel:${r['id']}', r['cancelled_at']);
      }
    } else if (c.table == 'order_reviews' && r['created_at'] != null) {
      _announce('review:${r['order_id']}', r['created_at']);
    }
  }

  /// The tone once, for a customer action that happened after the panel opened.
  void _announce(String key, Object? at) {
    final when = DateTime.tryParse('$at');
    if (when == null || when.isBefore(_since) || !_announced.add(key)) return;
    _ding();
  }

  /// One tone, unless one played less than 5 seconds ago.
  void _ding() {
    final now = DateTime.now();
    if (_lastTone != null && now.difference(_lastTone!) < _together) return;
    _lastTone = now;
    // Hidden or minimised with alerts on here: the notification sounds instead,
    // so this device never plays two sounds (v1.5 section 6).
    if (!pageVisible && ref.read(alertsProvider.notifier).onHere) return;
    if (state.soundOn && state.unlocked) _tone.playOrder();
  }

  void _showBanner(String text, {String? orderId}) {
    state = state.copyWith(
      banner: WatchBanner(seq: ++_seq, text: text, orderId: orderId),
    );
  }

  /// Backup for missed Realtime messages, also after a lost connection.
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
      final now = {for (final o in placed) o.id: o.orderNumber};
      final known = _known;
      if (known == null) {
        // Login or refresh: no sound, one quiet banner for what is waiting.
        if (now.isNotEmpty) _showBanner(S.ordersWaiting(now.length));
      } else {
        final fresh = [
          for (final o in placed)
            if (!known.contains(o.id)) o,
        ];
        if (fresh.isNotEmpty) {
          final t = DateTime.now();
          for (final o in fresh) {
            _arrived[o.id] = t;
          }
          _ding();
          _showBanner(
            fresh.length == 1
                ? S.newOrderBanner(fresh.first.orderNumber, now.length, kind: fresh.first.kind)
                : S.newOrdersBanner(fresh.length, now.length),
            orderId: fresh.length == 1 ? fresh.first.id : null,
          );
        }
      }
      _known = {...?known, ...now.keys};
      _arrived.removeWhere((id, _) => !now.containsKey(id));
      // Keep acks only for orders still waiting.
      final acked = state.acked.intersection(now.keys.toSet());
      state = state.copyWith(placed: now, acked: acked, arrivedIds: _arrived.keys.toSet());
      _saveAcks();
      _sync();
    } catch (_) {
    } finally {
      _refreshing = false;
    }
    _checkCustomerEvents();
  }

  /// Settings, "Remind me if a new order isn't opened": the tone and the
  /// banner one more time for that order, then never again.
  void _remind() {
    final minutes = prefs.getInt(remindKey) ?? 0;
    if (minutes <= 0) return;
    final due = DateTime.now().subtract(Duration(minutes: minutes));
    for (final MapEntry(key: id, value: at) in _arrived.entries) {
      if (at.isAfter(due) || state.acked.contains(id) || !_reminded.add(id)) continue;
      _lastTone = null;
      _ding();
      _showBanner(S.newOrderBanner(state.placed[id] ?? '', state.placed.length), orderId: id);
      return;
    }
  }

  /// Opening an order: no reminder for it any more.
  void ack(String orderId) {
    if (state.acked.contains(orderId)) return;
    state = state.copyWith(acked: {...state.acked, orderId});
    _saveAcks();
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
  }

  /// "(2) New orders" in the tab title while orders wait.
  void _sync() {
    final n = state.newCount;
    web.document.title = n > 0 ? S.newOrdersTitle(n) : '${S.appName} admin';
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
    _remindTimer?.cancel();
    _changes?.cancel();
    _unlocks?.cancel();
    _unlisten?.call();
    _releaseWakeLock();
    web.document.title = S.appName;
  }
}

final orderWatchProvider = NotifierProvider<OrderWatch, OrderWatchState>(OrderWatch.new);

/// "Tap anywhere to hear new orders" (only when sound is really blocked and
/// the store is open). A real loss of internet floats instead ([AdminOfflineNotice]).
class OrderWatchBars extends ConsumerWidget {
  const OrderWatchBars({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(orderWatchProvider);
    final width = MediaQuery.sizeOf(context).width;
    final pad = EdgeInsets.fromLTRB(Space.pageMargin(width), Space.s, Space.pageMargin(width), 0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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

/// "New order FF-0016. 4 orders waiting": slides in once over the page,
/// leaves by itself after 8 seconds, and waits while the pointer or the
/// keyboard is on it. A newer message replaces the text and starts again.
class NewOrderBanner extends ConsumerStatefulWidget {
  const NewOrderBanner({super.key});

  @override
  ConsumerState<NewOrderBanner> createState() => _NewOrderBannerState();
}

class _NewOrderBannerState extends ConsumerState<NewOrderBanner> {
  static const _show = Duration(seconds: 8);
  WatchBanner? _banner;
  bool _visible = false;
  bool _held = false;
  Timer? _timer;
  Duration _left = _show;
  DateTime _startedAt = DateTime.now();

  void _start(Duration d) {
    _timer?.cancel();
    _left = d;
    _startedAt = DateTime.now();
    if (!_held) _timer = Timer(d, _close);
  }

  void _hold(bool held) {
    if (held == _held) return;
    _held = held;
    if (held) {
      _timer?.cancel();
      _left -= DateTime.now().difference(_startedAt);
    } else if (_visible) {
      _start(_left.isNegative ? Duration.zero : _left);
    }
  }

  void _close() {
    _timer?.cancel();
    if (mounted) setState(() => _visible = false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(orderWatchProvider.select((s) => s.banner), (_, b) {
      if (b == null) return;
      setState(() {
        _banner = b;
        _visible = true;
      });
      _start(_show);
      SemanticsService.sendAnnouncement(View.of(context), b.text, TextDirection.ltr);
    });
    final b = _banner;
    final reduce = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, c) {
        final bodyWidth = c.maxWidth;
        return IgnorePointer(
          ignoring: !_visible,
          child: AnimatedSlide(
            offset: _visible ? Offset.zero : const Offset(0, -1.4),
            duration: reduce ? Duration.zero : Motion.slow,
            curve: Motion.curve,
            child: AnimatedOpacity(
              opacity: _visible ? 1 : 0,
              duration: reduce ? Duration.zero : Motion.slow,
              child: b == null
                  ? const SizedBox.shrink()
                  : Padding(
                      // The same side margins as the page, so it lines up with
                      // the page title at every width.
                      padding: EdgeInsets.symmetric(
                        horizontal: pageInsets(bodyWidth, Sizes.adminMaxWidth).left,
                        vertical: Space.s,
                      ),
                      // Lined up with the page title, so it never covers the
                      // buttons on the right of a page (such as the switches).
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: Sizes.bannerMaxWidth),
                          child: MouseRegion(
                            onEnter: (_) => _hold(true),
                            onExit: (_) => _hold(false),
                            child: Focus(
                              skipTraversal: true,
                              onFocusChange: _hold,
                              child: Material(
                                color: AppColors.newOrderBg,
                                elevation: Shadows.elevation,
                                shadowColor: AppColors.shadow,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(Radii.card),
                                  side: const BorderSide(color: AppColors.newOrderFg),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.xs, Space.s),
                                  child: Row(
                                    children: [
                                      const Icon(AppIcons.statusNew, color: AppColors.newOrderFg),
                                      const SizedBox(width: Space.m),
                                      Expanded(
                                        child: Text(b.text, style: AppText.label.copyWith(color: AppColors.text)),
                                      ),
                                      const SizedBox(width: Space.s),
                                      AppButton(
                                        label: b.orderId != null ? S.open : S.openOrders,
                                        icon: AppIcons.open,
                                        size: AppButtonSize.small,
                                        onPressed: () {
                                          _close();
                                          context.go(
                                            b.orderId != null ? '$adminRoot/orders/${b.orderId}' : '$adminRoot/orders',
                                          );
                                        },
                                      ),
                                      AppIconButton(icon: AppIcons.close, label: S.close, onPressed: _close),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}

/// Floats over admin pages only when the internet is really gone.
class AdminOfflineNotice extends ConsumerWidget {
  const AdminOfflineNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(liveProvider.select((s) => s.offline));
    return offline
        ? const FloatingNotice(text: S.offlineAdmin, icon: AppIcons.wifiOff)
        : const Positioned(left: 0, bottom: 0, child: SizedBox.shrink());
  }
}
