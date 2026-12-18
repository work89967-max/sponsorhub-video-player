import 'package:flutter_test/flutter_test.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

import '../helpers/fake_video_engine.dart';

void main() {
  group('DurationFormatter', () {
    test('formats sub-hour and multi-hour durations', () {
      expect(DurationFormatter.format(Duration.zero), '0:00');
      expect(DurationFormatter.format(const Duration(seconds: 9)), '0:09');
      expect(
        DurationFormatter.format(const Duration(minutes: 12, seconds: 34)),
        '12:34',
      );
      expect(
        DurationFormatter.format(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        '1:02:03',
      );
      expect(
        DurationFormatter.format(const Duration(seconds: -5)),
        '0:00',
      );
    });
  });

  group('VideoSource', () {
    test('validates network, asset, and file sources', () {
      final net = VideoSource.network('https://example.com/ad.webm');
      expect(net.type, VideoSourceType.network);

      final asset = VideoSource.asset('assets/sample.mp4');
      expect(asset.type, VideoSourceType.asset);

      final file = VideoSource.file('/tmp/video.mp4');
      expect(file.type, VideoSourceType.file);

      expect(() => VideoSource.network('ftp://example.com/v.mp4'),
          throwsArgumentError);
      expect(() => VideoSource.network('not-a-url'), throwsArgumentError);
      expect(() => VideoSource.asset('  '), throwsArgumentError);
      expect(() => VideoSource.file(''), throwsArgumentError);
    });
  });

  group('SponsorHubPlayerConfiguration', () {
    test('uses sensible defaults and validates bounds', () {
      final config = SponsorHubPlayerConfiguration();
      expect(config.autoplay, isFalse);
      expect(config.showControls, isTrue);
      expect(config.initialVolume, 1.0);
      expect(config.initialPlaybackSpeed, 1.0);

      expect(
        () => SponsorHubPlayerConfiguration(
            initialPosition: const Duration(seconds: -1)),
        throwsArgumentError,
      );
      expect(
        () => SponsorHubPlayerConfiguration(initialVolume: 1.5),
        throwsArgumentError,
      );
      expect(
        () => SponsorHubPlayerConfiguration(initialPlaybackSpeed: 0),
        throwsArgumentError,
      );
      expect(
        () => SponsorHubPlayerConfiguration(aspectRatio: -16 / 9),
        throwsArgumentError,
      );
      expect(
        () => SponsorHubPlayerConfiguration(
            controlsAutoHideDuration: Duration.zero),
        throwsArgumentError,
      );
    });
  });

  group('VideoEngineFactory', () {
    test('selects injected engine builders by VideoEngineType', () {
      final mkFake = FakeVideoEngine();
      final vpFake = FakeVideoEngine();

      final factory = VideoEngineFactory(
        mediaKitBuilder: () => mkFake,
        videoPlayerBuilder: () => vpFake,
      );

      expect(factory.create(VideoEngineType.mediaKit), same(mkFake));
      expect(factory.create(VideoEngineType.videoPlayer), same(vpFake));
    });
  });
}
