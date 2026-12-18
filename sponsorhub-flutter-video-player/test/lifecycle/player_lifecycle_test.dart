import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

import '../helpers/fake_video_engine.dart';

void main() {
  group('PlayerLifecycleObserver', () {
    testWidgets(
        'pauses on background and does not unexpectedly resume on foreground',
        (tester) async {
      final engine = FakeVideoEngine();
      final controller = SponsorHubPlayerController(
        configuration: SponsorHubPlayerConfiguration(autoplay: true),
        engine: engine,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SponsorHubPlayer(
              controller: controller,
              source: VideoSource.network('https://example.com/video.mp4'),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(controller.state.isPlaying, isTrue);

      // Simulate app entering background
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(controller.state.isPlaying, isFalse);
      expect(engine.pauseCalls, 1);

      // Simulate app returning to foreground -> remains paused by default
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(controller.state.isPlaying, isFalse);

      // Removing widget cleans up cleanly
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      expect(controller.state.isDisposed, isTrue);
    });
  });
}
