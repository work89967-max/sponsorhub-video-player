import 'dart:async';

import 'package:flutter/material.dart';

import '../lifecycle/ad_controller.dart';
import '../models/ad_enums.dart';
import '../models/ad_item.dart';
import '../renderers/active_time_ticker.dart';
import '../renderers/creative_content_view.dart';
import '../renderers/sandboxed_html_ad_view.dart';

/// Genuine two-part connected L-shaped advertisement frame (vertical side + horizontal bottom)
/// that wraps the active video viewport without pausing or distorting main playback.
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
    final duration = widget.ad.durationSeconds ?? 15;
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

  void _onAdTap() {
    unawaited(widget.adController.handleAdClick(widget.ad));
  }

  Widget _buildVerticalCreative(double sideW, bool isCompact) {
    final ad = widget.ad;
    final hasDualBottom = ad.bottomMediaUrl != null && ad.bottomMediaUrl!.isNotEmpty;

    // When a dedicated vertical image/HTML creative is provided, render it cleanly
    // preserving its aspect ratio inside the vertical L-strip.
    if (ad.creativeType == CreativeType.html ||
        (hasDualBottom && ad.mediaUrl != null && ad.mediaUrl!.isNotEmpty)) {
      return SizedBox(
        key: const Key('sponsorhub_l_shape_vertical'),
        width: sideW,
        height: double.infinity,
        child: CreativeContentView(
          ad: ad,
          allowHtmlJavaScript:
              widget.adController.configuration.allowHtmlJavaScript,
          onTap: _onAdTap,
          fit: BoxFit.cover,
        ),
      );
    }

    // Fallback single-creative branded vertical panel
    final advertiser =
        ad.metadata['advertiser_name'] as String? ?? 'Sponsored';
    final campaignTitle =
        ad.metadata['campaign_title'] as String? ?? advertiser;
    final headline = ad.metadata['headline'] as String? ?? '';
    final ctaText = ad.metadata['cta_text'] as String? ?? 'Learn More';

    return GestureDetector(
      key: const Key('sponsorhub_l_shape_vertical'),
      onTap: _onAdTap,
      child: SizedBox(
        width: sideW,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            isCompact ? 8 : 12,
            isCompact ? 26 : 30,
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
                  fontSize: isCompact ? 11 : 14,
                  fontWeight: FontWeight.w800,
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
                    fontSize: isCompact ? 9.5 : 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Expanded(
                child: Center(
                  child: CreativeContentView(
                    ad: ad,
                    allowHtmlJavaScript:
                        widget.adController.configuration.allowHtmlJavaScript,
                    onTap: _onAdTap,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              if (ad.clickUrl != null)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 8 : 10,
                    vertical: isCompact ? 4 : 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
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
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomCreative(double w, double bottomH, double sideW, String side, bool isCompact) {
    final ad = widget.ad;
    final bottomUrl = ad.bottomMediaUrl;
    final bottomHtml = ad.bottomHtmlContent;

    if (bottomUrl != null && bottomUrl.isNotEmpty) {
      return GestureDetector(
        key: const Key('sponsorhub_l_shape_bottom'),
        onTap: _onAdTap,
        child: SizedBox(
          height: bottomH,
          width: w,
          child: Image.network(
            bottomUrl,
            fit: BoxFit.cover,
            width: w,
            height: bottomH,
            errorBuilder: (_, __, ___) =>
                _buildBrandedBottomFallback(w, bottomH, sideW, side, isCompact),
          ),
        ),
      );
    }

    if (bottomHtml != null && bottomHtml.isNotEmpty) {
      return SizedBox(
        key: const Key('sponsorhub_l_shape_bottom'),
        height: bottomH,
        width: w,
        child: SandboxedHtmlAdView(
          htmlContent: bottomHtml,
          allowJavaScript:
              widget.adController.configuration.allowHtmlJavaScript,
          onTapFallback: _onAdTap,
          advertiserName: ad.metadata['advertiser_name'] as String?,
          title: ad.metadata['campaign_title'] as String?,
          description: ad.metadata['description'] as String?,
          ctaText: ad.metadata['cta_text'] as String?,
        ),
      );
    }

    return _buildBrandedBottomFallback(w, bottomH, sideW, side, isCompact);
  }

  Widget _buildBrandedBottomFallback(
      double w, double bottomH, double sideW, String side, bool isCompact) {
    final ad = widget.ad;
    final advertiser =
        ad.metadata['advertiser_name'] as String? ?? 'Sponsored';
    final description = ad.bottomTickerText ??
        (ad.metadata['description'] as String?) ??
        (ad.metadata['campaign_title'] as String?) ??
        advertiser;

    return GestureDetector(
      key: const Key('sponsorhub_l_shape_bottom'),
      onTap: _onAdTap,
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
              SizedBox(width: side == 'left' ? sideW * 0.2 : 0),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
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
              Expanded(
                child: Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isCompact ? 9.5 : 12,
                    fontWeight: FontWeight.w600,
                  ),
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
  }

  @override
  Widget build(BuildContext context) {
    final side = widget.ad.metadata['side'] as String? ?? 'left';
    final sideWidthRatio =
        (widget.ad.metadata['side_bar_width_ratio'] as num?)?.toDouble() ??
            0.22;
    final bottomHeightRatio =
        (widget.ad.metadata['bottom_bar_height_ratio'] as num?)?.toDouble() ??
            0.18;

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final sideW = (w * sideWidthRatio.clamp(0.16, 0.30));
        final bottomH = (h * bottomHeightRatio.clamp(0.13, 0.24));
        final isCompact = w < 520;

        final verticalStrip = _buildVerticalCreative(sideW, isCompact);
        final bottomStrip =
            _buildBottomCreative(w, bottomH, sideW, side, isCompact);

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
                        if (side == 'left') verticalStrip,
                        Expanded(
                          child: ClipRect(child: widget.videoChild),
                        ),
                        if (side != 'left') verticalStrip,
                      ],
                    ),
                  ),
                  bottomStrip,
                ],
              ),
              if (widget.ad.allowClose)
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
                      backgroundColor: const Color(0x99000000),
                    ),
                    color: Colors.white,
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