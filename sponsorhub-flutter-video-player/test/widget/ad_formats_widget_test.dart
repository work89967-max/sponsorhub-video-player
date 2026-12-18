import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

import '../helpers/fake_video_engine.dart';

SponsorHubAdConfiguration _adConfig() => SponsorHubAdConfiguration(
      apiBaseUrl: 'https://api.example.com',
      clientId: 'sh_widget_test',
      videoId: 'vid_w1',
      viewerId: 'usr_w1',
    );

http.Client _mockManifestClient(List<Map<String, dynamic>> ads) {
  return MockClient((request) async {
    if (request.url.path == '/api/v1/ads/session') {
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'session_token': 'tok_w',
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
            'manifest_id': 'man_w',
            'manifest_token': 'tok_man_w',
            'generated_at': '2026-12-18T06:00:00Z',
            'policy': {
              'preroll_enabled': true,
              'postroll_enabled': true,
              'min_gap_seconds': 0,
              'max_ads_per_video': 5,
              'skip_after_seconds': 1,
              'logo_visible': true,
              'banner_duration_seconds': 10,
              'fullscreen_duration_seconds': 10,
              'bottom_text_repeat_seconds': 60,
            },
            'ads': ads,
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
}

void main() {
  group('Ad Format Widgets', () {
    testWidgets(
        'renders pre-roll, skips after countdown, and resumes main content',
        (tester) async {
      final mainEngine = FakeVideoEngine();
      final adEngine =
          FakeVideoEngine(initialDuration: const Duration(seconds: 15));

      final factory = VideoEngineFactory(
        mediaKitBuilder: () => adEngine,
        videoPlayerBuilder: () => adEngine,
      );

      final playerController = SponsorHubPlayerController(
        configuration: SponsorHubPlayerConfiguration(autoplay: true),
        engine: mainEngine,
      );

      final adController = SponsorHubAdController(
        configuration: _adConfig(),
        playerController: playerController,
        engineFactory: factory,
        httpClient: _mockManifestClient([
          {
            'slot_id': 's_pre',
            'placement_id': 1,
            'campaign_uuid': 'cmp_1',
            'creative_uuid': 'crt_1',
            'ad_format': 'pre_roll',
            'creative_type': 'video',
            'media_url': 'https://api.example.com/ad.mp4',
            'duration_seconds': 15,
            'skip_after_seconds': 1,
            'click_url': 'https://sponsor.example.com',
            'trigger_at_seconds': 0,
          },
        ]),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SponsorHubPlayer(
              controller: playerController,
              adController: adController,
              source: VideoSource.network('https://example.com/main.mp4'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));
      await tester.pump();

      expect(find.byKey(const Key('sponsorhub_ad_skip_countdown')),
          findsOneWidget);
      expect(find.byKey(const Key('sponsorhub_ad_cta')), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(
          find.byKey(const Key('sponsorhub_ad_skip_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('sponsorhub_ad_skip_button')));
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();

      expect(adController.state.isLinearAdActive, isFalse);
      expect(playerController.state.isPlaying, isTrue);

      adController.dispose();
      playerController.dispose();
    });

    testWidgets(
        'renders corner logo, bottom ticker, L-shape, overlay banner, and companion slot',
        (tester) async {
      final mainEngine = FakeVideoEngine();
      final playerController = SponsorHubPlayerController(
        configuration: SponsorHubPlayerConfiguration(autoplay: true),
        engine: mainEngine,
      );

      final adController = SponsorHubAdController(
        configuration: _adConfig(),
        playerController: playerController,
        httpClient: _mockManifestClient([
          {
            'slot_id': 's_logo',
            'placement_id': 2,
            'campaign_uuid': 'cmp_1',
            'creative_uuid': 'crt_logo',
            'ad_format': 'corner_logo',
            'creative_type': 'html',
            'html_content': '<div>Logo</div>',
            'trigger_at_seconds': 0,
          },
          {
            'slot_id': 's_ticker',
            'placement_id': 3,
            'campaign_uuid': 'cmp_1',
            'creative_uuid': 'crt_tick',
            'ad_format': 'bottom_ticker',
            'creative_type': 'text',
            'ticker_text': '50% OFF SponsorHub Pro!',
            'duration_seconds': 20,
            'trigger_at_seconds': 0,
          },
          {
            'slot_id': 's_lshape',
            'placement_id': 4,
            'campaign_uuid': 'cmp_1',
            'creative_uuid': 'crt_ls',
            'ad_format': 'l_shape',
            'creative_type': 'html',
            'html_content': '<div>LShape</div>',
            'duration_seconds': 10,
            'trigger_at_seconds': 5,
          },
          {
            'slot_id': 's_banner',
            'placement_id': 5,
            'campaign_uuid': 'cmp_1',
            'creative_uuid': 'crt_bn',
            'ad_format': 'overlay_banner',
            'creative_type': 'html',
            'html_content': '<div>Banner</div>',
            'duration_seconds': 10,
            'trigger_at_seconds': 10,
          },
          {
            'slot_id': 's_comp',
            'placement_id': 6,
            'campaign_uuid': 'cmp_1',
            'creative_uuid': 'crt_cmp',
            'ad_format': 'companion',
            'creative_type': 'html',
            'html_content': '<div>Companion</div>',
            'trigger_at_seconds': 0,
          },
        ]),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SponsorHubPlayer(
                  controller: playerController,
                  adController: adController,
                  source: VideoSource.network('https://example.com/main.mp4'),
                ),
                SponsorHubCompanionAdView(adController: adController),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('sponsorhub_corner_logo')), findsOneWidget);
      expect(find.byKey(const Key('sponsorhub_bottom_ticker')), findsOneWidget);
      expect(find.byKey(const Key('sponsorhub_companion_ad')), findsOneWidget);

      // Advance to 5s -> L-shape triggers
      mainEngine.emitPosition(const Duration(seconds: 5));
      await tester.pump();
      expect(find.byKey(const Key('sponsorhub_l_shape_container')),
          findsOneWidget);

      // Dismiss L-shape -> advance to 10s -> OverlayBanner triggers
      await tester.tap(find.byKey(const Key('sponsorhub_l_shape_close')));
      await tester.pump();
      expect(
          find.byKey(const Key('sponsorhub_l_shape_container')), findsNothing);

      mainEngine.emitPosition(const Duration(seconds: 10));
      await tester.pump();
      expect(
          find.byKey(const Key('sponsorhub_overlay_banner')), findsOneWidget);

      adController.dispose();
      playerController.dispose();
    });

    testWidgets(
        'resumes main video when primary and fallback ad media both fail',
        (tester) async {
      final mainEngine = FakeVideoEngine();
      var totalAdInitCalls = 0;

      final playerController = SponsorHubPlayerController(
        configuration: SponsorHubPlayerConfiguration(autoplay: true),
        engine: mainEngine,
      );

      final adController = SponsorHubAdController(
        configuration: _adConfig(),
        playerController: playerController,
        engineFactory: VideoEngineFactory(
          mediaKitBuilder: () {
            totalAdInitCalls++;
            return FakeVideoEngine(failOnInit: true);
          },
          videoPlayerBuilder: () {
            totalAdInitCalls++;
            return FakeVideoEngine(failOnInit: true);
          },
        ),
        httpClient: _mockManifestClient([
          {
            'slot_id': 's_fail',
            'placement_id': 7,
            'campaign_uuid': 'cmp_1',
            'creative_uuid': 'crt_fail',
            'ad_format': 'pre_roll',
            'creative_type': 'video',
            'media_url': 'https://api.example.com/broken.webm',
            'fallback_media_url': 'https://api.example.com/broken.mp4',
            'duration_seconds': 15,
            'trigger_at_seconds': 0,
          },
        ]),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SponsorHubPlayer(
              controller: playerController,
              adController: adController,
              source: VideoSource.network('https://example.com/main.mp4'),
            ),
          ),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }

      // Primary + fallback both attempted (2 engine creations/inits), then main video resumed
      expect(totalAdInitCalls, 2);
      expect(adController.state.isLinearAdActive, isFalse);
      expect(playerController.state.isPlaying, isTrue);

      adController.dispose();
      playerController.dispose();
    });
  });
}
