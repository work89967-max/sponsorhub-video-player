import 'package:flutter/foundation.dart';

import 'ad_enums.dart';

/// Event payload matching Laravel `POST /api/v1/ads/events`.
@immutable
class AdTrackingEvent {
  const AdTrackingEvent({
    required this.eventUuid,
    required this.slotId,
    required this.placementId,
    required this.campaignUuid,
    required this.creativeUuid,
    required this.videoId,
    required this.eventType,
    this.playbackPositionSeconds = 0,
    this.rewardOpportunityId,
    required this.occurredAt,
    this.metadata = const <String, dynamic>{},
  });

  final String eventUuid;
  final String slotId;
  final int placementId;
  final String campaignUuid;
  final String creativeUuid;
  final String videoId;
  final AdEventType eventType;
  final int playbackPositionSeconds;
  final String? rewardOpportunityId;
  final DateTime occurredAt;
  final Map<String, dynamic> metadata;

  Map<String, dynamic> toJson() {
    return {
      'event_uuid': eventUuid,
      'slot_id': slotId,
      'placement_id': placementId,
      'campaign_uuid': campaignUuid,
      'creative_uuid': creativeUuid,
      'video_id': videoId,
      'event_type': eventType.wireValue,
      'playback_position_seconds': playbackPositionSeconds,
      if (rewardOpportunityId != null)
        'reward_opportunity_id': rewardOpportunityId,
      'occurred_at': occurredAt.toUtc().toIso8601String(),
      if (metadata.isNotEmpty) 'metadata': metadata,
    };
  }
}

/// Server acknowledgment counts for a tracking batch.
@immutable
class TrackingBatchResult {
  const TrackingBatchResult({
    required this.accepted,
    required this.duplicatesIgnored,
    required this.rejected,
  });

  factory TrackingBatchResult.fromJson(Map<String, dynamic> json) {
    return TrackingBatchResult(
      accepted: (json['accepted'] as num?)?.toInt() ?? 0,
      duplicatesIgnored: (json['duplicates_ignored'] as num?)?.toInt() ?? 0,
      rejected: (json['rejected'] as num?)?.toInt() ?? 0,
    );
  }

  final int accepted;
  final int duplicatesIgnored;
  final int rejected;
}
