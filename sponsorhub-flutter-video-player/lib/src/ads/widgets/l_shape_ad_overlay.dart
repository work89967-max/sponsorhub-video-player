import 'dart:async';

import 'package:flutter/material.dart';

import '../lifecycle/ad_controller.dart';
import '../models/ad_item.dart';
import '../renderers/active_time_ticker.dart';
import '../renderers/creative_content_view.dart';

/// Wraps the main player surface and exposes L-shaped side and bottom ad strips.
class LShapeAdOverlay extends StatefulWidget {
  const LShapeAdOverlay({
    super.key,
    required this.adController,
    required this.ad,
    required this.isActivePlayback,
    required this.videoChild,
  });

  final SponsorHubAdController adController;
  final AdItem ad;
  final bool isActivePlayback;
  final Widget videoChild;

  @override
  State<LShapeAdOverlay> createState() => _LShapeAdOverlayState();
}

class _LShapeAdOverlayState extends State<LShapeAdOverlay> {
  late ActiveTimeTicker _ticker;

  @override
  void initState() {
    super.initState();
    final duration = widget.ad.durationSeconds ?? 12;
    _ticker = ActiveTimeTicker(
      targetSeconds: duration,
      onElapsed: widget.adController.dismissActiveOverlay,
    )..setActivePlayback(widget.isActivePlayback);
  }

  @override
  void didUpdateWidget(covariant LShapeAdOverlay oldWidget) {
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
    final side = widget.ad.metadata['side'] as String? ?? 'left';
    final sideWidthRatio =
        (widget.ad.metadata['side_bar_width_ratio'] as num?)?.toDouble() ??
            0.22;
    final bottomHeightRatio =
        (widget.ad.metadata['bottom_bar_height_ratio'] as num?)?.toDouble() ??
            0.16;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final sideW = (w * sideWidthRatio.clamp(0.12, 0.35));
        final bottomH = (h * bottomHeightRatio.clamp(0.1, 0.28));

        final adStrip = CreativeContentView(
          ad: widget.ad,
          allowHtmlJavaScript:
              widget.adController.configuration.allowHtmlJavaScript,
          onTap: () => unawaited(widget.adController.handleAdClick(widget.ad)),
        );

        return Stack(
          key: const Key('sponsorhub_l_shape_container'),
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      if (side == 'left')
                        SizedBox(width: sideW, child: adStrip),
                      Expanded(child: widget.videoChild),
                      if (side != 'left')
                        SizedBox(width: sideW, child: adStrip),
                    ],
                  ),
                ),
                SizedBox(
                  height: bottomH,
                  width: w,
                  child: adStrip,
                ),
              ],
            ),
            Positioned(
              top: 6,
              left: 6,
              child: IconButton(
                key: const Key('sponsorhub_l_shape_close'),
                iconSize: 18,
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0x99000000),
                ),
                color: Colors.white,
                onPressed: widget.adController.dismissActiveOverlay,
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ],
        );
      },
    );
  }
}
