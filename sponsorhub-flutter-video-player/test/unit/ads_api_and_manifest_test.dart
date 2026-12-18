import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

SponsorHubAdConfiguration _testConfig() => SponsorHubAdConfiguration(
      apiBaseUrl: 'https://api.example.com',
      clientId: 'sh_mobile_v1',
      videoId: 'vid_100',
      viewerId: 'usr_100',
      maxTrackingRetries: 2,
    );

Map<String, dynamic> _sampleManifestData() => {
      'manifest_id': 'man_01',
      'manifest_token': 'jwt_manifest_token',
      'generated_at': '2026-12-18T06:00:00Z',
      'policy': {
        'preroll_enabled': true,
        'postroll_enabled': true,
        'midroll_interval_seconds': 300,
        'midroll_timestamps': [180],
        'max_ads_per_video': 5,
        'skip_after_seconds': 5,
        'min_gap_seconds': 120,
        'banner_duration_seconds': 15,
        'fullscreen_duration_seconds': 10,
        'logo_visible': true,
        'bottom_text_repeat_seconds': 180,
      },
      'ads': [
        {
          'slot_id': 'slot_pre_1',
          'placement_id': 10,
          'campaign_uuid': 'cmp_1',
          'creative_uuid': 'crt_1',
          'ad_format': 'pre_roll',
          'creative_type': 'video',
          'media_url': 'https://api.example.com/api/v1/ads/media/crt_1?sig=a',
          'mime_type': 'video/webm',
          'fallback_media_url':
              'https://api.example.com/api/v1/ads/media/crt_1?variant=fallback&sig=b',
          'fallback_mime_type': 'video/mp4',
          'duration_seconds': 15,
          'skip_after_seconds': 5,
          'trigger_at_seconds': 0,
        },
      ],
    };

