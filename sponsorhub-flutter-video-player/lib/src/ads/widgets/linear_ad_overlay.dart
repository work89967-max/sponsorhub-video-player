import 'dart:async';

import 'package:flutter/material.dart';

import '../../utils/duration_formatter.dart';
import '../lifecycle/ad_controller.dart';
import '../models/ad_enums.dart';
import '../models/ad_item.dart';
import '../models/ad_playback_state.dart';
import '../renderers/creative_content_view.dart';

/// Renders linear ads (`pre_roll`, `mid_roll`, `post_roll`, `fullscreen`, `rewarded`).
class LinearAdOverlay extends StatelessWidget {
  const LinearAdOverlay({
    super.key,
    required this.adController,
    required this.ad,
    required this.state,
  });

  final SponsorHubAdController adController;
  final AdItem ad;
  final AdEngineState state;

  @override
  Widget build(BuildContext context) {
    final remaining = state.adDuration > state.adPosition
        ? state.adDuration - state.adPosition
        : Duration.zero;
    final isRewarded = ad.adFormat == AdFormat.rewarded;

    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ad.creativeType == CreativeType.video)
            Center(child: adController.buildLinearAdView(context))
          else
            CreativeContentView(
              ad: ad,
              allowHtmlJavaScript:
                  adController.configuration.allowHtmlJavaScript,
              onTap: () => unawaited(adController.handleAdClick(ad)),
              fit: BoxFit.contain,
            ),

          if (state.status == AdPlaybackStatus.adLoading)
            const Center(
              child: CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),

          // Top-left Ad Badge & Remaining Time
          Positioned(
            top: 12,
            left: 12,
            child: SafeArea(
              bottom: false,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xB3000000),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isRewarded
                      ? 'Rewarded Ad • ${DurationFormatter.format(remaining)}'
                      : 'Ad • ${DurationFormatter.format(remaining)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),

          // Bottom-left Learn More CTA
          if (ad.clickUrl != null && ad.clickUrl!.isNotEmpty)
            Positioned(
              bottom: 16,
              left: 12,
              child: SafeArea(
                top: false,
                child: FilledButton.tonal(
                  key: const Key('sponsorhub_ad_cta'),
                  onPressed: () => unawaited(adController.handleAdClick(ad)),
                  child: const Text('Learn More'),
                ),
              ),
            ),

          // Bottom-right Skip Button (disabled for rewarded ads)
          if (!isRewarded)
            Positioned(
              bottom: 16,
              right: 12,
              child: SafeArea(
                top: false,
                child: state.canSkip
                    ? FilledButton.icon(
                        key: const Key('sponsorhub_ad_skip_button'),
                        onPressed: () => unawaited(adController.skipActiveAd()),
                        icon: const Icon(Icons.skip_next_rounded, size: 18),
                        label: const Text('Skip Ad'),
                      )
                    : Container(
                        key: const Key('sponsorhub_ad_skip_countdown'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xB3000000),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Skip in ${state.secondsUntilSkip}s',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}
