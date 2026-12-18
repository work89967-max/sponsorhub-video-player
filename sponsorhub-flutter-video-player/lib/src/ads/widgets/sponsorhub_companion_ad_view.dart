import 'dart:async';

import 'package:flutter/material.dart';

import '../lifecycle/ad_controller.dart';
import '../renderers/creative_content_view.dart';

/// Host-placed companion advertisement widget rendered outside the video player.
///
/// Remains visible during linear ad playback according to approved policy.
class SponsorHubCompanionAdView extends StatelessWidget {
  const SponsorHubCompanionAdView({
    super.key,
    required this.adController,
    this.height = 90,
  });

  final SponsorHubAdController adController;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: adController,
      builder: (context, _) {
        final companion = adController.state.activeCompanionAd;
        if (companion == null) {
          return const SizedBox.shrink();
        }

        return SizedBox(
          key: const Key('sponsorhub_companion_ad'),
          width: double.infinity,
          height: height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CreativeContentView(
              ad: companion,
              allowHtmlJavaScript:
                  adController.configuration.allowHtmlJavaScript,
              onTap: () => unawaited(adController.handleAdClick(companion)),
              fit: BoxFit.contain,
            ),
          ),
        );
      },
    );
  }
}
