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
    if (ad.creativeType == CreativeType.html) {
      return SandboxedHtmlAdView(
        htmlContent: ad.htmlContent,
        mediaUrl: ad.mediaUrl,
        allowJavaScript: allowHtmlJavaScript,
        onTapFallback: onTap,
      );
    }

    if (ad.creativeType == CreativeType.image && ad.mediaUrl != null) {
      return GestureDetector(
        onTap: onTap,
        child: Image.network(
          ad.mediaUrl!,
          fit: fit,
          errorBuilder: (_, __, ___) => const ColoredBox(
            color: Color(0xFF222222),
            child: Center(
              child: Icon(Icons.broken_image_outlined, color: Colors.white54),
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: ColoredBox(
        color: const Color(0xFF1F1F1F),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              ad.tickerText ?? 'Sponsored',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        ),
      ),
    );
  }
}
