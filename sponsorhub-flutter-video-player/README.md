# sponsorhub_video_player

A reusable **Flutter Video Player & Server-Driven Advertisement SDK** with YouTube-style controls, pluggable playback engines (`media_kit` & `video_player`), and support for **all 10 ad formats**.

Works for **unlimited videos** in your app — just pass a dynamic `VideoSource` and `videoId` for each video.

---

## Why Use This Package?

- **One Player for All Videos:** Reuse `SponsorHubPlayer` across your entire app (feeds, detail pages, courses, OTT apps) with any network URL or local source.
- **YouTube-Style Controls:** Responsive controls, double-tap seek (`-10s` / `+10s`), progress bar preview tooltip, fullscreen, and app lifecycle handling.
- **Pluggable Playback Engines:** Choose between `MediaKitEngine` (`WEBM` + `MP4`) and `VideoPlayerEngine`.
- **All 10 Ad Formats:** `pre_roll`, `mid_roll`, `post_roll`, `l_shape`, `fullscreen`, `corner_logo`, `bottom_ticker`, `overlay_banner`, `companion` (`SponsorHubCompanionAdView`), and `rewarded`.
- **Automatic Fallback & Tracking:** Primary-to-fallback retry (`.webm` → `.mp4`), bounded `AdTrackingQueue` with UUIDv4 idempotency, and server-authoritative `RewardCoordinator`.
- **Secure HTML Ads:** `SandboxedHtmlAdView` with JavaScript disabled by default and strict navigation lockdown.
- **Works With Laravel Backend:** Connects directly to [`sponsorhub/laravel-video-ads`](https://packagist.org/packages/sponsorhub/laravel-video-ads) or any compatible REST API.

---

## Quick Start

### Step 1: Add Dependency

In your `pubspec.yaml`:

```yaml
dependencies:
  sponsorhub_video_player: ^0.1.1
```

Then run:

```bash
flutter pub get
```

### Step 2: Use the Player (Standalone, Without Ads)

```dart
import 'package:flutter/material.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

class SimpleVideoScreen extends StatefulWidget {
  const SimpleVideoScreen({super.key, required this.videoUrl});
  final String videoUrl;

  @override
  State<SimpleVideoScreen> createState() => _SimpleVideoScreenState();
}

class _SimpleVideoScreenState extends State<SimpleVideoScreen> {
  late final SponsorHubPlayerController _playerController;

  @override
  void initState() {
    super.initState();
    _playerController = SponsorHubPlayerController(
      configuration: SponsorHubPlayerConfiguration(autoplay: true),
    );
  }

  @override
  void dispose() {
    _playerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SponsorHubPlayer(
      controller: _playerController,
      source: VideoSource.network(widget.videoUrl),
    );
  }
}
```

### Step 3: Use the Player With Ads (API-Driven)

Pass a unique `videoId` for each video in your app:

```dart
import 'package:flutter/material.dart';
import 'package:sponsorhub_video_player/sponsorhub_video_player.dart';

class VideoWithAdsScreen extends StatefulWidget {
  const VideoWithAdsScreen({
    super.key,
    required this.videoId,
    required this.videoUrl,
    required this.viewerId,
  });

  final String videoId;
  final String videoUrl;
  final String viewerId;

  @override
  State<VideoWithAdsScreen> createState() => _VideoWithAdsScreenState();
}

class _VideoWithAdsScreenState extends State<VideoWithAdsScreen> {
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
        apiBaseUrl: 'https://your-laravel-server.com',
        clientId: 'your_client_id',
        videoId: widget.videoId,
        viewerId: widget.viewerId,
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
          source: VideoSource.network(widget.videoUrl),
        ),
        const SizedBox(height: 12),
        SponsorHubCompanionAdView(adController: _adController),
      ],
    );
  }
}
```

---

## How It Connects to Your Ad Server

`SponsorHubAdController` automatically communicates with these REST endpoints on your `apiBaseUrl`:

| Purpose | Method | Endpoint |
|---|---|---|
| Create short-lived session token | `POST` | `/api/v1/ads/session` |
| Fetch ad manifest & schedule | `POST` | `/api/v1/ads/manifest` |
| Report impressions, clicks & skips | `POST` | `/api/v1/ads/events` |

No signing secrets are ever stored inside the Flutter app.

---

## Supported Ad Formats

| Format | Key | Description |
|---|---|---|
| Pre-roll | `pre_roll` | Plays before the main video starts |
| Mid-roll | `mid_roll` | Plays at configured intervals during playback |
| Post-roll | `post_roll` | Plays after the main video finishes |
| L-Shape | `l_shape` | Vertical + bottom dual creative overlay |
| Fullscreen | `fullscreen` | Fullscreen interstitial creative |
| Corner Logo | `corner_logo` | Branded watermark/logo overlay |
| Bottom Ticker | `bottom_ticker` | Sliding promotional text bar |
| Overlay Banner | `overlay_banner` | Banner displayed over the video |
| Companion | `companion` | Rendered outside player via `SponsorHubCompanionAdView` |
| Rewarded | `rewarded` | Server-verified non-skippable rewarded ad |

---

## Documentation

- [Player & Ad Architecture](doc/player-architecture.md)
- [Public API Reference](doc/flutter-public-api.md)
- [Engine Adapters & Compatibility](doc/engine-adapters.md)
- [Player Lifecycle](doc/player-lifecycle.md)