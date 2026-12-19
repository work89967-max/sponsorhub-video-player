import 'dart:async';

import 'package:flutter/material.dart';

import '../lifecycle/ad_controller.dart';
import '../models/ad_item.dart';
import '../renderers/creative_content_view.dart';

/// Persistent top-corner transparent watermark logo respecting player safe area.
class CornerLogoOverlay extends StatelessWidget {
  const CornerLogoOverlay({
    super.key,
    required this.adController,
    required this.ad,
  });

  final SponsorHubAdController adController;
  final AdItem ad;

  @override
  Widget build(BuildContext context) {
    final position = ad.metadata['position'] as String? ?? 'top_right';
    final isLeft = position == 'top_left';

    return Positioned(
      top: 12,
      left: isLeft ? 14 : null,
      right: isLeft ? null : 14,
      child: SafeArea(
        bottom: false,
        child: Opacity(
          opacity: 0.92,
          child: SizedBox(
            key: const Key('sponsorhub_corner_logo'),
            width: 112,
            height: 36,
            child: CreativeContentView(
              ad: ad,
              allowHtmlJavaScript:
                  adController.configuration.allowHtmlJavaScript,
              onTap: () => unawaited(adController.handleAdClick(ad)),
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    );
  }
}