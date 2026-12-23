// The hand-over from the HTML first screen in web/index.html to Flutter.
//
// index.html draws a light HTML Home at once and fetches the shop list and
// store status while Flutter downloads. It leaves three things on `window`:
//   ffBoot     { status, restaurants, bands }: promises of the JSON text
//   ffPending  what the customer tapped before Flutter was ready:
//              "/r/<id>", "action:location", "action:find" or "type:<id>"
//   ffFirstDone()  removes the HTML first screen or page skeleton
// Flutter reads the data once, then replaces the first screen when Home has
// drawn its shops, so the change-over isn't noticeable.

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

JSObject get _window => web.window as JSObject;

/// The JSON the first screen fetched for [key], once: waits for its request
/// if it is still on the way, so the data is fetched only once. Later calls,
/// or a failed request, give null and the caller asks the server itself.
Future<Object?> takeBootData(String key) async {
  final boot = _window.getProperty<JSObject?>('ffBoot'.toJS);
  if (boot == null || !boot.has(key)) return null;
  final pending = boot.getProperty<JSPromise<JSString?>?>(key.toJS);
  boot.delete(key.toJS);
  if (pending == null) return null;
  try {
    final text = (await pending.toDart.timeout(const Duration(seconds: 8)))?.toDart;
    return text == null ? null : jsonDecode(text);
  } catch (_) {
    return null;
  }
}

/// What the customer tapped on the first screen, once.
String? takePendingTap() {
  final v = _window.getProperty<JSString?>('ffPending'.toJS)?.toDart;
  if (v != null) _window.delete('ffPending'.toJS);
  return v;
}

/// True while the HTML first screen is showing.
bool get firstScreenShowing => web.document.getElementById('ff-first') != null;

/// Removes the HTML first screen or splash, and records when the app became
/// usable (read by the speed test).
void firstScreenDone() {
  if (!_window.has('ffUsable')) {
    _window.setProperty('ffUsable'.toJS, web.window.performance.now().toJS);
  }
  final done = _window.getProperty<JSFunction?>('ffFirstDone'.toJS);
  if (done != null) {
    done.callAsFunction();
  } else {
    web.document.getElementById('ff-first')?.remove();
    web.document.getElementById('splash')?.remove();
  }
}
