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
  const LiveState({this.catalog = 0, this.orders = 0, this.reviews = 0, this.connected = true});

  /// Goes up when any shop, menu, price, setting, fee or shop type changes.
  final int catalog;

  /// Goes up when an order the user can see changes, and on every backup check.
  final int orders;

  /// Goes up when a review changes, and on every backup check.
  final int reviews;

  /// False while the live connection is down; screens show "Reconnecting".
  final bool connected;

  LiveState copyWith({int? catalog, int? orders, int? reviews, bool? connected}) => LiveState(
    catalog: catalog ?? this.catalog,
    orders: orders ?? this.orders,
    reviews: reviews ?? this.reviews,
    connected: connected ?? this.connected,
  );
}

/// The one live connection for the whole app (spec section 4).
///
/// - One Realtime channel per browser tab for `orders`, `order_reviews` and
///   the single `live_version` row.
/// - Catalog changes are grouped: a burst of edits makes one refetch, 300 ms
///   after the last one.
/// - Backup: every 20 seconds while visible, when the tab is shown again and
///   when the connection returns, it checks `live_version` and refetches
///   orders, so nothing is missed if Realtime drops.
/// - The channel closes after the tab has been hidden for 2 minutes, unless
///   something asked to stay open (an admin shift, an active order).
///
/// Data providers watch the counters in [LiveState]; when one goes up they
/// refetch and screens keep showing the old data until the new data arrives.
class LiveService extends Notifier<LiveState> {
  static const groupDelay = Duration(milliseconds: 300);
  static const backupEvery = Duration(seconds: 20);
  static const closeWhenHiddenAfter = Duration(minutes: 2);

  RealtimeChannel? _channel;
  bool _closing = false;
  bool _wentDown = false;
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
    _poll = Timer.periodic(backupEvery, (_) {
      if (pageVisible) catchUp();
    });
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
        _open();
        catchUp();
      },
      onOffline: () => _setConnected(false),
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

  void _open() {
    if (_channel != null) return;
    _closing = false;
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
          if (status == RealtimeSubscribeStatus.subscribed) {
            final missed = _wentDown;
            _wentDown = false;
            _setConnected(true);
            if (missed) catchUp();
          } else if (!_closing) {
            _wentDown = true;
            _setConnected(false);
          }
        });
  }

  void _close() {
    final c = _channel;
    if (c == null) return;
    _closing = true;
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
      if (!state.connected && _channel != null && !_wentDown) _setConnected(true);
    } catch (_) {
      if (!browserOnline) _setConnected(false);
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

  void _setConnected(bool on) {
    if (state.connected != on) state = state.copyWith(connected: on);
  }

  void _dispose() {
    _poll?.cancel();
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
