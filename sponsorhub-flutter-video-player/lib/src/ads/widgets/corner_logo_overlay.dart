import 'dart:async';

import 'package:flutter/material.dart';

import '../lifecycle/ad_controller.dart';
import '../models/ad_item.dart';
import '../renderers/creative_content_view.dart';

/// Persistent top-corner sponsor logo respecting player safe area and controls.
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
      top: 10,
      left: isLeft ? 12 : null,
      right: isLeft ? null : 12,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          key: const Key('sponsorhub_corner_logo'),
          width: 48,
          height: 48,
          child: Opacity(
            opacity: 0.88,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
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
      ),
    );
  }
}
