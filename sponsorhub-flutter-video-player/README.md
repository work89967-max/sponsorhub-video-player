# sponsorhub_video_player

Reusable Flutter video player SDK with pluggable playback engines (`media_kit` and `video_player`), YouTube-like responsive controls, server-driven advertisement scheduling, all 10 ad formats, sandboxed HTML rendering, and playback-integrity tracking.

## Features

- **Core Player (Phase 4)**: Engine-agnostic `VideoEngine` (`MediaKitEngine` + `VideoPlayerEngine`), `SponsorHubPlayerController`, `SponsorHubPlayer`, fullscreen & app lifecycle handling.
- **Advertisement Engine (Phase 5)**:
  - Short-lived server session tokens (`POST /api/v1/ads/session`, zero permanent secrets on client).
  - Server-driven manifest & `slot_id` validation (`POST /api/v1/ads/manifest`).
  - All 10 ad formats: `pre_roll`, `mid_roll`, `post_roll`, `l_shape`, `fullscreen`, `corner_logo`, `bottom_ticker`, `overlay_banner`, `companion` (`SponsorHubCompanionAdView`), and `rewarded`.
  - Automatic primary-to-fallback media retry (`.webm` -> `.mp4`).
  - Sandboxed HTML WebView (`SandboxedHtmlAdView`) with JS disabled by default and scheme/navigation lockdown.
  - Bounded `AdTrackingQueue` with UUIDv4 idempotency and server-authoritative `RewardCoordinator`.

## Example Integration

```dart
import 'package:flutter/material.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

class VideoScreen extends StatefulWidget {
  const VideoScreen({super.key});

  @override
  State<VideoScreen> createState() => _VideoScreenState();
}

class _VideoScreenState extends State<VideoScreen> {
  late final SponsorHubPlayerController _playerController;
  late final SponsorHubAdController _adController;

  @override
  void initState() {
    super.initState();
    _playerController = SponsorHubPlayerController(
      configuration: SponsorHubPlayerConfiguration(autoplay: true),
    );
    _adController = SponsorHubAdController(
      configuration: SponsorHubAdConfiguration(
        apiBaseUrl: 'https://api.example.com',
        clientId: 'sh_mobile_app_v1',
        videoId: 'vid_100',
        viewerId: 'usr_42',
      ),
      playerController: _playerController,
    );
  }

  @override
  void dispose() {
    _adController.dispose();
    _playerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SponsorHubPlayer(
          controller: _playerController,
          adController: _adController,
          source: VideoSource.network('https://example.com/main.mp4'),
        ),
        const SizedBox(height: 12),
        SponsorHubCompanionAdView(adController: _adController),
      ],
    );
  }
}
```

## Documentation

- [Player & Ad Architecture](docs/player-architecture.md)
- [Public API Reference](docs/flutter-public-api.md)
- [Engine Adapters & Compatibility](docs/engine-adapters.md)
- [Player Lifecycle](docs/player-lifecycle.md)