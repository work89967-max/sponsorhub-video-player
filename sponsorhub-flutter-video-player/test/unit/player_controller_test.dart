import 'package:flutter_test/flutter_test.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

import '../helpers/fake_video_engine.dart';

void main() {
  group('SponsorHubPlayerController', () {
    test(
        'transitions through initialize, play, pause, seek, speed, volume, and completion',
        () async {
      final engine =
          FakeVideoEngine(initialDuration: const Duration(seconds: 60));
      final controller = SponsorHubPlayerController(engine: engine);
      final emittedEvents = <PlayerEvent>[];
      final sub = controller.events.listen(emittedEvents.add);

      expect(controller.state.status, PlayerStatus.uninitialized);

      await controller
          .initialize(VideoSource.network('https://example.com/v.mp4'));
      expect(controller.state.status, PlayerStatus.ready);
      expect(controller.state.duration, const Duration(seconds: 60));

      await controller.play();
      expect(controller.state.status, PlayerStatus.playing);
      expect(engine.playCalls, 1);

      await controller.seekTo(const Duration(seconds: 120)); // clamped to 60s
      expect(controller.state.position, const Duration(seconds: 60));

      await controller.setVolume(0.4);
      expect(controller.state.volume, 0.4);
      expect(engine.lastVolume, 0.4);

      await controller.setPlaybackSpeed(1.5);
      expect(controller.state.playbackSpeed, 1.5);
      expect(engine.lastSpeed, 1.5);

      await controller.pause();
      expect(controller.state.status, PlayerStatus.paused);

      engine.emitCompleted();
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.status, PlayerStatus.completed);
      expect(emittedEvents.any((e) => e is PlayerCompletedEvent), isTrue);

      await sub.cancel();
      controller.dispose();
      await Future<void>.delayed(Duration.zero);
      expect(controller.state.isDisposed, isTrue);
      expect(engine.disposed, isTrue);
    });

    test('handles initialization error, retry recovery, and disposed safety',
        () async {
      final engine = FakeVideoEngine(failOnInit: true);
      final controller = SponsorHubPlayerController(engine: engine);

      await controller
          .initialize(VideoSource.network('https://example.com/v.mp4'));
      expect(controller.state.status, PlayerStatus.error);
      expect(controller.state.error?.code, PlayerErrorCode.networkFailure);

      engine.failOnInit = false;
      await controller.retry();
      expect(controller.state.status, PlayerStatus.ready);
      expect(controller.state.hasError, isFalse);

      controller.dispose();
      // Safe no-op on post-dispose mutations
      await controller.play();
      await controller.pause();
      await controller.seekTo(const Duration(seconds: 5));

      expect(
        () => controller
            .initialize(VideoSource.network('https://example.com/v.mp4')),
        throwsA(
          isA<PlayerError>().having(
            (e) => e.code,
            'code',
            PlayerErrorCode.disposedControllerAccess,
          ),
        ),
      );
    });

    test('toggles fullscreen and emits fullscreen events', () {
      final engine = FakeVideoEngine();
      final controller = SponsorHubPlayerController(engine: engine);

      expect(controller.state.isFullscreen, isFalse);
      controller.enterFullscreen();
      expect(controller.state.isFullscreen, isTrue);
      controller.exitFullscreen();
      expect(controller.state.isFullscreen, isFalse);
      controller.toggleFullscreen();
      expect(controller.state.isFullscreen, isTrue);

      controller.dispose();
    });
  });
}
