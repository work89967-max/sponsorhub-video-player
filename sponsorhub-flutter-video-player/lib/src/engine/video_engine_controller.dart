import 'dart:async';

import 'video_engine.dart';
import 'video_engine_state.dart';

/// Coordinates subscription lifecycle for a [VideoEngine] instance.
class VideoEngineController {
  VideoEngineController({required this.engine});

  final VideoEngine engine;
  StreamSubscription<VideoEngineSnapshot>? _subscription;

  void listen(void Function(VideoEngineSnapshot snapshot) onSnapshot) {
    unawaited(_subscription?.cancel());
    _subscription = engine.stateStream.listen(onSnapshot);
  }

  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    await engine.dispose();
  }
}
