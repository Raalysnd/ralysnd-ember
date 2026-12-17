/// Foreground+visible polling for open pages (round-2,
/// scan 93 / NEW-4).
///
/// Several pages armed a periodic timer in initState and
/// kept reading files / setState-ing while the app was
/// backgrounded or the page was covered by another route.
/// This mixin owns the timer and runs it only while the
/// app is resumed, the widget's TickerMode is enabled
/// (visible tab), and its route is current. Becoming
/// visible again ticks at once so the page is fresh.
library;

import 'dart:async';

import 'package:flutter/material.dart';

mixin VisiblePagePoll<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  Timer? _visiblePollTimer;
  bool _appResumed = true;

  /// The poll cadence while visible.
  Duration get pollPeriod;

  /// Whether polling is wanted at all right now (e.g. a
  /// scan is running). Re-evaluated on every sync/tick;
  /// call [syncVisiblePoll] when it changes.
  bool get pollWanted => true;

  /// One poll. Only called while visible.
  void onPollTick();

  bool get _visible =>
      _appResumed &&
      mounted &&
      TickerMode.valuesOf(context).enabled &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  /// Arms/disarms the timer to match visibility+wanted.
  /// Idempotent; safe from build.
  void syncVisiblePoll() {
    if (_visible && pollWanted) {
      _visiblePollTimer ??= Timer.periodic(pollPeriod, (_) {
        if (_visible && pollWanted) {
          onPollTick();
        } else {
          syncVisiblePoll();
        }
      });
    } else if (_visiblePollTimer != null) {
      _visiblePollTimer!.cancel();
      _visiblePollTimer = null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncVisiblePoll();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    syncVisiblePoll();
    if (_appResumed && _visible && pollWanted) onPollTick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _visiblePollTimer?.cancel();
    _visiblePollTimer = null;
    super.dispose();
  }
}
