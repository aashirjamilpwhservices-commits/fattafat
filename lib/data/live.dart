import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/page_events.dart';
import '../core/supa.dart';

/// One row change reported by Realtime.
class LiveChange {
  const LiveChange(this.table, this.record);
  final String table;

  /// The new row, or the old key for a delete.
  final Map<String, dynamic> record;
}

class LiveState {
  const LiveState({this.catalog = 0, this.orders = 0, this.reviews = 0, this.offline = false});

  /// Goes up when any shop, menu, price, setting, fee or shop type changes.
  final int catalog;

  /// Goes up when an order the user can see changes, and on every backup check.
  final int orders;

  /// Goes up when a review changes, and on every backup check.
  final int reviews;

  /// True only for a real loss of internet: the browser is offline, or the
  /// backup check has failed for [LiveService.offlineAfter] in a row. A live
  /// channel that drops is repaired silently and never sets this.
  final bool offline;

  LiveState copyWith({int? catalog, int? orders, int? reviews, bool? offline}) => LiveState(
    catalog: catalog ?? this.catalog,
    orders: orders ?? this.orders,
    reviews: reviews ?? this.reviews,
    offline: offline ?? this.offline,
  );
}

/// The one live connection for the whole app (spec section 4).
///
/// - One Realtime channel per browser tab for `orders`, `order_reviews` and
///   the single `live_version` row.
/// - Catalog changes are grouped: a burst of edits makes one refetch, 300 ms
///   after the last one.
/// - Backup: every 20 seconds while visible (every 5 seconds while the live
///   channel is down), when the tab is shown again and when the connection
///   returns, it checks `live_version` and refetches orders, so nothing is
///   missed if Realtime drops.
/// - A dropped channel joins again by itself after 1, 2, 5, 10, then every
///   30 seconds, without telling anyone. Only a real loss of internet is shown.
/// - The channel closes after the tab has been hidden for 2 minutes, unless
///   something asked to stay open (an admin shift, an active order).
///
/// Data providers watch the counters in [LiveState]; when one goes up they
/// refetch and screens keep showing the old data until the new data arrives.
class LiveService extends Notifier<LiveState> {
  static const groupDelay = Duration(milliseconds: 300);
  static const backupEvery = Duration(seconds: 20);
  static const backupWhileDown = Duration(seconds: 5);
  static const offlineAfter = Duration(seconds: 20);
  static const rejoinAfter = [1, 2, 5, 10, 30];

  /// A join that isn't confirmed by then counts as failed; a failed socket doesn't always say so.
  static const joinTimeout = Duration(seconds: 5);
  static const closeWhenHiddenAfter = Duration(minutes: 2);

  RealtimeChannel? _channel;

  /// Numbers each channel, so answers from a closed one are ignored.
  int _gen = 0;
  bool _wentDown = false;
  int _attempt = 0;
  Timer? _rejoin;
  Timer? _joinWatch;
  DateTime? _failingSince;
  int? _version;
  Timer? _poll;
  Timer? _group;
  Timer? _hidden;
  bool _pendingCatalog = false;
  bool _pendingOrders = false;
  bool _pendingReviews = false;
  final _keepOpen = <String>{};
  final _changes = StreamController<LiveChange>.broadcast();
  void Function()? _unlisten;
  StreamSubscription<AuthState>? _auth;

  /// Every row change, as it arrives.
  Stream<LiveChange> get changes => _changes.stream;

  @override
  LiveState build() {
    ref.onDispose(_dispose);
    Future.microtask(_start);
    return const LiveState();
  }

  void _start() {
    _open();
    _schedulePoll();
    _unlisten = listenPageEvents(
      onVisible: () {
        _hidden?.cancel();
        _open();
        catchUp();
      },
      onHidden: () {
        _hidden?.cancel();
        _hidden = Timer(closeWhenHiddenAfter, () {
          if (!pageVisible && _keepOpen.isEmpty) _close();
        });
      },
      onOnline: () {
        _failingSince = null;
        _setOffline(false);
        _attempt = 0;
        _rejoin?.cancel();
        if (_wentDown) _close();
        _open();
        catchUp();
      },
      onOffline: () => _setOffline(true),
    );
    // A new session (first order, sign in, sign out) changes which orders
    // Realtime may send, so join again with it.
    _auth = supa.auth.onAuthStateChange.listen((s) {
      if (s.event == AuthChangeEvent.signedIn || s.event == AuthChangeEvent.signedOut) {
        _close();
        _open();
        catchUp();
      }
    });
    _checkVersion();
  }

  /// Keeps the connection open while the tab is hidden, for [reason].
  void keepOpen(String reason, bool on) {
    if (on) {
      _keepOpen.add(reason);
      _open();
    } else {
      _keepOpen.remove(reason);
    }
  }

