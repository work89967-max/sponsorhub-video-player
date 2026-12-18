import 'package:flutter/foundation.dart';

import 'ad_item.dart';
import 'ad_policy.dart';

/// Server-generated advertisement manifest returned by `POST /api/v1/ads/manifest`.
@immutable
class AdManifest {
  const AdManifest({
    required this.manifestId,
    required this.manifestToken,
    required this.generatedAt,
    required this.policy,
    required this.ads,
  });

  factory AdManifest.fromJson(Map<String, dynamic> json) {
    final manifestId = json['manifest_id'];
    final manifestToken = json['manifest_token'];
    final generatedAtRaw = json['generated_at'];
    final policyRaw = json['policy'];
    final adsRaw = json['ads'];

    if (manifestId is! String || manifestId.isEmpty) {
      throw const FormatException('AdManifest missing manifest_id.');
    }
    if (manifestToken is! String || manifestToken.isEmpty) {
      throw const FormatException('AdManifest missing manifest_token.');
    }
    final generatedAt = generatedAtRaw is String
        ? DateTime.tryParse(generatedAtRaw)?.toUtc()
        : null;
    if (generatedAt == null) {
      throw const FormatException('AdManifest missing valid generated_at.');
    }
    if (policyRaw is! Map) {
      throw const FormatException('AdManifest missing policy object.');
    }
    if (adsRaw is! List) {
      throw const FormatException('AdManifest missing ads list.');
    }

    final parsedAds = <AdItem>[];
    for (final entry in adsRaw) {
      if (entry is! Map) {
        throw const FormatException('Invalid ad item in manifest.');
      }
      parsedAds.add(AdItem.fromJson(entry.cast<String, dynamic>()));
    }

    return AdManifest(
      manifestId: manifestId,
      manifestToken: manifestToken,
      generatedAt: generatedAt,
      policy: AdPolicy.fromJson(policyRaw.cast<String, dynamic>()),
      ads: List<AdItem>.unmodifiable(parsedAds),
    );
  }

  final String manifestId;
  final String manifestToken;
  final DateTime generatedAt;
  final AdPolicy policy;
  final List<AdItem> ads;
}
