import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Renders HTML ad creatives inside a restricted WebView sandbox.
///
/// Security guarantees:
/// - No `JavaScriptChannel` / native bridges are registered.
/// - JavaScript is disabled by default unless `allowJavaScript` is explicitly enabled.
/// - Blocks `file://`, `intent://`, `tel:`, `sms:`, and unprompted redirects.
class SandboxedHtmlAdView extends StatefulWidget {
  const SandboxedHtmlAdView({
    super.key,
    this.htmlContent,
    this.mediaUrl,
    this.allowJavaScript = false,
    this.onTapFallback,
  });

  final String? htmlContent;
  final String? mediaUrl;
  final bool allowJavaScript;
  final VoidCallback? onTapFallback;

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

              // Allow only the initial signed creative URL or about:blank
              if (request.url == widget.mediaUrl || uri.scheme == 'about') {
                return NavigationDecision.navigate;
              }

              // Block all other schemes and unprompted redirects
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

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (!_platformSupported || controller == null) {
      return GestureDetector(
        onTap: widget.onTapFallback,
        child: ColoredBox(
          color: const Color(0xFF1A1A1A),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                widget.htmlContent?.isNotEmpty == true
                    ? 'Sponsored Ad'
                    : 'HTML Ad',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return WebViewWidget(controller: controller);
  }
}
