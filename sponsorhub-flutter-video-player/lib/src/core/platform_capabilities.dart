import 'package:flutter/foundation.dart';

/// Reports runtime playback and advertisement capabilities for the active platform.
@immutable
class SponsorHubPlatformCapabilities {
  const SponsorHubPlatformCapabilities({
    required this.platformName,
    required this.supportsWebViewHtmlSandbox,
    required this.supportsNativeWebmVideoPlayer,
    required this.supportsPictureInPicture,
    required this.supportsKeyboardShortcuts,
    required this.supportsTouchGestures,
    required this.supportsBackgroundAudio,
  });

  factory SponsorHubPlatformCapabilities.current() {
    if (kIsWeb) {
      return const SponsorHubPlatformCapabilities(
        platformName: 'web',
        supportsWebViewHtmlSandbox: false,
        supportsNativeWebmVideoPlayer: true,
        supportsPictureInPicture: true,
        supportsKeyboardShortcuts: true,
        supportsTouchGestures: false,
        supportsBackgroundAudio: false,
      );
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android => const SponsorHubPlatformCapabilities(
          platformName: 'android',
          supportsWebViewHtmlSandbox: true,
          supportsNativeWebmVideoPlayer: true,
          supportsPictureInPicture: true,
          supportsKeyboardShortcuts: false,
          supportsTouchGestures: true,
          supportsBackgroundAudio: true,
        ),
      TargetPlatform.iOS => const SponsorHubPlatformCapabilities(
          platformName: 'ios',
          supportsWebViewHtmlSandbox: true,
          supportsNativeWebmVideoPlayer: false,
          supportsPictureInPicture: true,
          supportsKeyboardShortcuts: false,
          supportsTouchGestures: true,
          supportsBackgroundAudio: true,
        ),
      TargetPlatform.windows => const SponsorHubPlatformCapabilities(
          platformName: 'windows',
          supportsWebViewHtmlSandbox: false,
          supportsNativeWebmVideoPlayer: false,
          supportsPictureInPicture: false,
          supportsKeyboardShortcuts: true,
          supportsTouchGestures: false,
          supportsBackgroundAudio: true,
        ),
      TargetPlatform.macOS => const SponsorHubPlatformCapabilities(
          platformName: 'macos',
          supportsWebViewHtmlSandbox: true,
          supportsNativeWebmVideoPlayer: false,
          supportsPictureInPicture: true,
          supportsKeyboardShortcuts: true,
          supportsTouchGestures: false,
          supportsBackgroundAudio: true,
        ),
      TargetPlatform.linux => const SponsorHubPlatformCapabilities(
          platformName: 'linux',
          supportsWebViewHtmlSandbox: false,
          supportsNativeWebmVideoPlayer: false,
          supportsPictureInPicture: false,
          supportsKeyboardShortcuts: true,
          supportsTouchGestures: false,
          supportsBackgroundAudio: true,
        ),
      TargetPlatform.fuchsia => const SponsorHubPlatformCapabilities(
          platformName: 'fuchsia',
          supportsWebViewHtmlSandbox: false,
          supportsNativeWebmVideoPlayer: false,
          supportsPictureInPicture: false,
          supportsKeyboardShortcuts: true,
          supportsTouchGestures: true,
          supportsBackgroundAudio: false,
        ),
    };
  }

  final String platformName;
  final bool supportsWebViewHtmlSandbox;
  final bool supportsNativeWebmVideoPlayer;
  final bool supportsPictureInPicture;
  final bool supportsKeyboardShortcuts;
  final bool supportsTouchGestures;
  final bool supportsBackgroundAudio;
}