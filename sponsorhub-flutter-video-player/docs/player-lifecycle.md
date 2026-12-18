# Player Lifecycle Behavior

## App Lifecycle (`PlayerLifecycleObserver`)
- **`paused` / `inactive` / `hidden` / `detached`**: Pauses active playback when `pauseOnBackground` is `true` (default).
- **`resumed`**: Does **not** auto-resume playback by default (`resumeOnForeground == false`), avoiding unexpected audio/video playback when returning to the app.

## Widget Removal & Disposal
- `SponsorHubPlayer.dispose()` cancels auto-hide timers, detaches `PlayerLifecycleObserver`, and removes its controller listener.
- `SponsorHubPlayerController.dispose()` cancels all engine stream subscriptions, disposes the underlying `VideoEngine`, closes `events`, and transitions `status` to `PlayerStatus.disposed`. Post-disposal calls to `play()`, `pause()`, `seekTo()`, etc. safely no-op; `initialize()` throws `PlayerErrorCode.disposedControllerAccess`.

## Known Limitations (Phase 4)
- Native `media_kit` and `video_player` platform channels cannot execute inside headless `flutter test` on Windows without a connected device/emulator; unit and widget tests verify behavior against a `FakeVideoEngine`.