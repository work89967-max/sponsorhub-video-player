import 'dart:async';

import 'package:flutter/foundation.dart';

/// Tracks active playback time (in seconds), pausing automatically when the
/// main video is paused, buffering, or interrupted by a linear ad.
class ActiveTimeTicker {
  ActiveTimeTicker({
    required this.targetSeconds,
    required this.onElapsed,
  });

  final int targetSeconds;
  final VoidCallback onElapsed;

  Timer? _timer;
  int _accumulatedSeconds = 0;
  bool _isActive = false;
  bool _disposed = false;

  int get accumulatedSeconds => _accumulatedSeconds;
  bool get isRunning => _timer != null;

  void setActivePlayback(bool active) {
    if (_disposed) return;
    if (_isActive == active) return;
    _isActive = active;

    if (_isActive) {
      _startTimer();
    } else {
      _stopTimer();
    }
  }

  void reset() {
    _accumulatedSeconds = 0;
  }

  void _startTimer() {
    if (_timer != null || _disposed || targetSeconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || !_isActive) return;
      _accumulatedSeconds++;
      if (_accumulatedSeconds >= targetSeconds) {
        _accumulatedSeconds = 0;
        onElapsed();
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    _disposed = true;
    _isActive = false;
    _stopTimer();
  }
}
