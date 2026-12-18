import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/ad_config.dart';
import '../models/ad_manifest.dart';
import '../models/ad_session.dart';
import '../models/ad_tracking_event.dart';
import 'ad_api_exception.dart';

/// HTTP client communicating with the `sponsorhub/laravel-video-ads` v1 REST API.
class AdApiClient {
  AdApiClient({
    required this.configuration,
    http.Client? httpClient,
  })  : _httpClient = httpClient ?? http.Client(),
        _ownsClient = httpClient == null;

  final SponsorHubAdConfiguration configuration;
  final http.Client _httpClient;
  final bool _ownsClient;
  bool _disposed = false;

  Future<AdSession> createSession({
    required String platform,
  }) async {
    final uri =
        Uri.parse('${configuration.normalizedBaseUrl}/api/v1/ads/session');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'X-SH-Client-Id': configuration.clientId,
      if (configuration.bundleId != null)
        'X-SH-Bundle-Id': configuration.bundleId!,
      if (configuration.origin != null) 'Origin': configuration.origin!,
    };

    final body = jsonEncode({
      'viewer_id': configuration.viewerId,
      'device_fingerprint': configuration.deviceFingerprint,
      'platform': platform,
    });

    final data = await _postJson(uri, headers: headers, body: body);
    return AdSession.fromJson(data);
  }

  Future<AdManifest> fetchManifest({
    required String sessionToken,
    required int videoDurationSeconds,
    required String platform,
    required String engine,
    required List<String> supportedCodecs,
  }) async {
    final uri =
        Uri.parse('${configuration.normalizedBaseUrl}/api/v1/ads/manifest');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $sessionToken',
    };

    final body = jsonEncode({
      'video_id': configuration.videoId,
      'video_duration_seconds':
          videoDurationSeconds < 1 ? 1 : videoDurationSeconds,
      'platform': platform,
      'engine': engine,
      'supported_codecs': supportedCodecs,
    });

    final data = await _postJson(uri, headers: headers, body: body);
    return AdManifest.fromJson(data);
  }

  Future<TrackingBatchResult> submitEvents({
    required String sessionToken,
    required String manifestToken,
    required List<AdTrackingEvent> events,
  }) async {
    final uri =
        Uri.parse('${configuration.normalizedBaseUrl}/api/v1/ads/events');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $sessionToken',
    };

    final body = jsonEncode({
      'manifest_token': manifestToken,
      'events': events.map((e) => e.toJson()).toList(),
    });

    final data = await _postJson(uri, headers: headers, body: body);
    return TrackingBatchResult.fromJson(data);
  }

  Future<Map<String, dynamic>> _postJson(
    Uri uri, {
    required Map<String, String> headers,
    required String body,
  }) async {
    if (_disposed) {
      throw const AdApiException(
        message: 'AdApiClient has been disposed.',
        code: 'CLIENT_DISPOSED',
      );
    }

    try {
      final response = await _httpClient
          .post(uri, headers: headers, body: body)
          .timeout(configuration.requestTimeout);

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw AdApiException(
          message: 'Unexpected response format from server.',
          statusCode: response.statusCode,
          isTransient: response.statusCode >= 500,
        );
      }

      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded['success'] != true || decoded['data'] is! Map) {
          throw AdApiException(
            message: 'Malformed success envelope from server.',
            statusCode: response.statusCode,
          );
        }
        return (decoded['data'] as Map).cast<String, dynamic>();
      }

      final errorObj = decoded['error'];
      final code = errorObj is Map && errorObj['code'] is String
          ? errorObj['code'] as String
          : 'HTTP_${response.statusCode}';
      final message = errorObj is Map && errorObj['message'] is String
          ? errorObj['message'] as String
          : 'Request failed with status ${response.statusCode}.';

      throw AdApiException(
        message: message,
        statusCode: response.statusCode,
        code: code,
        isTransient: response.statusCode == 429 || response.statusCode >= 500,
      );
    } on AdApiException {
      rethrow;
    } on TimeoutException {
      throw const AdApiException(
        message: 'Request timed out.',
        code: 'TIMEOUT',
        isTransient: true,
      );
    } on FormatException {
      throw const AdApiException(
        message: 'Invalid JSON received from server.',
        code: 'INVALID_JSON',
      );
    } catch (error) {
      throw AdApiException(
        message: 'Network request failed: $error',
        code: 'NETWORK_ERROR',
        isTransient: true,
      );
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_ownsClient) {
      _httpClient.close();
    }
  }
}
