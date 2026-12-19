import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../core/player_controller.dart';
import '../../core/player_event.dart';
import '../../core/player_state.dart';
import '../../core/video_source.dart';
import '../../engine/video_engine.dart';
import '../../engine/video_engine_factory.dart';
import '../../engine/video_engine_state.dart';
import '../api/ad_api_client.dart';
import '../auth/ad_session_manager.dart';
import '../manifest/ad_manifest_repository.dart';
import '../models/ad_config.dart';
import '../models/ad_enums.dart';
import '../models/ad_item.dart';
import '../models/ad_manifest.dart';
import '../models/ad_playback_state.dart';
import '../reward/reward_coordinator.dart';
import '../scheduler/ad_scheduler.dart';
import '../tracking/ad_tracking_queue.dart';

/// Coordinates server-driven ad scheduling, linear/non-linear playback,
/// fallback recovery, and playback-integrity tracking with [SponsorHubPlayerController].
class SponsorHubAdController extends ChangeNotifier {
  SponsorHubAdController({
    required this.configuration,
    required SponsorHubPlayerController playerController,
    VideoEngineFactory? engineFactory,
    http.Client? httpClient,
    DateTime Function()? clock,
  })  : _playerController = playerController,
        _engineFactory = engineFactory ?? const VideoEngineFactory(),
        _clock = clock ?? (() => DateTime.now().toUtc()) {
    _apiClient = AdApiClient(
      configuration: configuration,
      httpClient: httpClient,
    );
    _sessionManager = AdSessionManager(
      apiClient: _apiClient,
      platform: _detectPlatform(),
      clock: _clock,
    );
    _manifestRepository = AdManifestRepository(
      apiClient: _apiClient,
      sessionManager: _sessionManager,
    );
    _trackingQueue = AdTrackingQueue(
      apiClient: _apiClient,
      sessionManager: _sessionManager,
      videoId: configuration.videoId,
      maxRetries: configuration.maxTrackingRetries,
      maxQueueSize: configuration.maxTrackingQueueSize,
      clock: _clock,
    );
    _rewardCoordinator = RewardCoordinator(trackingQueue: _trackingQueue);
    _playerSubscription = _playerController.events.listen(_onPlayerEvent);
  }

  final SponsorHubAdConfiguration configuration;
  final SponsorHubPlayerController _playerController;
  final VideoEngineFactory _engineFactory;
  final DateTime Function() _clock;

  late final AdApiClient _apiClient;
  late final AdSessionManager _sessionManager;
  late final AdManifestRepository _manifestRepository;
  late final AdTrackingQueue _trackingQueue;
  late final RewardCoordinator _rewardCoordinator;

  final StreamController<AdLifecycleEvent> _eventController =
      StreamController<AdLifecycleEvent>.broadcast();

  StreamSubscription<PlayerEvent>? _playerSubscription;
  StreamSubscription<VideoEngineSnapshot>? _adEngineSubscription;
  VideoEngine? _adEngine;
  Timer? _skipTimer;
  Timer? _linearImageTimer;

  AdEngineState _state = const AdEngineState();
  AdManifest? _manifest;
  AdScheduler? _scheduler;
  bool _disposed = false;
  bool _isTransitioningLinear = false;
  bool _shouldResumeContentAfterLinear = false;
  bool _enteredFullscreenForAd = false;
  bool _attemptedFallbackForCurrentAd = false;
  final Set<String> _recordedLinearSlotIds = <String>{};
  int _lastSentProgressSec = 0;

  AdEngineState get state => _state;
  AdManifest? get manifest => _manifest;
  Stream<AdLifecycleEvent> get events => _eventController.stream;
  SponsorHubPlayerController get playerController => _playerController;

