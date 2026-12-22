import 'dart:js_interop';

import 'package:web/web.dart' as web;

bool get pageVisible => web.document.visibilityState == 'visible';

/// Calls [onVisible] when the tab becomes visible and [onOnline] when the
/// connection returns. Returns a function that removes the listeners.
void Function() listenPageEvents({void Function()? onVisible, void Function()? onOnline}) {
  final vis = ((web.Event _) {
    if (pageVisible) onVisible?.call();
  }).toJS;
  final online = ((web.Event _) => onOnline?.call()).toJS;
  web.document.addEventListener('visibilitychange', vis);
  web.window.addEventListener('online', online);
  return () {
    web.document.removeEventListener('visibilitychange', vis);
    web.window.removeEventListener('online', online);
  };
}
