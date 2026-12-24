import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:web/web.dart' as web;

/// The one order tone, shared by the admin alarm and customer alerts.
/// Browsers keep sound off until the person taps the page, so [unlock]
/// must be called from a tap.
class Tone {
  Tone._();
  static final Tone instance = Tone._();

  web.AudioContext? _ctx;

  /// True once a tap has allowed sound in this page.
  bool get unlocked => _ctx?.state == 'running';

  final _unlockedEvents = StreamController<void>.broadcast();

  /// Fires when sound becomes allowed.
  Stream<void> get onUnlocked => _unlockedEvents.stream;

  Future<void> unlock() async {
    final before = unlocked;
    try {
      _ctx ??= web.AudioContext();
      await _ctx!.resume().toDart;
    } catch (_) {}
    if (!before && unlocked) _unlockedEvents.add(null);
  }

  JSFunction? _tapListener;
  static const _tapEvents = ['pointerdown', 'pointerup', 'touchend', 'click', 'keydown'];

  /// Turns sound on at the next tap or key press anywhere on the page, and
  /// keeps trying on each one until the browser allows it. Browsers count a
  /// different event as the tap on phones and computers, so all are tried.
  void unlockOnTaps() {
    if (unlocked || _tapListener != null) return;
    final listener = ((web.Event _) {
      unlock().then((_) {
        if (!unlocked) return;
        final l = _tapListener;
        if (l == null) return;
        for (final t in _tapEvents) {
          web.document.removeEventListener(t, l, true.toJS);
        }
        _tapListener = null;
      });
    }).toJS;
    _tapListener = listener;
    for (final t in _tapEvents) {
      web.document.addEventListener(t, listener, true.toJS);
    }
  }

  /// Three short beeps, about 2 seconds with the fade, played once.
  void playOnce() {
    final ctx = _ctx;
    if (ctx == null || !unlocked) return;
    final src = ctx.createBufferSource()..buffer = _pattern(ctx, 2, const [0, 0.3, 0.6]);
    src.connect(ctx.destination);
    src.start();
  }

  /// One beep, to show sound works.
  void test() {
    final ctx = _ctx;
    if (ctx == null) return;
    final src = ctx.createBufferSource()..buffer = _pattern(ctx, 0.5, const [0]);
    src.connect(ctx.destination);
    src.start();
  }

  /// The order tone: two sets of three beeps, about 3 seconds, played once.
  /// Nothing in the app repeats a sound by itself.
  void playOrder() {
    final ctx = _ctx;
    if (ctx == null || !unlocked) return;
    final src = ctx.createBufferSource()..buffer = _pattern(ctx, 3, const [0, 0.3, 0.6, 1.4, 1.7, 2.0]);
    src.connect(ctx.destination);
    src.start();
  }

  /// Three short beeps, then silence: the store was just opened.
  void playOpened() {
    final ctx = _ctx;
    if (ctx == null || !unlocked) return;
    final src = ctx.createBufferSource()..buffer = _pattern(ctx, 0.9, const [0, 0.25, 0.5]);
    src.connect(ctx.destination);
    src.start();
  }

  static web.AudioBuffer _pattern(web.AudioContext ctx, double seconds, List<double> beepStarts) {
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
}
