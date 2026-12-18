import 'dart:collection';

import '../models/ad_item.dart';
import '../models/ad_manifest.dart';
import '../timeline/ad_timeline.dart';

/// Deterministic server-driven ad scheduler handling timeline triggers,
/// min-gap, max-ads, forward/backward seeks, and overlay collision deferral.
class AdScheduler {
  AdScheduler({
    required this.manifest,
    this.suppressSkippedMidrolls = false,
    DateTime Function()? clock,
  })  : timeline = AdTimeline.fromManifest(manifest),
        _clock = clock ?? (() => DateTime.now().toUtc());

  final AdManifest manifest;
  final AdTimeline timeline;
  final bool suppressSkippedMidrolls;
  final DateTime Function() _clock;

  final Set<String> _consumedSlotIds = <String>{};
  final Queue<AdItem> _deferredBanners = Queue<AdItem>();

  Duration _lastPosition = Duration.zero;
  DateTime? _lastLinearAdEndedAt;
  DateTime? _lastOverlayEndedAt;
  int _linearAdsShown = 0;

  bool get hasPendingPreRoll =>
      manifest.policy.prerollEnabled &&
      timeline.preRoll != null &&
      !_consumedSlotIds.contains(timeline.preRoll!.slotId) &&
      _linearAdsShown < manifest.policy.maxAdsPerVideo;

  AdItem? takePreRoll() {
    if (!hasPendingPreRoll) return null;
    final ad = timeline.preRoll!;
    _consumedSlotIds.add(ad.slotId);
    _linearAdsShown++;
    return ad;
  }

  /// Called only when the main video completes naturally (not on seek-to-end).
  AdItem? takePostRoll() {
    if (!manifest.policy.postrollEnabled || timeline.postRoll == null) {
      return null;
    }
    final ad = timeline.postRoll!;
    if (_consumedSlotIds.contains(ad.slotId)) return null;
    if (_linearAdsShown >= manifest.policy.maxAdsPerVideo) return null;
    if (!_isLinearMinGapSatisfied()) return null;

    _consumedSlotIds.add(ad.slotId);
    _linearAdsShown++;
    return ad;
  }

  /// Evaluates linear mid-roll/fullscreen triggers for [position].
  AdItem? evaluateLinearAt(
    Duration position, {
    bool isSeeking = false,
  }) {
    final prevSeconds = _lastPosition.inSeconds;
    final currentSeconds = position.inSeconds;
    final isBackward = currentSeconds < prevSeconds;
    final isForwardJump = isSeeking || (currentSeconds - prevSeconds > 2);

    _lastPosition = position;

    if (isBackward) {
      // Never replay already-consumed ads on backward seek
      return null;
    }

    if (_linearAdsShown >= manifest.policy.maxAdsPerVideo) {
      return null;
    }

    final linearCandidates = <AdItem>[
      ...timeline.midRolls,
      ...timeline.fullscreens,
    ]..sort((a, b) => a.triggerAtSeconds.compareTo(b.triggerAtSeconds));

    if (isForwardJump) {
      final crossed = linearCandidates
          .where(
            (ad) =>
                !_consumedSlotIds.contains(ad.slotId) &&
                ad.triggerAtSeconds > prevSeconds &&
                ad.triggerAtSeconds <= currentSeconds,
          )
          .toList();

      if (crossed.isEmpty) return null;

      if (suppressSkippedMidrolls) {
        for (final ad in crossed) {
          _consumedSlotIds.add(ad.slotId);
        }
        return null;
      }

      // Play at most the single most recent crossed ad; suppress earlier ones
      for (var i = 0; i < crossed.length - 1; i++) {
        _consumedSlotIds.add(crossed[i].slotId);
      }

      final latest = crossed.last;
      if (!_isLinearMinGapSatisfied()) {
        return null;
      }
      _consumedSlotIds.add(latest.slotId);
      _linearAdsShown++;
      return latest;
    }

    // Normal playback tick
    for (final ad in linearCandidates) {
      if (_consumedSlotIds.contains(ad.slotId)) continue;
      if (currentSeconds >= ad.triggerAtSeconds) {
        if (!_isLinearMinGapSatisfied()) {
          continue;
        }
        _consumedSlotIds.add(ad.slotId);
        _linearAdsShown++;
        return ad;
      }
    }

    return null;
  }

  /// Evaluates non-linear overlay collision (`lShape` > `overlayBanner`).
  /// Deferred banners are preserved and emitted once the slot & minGap clear.
  AdItem? evaluateOverlayAt(
    Duration position, {
    required bool hasActiveOverlay,
  }) {
    if (hasActiveOverlay) {
      return null;
    }

    final currentSeconds = position.inSeconds;

    // 1. Check due L-shaped ads first (higher priority)
    for (final lShape in timeline.lShapes) {
      if (_consumedSlotIds.contains(lShape.slotId)) continue;
      if (currentSeconds >= lShape.triggerAtSeconds) {
        if (!_isOverlayMinGapSatisfied()) {
          return null;
        }
        // Defer any overlayBanner due at the same time so it is not lost
        for (final banner in timeline.overlayBanners) {
          if (!_consumedSlotIds.contains(banner.slotId) &&
              currentSeconds >= banner.triggerAtSeconds &&
              !_deferredBanners.any((b) => b.slotId == banner.slotId)) {
            _deferredBanners.addLast(banner);
          }
        }
        _consumedSlotIds.add(lShape.slotId);
        return lShape;
      }
    }

    // 2. Check deferred banners if minGap is satisfied
    if (_deferredBanners.isNotEmpty && _isOverlayMinGapSatisfied()) {
      final nextBanner = _deferredBanners.removeFirst();
      if (!_consumedSlotIds.contains(nextBanner.slotId)) {
        _consumedSlotIds.add(nextBanner.slotId);
        return nextBanner;
      }
    }

    // 3. Check newly due overlay banners
    for (final banner in timeline.overlayBanners) {
      if (_consumedSlotIds.contains(banner.slotId)) continue;
      if (currentSeconds >= banner.triggerAtSeconds) {
        if (!_isOverlayMinGapSatisfied()) {
          return null;
        }
        _consumedSlotIds.add(banner.slotId);
        return banner;
      }
    }

    return null;
  }

  void notifyLinearAdEnded() {
    _lastLinearAdEndedAt = _clock();
  }

  void notifyOverlayAdEnded() {
    _lastOverlayEndedAt = _clock();
  }

  bool isConsumed(String slotId) => _consumedSlotIds.contains(slotId);

  bool _isLinearMinGapSatisfied() {
    final last = _lastLinearAdEndedAt;
    if (last == null) return true;
    return _clock().difference(last).inSeconds >= manifest.policy.minGapSeconds;
  }

  bool _isOverlayMinGapSatisfied() {
    final last = _lastOverlayEndedAt;
    if (last == null) return true;
    return _clock().difference(last).inSeconds >= manifest.policy.minGapSeconds;
  }
}
