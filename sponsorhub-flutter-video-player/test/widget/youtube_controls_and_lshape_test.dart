import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

import '../helpers/fake_video_engine.dart';

void main() {
  testWidgets(
      'YouTube-style controls support seek -10/+10, settings sheet, quality, CC, skip-intro, and PiP',
      (tester) async {
    final engine =
        FakeVideoEngine(initialDuration: const Duration(seconds: 120));
    final controller = SponsorHubPlayerController(
      configuration: SponsorHubPlayerConfiguration(autoplay: true),
      engine: engine,
    );

    var selectedQuality = 'Auto (1080p)';
    var ccEnabled = false;
    var pipTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SponsorHubPlayer(
              controller: controller,
              source: VideoSource.network('https://example.com/main.mp4'),
              availableQualities: const ['Auto (1080p)', '720p', '480p'],
              selectedQuality: selectedQuality,
              onQualitySelected: (q) => setState(() => selectedQuality = q),
              subtitlesAvailable: true,
              subtitlesEnabled: ccEnabled,
              activeSubtitleText: 'Welcome to SponsorHub',
              onToggleSubtitles: () => setState(() => ccEnabled = !ccEnabled),
              onTogglePictureInPicture: () => pipTapped = true,
              introSkipStart: const Duration(seconds: 5),
              introSkipEnd: const Duration(seconds: 25),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // Seek forward +10s -> enters intro skip range (5s..25s)
    await tester.tap(find.byKey(const Key('sponsorhub_seek_forward')));
    await tester.pump();
    expect(controller.state.position, const Duration(seconds: 10));
    expect(find.byKey(const Key('sponsorhub_skip_intro_button')), findsOneWidget);

    // Tap Skip Intro -> jumps to 25s
    await tester.tap(find.byKey(const Key('sponsorhub_skip_intro_button')));
    await tester.pump();
    expect(controller.state.position, const Duration(seconds: 25));

    // Seek backward -10s -> 15s
    await tester.tap(find.byKey(const Key('sponsorhub_seek_backward')));
    await tester.pump();
    expect(controller.state.position, const Duration(seconds: 15));

    // Toggle CC -> subtitle overlay renders
    await tester.tap(find.byKey(const Key('sponsorhub_cc_toggle')));
    await tester.pump();
    expect(ccEnabled, isTrue);
    expect(find.byKey(const Key('sponsorhub_subtitle_overlay')), findsOneWidget);

    // Tap PiP
    await tester.tap(find.byKey(const Key('sponsorhub_pip_toggle')));
    await tester.pump();
    expect(pipTapped, isTrue);

    // Open in-player frosted-glass Settings popover, drill into Quality, and select 720p
    await tester.tap(find.byKey(const Key('sponsorhub_settings_button')));
    await tester.pump();
    expect(find.byKey(const Key('sponsorhub_settings_popover')), findsOneWidget);
    expect(find.text('Playback Settings'), findsOneWidget);
    await tester.tap(find.text('Quality'));
    await tester.pump();
    await tester.tap(find.text('720p'));
    await tester.pump();
    expect(selectedQuality, '720p');

    controller.dispose();
  });

  testWidgets(
      'L-Shape renders connected vertical + bottom sections and respects allow_close policy',
      (tester) async {
    final mainEngine =
        FakeVideoEngine(initialDuration: const Duration(seconds: 120));
    final playerController = SponsorHubPlayerController(
      configuration: SponsorHubPlayerConfiguration(autoplay: true),
      engine: mainEngine,
    );

    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/v1/ads/session') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'session_token': 'sess_lshape',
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
              'manifest_id': 'man_lshape',
              'manifest_token': 'tok_lshape',
              'generated_at': '2026-12-19T06:00:00Z',
              'policy': {'preroll_enabled': false, 'postroll_enabled': false, 'min_gap_seconds': 0},
              'ads': [
                {
                  'slot_id': 'slot_l_dual',
                  'placement_id': 77,
                  'campaign_uuid': 'cmp_l',
                  'creative_uuid': 'crt_l',
                  'ad_format': 'l_shape',
                  'creative_type': 'html',
                  'html_content': '<div>Vertical L Ad</div>',
                  'duration_seconds': 15,
                  'trigger_at_seconds': 5,
                  'metadata': {
                    'side': 'left',
                    'side_bar_width_ratio': 0.22,
                    'bottom_bar_height_ratio': 0.18,
                    'allow_close': false,
                    'bottom_html_content': '<div>Bottom Horizontal Ad</div>',
                  },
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

    final adController = SponsorHubAdController(
      configuration: SponsorHubAdConfiguration(
        apiBaseUrl: 'https://ads.example.com',
        clientId: 'client_l',
        videoId: 'vid_l',
        viewerId: 'viewer_l',
      ),
      playerController: playerController,
      httpClient: mockHttp,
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    mainEngine.emitPosition(const Duration(seconds: 5));
    await tester.pump();
    await tester.pump();

    expect(adController.state.lastErrorMessage, isNull);
    expect(playerController.state.isPlaying, isTrue, reason: 'playing');
    expect(adController.manifest, isNotNull, reason: 'manifest');
    expect(adController.state.activeOverlayAd, isNotNull, reason: 'overlay');
    expect(find.byKey(const Key('sponsorhub_l_shape_container')), findsOneWidget);
    expect(find.byKey(const Key('sponsorhub_l_shape_vertical')), findsOneWidget);
    expect(find.byKey(const Key('sponsorhub_l_shape_bottom')), findsOneWidget);
    expect(find.byKey(const Key('sponsorhub_l_shape_close')), findsNothing);

    adController.dispose();
    playerController.dispose();
  });

  test('AdRendererRegistry and SponsorHubPlatformCapabilities work cleanly', () {
    final registry = AdRendererRegistry();
    expect(registry.has('pause_ad'), isFalse);
    registry.register('pause_ad', (ctx, ctrl, ad) => const SizedBox.shrink());
    expect(registry.has('pause_ad'), isTrue);
    expect(registry.registeredFormats, contains('pause_ad'));
    registry.unregister('pause_ad');
    expect(registry.has('pause_ad'), isFalse);

    final caps = SponsorHubPlatformCapabilities.current();
    expect(caps.platformName, isNotEmpty);
  });
}