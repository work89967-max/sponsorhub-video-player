import '../models/ad_enums.dart';
import '../models/ad_item.dart';
import '../models/ad_playback_state.dart';
import '../tracking/ad_tracking_queue.dart';

/// Coordinates server-tracked rewarded ad progress and awaits authoritative
/// server confirmation before reporting [RewardStatus.granted].
class RewardCoordinator {
  RewardCoordinator({
    required this.trackingQueue,
    this.progressIntervalSeconds = 5,
  });

  final AdTrackingQueue trackingQueue;
  final int progressIntervalSeconds;

  String? _activeSlotId;
  int _lastReportedPosition = 0;
  bool _impressionSent = false;

  void startOpportunity(AdItem ad) {
    _activeSlotId = ad.slotId;
    _lastReportedPosition = 0;
    _impressionSent = true;
    trackingQueue.enqueue(
      ad: ad,
      eventType: AdEventType.impression,
      playbackPositionSeconds: 0,
    );
  }

  void onProgress(AdItem ad, Duration position) {
    if (_activeSlotId != ad.slotId || !_impressionSent) return;
    final posSec = position.inSeconds;
    if (posSec <= _lastReportedPosition) return;

    if (posSec - _lastReportedPosition >= progressIntervalSeconds) {
      _lastReportedPosition = posSec;
      trackingQueue.enqueue(
        ad: ad,
        eventType: AdEventType.progress,
        playbackPositionSeconds: posSec,
      );
    }
  }

  /// Flushes prior progress events, then submits `reward_granted` in its own
  /// dedicated batch and awaits Laravel's authoritative confirmation.
  Future<RewardStatus> completeAndVerify(
      AdItem ad, Duration finalPosition) async {
    if (_activeSlotId != ad.slotId || !_impressionSent) {
      return RewardStatus.rejected;
    }

    final finalSec = finalPosition.inSeconds;
    if (finalSec > _lastReportedPosition) {
      _lastReportedPosition = finalSec;
      trackingQueue.enqueue(
        ad: ad,
        eventType: AdEventType.progress,
        playbackPositionSeconds: finalSec,
      );
    }

    final result = await trackingQueue.submitSingleDirect(
      ad: ad,
      eventType: AdEventType.rewardGranted,
      playbackPositionSeconds: finalSec,
    );
    reset();

    if (result.accepted == 1 && result.rejected == 0) {
      return RewardStatus.granted;
    }
    return RewardStatus.rejected;
  }

  void reset() {
    _activeSlotId = null;
    _lastReportedPosition = 0;
    _impressionSent = false;
  }
}
