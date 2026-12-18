import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sponsorhub_flutter_demo/main.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

import '../../sponsorhub-flutter-video-player/test/helpers/fake_video_engine.dart';

void main() {
  testWidgets('Demo app mounts SponsorHubPlayer and CompanionAdView using local package', (tester) async {
    final engine = FakeVideoEngine();
    final playerController = SponsorHubPlayerController(engine: engine);

    final mockHttp = MockClient((request) async {
      if (request.url.path == '/api/v1/ads/session') {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'session_token': 'demo_tok',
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
              'manifest_id': 'man_demo',
              'manifest_token': 'tok_demo',
              'generated_at': '2026-12-18T06:00:00Z',
              'policy': {'preroll_enabled': false, 'postroll_enabled': false},
              'ads': [
                {
                  'slot_id': 's_comp',
                  'placement_id': 1,
                  'campaign_uuid': 'cmp_1',
                  'creative_uuid': 'crt_1',
                  'ad_format': 'companion',
                  'creative_type': 'html',
                  'html_content': '<div>Demo Companion</div>',
                  'trigger_at_seconds': 0,
                },
              ],
            },
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({'success': true, 'data': {'accepted': 1, 'duplicates_ignored': 0, 'rejected': 0}}),
        200,
      );
    });

    final adController = SponsorHubAdController(
      configuration: SponsorHubAdConfiguration(
        apiBaseUrl: 'http://127.0.0.1:8000',
        clientId: 'sh_demo_app',
        videoId: 'demo_vid_1',
        viewerId: 'demo_viewer_1',
      ),
      playerController: playerController,
      httpClient: mockHttp,
    );

    await tester.pumpWidget(
      SponsorHubDemoApp(
        playerController: playerController,
        adController: adController,
        videoSource: VideoSource.network('http://127.0.0.1:8000/demo.mp4'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    await tester.pump();

    expect(find.text('SponsorHub Player Demo'), findsOneWidget);
    expect(find.byType(SponsorHubPlayer), findsOneWidget);
    expect(find.byType(SponsorHubCompanionAdView), findsOneWidget);
    expect(find.text('Watch Rewarded Ad'), findsOneWidget);

    adController.dispose();
    playerController.dispose();
  });
}