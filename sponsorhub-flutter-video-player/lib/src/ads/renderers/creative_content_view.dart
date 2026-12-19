import 'package:flutter/material.dart';

import '../models/ad_enums.dart';
import '../models/ad_item.dart';
import 'sandboxed_html_ad_view.dart';

/// Shared creative renderer for image, sandboxed HTML, and text creatives.
class CreativeContentView extends StatelessWidget {
  const CreativeContentView({
    super.key,
    required this.ad,
    required this.allowHtmlJavaScript,
    this.onTap,
    this.fit = BoxFit.cover,
  });

  final AdItem ad;
  final bool allowHtmlJavaScript;
  final VoidCallback? onTap;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final advertiser = ad.metadata['advertiser_name'] as String?;
    final title = ad.metadata['campaign_title'] as String?;
    final description = ad.metadata['description'] as String?;
    final ctaText = ad.metadata['cta_text'] as String?;

    if (ad.creativeType == CreativeType.html) {
      return SandboxedHtmlAdView(
        htmlContent: ad.htmlContent,
        mediaUrl: ad.mediaUrl,
        allowJavaScript: allowHtmlJavaScript,
        onTapFallback: onTap,
        advertiserName: advertiser,
        title: title,
        description: description,
        ctaText: ctaText,
      );
    }

    if (ad.creativeType == CreativeType.image && ad.mediaUrl != null) {
      return GestureDetector(
        onTap: onTap,
        child: Image.network(
          ad.mediaUrl!,
          fit: fit,
          errorBuilder: (_, __, ___) => Container(
            color: const Color(0xFF161D2F),
            padding: const EdgeInsets.all(12),
            child: Center(
              child: Text(
                title ?? advertiser ?? 'Sponsored Creative',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFFE2E8F0),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF171E31), Color(0xFF232B4A)],
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Center(
          child: Text(
            ad.tickerText ?? title ?? advertiser ?? 'Sponsored',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}