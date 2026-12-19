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
    final totalMs = state.adDuration.inMilliseconds;
    final posMs = state.adPosition.inMilliseconds;
    final progress = totalMs > 0 ? (posMs / totalMs).clamp(0.0, 1.0) : 0.0;
    final remaining = state.adDuration > state.adPosition
        ? state.adDuration - state.adPosition
        : Duration.zero;
    final isRewarded = ad.adFormat == AdFormat.rewarded;
    final isPaused = state.status == AdPlaybackStatus.adPaused;

    final advertiser = ad.metadata['advertiser_name'] as String? ?? 'SponsorHub';
    final campaignTitle = ad.metadata['campaign_title'] as String?;
    final ctaText = ad.metadata['cta_text'] as String? ?? 'Learn More';
    final rewardDesc = ad.metadata['reward_description'] as String?;

    return ColoredBox(
      color: const Color(0xFF070A12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ad.creativeType == CreativeType.video)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const Key('sponsorhub_ad_surface_click'),
                behavior: HitTestBehavior.opaque,
                onTap: () => unawaited(adController.handleAdClick(ad)),
                child: SizedBox.expand(
                  child: adController.buildLinearAdView(
                    context,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            )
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
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF818CF8)),
              ),
            ),

          if (isPaused)
            Center(
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  key: const Key('sponsorhub_ad_resume_button'),
                  onTap: () => unawaited(adController.resumeActiveAd()),
                  borderRadius: BorderRadius.circular(40),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xE60F172A),
                      borderRadius: BorderRadius.circular(40),
                      border: Border.all(color: const Color(0x99818CF8)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x66000000),
                          blurRadius: 16,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isRewarded
                              ? 'Play Rewarded Ad'
                              : 'Play Sponsored Ad',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Top-left Advertiser Badge & Remaining Time
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0F172A),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0x33FFFFFF)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B),
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            isRewarded ? 'REWARDED' : 'AD',
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          campaignTitle != null
                              ? '$advertiser • $campaignTitle • ${DurationFormatter.format(remaining)}'
                              : '$advertiser • ${DurationFormatter.format(remaining)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (isRewarded && rewardDesc != null)
            Positioned(
              top: 48,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xCC312E81),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0x66818CF8)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.card_giftcard_rounded,
                      color: Color(0xFFFCD34D),
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      rewardDesc,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Bottom-left CTA
          if (ad.clickUrl != null && ad.clickUrl!.isNotEmpty)
            Positioned(
              bottom: 18,
              left: 12,
              child: SafeArea(
                top: false,
                child: FilledButton.icon(
                  key: const Key('sponsorhub_ad_cta'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  onPressed: () => unawaited(adController.handleAdClick(ad)),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(ctaText),
                ),
              ),
            ),

          // Bottom-right Skip Button (disabled for rewarded ads)
          if (!isRewarded)
            Positioned(
              bottom: 18,
              right: 12,
              child: SafeArea(
                top: false,
                child: state.canSkip
                    ? FilledButton.icon(
                        key: const Key('sponsorhub_ad_skip_button'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xE60F172A),
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0x66FFFFFF)),
                        ),
                        onPressed: () => unawaited(adController.skipActiveAd()),
                        icon: const Icon(Icons.skip_next_rounded, size: 18),
                        label: const Text('Skip Ad'),
                      )
                    : GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {},
                        child: Container(
                        key: const Key('sponsorhub_ad_skip_countdown'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC0F172A),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0x33FFFFFF)),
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
            ),

          // Bottom linear ad progress bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: const Color(0x33FFFFFF),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(Color(0xFFF59E0B)),
            ),
          ),
        ],
      ),
    );
  }
}