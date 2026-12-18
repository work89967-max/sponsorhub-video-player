import 'package:flutter/foundation.dart';

/// Configuration for the SponsorHub Advertisement Engine.
@immutable
class SponsorHubAdConfiguration {
  SponsorHubAdConfiguration({
    required this.apiBaseUrl,
    required this.clientId,
    required this.videoId,
    required this.viewerId,
    this.deviceFingerprint = 'flutter_sdk_device',
    this.enabled = true,
    this.requestTimeout = const Duration(seconds: 10),
    this.maxTrackingRetries = 3,
    this.maxTrackingQueueSize = 200,
    this.suppressSkippedMidrolls = false,
    this.allowHtmlJavaScript = false,
    this.bundleId,
    this.origin,
  }) {
    final parsed = Uri.tryParse(apiBaseUrl.trim());
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      throw ArgumentError.value(
        apiBaseUrl,
        'apiBaseUrl',
        'apiBaseUrl must be a valid HTTP/HTTPS URL.',
      );
    }
    if (clientId.trim().isEmpty) {
      throw ArgumentError.value(clientId, 'clientId', 'clientId is required.');
    }
    if (videoId.trim().isEmpty) {
      throw ArgumentError.value(videoId, 'videoId', 'videoId is required.');
    }
    if (viewerId.trim().isEmpty) {
      throw ArgumentError.value(viewerId, 'viewerId', 'viewerId is required.');
    }
    if (maxTrackingRetries < 0 || maxTrackingRetries > 10) {
      throw ArgumentError.value(
        maxTrackingRetries,
        'maxTrackingRetries',
        'maxTrackingRetries must be between 0 and 10.',
      );
    }
    if (maxTrackingQueueSize < 10) {
      throw ArgumentError.value(
        maxTrackingQueueSize,
        'maxTrackingQueueSize',
        'maxTrackingQueueSize must be at least 10.',
      );
    }
  }

  /// Base URL of the Laravel backend (e.g., `https://api.example.com`).
  final String apiBaseUrl;

  /// Public client identifier (`X-SH-Client-Id`). Never store signing secrets here.
  final String clientId;

  /// Host video identifier sent to `/api/v1/ads/manifest`.
  final String videoId;

  /// Viewer or anonymous device identifier.
  final String viewerId;

  /// Device fingerprint hash sent during session creation.
  final String deviceFingerprint;

  /// Enables or disables ad fetching and playback.
  final bool enabled;

  /// HTTP request timeout for session, manifest, and tracking calls.
  final Duration requestTimeout;

  /// Maximum retry attempts for temporary tracking delivery failures.
  final int maxTrackingRetries;

  /// Upper bound on queued tracking events to prevent unbounded memory growth.
  final int maxTrackingQueueSize;

  /// Policy for forward-seeks crossing mid-rolls (default `false`: play latest crossed).
  final bool suppressSkippedMidrolls;

  /// Whether JavaScript is enabled inside sandboxed HTML ad WebViews (default `false`).
  final bool allowHtmlJavaScript;

  /// Optional mobile app bundle ID (`X-SH-Bundle-Id`).
  final String? bundleId;

  /// Optional origin header for Web requests.
  final String? origin;

  String get normalizedBaseUrl =>
      apiBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
}
