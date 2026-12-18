import 'package:flutter/foundation.dart';

/// Short-lived server-signed session token returned by `POST /api/v1/ads/session`.
@immutable
class AdSession {
  const AdSession({
    required this.sessionToken,
    required this.expiresInSeconds,
    required this.expiresAt,
  });

  factory AdSession.fromJson(Map<String, dynamic> json) {
    final token = json['session_token'];
    final expiresAtRaw = json['expires_at'];
    final expiresIn = json['expires_in'];

    if (token is! String || token.isEmpty) {
      throw const FormatException('Missing session_token in session response.');
    }

    final parsedExpiresAt = expiresAtRaw is String
        ? DateTime.tryParse(expiresAtRaw)?.toUtc()
        : null;
    if (parsedExpiresAt == null) {
      throw const FormatException('Invalid expires_at in session response.');
    }

    return AdSession(
      sessionToken: token,
      expiresInSeconds: expiresIn is int ? expiresIn : 1800,
      expiresAt: parsedExpiresAt,
    );
  }

  final String sessionToken;
  final int expiresInSeconds;
  final DateTime expiresAt;

  bool isExpiredAt(DateTime now) => !expiresAt.isAfter(now);

  bool needsRefreshAt(
    DateTime now, {
    Duration leeway = const Duration(seconds: 60),
  }) {
    return !expiresAt.subtract(leeway).isAfter(now);
  }
}
