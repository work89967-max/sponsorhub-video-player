import '../api/ad_api_client.dart';
import '../models/ad_session.dart';

/// Manages short-lived server-issued session tokens without storing secrets.
class AdSessionManager {
  AdSessionManager({
    required this.apiClient,
    required this.platform,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final AdApiClient apiClient;
  final String platform;
  final DateTime Function() _clock;

  AdSession? _currentSession;
  Future<AdSession>? _inFlightRequest;

  AdSession? get currentSession => _currentSession;

  /// Returns a valid session token, refreshing automatically when expired or near expiry.
  Future<AdSession> ensureValidSession({bool forceRefresh = false}) async {
    final now = _clock();
    final existing = _currentSession;
    if (!forceRefresh && existing != null && !existing.needsRefreshAt(now)) {
      return existing;
    }

    final inFlight = _inFlightRequest;
    if (inFlight != null) {
      return inFlight;
    }

    final future = apiClient.createSession(platform: platform).then((session) {
      _currentSession = session;
      return session;
    }).whenComplete(() {
      _inFlightRequest = null;
    });

    _inFlightRequest = future;
    return future;
  }

  void invalidate() {
    _currentSession = null;
  }
}
