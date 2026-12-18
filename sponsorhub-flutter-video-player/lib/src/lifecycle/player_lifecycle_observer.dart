import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/player_controller.dart';

/// Observes Flutter application lifecycle transitions and coordinates
/// predictable background/foreground playback behavior.
class PlayerLifecycleObserver with WidgetsBindingObserver {
  PlayerLifecycleObserver({
    required this.controller,
  });

  final SponsorHubPlayerController controller;
  bool _attached = false;
  bool _wasPlayingBeforeBackground = false;

  void attach() {
    if (_attached) return;
    WidgetsBinding.instance.addObserver(this);
    _attached = true;
  }

  void detach() {
    if (!_attached) return;
    WidgetsBinding.instance.removeObserver(this);
    _attached = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (controller.state.isDisposed) {
      detach();
      return;
    }

    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (controller.configuration.pauseOnBackground &&
            controller.state.isPlaying) {
          _wasPlayingBeforeBackground = true;
          unawaited(controller.pause());
        }
      case AppLifecycleState.resumed:
        if (controller.configuration.resumeOnForeground &&
            _wasPlayingBeforeBackground) {
          _wasPlayingBeforeBackground = false;
          unawaited(controller.play());
        } else {
          _wasPlayingBeforeBackground = false;
        }
    }
  }
}
