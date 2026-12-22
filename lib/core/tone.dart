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
  web.AudioBufferSourceNode? _loop;

  /// True once a tap has allowed sound in this page.
  bool get unlocked => _ctx?.state == 'running';

  Future<void> unlock() async {
    try {
      _ctx ??= web.AudioContext();
      await _ctx!.resume().toDart;
    } catch (_) {}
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

  /// A looping buffer keeps ringing even when the tab is in the background,
  /// because it doesn't depend on timers.
  void startLoop() {
    final ctx = _ctx;
    if (ctx == null || _loop != null) return;
    final src = ctx.createBufferSource()
      ..buffer = _pattern(ctx, 3, const [0, 0.3, 0.6])
      ..loop = true;
    src.connect(ctx.destination);
    src.start();
    _loop = src;
  }

  void stopLoop() {
    try {
      _loop?.stop();
    } catch (_) {}
    _loop = null;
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
