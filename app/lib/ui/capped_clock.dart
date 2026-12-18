import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Time for an endless animation, advanced by a timer at most [fps] times a second.
///
/// A Ticker moves on every screen refresh, and every refresh redraws the whole window, blurs
/// included: on a 240 Hz screen a few bouncing bars cost 240 full redraws a second. Endless
/// decorations (equaliser bars, sparks, rainbow floors) look the same at 30–60 steps a second.
/// Paused (keeping its place) while [shouldRun] says no.
class CappedClock extends ValueNotifier<Duration> {
  CappedClock({required this.fps}) : super(Duration.zero);

  final int fps;
  final _watch = Stopwatch();
  Timer? _timer;

  bool get isRunning => _timer != null;

  /// Starts or pauses the clock; [on] is usually [shouldRun].
  void run(bool on) {
    if (on && _timer == null) {
      _watch.start();
      _timer = Timer.periodic(Duration(microseconds: 1000000 ~/ fps), (_) => value = _watch.elapsed);
    } else if (!on && _timer != null) {
      _timer!.cancel();
      _timer = null;
      _watch.stop();
    }
  }

  /// Whether an endless animation at [context] should move: its page is shown (hidden tabs
  /// mute their tickers through [TickerMode]) and the system has not asked for no animations.
  static bool shouldRun(BuildContext context) =>
      TickerMode.valuesOf(context).enabled && !MediaQuery.disableAnimationsOf(context);

  @override
  void dispose() {
    run(false);
    super.dispose();
  }
}
