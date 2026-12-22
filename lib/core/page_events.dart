import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool get pageVisible => web.document.visibilityState == 'visible';
bool get browserOnline => web.window.navigator.onLine;

/// Calls the callbacks when the tab is shown or hidden and when the
/// connection drops or returns. Returns a function that removes the listeners.
void Function() listenPageEvents({
  void Function()? onVisible,
  void Function()? onHidden,
  void Function()? onOnline,
  void Function()? onOffline,
}) {
  final vis = ((web.Event _) {
    if (pageVisible) {
      onVisible?.call();
    } else {
      onHidden?.call();
    }
  }).toJS;
  final online = ((web.Event _) => onOnline?.call()).toJS;
  final offline = ((web.Event _) => onOffline?.call()).toJS;
  web.document.addEventListener('visibilitychange', vis);
  web.window.addEventListener('online', online);
  web.window.addEventListener('offline', offline);
  return () {
    web.document.removeEventListener('visibilitychange', vis);
    web.window.removeEventListener('online', online);
    web.window.removeEventListener('offline', offline);
  };
}

/// Calls [f] once, on the first tap or key press anywhere on the page.
void onFirstGesture(void Function() f) {
  late final JSFunction js;
  js = ((web.Event _) {
    web.document.removeEventListener('pointerdown', js);
    web.document.removeEventListener('keydown', js);
    f();
  }).toJS;
  web.document.addEventListener('pointerdown', js);
  web.document.addEventListener('keydown', js);
}

/// Short vibration where the phone supports it.
void vibrate() {
  try {
    web.window.navigator.vibrate([200, 100, 200].map((e) => e.toJS).toList().toJS);
  } catch (_) {}
}
