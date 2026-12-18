import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

import '../helpers/fake_video_engine.dart';

void main() {
  group('SponsorHubPlayer Widget', () {
    testWidgets(
        'renders video surface, play/pause controls, duration, and auto-hides',
        (tester) async {
      final engine =
          FakeVideoEngine(initialDuration: const Duration(minutes: 1));
      final controller = SponsorHubPlayerController(
        configuration: SponsorHubPlayerConfiguration(
          controlsAutoHideDuration: const Duration(seconds: 2),
        ),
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

      expect(find.byKey(const Key('fake_video_surface')), findsOneWidget);
      expect(find.text('0:00 / 1:00'), findsOneWidget);

      // Tap center play button -> transitions to playing
      await tester.tap(find.byKey(const Key('sponsorhub_center_play_pause')));
      await tester.pump();
      expect(controller.state.isPlaying, isTrue);

      // Controls auto-hide after 2s while playing
      await tester.pump(const Duration(seconds: 3));
      final opacityWidget =
          tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
      expect(opacityWidget.opacity, 0.0);

      // Tap surface to show controls again
      await tester.tap(find.byType(SponsorHubPlayer));
      await tester.pump();
      final visibleAgain =
          tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
      expect(visibleAgain.opacity, 1.0);

      controller.dispose();
    });

    testWidgets('shows error view and recovers on retry tap', (tester) async {
      final engine = FakeVideoEngine(failOnInit: true);
      final controller = SponsorHubPlayerController(engine: engine);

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

      expect(find.text('Simulated network failure'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      engine.failOnInit = false;
      await tester.tap(find.text('Retry'));
      await tester.pump();
      await tester.pump();

      expect(controller.state.status, PlayerStatus.ready);
      expect(find.text('Retry'), findsNothing);

      controller.dispose();
    });
  });
}