  /// Refetches everything that may have changed. Safe to call often.
  void catchUp() {
    _checkVersion();
    _queue(orders: true, reviews: true);
  }

  /// The backup check, faster while the live channel is down or the check fails.
  void _schedulePoll() {
    _poll?.cancel();
    final fast = _wentDown || _failingSince != null;
    _poll = Timer(fast ? backupWhileDown : backupEvery, () {
      if (pageVisible || fast) catchUp();
      _schedulePoll();
    });
  }

  void _open() {
    if (_channel != null) return;
    _rejoin?.cancel();
    final gen = ++_gen;
    var joined = false;
    _joinWatch?.cancel();
    _joinWatch = Timer(joinTimeout, () {
      if (gen == _gen && !joined) _down();
    });
    _channel = supa
        .channel('live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'orders',
          callback: (p) => _change('orders', p),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'order_reviews',
          callback: (p) => _change('order_reviews', p),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'live_version',
          callback: (p) => _setVersion(p.newRecord['version']),
        )
        .subscribe((status, _) {
          if (gen != _gen) return; // an old channel
          if (status == RealtimeSubscribeStatus.subscribed) {
            joined = true;
            _joinWatch?.cancel();
            final missed = _wentDown;
            _wentDown = false;
            _attempt = 0;
            if (missed) {
              _schedulePoll();
              catchUp();
            }
          } else {
            _down();
          }
        });
  }

  /// The live channel dropped: repair it quietly and check more often meanwhile.
  void _down() {
    final first = !_wentDown;
    _wentDown = true;
    _close();
    if (first) _schedulePoll();
    _rejoin?.cancel();
    final wait = rejoinAfter[_attempt < rejoinAfter.length ? _attempt : rejoinAfter.length - 1];
    _attempt++;
    // A socket that never finished connecting blocks every later connect, so start it fresh.
    final reset = supa.realtime.isConnected ? Future<void>.value() : supa.realtime.disconnect().catchError((_) {});
    _rejoin = Timer(Duration(seconds: wait), () async {
      await reset;
      if (_channel == null && (pageVisible || _keepOpen.isNotEmpty)) _open();
    });
  }

  void _close() {
    final c = _channel;
    if (c == null) return;
    _gen++;
    _joinWatch?.cancel();
    _channel = null;
    supa.removeChannel(c);
  }

  void _change(String table, PostgresChangePayload p) {
    final row = p.newRecord.isNotEmpty ? p.newRecord : p.oldRecord;
    _changes.add(LiveChange(table, row));
    _queue(orders: table == 'orders', reviews: table == 'order_reviews');
  }

  Future<void> _checkVersion() async {
    try {
      final row = await supa.from('live_version').select('version').eq('id', 1).maybeSingle();
      _setVersion(row?['version']);
      _failingSince = null;
      if (state.offline && browserOnline) _setOffline(false);
    } catch (_) {
      final first = _failingSince == null;
      final since = _failingSince ??= DateTime.now();
      if (first) _schedulePoll();
      if (!browserOnline || DateTime.now().difference(since) >= offlineAfter) _setOffline(true);
    }
  }

  void _setVersion(Object? v) {
    final n = v is num ? v.toInt() : int.tryParse('$v');
    if (n == null) return;
    final first = _version == null;
    if (n == _version) return;
    _version = n;
    if (!first) _queue(catalog: true);
  }

  void _queue({bool catalog = false, bool orders = false, bool reviews = false}) {
    _pendingCatalog |= catalog;
    _pendingOrders |= orders;
    _pendingReviews |= reviews;
    _group?.cancel();
    _group = Timer(groupDelay, () {
      state = state.copyWith(
        catalog: _pendingCatalog ? state.catalog + 1 : null,
        orders: _pendingOrders ? state.orders + 1 : null,
        reviews: _pendingReviews ? state.reviews + 1 : null,
      );
      _pendingCatalog = _pendingOrders = _pendingReviews = false;
    });
  }

  void _setOffline(bool on) {
    if (state.offline != on) state = state.copyWith(offline: on);
  }

  void _dispose() {
    _poll?.cancel();
    _rejoin?.cancel();
    _joinWatch?.cancel();
    _group?.cancel();
    _hidden?.cancel();
    _unlisten?.call();
    _auth?.cancel();
    _close();
    _changes.close();
  }
}

final liveProvider = NotifierProvider<LiveService, LiveState>(LiveService.new);

/// Watch in any provider that shows shops, menus, prices or settings.
final liveCatalogProvider = Provider<int>((ref) => ref.watch(liveProvider.select((s) => s.catalog)));

/// Watch in any provider that shows orders.
final liveOrdersProvider = Provider<int>((ref) => ref.watch(liveProvider.select((s) => s.orders)));

/// Watch in any provider that shows reviews.
final liveReviewsProvider = Provider<int>((ref) => ref.watch(liveProvider.select((s) => s.reviews)));
