import 'dart:async';

import 'package:flutter/material.dart';

import '../lifecycle/ad_controller.dart';
import '../models/ad_item.dart';
import '../renderers/active_time_ticker.dart';
import '../renderers/creative_content_view.dart';

/// Broadcast-style seamless L-shaped frame wrapping the active video viewport.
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
    final advertiser =
        widget.ad.metadata['advertiser_name'] as String? ?? 'Sponsored';
    final campaignTitle =
        widget.ad.metadata['campaign_title'] as String? ?? advertiser;
    final headline = widget.ad.metadata['headline'] as String? ?? '';
    final description = widget.ad.metadata['description'] as String? ?? '';
    final ctaText = widget.ad.metadata['cta_text'] as String? ?? 'Learn More';
    final sideWidthRatio =
        (widget.ad.metadata['side_bar_width_ratio'] as num?)?.toDouble() ??
            0.24;
    final bottomHeightRatio =
        (widget.ad.metadata['bottom_bar_height_ratio'] as num?)?.toDouble() ??
            0.17;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final sideW = (w * sideWidthRatio.clamp(0.18, 0.30));
        final bottomH = (h * bottomHeightRatio.clamp(0.13, 0.22));
        final isCompact = w < 520;

        final sidePanel = GestureDetector(
          onTap: () => unawaited(widget.adController.handleAdClick(widget.ad)),
          child: SizedBox(
            width: sideW,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                isCompact ? 8 : 14,
                isCompact ? 24 : 28,
                isCompact ? 8 : 12,
                8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    campaignTitle.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: isCompact ? 11 : 15,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      height: 1.15,
                    ),
                  ),
                  if (headline.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      headline,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: const Color(0xFF7DD3FC),
                        fontSize: isCompact ? 9.5 : 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Expanded(
                    child: Center(
                      child: CreativeContentView(
                        ad: widget.ad,
                        allowHtmlJavaScript:
                            widget.adController.configuration.allowHtmlJavaScript,
                        onTap: () => unawaited(
                          widget.adController.handleAdClick(widget.ad),
                        ),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (widget.ad.clickUrl != null)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 8 : 12,
                        vertical: isCompact ? 4 : 6,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white70),
                        color: const Color(0x26FFFFFF),
                      ),
                      child: Text(
                        ctaText.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isCompact ? 8.5 : 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );

        final bottomStrip = GestureDetector(
          onTap: () => unawaited(widget.adController.handleAdClick(widget.ad)),
          child: SizedBox(
            height: bottomH,
            width: w,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 10 : 18,
                vertical: 6,
              ),
              child: Row(
                children: [
                  SizedBox(width: side == 'left' ? sideW * 0.45 : 0),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x33FFFFFF),
                                borderRadius: BorderRadius.circular(3),
                              ),
                              child: const Text(
                                'SPONSORED',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                description.isNotEmpty
                                    ? description
                                    : campaignTitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isCompact ? 9.5 : 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    advertiser.toUpperCase(),
                    style: TextStyle(
                      color: const Color(0xFF38BDF8),
                      fontSize: isCompact ? 11 : 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        return Container(
          key: const Key('sponsorhub_l_shape_container'),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF061026), Color(0xFF0D275C), Color(0xFF081633)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        if (side == 'left') sidePanel,
                        Expanded(
                          child: ClipRect(child: widget.videoChild),
                        ),
                        if (side != 'left') sidePanel,
                      ],
                    ),
                  ),
                  bottomStrip,
                ],
              ),
              Positioned(
                top: 6,
                left: side == 'left' ? 6 : null,
                right: side != 'left' ? 6 : null,
                child: IconButton(
                  key: const Key('sponsorhub_l_shape_close'),
                  iconSize: 16,
                  padding: EdgeInsets.zero,
                  constraints:
                      const BoxConstraints(minWidth: 24, minHeight: 24),
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0x66000000),
                  ),
                  color: Colors.white70,
                  onPressed: widget.adController.dismissActiveOverlay,
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}