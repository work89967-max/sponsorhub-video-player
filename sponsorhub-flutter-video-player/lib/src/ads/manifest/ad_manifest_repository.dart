import '../api/ad_api_client.dart';
import '../api/ad_api_exception.dart';
import '../auth/ad_session_manager.dart';
import '../models/ad_manifest.dart';

/// Fetches and validates server-generated [AdManifest] instances with 401 session retry.
class AdManifestRepository {
  AdManifestRepository({
    required this.apiClient,
    required this.sessionManager,
  });

  final AdApiClient apiClient;
  final AdSessionManager sessionManager;

  Future<AdManifest> fetchManifest({
    required int videoDurationSeconds,
    required String platform,
    required String engine,
    required List<String> supportedCodecs,
  }) async {
    var session = await sessionManager.ensureValidSession();

    try {
      return await apiClient.fetchManifest(
        sessionToken: session.sessionToken,
        videoDurationSeconds: videoDurationSeconds,
        platform: platform,
        engine: engine,
        supportedCodecs: supportedCodecs,
      );
    } on AdApiException catch (error) {
      if (!error.isUnauthorized) rethrow;
      // Renew short-lived session token once and retry
      sessionManager.invalidate();
      session = await sessionManager.ensureValidSession(forceRefresh: true);
      return apiClient.fetchManifest(
        sessionToken: session.sessionToken,
        videoDurationSeconds: videoDurationSeconds,
        platform: platform,
        engine: engine,
        supportedCodecs: supportedCodecs,
      );
    }
  }
}
