# Platform Compatibility, Engine Evaluation & WEBM Strategy (Revised)

## 1. Actual WEBM Playback Compatibility (Android, iOS, Flutter Web)

A `.webm` file is a container format that typically carries **VP8**, **VP9**, or **AV1** video with **Vorbis** or **Opus** audio. Native OS support differs sharply:

| Platform | VP8 (WebM) | VP9 (WebM) | AV1 (WebM) | Audio (Opus / Vorbis) | Real-World Behaviour |
| --- | --- | --- | --- | --- | --- |
| **Android** (ExoPlayer / Media3) | Yes (API 16+) | Yes (API 21+) | Yes (API 29+ SW/HW) | Yes (Vorbis API 16+, Opus API 21+) | Reliable across modern Android devices |
| **iOS** (Native `AVPlayer`) | **No** | **No** | **No** | **No** (Opus only in CAF/MP4, not WebM container) | `AVPlayer` rejects `.webm` URLs outright |
| **Flutter Web** (Chrome / Edge / Firefox) | Yes | Yes | Yes (modern builds) | Yes | Full HTML5 `<video>` support |
| **Flutter Web** (Safari macOS / iOS) | Limited / No | Partial (macOS 14+/iOS 17+ MSE/WebM, inconsistent in `<video src="...webm">`) | Hardware-dependent (Apple Silicon / iPhone 15 Pro+) | Opus supported in newer Safari | Direct `.webm` URLs in `<video>` frequently fail on older Safari/iOS |

---

## 2. Separate Evaluation of Flutter Video Engines

### 2.1 `media_kit` (`package:media_kit` + `media_kit_video` + `media_kit_libs_video`)
- **How it works**: Wraps `libmpv` / `FFmpeg` on Android, iOS, macOS, Windows, and Linux; delegates to HTML5 `<video>` on Flutter Web.
- **Pros**:
  - Plays `.webm` (VP8, VP9, AV1, Opus, Vorbis) natively on **both Android and iOS** without needing MP4 transcoding.
  - Supports HTTP `206` Range requests, custom HTTP headers (for Bearer/Session tokens if ever needed), and hardware acceleration.
  - Consistent API across mobile and desktop.
- **Cons**:
  - Increases compiled app size by **~15–25 MB per ABI** (Android) and **~20 MB** (iOS) due to bundled `libmpv`/FFmpeg binaries.
  - On Flutter Web, it still relies on the browser's `<video>` element, so Safari WebM limitations still apply.
  - FFmpeg build flags must be checked for LGPL compliance (default `media_kit_libs_video` uses LGPL-compatible builds).

### 2.2 `video_player` (Official Flutter Plugin)
- **How it works**: Wraps **Media3/ExoPlayer** on Android, **AVPlayer** on iOS/macOS, and **HTML5 `<video>`** on Web.
- **Pros**:
  - Tiny binary size overhead (~1–2 MB).
  - First-party maintained by the Flutter team; deep OS power/DRM/hardware integration.
- **Cons**:
  - **Fails on `.webm` on iOS** because `AVPlayer` does not support WebM containers.
  - Fails on `.webm` in Safari on Web.
  - Cannot play `.webm` on iOS unless the server provides an MP4 (H.264/AAC) fallback.

---

## 3. Graceful Fallback Strategy (Codec & Engine)

Because `sponsorhub_video_player` abstracts playback behind `PlayerEngine`, host apps can choose `MediaKitPlayerEngine` (recommended for universal WEBM) or `VideoPlayerEngine` (minimal binary size). Both use the same 3-step fallback chain:

1. **Capability Negotiation**:
   - Flutter sends `platform` (`android | ios | web`), `engine` (`media_kit | video_player`), and `supported_codecs` in `POST /api/v1/ads/manifest`.
2. **Primary + Fallback URLs in Manifest**:
   - Laravel returns `media_url` (primary, e.g. `.webm`) and `fallback_media_url` (optional H.264/AAC `.mp4`) when uploaded or transcoded.
   - If the client is `ios` with `video_player` or `web` (Safari), Flutter proactively selects `fallback_media_url` if present—avoiding a wasted failed network request.
3. **Runtime Error Fallback**:
   - If `media_url` fails to initialize or throws a codec/decode error at runtime, the SDK automatically retries once with `fallback_media_url`.
   - If no fallback exists (or fallback also fails), the SDK logs an `error` tracking event and **immediately skips the ad** so the user's main video never freezes on an error screen.

---

## 4. HTML Ad Rendering & Fullscreen Compatibility

- **Android / iOS**: `webview_flutter` (`webview_flutter_android`, `webview_flutter_wkwebview`) with JS channels disabled and `NavigationDelegate` lockdown.
- **Web**: `<iframe sandbox="allow-scripts allow-popups">` (without `allow-same-origin`).
- **Fullscreen**: Mobile uses `SystemChrome` orientation + immersive UI; Web uses browser Fullscreen API. All overlay ads (`l_shape`, `corner_logo`, `bottom_ticker`, `overlay_banner`) live inside the player's `Stack` so they remain visible in fullscreen.

## 5. Minimum Supported Versions
- **Laravel Package**: PHP `>= 8.2`, Laravel `10.x | 11.x | 12.x`
- **Flutter SDK**: Dart `>= 3.3.0`, Flutter `>= 3.19.0`, Android `minSdk >= 21`, iOS `>= 13.0`