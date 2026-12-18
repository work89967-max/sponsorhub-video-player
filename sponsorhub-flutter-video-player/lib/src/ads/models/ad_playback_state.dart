import 'package:flutter/foundation.dart';

import 'ad_item.dart';
import 'ad_policy.dart';

/// Lifecycle status of the advertisement engine.
enum AdPlaybackStatus {
  idle,
  loadingManifest,
  adLoading,
  adPlaying,
  adPaused,
  adCompleted,
  adSkipped,
  adFailed,
}

/// Authoritative server-confirmed reward status.
enum RewardStatus {
  none,
  inProgress,
  verifying,
  granted,
  rejected,
}

/// Observable state of [SponsorHubAdController].
@immutable
class AdEngineState {
  const AdEngineState({
    this.status = AdPlaybackStatus.idle,
    this.policy = const AdPolicy(),
    this.activeLinearAd,
    this.activeOverlayAd,
    this.activeCornerLogo,
    this.activeTickerAd,
    this.activeCompanionAd,
    this.adPosition = Duration.zero,
    this.adDuration = Duration.zero,
    this.canSkip = false,
    this.secondsUntilSkip = 0,
    this.rewardStatus = RewardStatus.none,
    this.lastErrorMessage,
  });

  final AdPlaybackStatus status;
  final AdPolicy policy;
  final AdItem? activeLinearAd;
  final AdItem? activeOverlayAd;
  final AdItem? activeCornerLogo;
  final AdItem? activeTickerAd;
  final AdItem? activeCompanionAd;
  final Duration adPosition;
  final Duration adDuration;
  final bool canSkip;
  final int secondsUntilSkip;
  final RewardStatus rewardStatus;
  final String? lastErrorMessage;

  bool get isLinearAdActive => activeLinearAd != null;

  AdEngineState copyWith({
    AdPlaybackStatus? status,
    AdPolicy? policy,
    AdItem? activeLinearAd,
    bool clearLinearAd = false,
    AdItem? activeOverlayAd,
    bool clearOverlayAd = false,
    AdItem? activeCornerLogo,
    bool clearCornerLogo = false,
    AdItem? activeTickerAd,
    bool clearTickerAd = false,
    AdItem? activeCompanionAd,
    bool clearCompanionAd = false,
    Duration? adPosition,
    Duration? adDuration,
    bool? canSkip,
    int? secondsUntilSkip,
    RewardStatus? rewardStatus,
    String? lastErrorMessage,
    bool clearError = false,
  }) {
    return AdEngineState(
      status: status ?? this.status,
      policy: policy ?? this.policy,
      activeLinearAd:
          clearLinearAd ? null : (activeLinearAd ?? this.activeLinearAd),
      activeOverlayAd:
          clearOverlayAd ? null : (activeOverlayAd ?? this.activeOverlayAd),
      activeCornerLogo:
          clearCornerLogo ? null : (activeCornerLogo ?? this.activeCornerLogo),
      activeTickerAd:
          clearTickerAd ? null : (activeTickerAd ?? this.activeTickerAd),
      activeCompanionAd: clearCompanionAd
          ? null
          : (activeCompanionAd ?? this.activeCompanionAd),
      adPosition: adPosition ?? this.adPosition,
      adDuration: adDuration ?? this.adDuration,
      canSkip: canSkip ?? this.canSkip,
      secondsUntilSkip: secondsUntilSkip ?? this.secondsUntilSkip,
      rewardStatus: rewardStatus ?? this.rewardStatus,
      lastErrorMessage:
          clearError ? null : (lastErrorMessage ?? this.lastErrorMessage),
    );
  }
}

/// Public ad lifecycle events for host apps.
@immutable
sealed class AdLifecycleEvent {
  const AdLifecycleEvent({required this.timestamp});

  final DateTime timestamp;
}

final class AdStartedEvent extends AdLifecycleEvent {
  const AdStartedEvent({required super.timestamp, required this.ad});
  final AdItem ad;
}

final class AdCompletedEvent extends AdLifecycleEvent {
  const AdCompletedEvent({required super.timestamp, required this.ad});
  final AdItem ad;
}

final class AdSkippedEvent extends AdLifecycleEvent {
  const AdSkippedEvent({required super.timestamp, required this.ad});
  final AdItem ad;
}

final class AdFailedEvent extends AdLifecycleEvent {
  const AdFailedEvent({
    required super.timestamp,
    required this.ad,
    required this.reason,
  });
  final AdItem ad;
  final String reason;
}

final class AdClickedEvent extends AdLifecycleEvent {
  const AdClickedEvent({required super.timestamp, required this.ad});
  final AdItem ad;
}

final class RewardStatusUpdatedEvent extends AdLifecycleEvent {
  const RewardStatusUpdatedEvent({
    required super.timestamp,
    required this.ad,
    required this.status,
  });
  final AdItem ad;
  final RewardStatus status;
}

final class ContentResumedEvent extends AdLifecycleEvent {
  const ContentResumedEvent({required super.timestamp});
}
