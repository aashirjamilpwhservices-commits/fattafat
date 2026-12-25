import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'device_label.dart';

/// What this browser can do with order alerts.
enum PushSupport {
  /// Web push works here.
  ok,

  /// iPhone or iPad in Safari: alerts work only from the Home Screen.
  needsHomeScreen,

  /// This browser can't show web push notifications.
  unsupported,
}

/// A browser subscription, ready to save in push_devices.
typedef PushKeys = ({String endpoint, String p256dh, String auth});

/// The browser side of the order alerts: permission, the service worker and
/// the push subscription. Nothing here talks to Supabase.
class BrowserPush {
  const BrowserPush._();

  /// Served from the site root; its scope is a folder no page uses, so it
  /// never controls a page and has no fetch handler or cache.
  static const workerUrl = '/admin-push-sw.js';
  static const scope = '/admin-push/';

  static String get _ua => web.window.navigator.userAgent;

  /// The site's address, such as https://example.com.
  static String get origin => web.window.location.origin;

  /// iPhone or iPad (an iPad says Macintosh but has a touch screen).
  static bool get isIos =>
      RegExp('iPhone|iPad|iPod').hasMatch(_ua) ||
      (_ua.contains('Macintosh') && web.window.navigator.maxTouchPoints > 1);

  static bool get isWindows => _ua.contains('Windows');

  static bool get _standalone {
    final nav = web.window.navigator as JSObject;
    return web.window.matchMedia('(display-mode: standalone)').matches ||
        nav.getProperty<JSAny?>('standalone'.toJS).dartify() == true;
  }

  static PushSupport support() {
    final g = globalContext;
    final can =
        g.has('PushManager') && g.has('Notification') && (web.window.navigator as JSObject).has('serviceWorker');
    // iOS 16.4 and later: web push only in the app added to the Home Screen.
    if (isIos && !_standalone) return PushSupport.needsHomeScreen;
    return can ? PushSupport.ok : PushSupport.unsupported;
  }

  /// default, granted or denied.
  static String permission() => globalContext.has('Notification') ? web.Notification.permission : 'denied';

  static Future<web.ServiceWorkerRegistration?> _registration() async {
    final reg = await web.window.navigator.serviceWorker.getRegistration(scope).toDart;
    return reg;
  }

  /// The endpoint of this browser's subscription, or null.
  static Future<String?> currentEndpoint() async {
    if (support() != PushSupport.ok || permission() != 'granted') return null;
    try {
      final reg = await _registration();
      final sub = await reg?.pushManager.getSubscription().toDart;
      return sub?.endpoint;
    } catch (_) {
      return null;
    }
  }

  /// Asks for permission (only from a tap), registers the worker and subscribes.
  /// Returns null when the person said no.
  static Future<PushKeys?> turnOn(String publicKey) async {
    final answer = (await web.Notification.requestPermission().toDart).toDart;
    if (answer != 'granted') return null;
    final reg = await web.window.navigator.serviceWorker
        .register(workerUrl.toJS, web.RegistrationOptions(scope: scope, updateViaCache: 'none'))
        .toDart;
    await _activated(reg);
    final existing = await reg.pushManager.getSubscription().toDart;
    final sub =
        existing ??
        await reg.pushManager
            .subscribe(
              web.PushSubscriptionOptionsInit(userVisibleOnly: true, applicationServerKey: _bytes(publicKey).toJS),
            )
            .toDart;
    String key(String name) => _b64(sub.getKey(name)!.toDart.asUint8List());
    return (endpoint: sub.endpoint, p256dh: key('p256dh'), auth: key('auth'));
  }

  /// Ends this browser's subscription. Its row is removed by the caller.
  static Future<void> turnOff() async {
    try {
      final reg = await _registration();
      final sub = await reg?.pushManager.getSubscription().toDart;
      await sub?.unsubscribe().toDart;
    } catch (_) {}
  }

  /// Waits until the worker is active: a push subscription needs one.
  static Future<void> _activated(web.ServiceWorkerRegistration reg) async {
    if (reg.active != null) return;
    final worker = reg.installing ?? reg.waiting;
    if (worker == null) return;
    final done = Completer<void>();
    void check() {
      if (worker.state == 'activated' && !done.isCompleted) done.complete();
    }

    worker.onstatechange = ((web.Event _) => check()).toJS;
    check();
    await done.future.timeout(const Duration(seconds: 20));
  }

  /// "Chrome on Windows": the name of this device in the list.
  static String deviceLabel() => deviceLabelFor(_ua);

  /// Messages from the worker: a tap on a notification asks an open admin tab to show the order.
  static void onOpenRequest(void Function(String url) open) {
    if (!(web.window.navigator as JSObject).has('serviceWorker')) return;
    web.window.navigator.serviceWorker.onmessage = ((web.MessageEvent e) {
      final data = e.data.dartify();
      if (data is Map && data['type'] == 'ff-open' && data['url'] is String) open(data['url'] as String);
    }).toJS;
    web.window.navigator.serviceWorker.startMessages();
  }

  static Uint8List _bytes(String b64url) => base64Url.decode(base64Url.normalize(b64url));
  static String _b64(Uint8List b) => base64Url.encode(b).replaceAll('=', '');
}
