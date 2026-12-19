import 'package:flutter/foundation.dart';

import 'ad_enums.dart';

/// A single server-scheduled advertisement slot from `AdManifest.ads`.
@immutable
class AdItem {
  const AdItem({
    required this.slotId,
    required this.placementId,
    required this.campaignUuid,
    required this.creativeUuid,
    required this.adFormat,
    required this.creativeType,
    this.mediaUrl,
    this.mimeType,
    this.fallbackMediaUrl,
    this.fallbackMimeType,
    this.bottomMediaUrl,
    this.htmlContent,
    this.tickerText,
    this.durationSeconds,
    this.skipAfterSeconds = 0,
    this.clickUrl,
    this.triggerAtSeconds = 0,
    this.rewardOpportunityId,
    this.metadata = const <String, dynamic>{},
  });

  factory AdItem.fromJson(Map<String, dynamic> json) {
    final slotId = json['slot_id'];
    final placementId = json['placement_id'];
    final campaignUuid = json['campaign_uuid'];
    final creativeUuid = json['creative_uuid'];
    final adFormatRaw = json['ad_format'];
    final creativeTypeRaw = json['creative_type'];

    if (slotId is! String || slotId.isEmpty) {
      throw const FormatException('AdItem missing required slot_id.');
    }
    if (placementId is! num || placementId.toInt() <= 0) {
      throw const FormatException('AdItem missing valid placement_id.');
    }
    if (campaignUuid is! String || campaignUuid.isEmpty) {
      throw const FormatException('AdItem missing campaign_uuid.');
    }
    if (creativeUuid is! String || creativeUuid.isEmpty) {
      throw const FormatException('AdItem missing creative_uuid.');
    }
    if (adFormatRaw is! String || creativeTypeRaw is! String) {
      throw const FormatException('AdItem missing ad_format or creative_type.');
    }

    final rawMeta = json['metadata'];
    final metadata = rawMeta is Map
        ? Map<String, dynamic>.unmodifiable(rawMeta.cast<String, dynamic>())
        : const <String, dynamic>{};

    return AdItem(
      slotId: slotId,
      placementId: placementId.toInt(),
      campaignUuid: campaignUuid,
      creativeUuid: creativeUuid,
      adFormat: AdFormat.fromWire(adFormatRaw),
      creativeType: CreativeType.fromWire(creativeTypeRaw),
      mediaUrl: json['media_url'] as String?,
      mimeType: json['mime_type'] as String?,
      fallbackMediaUrl: json['fallback_media_url'] as String?,
      fallbackMimeType: json['fallback_mime_type'] as String?,
      bottomMediaUrl: (json['bottom_media_url'] as String?) ??
          (metadata['bottom_media_url'] as String?),
      htmlContent: json['html_content'] as String?,
      tickerText: json['ticker_text'] as String?,
      durationSeconds: (json['duration_seconds'] as num?)?.toInt(),
      skipAfterSeconds: (json['skip_after_seconds'] as num?)?.toInt() ?? 0,
      clickUrl: json['click_url'] as String?,
      triggerAtSeconds: (json['trigger_at_seconds'] as num?)?.toInt() ?? 0,
      rewardOpportunityId: json['reward_opportunity_id'] as String?,
      metadata: metadata,
    );
  }

  final String slotId;
  final int placementId;
  final String campaignUuid;
  final String creativeUuid;
  final AdFormat adFormat;
  final CreativeType creativeType;
  final String? mediaUrl;
  final String? mimeType;
  final String? fallbackMediaUrl;
  final String? fallbackMimeType;
  final String? bottomMediaUrl;

  /// Optional HTML creative specifically for the horizontal bottom strip of an L-shape ad.
  String? get bottomHtmlContent => metadata['bottom_html_content'] as String?;

  /// Optional ticker/banner text for the horizontal bottom strip of an L-shape ad.
  String? get bottomTickerText => metadata['bottom_ticker_text'] as String?;

  /// Whether server policy permits the user to close this non-linear ad.
  bool get allowClose => metadata['allow_close'] as bool? ?? true;
  final String? htmlContent;
  final String? tickerText;
  final int? durationSeconds;
  final int skipAfterSeconds;
  final String? clickUrl;
  final int triggerAtSeconds;
  final String? rewardOpportunityId;
  final Map<String, dynamic> metadata;
}
