import 'package:flutter/foundation.dart';

/// Server-resolved advertisement scheduling and display policy.
@immutable
class AdPolicy {
  const AdPolicy({
    this.prerollEnabled = true,
    this.postrollEnabled = true,
    this.midrollIntervalSeconds,
    this.midrollTimestamps = const [],
    this.maxAdsPerVideo = 5,
    this.skipAfterSeconds = 5,
    this.minGapSeconds = 120,
    this.bannerDurationSeconds = 15,
    this.fullscreenDurationSeconds = 10,
    this.logoVisible = true,
    this.bottomTextRepeatSeconds = 180,
  });

  factory AdPolicy.fromJson(Map<String, dynamic> json) {
    final rawTimestamps = json['midroll_timestamps'];
    final timestamps = rawTimestamps is List
        ? rawTimestamps.whereType<num>().map((e) => e.toInt()).toList()
        : const <int>[];

    return AdPolicy(
      prerollEnabled: json['preroll_enabled'] as bool? ?? true,
      postrollEnabled: json['postroll_enabled'] as bool? ?? true,
      midrollIntervalSeconds:
          (json['midroll_interval_seconds'] as num?)?.toInt(),
      midrollTimestamps: List<int>.unmodifiable(timestamps),
      maxAdsPerVideo: (json['max_ads_per_video'] as num?)?.toInt() ?? 5,
      skipAfterSeconds: (json['skip_after_seconds'] as num?)?.toInt() ?? 5,
      minGapSeconds: (json['min_gap_seconds'] as num?)?.toInt() ?? 120,
      bannerDurationSeconds:
          (json['banner_duration_seconds'] as num?)?.toInt() ?? 15,
      fullscreenDurationSeconds:
          (json['fullscreen_duration_seconds'] as num?)?.toInt() ?? 10,
      logoVisible: json['logo_visible'] as bool? ?? true,
      bottomTextRepeatSeconds:
          (json['bottom_text_repeat_seconds'] as num?)?.toInt() ?? 180,
    );
  }

  final bool prerollEnabled;
  final bool postrollEnabled;
  final int? midrollIntervalSeconds;
  final List<int> midrollTimestamps;
  final int maxAdsPerVideo;
  final int skipAfterSeconds;
  final int minGapSeconds;
  final int bannerDurationSeconds;
  final int fullscreenDurationSeconds;
  final bool logoVisible;
  final int bottomTextRepeatSeconds;
}
