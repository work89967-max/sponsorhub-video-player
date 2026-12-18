import 'package:flutter/foundation.dart';

/// Supported media source types for [SponsorHubPlayerController].
enum VideoSourceType {
  network,
  asset,
  file,
}

/// Immutable descriptor for a video asset to be played by the SDK.
@immutable
class VideoSource {
  const VideoSource._({
    required this.type,
    required this.uri,
    this.headers = const <String, String>{},
    this.package,
  });

  /// Creates a network video source from an HTTP/HTTPS URL.
  factory VideoSource.network(
    String url, {
    Map<String, String> headers = const <String, String>{},
  }) {
    final parsed = Uri.tryParse(url.trim());
    if (parsed == null ||
        !parsed.hasScheme ||
        (parsed.scheme != 'http' && parsed.scheme != 'https') ||
        parsed.host.isEmpty) {
      throw ArgumentError.value(
        url,
        'url',
        'Network VideoSource requires a valid HTTP or HTTPS URL.',
      );
    }
    return VideoSource._(
      type: VideoSourceType.network,
      uri: parsed.toString(),
      headers: Map<String, String>.unmodifiable(headers),
    );
  }

  /// Creates a Flutter asset video source.
  factory VideoSource.asset(
    String assetPath, {
    String? package,
  }) {
    if (assetPath.trim().isEmpty) {
      throw ArgumentError.value(
        assetPath,
        'assetPath',
        'Asset VideoSource requires a non-empty asset path.',
      );
    }
    return VideoSource._(
      type: VideoSourceType.asset,
      uri: assetPath.trim(),
      package: package,
    );
  }

  /// Creates a local filesystem video source (not supported on Web).
  factory VideoSource.file(String filePath) {
    if (filePath.trim().isEmpty) {
      throw ArgumentError.value(
        filePath,
        'filePath',
        'File VideoSource requires a non-empty file path.',
      );
    }
    return VideoSource._(
      type: VideoSourceType.file,
      uri: filePath.trim(),
    );
  }

  final VideoSourceType type;
  final String uri;
  final Map<String, String> headers;
  final String? package;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VideoSource &&
        other.type == type &&
        other.uri == uri &&
        other.package == package &&
        mapEquals(other.headers, headers);
  }

  @override
  int get hashCode => Object.hash(
        type,
        uri,
        package,
        Object.hashAllUnordered(
          headers.entries.map((e) => Object.hash(e.key, e.value)),
        ),
      );
}
