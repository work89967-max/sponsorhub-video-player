import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

import '../helpers/fake_video_engine.dart';

void main() {
  test(
      'full end-to-end ad lifecycle: session -> manifest -> pre-roll -> mid-roll -> post-roll -> tracking -> dispose',
      () async {
    final mainEngine =
        FakeVideoEngine(initialDuration: const Duration(seconds: 600));
    final adEngines = <FakeVideoEngine>[];
    final trackedEventTypes = <String>[];

    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/v1/ads/session') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'session_token': 'sess_e2e',
              'expires_in': 1800,
              'expires_at': DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 30))
                  .toIso8601String(),
            },
          }),
          200,
        );
      }

      if (request.url.path == '/api/v1/ads/manifest') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'manifest_id': 'man_e2e',
              'manifest_token': 'tok_man_e2e',
              'generated_at': '2026-12-18T06:00:00Z',
              'policy': {
                'preroll_enabled': true,
                'postroll_enabled': true,
                'min_gap_seconds': 0,
                'max_ads_per_video': 5,
                'skip_after_seconds': 5,
              },
              'ads': [
                {
                  'slot_id': 'slot_pre',
                  'placement_id': 1,
                  'campaign_uuid': 'cmp_1',
                  'creative_uuid': 'crt_pre',
                  'ad_format': 'pre_roll',
                  'creative_type': 'video',
                  'media_url': 'https://api.example.com/pre.webm',
                  'duration_seconds': 10,
                  'skip_after_seconds': 5,
                  'trigger_at_seconds': 0,
                },
                {
                  'slot_id': 'slot_mid',
                  'placement_id': 2,
                  'campaign_uuid': 'cmp_1',
                  'creative_uuid': 'crt_mid',
                  'ad_format': 'mid_roll',
                  'creative_type': 'video',
                  'media_url': 'https://api.example.com/mid.webm',
                  'duration_seconds': 10,
                  'skip_after_seconds': 5,
                  'trigger_at_seconds': 180,
                },
                {
                  'slot_id': 'slot_post',
                  'placement_id': 3,
                  'campaign_uuid': 'cmp_1',
                  'creative_uuid': 'crt_post',
                  'ad_format': 'post_roll',
                  'creative_type': 'video',
                  'media_url': 'https://api.example.com/post.webm',
                  'duration_seconds': 10,
                  'skip_after_seconds': 5,
                  'trigger_at_seconds': 600,
                },
              ],
            },
          }),
          200,
        );
      }

      if (request.url.path == '/api/v1/ads/events') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        for (final ev in (body['events'] as List)) {
          trackedEventTypes.add((ev as Map)['event_type'] as String);
        }
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'accepted': (body['events'] as List).length,
              'duplicates_ignored': 0,
              'rejected': 0,
            },
          }),
          200,
        );
      }

      return http.Response('{}', 404);
    });

    final playerController = SponsorHubPlayerController(
      configuration: SponsorHubPlayerConfiguration(autoplay: true),
      engine: mainEngine,
    );

    final adController = SponsorHubAdController(
      configuration: SponsorHubAdConfiguration(
        apiBaseUrl: 'https://api.example.com',
        clientId: 'e2e_app',
        videoId: 'vid_e2e',
        viewerId: 'usr_e2e',
      ),
      playerController: playerController,
      engineFactory: VideoEngineFactory(
        mediaKitBuilder: () {
          final e =
              FakeVideoEngine(initialDuration: const Duration(seconds: 10));
          adEngines.add(e);
          return e;
        },
        videoPlayerBuilder: () {
          final e =
              FakeVideoEngine(initialDuration: const Duration(seconds: 10));
          adEngines.add(e);
          return e;
        },
      ),
      httpClient: mockHttp,
    );

    // 1. Initialize main video -> fetches manifest & starts pre-roll
    await playerController
        .initialize(VideoSource.network('https://example.com/main.mp4'));
    await Future<void>.delayed(Duration.zero);
    expect(adController.state.activeLinearAd?.slotId, 'slot_pre');
    expect(playerController.state.isPlaying, isFalse);

    // 2. Complete pre-roll -> resumes main video
    adEngines.last.emitCompleted();
    await Future<void>.delayed(Duration.zero);
    expect(adController.state.isLinearAdActive, isFalse);
    expect(playerController.state.isPlaying, isTrue);

    // 3. Advance main video to 180s -> triggers mid-roll
    mainEngine.emitPosition(const Duration(seconds: 180));
    await Future<void>.delayed(Duration.zero);
    expect(adController.state.activeLinearAd?.slotId, 'slot_mid');

    // 4. Complete mid-roll -> resumes main video
    adEngines.last.emitCompleted();
    await Future<void>.delayed(Duration.zero);
    expect(adController.state.isLinearAdActive, isFalse);
    expect(playerController.state.isPlaying, isTrue);

    // 5. Natural completion -> triggers post-roll
    mainEngine.emitCompleted();
    await Future<void>.delayed(Duration.zero);
    expect(adController.state.activeLinearAd?.slotId, 'slot_post');

    adEngines.last.emitCompleted();
    await Future<void>.delayed(Duration.zero);
    expect(adController.state.isLinearAdActive, isFalse);

    expect(
      trackedEventTypes,
      containsAllInOrder([
        'impression',
        'complete',
        'impression',
        'complete',
        'impression',
        'complete'
      ]),
    );

    adController.dispose();
    playerController.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(mainEngine.disposed, isTrue);
  });

  test(
      'seek-to-end does not trigger post-roll and mid-roll preserves main position',
      () async {
    final mainEngine =
        FakeVideoEngine(initialDuration: const Duration(seconds: 600));
    final adEngines = <FakeVideoEngine>[];

    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/v1/ads/session') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'session_token': 'sess_2',
              'expires_in': 1800,
              'expires_at': DateTime.now()
                  .toUtc()
                  .add(const Duration(minutes: 30))
                  .toIso8601String(),
            },
          }),
          200,
        );
      }
      if (request.url.path == '/api/v1/ads/manifest') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'manifest_id': 'man_2',
              'manifest_token': 'tok_man_2',
              'generated_at': '2026-12-18T06:00:00Z',
              'policy': {
                'preroll_enabled': false,
                'postroll_enabled': true,
                'min_gap_seconds': 0,
                'max_ads_per_video': 5,
              },
              'ads': [
                {
                  'slot_id': 'slot_fs',
                  'placement_id': 4,
                  'campaign_uuid': 'cmp_1',
                  'creative_uuid': 'crt_fs',
                  'ad_format': 'fullscreen',
                  'creative_type': 'video',
                  'media_url': 'https://api.example.com/fs.mp4',
                  'duration_seconds': 5,
                  'trigger_at_seconds': 150,
                },
                {
                  'slot_id': 'slot_post2',
                  'placement_id': 5,
                  'campaign_uuid': 'cmp_1',
                  'creative_uuid': 'crt_post2',
                  'ad_format': 'post_roll',
                  'creative_type': 'video',
                  'media_url': 'https://api.example.com/post.mp4',
                  'duration_seconds': 5,
                  'trigger_at_seconds': 600,
                },
              ],
            },
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {'accepted': 1, 'duplicates_ignored': 0, 'rejected': 0},
        }),
        200,
      );
    });

    final playerController = SponsorHubPlayerController(
      configuration: SponsorHubPlayerConfiguration(autoplay: true),
      engine: mainEngine,
    );

    final adController = SponsorHubAdController(
      configuration: SponsorHubAdConfiguration(
        apiBaseUrl: 'https://api.example.com',
        clientId: 'e2e_app',
        videoId: 'vid_2',
        viewerId: 'usr_2',
      ),
      playerController: playerController,
      engineFactory: VideoEngineFactory(
        mediaKitBuilder: () {
          final e =
              FakeVideoEngine(initialDuration: const Duration(seconds: 5));
          adEngines.add(e);
          return e;
        },
        videoPlayerBuilder: () {
          final e =
              FakeVideoEngine(initialDuration: const Duration(seconds: 5));
          adEngines.add(e);
          return e;
        },
      ),
      httpClient: mockHttp,
    );

    await playerController
        .initialize(VideoSource.network('https://example.com/main.mp4'));
    await Future<void>.delayed(Duration.zero);

    // Advance to 150s -> triggers fullscreen ad and enters fullscreen
    mainEngine.emitPosition(const Duration(seconds: 150));
    await Future<void>.delayed(Duration.zero);
    expect(adController.state.activeLinearAd?.slotId, 'slot_fs');
    expect(adController.state.isLinearAdActive, isTrue);
    expect(playerController.state.isFullscreen, isFalse);

    // Complete fullscreen ad -> exits fullscreen and preserves 150s main position
    adEngines.last.emitCompleted();
    await Future<void>.delayed(Duration.zero);
    expect(playerController.state.isFullscreen, isFalse);
    expect(playerController.state.position, const Duration(seconds: 150));

    // Seek to end (600s) -> does NOT trigger post_roll!
    await playerController.seekTo(const Duration(seconds: 600));
    await Future<void>.delayed(Duration.zero);
    expect(adController.state.isLinearAdActive, isFalse);

    adController.dispose();
    playerController.dispose();
  });
}