void main() {
  group('AdApiClient, AdSessionManager, and AdManifestRepository', () {
    test('creates session, refreshes expired token, and parses manifest',
        () async {
      var sessionCalls = 0;
      var manifestCalls = 0;
      final now = DateTime.utc(2026, 12, 18, 6, 0, 0);

      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/v1/ads/session') {
          sessionCalls++;
          expect(request.headers['X-SH-Client-Id'], 'sh_mobile_v1');
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'session_token': 'tok_$sessionCalls',
                'token_type': 'Bearer',
                'expires_in': 1800,
                'expires_at':
                    now.add(const Duration(minutes: 30)).toIso8601String(),
              },
            }),
            200,
          );
        }

        if (request.url.path == '/api/v1/ads/manifest') {
          manifestCalls++;
          if (manifestCalls == 1) {
            return http.Response(
              jsonEncode({
                'success': false,
                'error': {
                  'code': 'SESSION_TOKEN_INVALID',
                  'message': 'Expired'
                },
              }),
              401,
            );
          }
          expect(request.headers['Authorization'], 'Bearer tok_2');
          return http.Response(
            jsonEncode({'success': true, 'data': _sampleManifestData()}),
            200,
          );
        }

        return http.Response('{}', 404);
      });

      final client =
          AdApiClient(configuration: _testConfig(), httpClient: mockHttp);
      final sessionMgr = AdSessionManager(
        apiClient: client,
        platform: 'ios',
        clock: () => now,
      );
      final repo = AdManifestRepository(
        apiClient: client,
        sessionManager: sessionMgr,
      );

      final manifest = await repo.fetchManifest(
        videoDurationSeconds: 600,
        platform: 'ios',
        engine: 'media_kit',
        supportedCodecs: const ['vp9', 'h264'],
      );

      expect(sessionCalls, 2);
      expect(manifestCalls, 2);
      expect(manifest.manifestId, 'man_01');
      expect(manifest.ads.single.slotId, 'slot_pre_1');
      expect(manifest.ads.single.fallbackMediaUrl, isNotNull);

      client.dispose();
    });

    test('rejects malformed manifest JSON missing slot_id or manifest_token',
        () {
      final missingToken = _sampleManifestData()..remove('manifest_token');
      expect(() => AdManifest.fromJson(missingToken), throwsFormatException);

      final badSlot = _sampleManifestData();
      (badSlot['ads'] as List).first['slot_id'] = '';
      expect(() => AdManifest.fromJson(badSlot), throwsFormatException);
    });
  });

  group('AdTrackingQueue and RewardCoordinator', () {
    test(
        'retries transient 503 failure, preserves event_uuid, and handles duplicates',
        () async {
      var eventCalls = 0;
      String? firstUuid;
      String? secondUuid;

      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/v1/ads/session') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'session_token': 'tok_1',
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

        eventCalls++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final ev = (body['events'] as List).first as Map<String, dynamic>;
        if (eventCalls == 1) {
          firstUuid = ev['event_uuid'] as String;
          return http.Response(
            jsonEncode({
              'success': false,
              'error': {'code': 'TEMP_UNAVAILABLE', 'message': 'Retry'},
            }),
            503,
          );
        }
        secondUuid = ev['event_uuid'] as String;
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {'accepted': 0, 'duplicates_ignored': 1, 'rejected': 0},
          }),
          200,
        );
      });

      final client =
          AdApiClient(configuration: _testConfig(), httpClient: mockHttp);
      final sessionMgr =
          AdSessionManager(apiClient: client, platform: 'android');
      final queue = AdTrackingQueue(
        apiClient: client,
        sessionManager: sessionMgr,
        videoId: 'vid_100',
        retryBaseDelay: const Duration(milliseconds: 5),
      )..setManifestToken('man_tok');

      final ad = AdItem.fromJson(
          (_sampleManifestData()['ads'] as List).first as Map<String, dynamic>);
      queue.enqueue(ad: ad, eventType: AdEventType.impression);

      final result = await queue.flush();
      expect(eventCalls, 2);
      expect(firstUuid, isNotNull);
      expect(firstUuid, equals(secondUuid));
      expect(result.duplicatesIgnored, 1);

      queue.dispose();
      client.dispose();
    });

    test(
        'RewardCoordinator only grants reward when server accepts reward_granted',
        () async {
      var shouldReject = true;
      final mockHttp = MockClient((request) async {
        if (request.url.path == '/api/v1/ads/session') {
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'session_token': 'tok_1',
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
        return http.Response(
          jsonEncode({
            'success': true,
            'data': shouldReject
                ? {'accepted': 0, 'duplicates_ignored': 0, 'rejected': 1}
                : {'accepted': 1, 'duplicates_ignored': 0, 'rejected': 0},
          }),
          200,
        );
      });

      final client =
          AdApiClient(configuration: _testConfig(), httpClient: mockHttp);
      final sessionMgr =
          AdSessionManager(apiClient: client, platform: 'android');
      final queue = AdTrackingQueue(
        apiClient: client,
        sessionManager: sessionMgr,
        videoId: 'vid_100',
      )..setManifestToken('man_tok');

      const rewardAd = AdItem(
        slotId: 'slot_rew_1',
        placementId: 99,
        campaignUuid: 'cmp_1',
        creativeUuid: 'crt_rew',
        adFormat: AdFormat.rewarded,
        creativeType: CreativeType.video,
        durationSeconds: 15,
        rewardOpportunityId: 'rew_opp_1',
      );

      final coordinator = RewardCoordinator(trackingQueue: queue);
      coordinator.startOpportunity(rewardAd);
      coordinator.onProgress(rewardAd, const Duration(seconds: 5));
      expect(
        await coordinator.completeAndVerify(
            rewardAd, const Duration(seconds: 15)),
        RewardStatus.rejected,
      );

      shouldReject = false;
      coordinator.startOpportunity(rewardAd);
      coordinator.onProgress(rewardAd, const Duration(seconds: 5));
      expect(
        await coordinator.completeAndVerify(
            rewardAd, const Duration(seconds: 15)),
        RewardStatus.granted,
      );

      queue.dispose();
      client.dispose();
    });
  });
}
