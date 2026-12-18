import 'package:flutter_test/flutter_test.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

AdManifest _buildManifest({
  AdPolicy policy = const AdPolicy(),
  required List<AdItem> ads,
}) {
  return AdManifest(
    manifestId: 'man_sched',
    manifestToken: 'tok_sched',
    generatedAt: DateTime.utc(2026, 12, 18),
    policy: policy,
    ads: ads,
  );
}

void main() {
  group('AdScheduler', () {
    test(
        'schedules pre-roll, mid-roll with minGap & maxAds, and natural post-roll',
        () {
      var now = DateTime.utc(2026, 12, 18, 12, 0, 0);
      final manifest = _buildManifest(
        policy: const AdPolicy(
          prerollEnabled: true,
          postrollEnabled: true,
          minGapSeconds: 100,
          maxAdsPerVideo: 3,
        ),
        ads: const [
          AdItem(
            slotId: 's_pre',
            placementId: 1,
            campaignUuid: 'c1',
            creativeUuid: 'cr1',
            adFormat: AdFormat.preRoll,
            creativeType: CreativeType.video,
          ),
          AdItem(
            slotId: 's_mid1',
            placementId: 2,
            campaignUuid: 'c1',
            creativeUuid: 'cr2',
            adFormat: AdFormat.midRoll,
            creativeType: CreativeType.video,
            triggerAtSeconds: 120,
          ),
          AdItem(
            slotId: 's_post',
            placementId: 3,
            campaignUuid: 'c1',
            creativeUuid: 'cr3',
            adFormat: AdFormat.postRoll,
            creativeType: CreativeType.video,
            triggerAtSeconds: 600,
          ),
        ],
      );

      final scheduler = AdScheduler(manifest: manifest, clock: () => now);

      expect(scheduler.takePreRoll()?.slotId, 's_pre');
      expect(scheduler.takePreRoll(), isNull); // No duplicate pre-roll
      scheduler.notifyLinearAdEnded();

      // Within minGap (only 50s elapsed) -> mid-roll blocked
      now = now.add(const Duration(seconds: 50));
      expect(scheduler.evaluateLinearAt(const Duration(seconds: 120)), isNull);

      // Past minGap (110s elapsed) -> mid-roll fires
      now = now.add(const Duration(seconds: 60));
      expect(scheduler.evaluateLinearAt(const Duration(seconds: 121))?.slotId,
          's_mid1');
      scheduler.notifyLinearAdEnded();

      // Backward seek never replays s_mid1
      expect(scheduler.evaluateLinearAt(const Duration(seconds: 30)), isNull);

      // Post-roll fires on natural completion once minGap clears
      now = now.add(const Duration(seconds: 120));
      expect(scheduler.takePostRoll()?.slotId, 's_post');
    });

    test('handles forward seek with suppressSkippedMidrolls false vs true', () {
      const mid1 = AdItem(
        slotId: 's_m1',
        placementId: 2,
        campaignUuid: 'c1',
        creativeUuid: 'cr2',
        adFormat: AdFormat.midRoll,
        creativeType: CreativeType.video,
        triggerAtSeconds: 100,
      );
      const mid2 = AdItem(
        slotId: 's_m2',
        placementId: 2,
        campaignUuid: 'c1',
        creativeUuid: 'cr2',
        adFormat: AdFormat.midRoll,
        creativeType: CreativeType.video,
        triggerAtSeconds: 200,
      );

      final manifest = _buildManifest(ads: const [mid1, mid2]);

      // Default false: plays only the latest crossed mid-roll (s_m2), suppresses s_m1
      final defaultSched = AdScheduler(manifest: manifest);
      expect(
        defaultSched
            .evaluateLinearAt(const Duration(seconds: 250), isSeeking: true)
            ?.slotId,
        's_m2',
      );
      expect(defaultSched.isConsumed('s_m1'), isTrue);

      // suppressSkippedMidrolls: true -> suppresses both
      final suppressSched = AdScheduler(
        manifest: manifest,
        suppressSkippedMidrolls: true,
      );
      expect(
        suppressSched.evaluateLinearAt(const Duration(seconds: 250),
            isSeeking: true),
        isNull,
      );
      expect(suppressSched.isConsumed('s_m1'), isTrue);
      expect(suppressSched.isConsumed('s_m2'), isTrue);
    });

    test(
        'resolves overlay collision with L-shape priority and preserves deferred banner',
        () {
      var now = DateTime.utc(2026, 12, 18, 12, 0, 0);
      final manifest = _buildManifest(
        policy: const AdPolicy(minGapSeconds: 60),
        ads: const [
          AdItem(
            slotId: 's_lshape',
            placementId: 10,
            campaignUuid: 'c1',
            creativeUuid: 'cr_l',
            adFormat: AdFormat.lShape,
            creativeType: CreativeType.image,
            triggerAtSeconds: 30,
          ),
          AdItem(
            slotId: 's_banner',
            placementId: 11,
            campaignUuid: 'c1',
            creativeUuid: 'cr_b',
            adFormat: AdFormat.overlayBanner,
            creativeType: CreativeType.image,
            triggerAtSeconds: 30,
          ),
        ],
      );

      final scheduler = AdScheduler(manifest: manifest, clock: () => now);

      // Both due at 30s -> L-shape wins, banner deferred
      final first = scheduler.evaluateOverlayAt(
        const Duration(seconds: 30),
        hasActiveOverlay: false,
      );
      expect(first?.slotId, 's_lshape');

      scheduler.notifyOverlayAdEnded();
      // Within minGap -> deferred banner waits
      expect(
        scheduler.evaluateOverlayAt(const Duration(seconds: 40),
            hasActiveOverlay: false),
        isNull,
      );

      // Past minGap -> deferred banner is emitted (not lost!)
      now = now.add(const Duration(seconds: 65));
      final second = scheduler.evaluateOverlayAt(
        const Duration(seconds: 95),
        hasActiveOverlay: false,
      );
      expect(second?.slotId, 's_banner');
    });
  });

  group('ActiveTimeTicker', () {
    test('counts only active playback seconds and pauses when inactive',
        () async {
      var elapsedCount = 0;
      final ticker = ActiveTimeTicker(
        targetSeconds: 2,
        onElapsed: () => elapsedCount++,
      );

      ticker.setActivePlayback(true);
      await Future<void>.delayed(const Duration(milliseconds: 1150));
      ticker.setActivePlayback(false); // Paused!
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(elapsedCount, 0); // Still 0 because paused

      ticker.setActivePlayback(true);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(elapsedCount, 1);

      ticker.dispose();
    });
  });
}
