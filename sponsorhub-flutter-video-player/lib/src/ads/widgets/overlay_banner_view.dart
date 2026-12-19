import 'dart:async';

import 'package:flutter/material.dart';

import '../lifecycle/ad_controller.dart';
import '../models/ad_item.dart';
import '../renderers/active_time_ticker.dart';
import '../renderers/creative_content_view.dart';

/// Overlay/banner advertisement anchored above bottom controls with active-time auto-hide.
class OverlayBannerView extends StatefulWidget {
  const OverlayBannerView({
    super.key,
    required this.adController,
    required this.ad,
    required this.defaultDurationSeconds,
    required this.isActivePlayback,
    this.controlsVisible = false,
  });

  final SponsorHubAdController adController;
  final AdItem ad;
  final int defaultDurationSeconds;
  final bool isActivePlayback;
  final bool controlsVisible;

  @override
  State<OverlayBannerView> createState() => _OverlayBannerViewState();
}

class _OverlayBannerViewState extends State<OverlayBannerView> {
  late ActiveTimeTicker _ticker;

  @override
  void initState() {
    super.initState();
    final duration = widget.ad.durationSeconds ?? widget.defaultDurationSeconds;
    _ticker = ActiveTimeTicker(
      targetSeconds: duration,
      onElapsed: widget.adController.dismissActiveOverlay,
    )..setActivePlayback(widget.isActivePlayback);
  }

  @override
  void didUpdateWidget(covariant OverlayBannerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ticker.setActivePlayback(widget.isActivePlayback);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 24,
      right: 24,
      bottom: widget.controlsVisible ? 68 : 16,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 82),
          child: Container(
            key: const Key('sponsorhub_overlay_banner'),
            decoration: BoxDecoration(
              color: const Color(0xE60F172A),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0x66818CF8)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x80000000),
                  blurRadius: 16,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CreativeContentView(
                    ad: widget.ad,
                    allowHtmlJavaScript:
                        widget.adController.configuration.allowHtmlJavaScript,
                    onTap: () =>
                        unawaited(widget.adController.handleAdClick(widget.ad)),
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: IconButton(
                    key: const Key('sponsorhub_overlay_banner_close'),
                    iconSize: 16,
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 24, minHeight: 24),
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xCC0F172A),
                    ),
                    color: Colors.white,
                    onPressed: widget.adController.dismissActiveOverlay,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}