/// Structured HTTP/API exception thrown by [AdApiClient].
class AdApiException implements Exception {
  const AdApiException({
    required this.message,
    this.statusCode,
    this.code = 'API_ERROR',
    this.isTransient = false,
  });

  final String message;
  final int? statusCode;
  final String code;
  final bool isTransient;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'AdApiException($statusCode, $code): $message';
}