  /// Fetches the ad manifest from Laravel and evaluates pre-roll if ready.
  Future<void> loadManifest({int videoDurationSeconds = 600}) async {
    if (_disposed || !configuration.enabled) return;

    _updateState(_state.copyWith(
        status: AdPlaybackStatus.loadingManifest, clearError: true));

    try {
      final platform = _detectPlatform();
      final engineName = VideoEngineFactory.resolveType(
                _playerController.configuration.engineType,
              ) ==
              VideoEngineType.mediaKit
          ? 'media_kit'
          : 'video_player';

      final manifest = await _manifestRepository.fetchManifest(
        videoDurationSeconds: videoDurationSeconds,
        platform: platform,
        engine: engineName,
        supportedCodecs: engineName == 'media_kit'
            ? const ['vp9', 'vp8', 'av1', 'h264']
            : const ['h264', 'vp9'],
      );

      if (_disposed) return;

      _manifest = manifest;
      _trackingQueue.setManifestToken(manifest.manifestToken);
      _scheduler = AdScheduler(
        manifest: manifest,
        suppressSkippedMidrolls: configuration.suppressSkippedMidrolls,
        clock: _clock,
      );

      final timeline = _scheduler!.timeline;
      _updateState(
        _state.copyWith(
          status: AdPlaybackStatus.idle,
          policy: manifest.policy,
          activeCornerLogo:
              manifest.policy.logoVisible ? timeline.cornerLogo : null,
          clearCornerLogo:
              !manifest.policy.logoVisible || timeline.cornerLogo == null,
          activeTickerAd: timeline.bottomTicker,
          clearTickerAd: timeline.bottomTicker == null,
          activeCompanionAd:
              timeline.companions.isNotEmpty ? timeline.companions.first : null,
          clearCompanionAd: timeline.companions.isEmpty,
        ),
      );

      if (_scheduler!.hasPendingPreRoll) {
        final preRoll = _scheduler!.takePreRoll();
        if (preRoll != null) {
          await _startLinearAd(preRoll,
              resumeContentAfter: _playerController.configuration.autoplay);
        }
      }
    } catch (error) {
      if (_disposed) return;
      _updateState(
        _state.copyWith(
          status: AdPlaybackStatus.idle,
          lastErrorMessage: error.toString(),
        ),
      );
    }
  }

  /// Manually triggers a specific ad format from the loaded manifest (useful for previews and demos).
  Future<bool> triggerAdFormat(AdFormat format) async {
    if (_disposed) return false;
    final manifest = _manifest;
    if (manifest == null) return false;
    AdItem? match;
    for (final item in manifest.ads) {
      if (item.adFormat == format) {
        match = item;
        break;
      }
    }
    if (match == null) return false;
    if (_state.isLinearAdActive) {
      await skipActiveAd();
    }
    dismissActiveOverlay();
    if (format == AdFormat.lShape || format == AdFormat.overlayBanner) {
      _updateState(
        _state.copyWith(
          status: AdPlaybackStatus.adPlaying,
          activeOverlayAd: match,
        ),
      );
      _trackingQueue.enqueue(
        ad: match,
        eventType: AdEventType.impression,
        playbackPositionSeconds: _playerController.state.position.inSeconds,
      );
      unawaited(_trackingQueue.flush());
      return true;
    }
    if (format == AdFormat.cornerLogo) {
      _updateState(_state.copyWith(activeCornerLogo: match));
      return true;
    }
    if (format == AdFormat.bottomTicker) {
      _updateState(_state.copyWith(activeTickerAd: match));
      return true;
    }
    if (format == AdFormat.rewarded) {
      unawaited(showRewardedAd(match));
      return true;
    }
    final shouldResume = _playerController.state.isPlaying;
    await _startLinearAd(match, resumeContentAfter: shouldResume);
    return true;
  }

  /// Launches a user-initiated rewarded ad and returns the server-confirmed [RewardStatus].
  Future<RewardStatus> showRewardedAd([AdItem? explicitAd]) async {
    if (_disposed || _scheduler == null) return RewardStatus.rejected;
    final ad = explicitAd ??
        (_scheduler!.timeline.rewardedAds.isNotEmpty
            ? _scheduler!.timeline.rewardedAds.first
            : null);
    if (ad == null) return RewardStatus.rejected;

    final wasPlaying = _playerController.state.isPlaying;
    await _startLinearAd(ad, resumeContentAfter: wasPlaying);

    // Wait for verification completion or return current status
    return _state.rewardStatus;
  }

  /// Skips the active linear ad if `canSkip` is true.
  /// Resumes or starts a paused linear ad (for example after browser autoplay block).
  Future<void> resumeActiveAd() async {
    final ad = _state.activeLinearAd;
    final engine = _adEngine;
    if (_disposed || ad == null || engine == null) return;
    if (_state.status != AdPlaybackStatus.adPaused) return;

    try {
      await engine.play();
      if (_disposed || _state.activeLinearAd?.slotId != ad.slotId) return;
      _recordLinearImpression(ad);
      if (_skipTimer == null || !_skipTimer!.isActive) {
        _startSkipTimer(ad);
      }
      _updateState(_state.copyWith(status: AdPlaybackStatus.adPlaying));
    } catch (error) {
      await _onLinearEngineError(ad, error.toString());
    }
  }

