import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Renders HTML ad creatives inside a restricted WebView sandbox.
///
/// Security guarantees:
/// - No `JavaScriptChannel` / native bridges are registered.
/// - JavaScript is disabled by default unless `allowJavaScript` is explicitly enabled.
/// - Blocks `file://`, `intent://`, `tel:`, `sms:`, and unprompted redirects.
/// - On platforms without a `WebViewPlatform` implementation (e.g. Web/Desktop tests),
///   renders a safe, non-executing commercial creative card without exposing secrets.
class SandboxedHtmlAdView extends StatefulWidget {
  const SandboxedHtmlAdView({
    super.key,
    this.htmlContent,
    this.mediaUrl,
    this.allowJavaScript = false,
    this.onTapFallback,
    this.advertiserName,
    this.title,
    this.description,
    this.ctaText,
  });

  final String? htmlContent;
  final String? mediaUrl;
  final bool allowJavaScript;
  final VoidCallback? onTapFallback;
  final String? advertiserName;
  final String? title;
  final String? description;
  final String? ctaText;

  @override
  State<SandboxedHtmlAdView> createState() => _SandboxedHtmlAdViewState();
}

class _SandboxedHtmlAdViewState extends State<SandboxedHtmlAdView> {
  WebViewController? _controller;
  bool _platformSupported = true;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  void _initController() {
    if (WebViewPlatform.instance == null) {
      _platformSupported = false;
      return;
    }

    try {
      final controller = WebViewController()
        ..setJavaScriptMode(
          widget.allowJavaScript
              ? JavaScriptMode.unrestricted
              : JavaScriptMode.disabled,
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onNavigationRequest: (request) {
              final uri = Uri.tryParse(request.url);
              if (uri == null) return NavigationDecision.prevent;

              if (request.url == widget.mediaUrl || uri.scheme == 'about') {
                return NavigationDecision.navigate;
              }

              return NavigationDecision.prevent;
            },
          ),
        );

      if (widget.htmlContent != null && widget.htmlContent!.isNotEmpty) {
        unawaited(controller.loadHtmlString(widget.htmlContent!));
      } else if (widget.mediaUrl != null && widget.mediaUrl!.isNotEmpty) {
        final uri = Uri.tryParse(widget.mediaUrl!);
        if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
          unawaited(controller.loadRequest(uri));
        }
      }

      _controller = controller;
    } catch (_) {
      _platformSupported = false;
    }
  }

  String _extractSafeSummary() {
    if (widget.description != null && widget.description!.trim().isNotEmpty) {
      return widget.description!.trim();
    }
    final raw = widget.htmlContent ?? '';
    if (raw.trim().isEmpty) {
      return 'Interactive HTML creative ready for mobile WebView.';
    }
    final stripped = raw
        .replaceAll(RegExp(r'<script[^>]*>.*?</script>', dotAll: true), ' ')
        .replaceAll(RegExp(r'<style[^>]*>.*?</style>', dotAll: true), ' ')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return stripped.isEmpty ? 'Sponsored Advertisement' : stripped;
  }

  Widget _sponsoredBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF59E0B),
        borderRadius: BorderRadius.circular(4),
      ),
      child: const Text(
        'SPONSORED',
        style: TextStyle(
          color: Colors.black,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (!_platformSupported || controller == null) {
      final headline = widget.title?.trim().isNotEmpty == true
          ? widget.title!.trim()
          : (widget.advertiserName?.trim().isNotEmpty == true
              ? widget.advertiserName!.trim()
              : 'Sponsored Partner');
      final summary = _extractSafeSummary();
      final cta = widget.ctaText?.trim().isNotEmpty == true
          ? widget.ctaText!.trim()
          : 'Learn More';

      return LayoutBuilder(
        builder: (context, constraints) {
          final isTiny =
              constraints.maxWidth < 96 || constraints.maxHeight < 64;
          final isCompact = constraints.maxWidth < 260;

          if (isTiny) {
            return GestureDetector(
              onTap: widget.onTapFallback,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF171E31), Color(0xFF232B4A)],
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                alignment: Alignment.center,
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Icon(
                    Icons.campaign_rounded,
                    color: Color(0xFFA5B4FC),
                    size: 20,
                  ),
                ),
              ),
            );
          }

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTapFallback,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? 8 : 14,
                  vertical: isCompact ? 6 : 10,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF171E31), Color(0xFF232B4A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0x4D818CF8)),
                ),
                child: isCompact
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _sponsoredBadge(),
                          const SizedBox(height: 4),
                          Flexible(
                            child: Text(
                              headline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: const Color(0x336366F1),
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: const Color(0x66818CF8)),
                            ),
                            child: const Icon(
                              Icons.campaign_rounded,
                              color: Color(0xFFA5B4FC),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    _sponsoredBadge(),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        headline,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  summary,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFCBD5E1),
                                    fontSize: 11.5,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (widget.onTapFallback != null) ...[
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF4F46E5),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                cta,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          );
        },
      );
    }

    return WebViewWidget(controller: controller);
  }
}