  /// Pauses the currently playing linear video ad.
  Future<void> pauseActiveAd() async {
    final engine = _adEngine;
    if (_disposed || engine == null) return;
    if (_state.status != AdPlaybackStatus.adPlaying) return;
    await engine.pause();
    if (_disposed) return;
    _updateState(_state.copyWith(status: AdPlaybackStatus.adPaused));
  }

  Future<void> skipActiveAd() async {
    final ad = _state.activeLinearAd;
    if (_disposed || ad == null || !_state.canSkip) return;
    if (ad.adFormat == AdFormat.rewarded) return;

    _trackingQueue.enqueue(
      ad: ad,
      eventType: AdEventType.skip,
      playbackPositionSeconds: _state.adPosition.inSeconds,
    );
    _emitEvent(AdSkippedEvent(timestamp: _clock(), ad: ad));
    await _finishLinearAd(AdPlaybackStatus.adSkipped);
  }

  /// Dismisses the active non-linear overlay (`l_shape` or `overlay_banner`).
  void dismissActiveOverlay() {
    if (_disposed || _state.activeOverlayAd == null) return;
    _scheduler?.notifyOverlayAdEnded();
    _updateState(_state.copyWith(clearOverlayAd: true));
  }

  /// Records a click and opens `ad.clickUrl` safely in an external browser if HTTPS/HTTP.
  Future<void> handleAdClick(AdItem ad) async {
    if (_disposed) return;
    _trackingQueue.enqueue(
      ad: ad,
      eventType: AdEventType.click,
      playbackPositionSeconds: _state.isLinearAdActive
          ? _state.adPosition.inSeconds
          : _playerController.state.position.inSeconds,
    );
    _emitEvent(AdClickedEvent(timestamp: _clock(), ad: ad));
    unawaited(_trackingQueue.flush());

    final url = ad.clickUrl;
    if (url != null) {
      final uri = Uri.tryParse(url);
      if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
        try {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } catch (_) {
          // Ignore platform launcher failures in headless/unsupported environments
        }
      }
    }
  }

  Widget buildLinearAdView(BuildContext context,
      {BoxFit fit = BoxFit.contain}) {
    final engine = _adEngine;
    if (engine == null || _disposed) return const SizedBox.shrink();
    return engine.buildView(context, fit: fit);
  }

  void _onPlayerEvent(PlayerEvent event) {
    if (_disposed || !configuration.enabled) return;

    if (event is PlayerInitializedEvent) {
      if (_manifest == null) {
        unawaited(loadManifest(videoDurationSeconds: event.duration.inSeconds));
      }
      return;
    }

    if (_isTransitioningLinear || _state.isLinearAdActive) {
      return;
    }

    final scheduler = _scheduler;
    if (scheduler == null) return;

    if (event is PlayerSeekEvent) {
      final crossed = scheduler.evaluateLinearAt(event.to, isSeeking: true);
      if (crossed != null) {
        unawaited(_startLinearAd(crossed,
            resumeContentAfter: _playerController.state.isPlaying));
      }
      return;
    }

    if (event is PlayerPositionChangedEvent) {
      if (!_playerController.state.isPlaying) return;

      final dueLinear = scheduler.evaluateLinearAt(event.position);
      if (dueLinear != null) {
        unawaited(_startLinearAd(dueLinear, resumeContentAfter: true));
        return;
      }

      final dueOverlay = scheduler.evaluateOverlayAt(
        event.position,
        hasActiveOverlay: _state.activeOverlayAd != null,
      );
      if (dueOverlay != null) {
        _trackingQueue.enqueue(
          ad: dueOverlay,
          eventType: AdEventType.impression,
          playbackPositionSeconds: event.position.inSeconds,
        );
        unawaited(_trackingQueue.flush());
        _updateState(_state.copyWith(activeOverlayAd: dueOverlay));
        _emitEvent(AdStartedEvent(timestamp: _clock(), ad: dueOverlay));
      }
      return;
    }

    if (event is PlayerCompletedEvent) {
      final postRoll = scheduler.takePostRoll();
      if (postRoll != null) {
        unawaited(_startLinearAd(postRoll, resumeContentAfter: false));
      } else {
        unawaited(_trackingQueue.flush());
      }
    }
  }

  Future<void> _startLinearAd(AdItem ad,
      {required bool resumeContentAfter}) async {
    if (_disposed || _isTransitioningLinear) return;
    _isTransitioningLinear = true;
    _shouldResumeContentAfterLinear = resumeContentAfter;
    _attemptedFallbackForCurrentAd = false;
    _lastSentProgressSec = 0;

    if (_playerController.state.isPlaying) {
      await _playerController.pause();
    }

    // Fullscreen ads fill 100% of the player viewport via LinearAdOverlay
    // without forcibly pushing a monitor-wide fullscreen route.

    final skipAfter =
        ad.adFormat == AdFormat.rewarded ? 0 : ad.skipAfterSeconds;
    _updateState(
      _state.copyWith(
        status: AdPlaybackStatus.adLoading,
        activeLinearAd: ad,
        clearOverlayAd: true,
        adPosition: Duration.zero,
        adDuration: Duration(seconds: ad.durationSeconds ?? 0),
        canSkip: ad.adFormat != AdFormat.rewarded && skipAfter <= 0,
        secondsUntilSkip: skipAfter,
        rewardStatus: ad.adFormat == AdFormat.rewarded
            ? RewardStatus.inProgress
            : _state.rewardStatus,
        clearError: true,
      ),
    );

    if (ad.creativeType == CreativeType.video) {
      await _startLinearVideoEngine(ad, useFallback: false);
    } else {
      // Timed non-video fullscreen/rewarded creative (image/html)
      _recordLinearImpression(ad);
      _startSkipTimer(ad);
      final displaySec =
          ad.durationSeconds ?? _state.policy.fullscreenDurationSeconds;
      _updateState(_state.copyWith(status: AdPlaybackStatus.adPlaying));
      _linearImageTimer?.cancel();
      _linearImageTimer = Timer(Duration(seconds: displaySec), () {
        unawaited(_onLinearAdCompleted(ad));
      });
    }

    _isTransitioningLinear = false;
  }

  Future<void> _startLinearVideoEngine(AdItem ad,
      {required bool useFallback}) async {
    final url = useFallback ? ad.fallbackMediaUrl : ad.mediaUrl;
    if (url == null || url.isEmpty) {
      await _handleLinearAdFailure(ad, 'No playable media URL for ad.');
      return;
    }

    try {
      await _disposeAdEngineOnly();
      if (_disposed) return;

      var initCompleted = false;
      final engine =
          _engineFactory.create(_playerController.configuration.engineType);
      _adEngine = engine;
      _adEngineSubscription = engine.stateStream.listen((snapshot) {
        if (!initCompleted) return;
        if (_disposed || _state.activeLinearAd?.slotId != ad.slotId) return;

        if (snapshot.error != null) {
          unawaited(_onLinearEngineError(ad, snapshot.error!.message));
          return;
        }

        _updateState(
          _state.copyWith(
            adPosition: snapshot.position,
            adDuration: snapshot.duration > Duration.zero
                ? snapshot.duration
                : _state.adDuration,
          ),
        );

        if (ad.adFormat == AdFormat.rewarded && snapshot.isPlaying) {
          _rewardCoordinator.onProgress(ad, snapshot.position);
          _lastSentProgressSec = snapshot.position.inSeconds;
        }

        if (snapshot.isCompleted) {
          unawaited(_onLinearAdCompleted(ad));
        }
      });

      await engine.initialize(
        VideoSource.network(url),
        volume: _playerController.state.volume,
      );
      initCompleted = true;
      if (_disposed) return;

      try {
        await engine.play();
        if (_disposed || _state.activeLinearAd?.slotId != ad.slotId) return;
        _recordLinearImpression(ad);
        _startSkipTimer(ad);
        _updateState(_state.copyWith(status: AdPlaybackStatus.adPlaying));
      } catch (playError) {
        final msg = playError.toString().toLowerCase();
        if (msg.contains('notallowederror') ||
            msg.contains('interact') ||
            msg.contains('autoplay')) {
          _updateState(_state.copyWith(status: AdPlaybackStatus.adPaused));
        } else {
          rethrow;
        }
      }
    } catch (error) {
      await _onLinearEngineError(ad, error.toString());
    }
  }

  void _recordLinearImpression(AdItem ad) {
    if (!_recordedLinearSlotIds.add(ad.slotId)) return;
    if (ad.adFormat == AdFormat.rewarded) {
      _rewardCoordinator.startOpportunity(ad);
    } else {
      _trackingQueue.enqueue(
        ad: ad,
        eventType: AdEventType.impression,
        playbackPositionSeconds: 0,
      );
    }
    unawaited(_trackingQueue.flush());
    _emitEvent(AdStartedEvent(timestamp: _clock(), ad: ad));
  }

  void _startSkipTimer(AdItem ad) {
    _skipTimer?.cancel();
    if (ad.adFormat == AdFormat.rewarded || ad.skipAfterSeconds <= 0) return;

    _skipTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_disposed || _state.activeLinearAd?.slotId != ad.slotId) {
        timer.cancel();
        return;
      }
      final next = _state.secondsUntilSkip - 1;
      if (next <= 0) {
        timer.cancel();
        _updateState(_state.copyWith(canSkip: true, secondsUntilSkip: 0));
      } else {
        _updateState(_state.copyWith(secondsUntilSkip: next));
      }
    });
  }

  Future<void> _onLinearEngineError(AdItem ad, String reason) async {
    if (!_attemptedFallbackForCurrentAd &&
        ad.fallbackMediaUrl != null &&
        ad.fallbackMediaUrl!.isNotEmpty) {
      _attemptedFallbackForCurrentAd = true;
      await _startLinearVideoEngine(ad, useFallback: true);
      return;
    }

    await _handleLinearAdFailure(ad, reason);
  }

  Future<void> _handleLinearAdFailure(AdItem ad, String reason) async {
    _trackingQueue.enqueue(
      ad: ad,
      eventType: AdEventType.error,
      metadata: {'reason': reason},
    );
    unawaited(_trackingQueue.flush());

    if (ad.adFormat == AdFormat.rewarded) {
      _rewardCoordinator.reset();
      _updateState(_state.copyWith(rewardStatus: RewardStatus.rejected));
      _emitEvent(
        RewardStatusUpdatedEvent(
          timestamp: _clock(),
          ad: ad,
          status: RewardStatus.rejected,
        ),
      );
    }

    _emitEvent(AdFailedEvent(timestamp: _clock(), ad: ad, reason: reason));
    await _finishLinearAd(AdPlaybackStatus.adFailed, errorMessage: reason);
  }

  Future<void> _onLinearAdCompleted(AdItem ad) async {
    if (_disposed || _state.activeLinearAd?.slotId != ad.slotId) return;

    if (ad.adFormat == AdFormat.rewarded) {
      _updateState(_state.copyWith(rewardStatus: RewardStatus.verifying));
      final finalPos = _state.adDuration > Duration.zero
          ? _state.adDuration
          : Duration(seconds: ad.durationSeconds ?? _lastSentProgressSec);
      final rewardStatus =
          await _rewardCoordinator.completeAndVerify(ad, finalPos);
      if (_disposed) return;

      _updateState(_state.copyWith(rewardStatus: rewardStatus));
      _emitEvent(
        RewardStatusUpdatedEvent(
          timestamp: _clock(),
          ad: ad,
          status: rewardStatus,
        ),
      );
    } else {
      _trackingQueue.enqueue(
        ad: ad,
        eventType: AdEventType.complete,
        playbackPositionSeconds: _state.adDuration.inSeconds,
      );
    }

    _emitEvent(AdCompletedEvent(timestamp: _clock(), ad: ad));
    await _finishLinearAd(AdPlaybackStatus.adCompleted);
  }

  Future<void> _finishLinearAd(
    AdPlaybackStatus terminalStatus, {
    String? errorMessage,
  }) async {
    _skipTimer?.cancel();
    _linearImageTimer?.cancel();
    await _disposeAdEngineOnly();
    if (_disposed) return;

    if (_enteredFullscreenForAd) {
      _enteredFullscreenForAd = false;
      _playerController.exitFullscreen();
    }
    _scheduler?.notifyLinearAdEnded();
    unawaited(_trackingQueue.flush());

    _updateState(
      _state.copyWith(
        status: terminalStatus,
        clearLinearAd: true,
        canSkip: false,
        secondsUntilSkip: 0,
        lastErrorMessage: errorMessage,
      ),
    );

    if (_shouldResumeContentAfterLinear &&
        _playerController.state.status != PlayerStatus.completed) {
      await _playerController.play();
      _emitEvent(ContentResumedEvent(timestamp: _clock()));
    }
  }

  String _detectPlatform() {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      _ => 'android',
    };
  }

  void _updateState(AdEngineState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  void _emitEvent(AdLifecycleEvent event) {
    if (!_eventController.isClosed) {
      _eventController.add(event);
    }
  }

  Future<void> _disposeAdEngineOnly() async {
    await _adEngineSubscription?.cancel();
    _adEngineSubscription = null;
    final engine = _adEngine;
    _adEngine = null;
    if (engine != null) {
      await engine.dispose();
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _skipTimer?.cancel();
    _linearImageTimer?.cancel();
    unawaited(_playerSubscription?.cancel());
    unawaited(_disposeAdEngineOnly());
    _trackingQueue.dispose();
    _apiClient.dispose();
    unawaited(_eventController.close());
    super.dispose();
  }
}
