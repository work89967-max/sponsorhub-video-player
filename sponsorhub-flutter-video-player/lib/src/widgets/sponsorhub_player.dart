import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ads/lifecycle/ad_controller.dart';
import '../ads/models/ad_enums.dart';
import '../ads/models/ad_playback_state.dart';
import '../ads/widgets/bottom_ticker_overlay.dart';
import '../ads/widgets/corner_logo_overlay.dart';
import '../ads/widgets/l_shape_ad_overlay.dart';
import '../ads/widgets/linear_ad_overlay.dart';
import '../ads/widgets/overlay_banner_view.dart';
import '../core/player_controller.dart';
import '../core/player_error.dart';
import '../core/player_state.dart';
import '../core/video_source.dart';
import '../lifecycle/player_lifecycle_observer.dart';
import 'player_controls.dart';
import 'player_error_view.dart';
import 'player_fullscreen.dart';
import 'player_loading.dart';
import 'player_surface.dart';

typedef PlayerErrorWidgetBuilder = Widget Function(
  BuildContext context,
  PlayerError error,
  VoidCallback onRetry,
);

/// Main public SponsorHub video player widget with responsive YouTube-style controls,
/// keyboard shortcuts, double-tap seeking, optional captions/skip-intro, and
/// server-driven advertisement integration.
class SponsorHubPlayer extends StatefulWidget {
  const SponsorHubPlayer({
    super.key,
    required this.controller,
    this.source,
    this.adController,
    this.loadingBuilder,
    this.errorBuilder,
    this.availableQualities = const <String>[],
    this.selectedQuality,
    this.onQualitySelected,
    this.subtitlesAvailable = false,
    this.subtitlesEnabled = false,
    this.activeSubtitleText,
    this.onToggleSubtitles,
    this.onTogglePictureInPicture,
    this.autoplayEnabled = false,
    this.onToggleAutoplay,
    this.introSkipStart,
    this.introSkipEnd,
  });

  final SponsorHubPlayerController controller;
  final VideoSource? source;
  final SponsorHubAdController? adController;
  final WidgetBuilder? loadingBuilder;
  final PlayerErrorWidgetBuilder? errorBuilder;
  final List<String> availableQualities;
  final String? selectedQuality;
  final ValueChanged<String>? onQualitySelected;
  final bool subtitlesAvailable;
  final bool subtitlesEnabled;
  final String? activeSubtitleText;
  final VoidCallback? onToggleSubtitles;
  final VoidCallback? onTogglePictureInPicture;
  final bool autoplayEnabled;
  final VoidCallback? onToggleAutoplay;
  final Duration? introSkipStart;
  final Duration? introSkipEnd;

  @override
  State<SponsorHubPlayer> createState() => _SponsorHubPlayerState();
}

class _SponsorHubPlayerState extends State<SponsorHubPlayer> {
  late PlayerLifecycleObserver _lifecycleObserver;
  final FocusNode _focusNode = FocusNode(debugLabel: 'SponsorHubPlayer');
  Timer? _hideTimer;
  Timer? _doubleTapFeedbackTimer;
  int? _doubleTapSeekDelta;
  DateTime? _lastSurfaceTapAt;
  bool _controlsVisible = true;
  bool _isFullscreenRouteOpen = false;

  @override
  void initState() {
    super.initState();
    _controlsVisible = widget.controller.configuration.showControls;
    _lifecycleObserver = PlayerLifecycleObserver(controller: widget.controller)
      ..attach();
    widget.controller.addListener(_onControllerChanged);

    if (widget.source != null &&
        widget.controller.state.status == PlayerStatus.uninitialized) {
      unawaited(widget.controller.initialize(widget.source!));
    }
    _scheduleAutoHideIfNeeded();
  }

  @override
  void didUpdateWidget(covariant SponsorHubPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _lifecycleObserver.detach();
      _lifecycleObserver =
          PlayerLifecycleObserver(controller: widget.controller)..attach();
      widget.controller.addListener(_onControllerChanged);
    }

    if (widget.source != null &&
        widget.source != oldWidget.source &&
        !widget.controller.state.isDisposed) {
      unawaited(widget.controller.initialize(widget.source!));
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    final state = widget.controller.state;

    if (state.status == PlayerStatus.paused ||
        state.status == PlayerStatus.buffering ||
        state.status == PlayerStatus.completed) {
      _hideTimer?.cancel();
      if (widget.controller.configuration.showControls && !_controlsVisible) {
        setState(() => _controlsVisible = true);
      }
    } else if (state.status == PlayerStatus.playing) {
      _scheduleAutoHideIfNeeded();
    }

    if (state.isFullscreen && !_isFullscreenRouteOpen) {
      _openFullscreenRoute();
    } else if (!state.isFullscreen && _isFullscreenRouteOpen) {
      Navigator.of(context, rootNavigator: true).maybePop();
    }
  }

  void _openFullscreenRoute() {
    _isFullscreenRouteOpen = true;
    unawaited(
      PlayerFullscreen.push(
        context,
        builder: (_) => _buildPlayerBody(isFullscreenView: true),
        onExit: () {
          _isFullscreenRouteOpen = false;
          if (!widget.controller.state.isDisposed) {
            widget.controller.exitFullscreen();
          }
        },
      ),
    );
  }

  void _scheduleAutoHideIfNeeded() {
    _hideTimer?.cancel();
    final config = widget.controller.configuration;
    final status = widget.controller.state.status;
    if (!config.showControls ||
        !config.controlsAutoHide ||
        status != PlayerStatus.playing) {
      return;
    }

    _hideTimer = Timer(config.controlsAutoHideDuration, () {
      if (!mounted) return;
      if (widget.controller.state.status == PlayerStatus.playing) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _handleSurfaceTapUp(TapUpDetails details, double width) {
    final now = DateTime.now();
    final prev = _lastSurfaceTapAt;
    _lastSurfaceTapAt = now;

    if (prev != null &&
        now.difference(prev) <= const Duration(milliseconds: 300) &&
        widget.controller.configuration.allowSeeking &&
        width > 0) {
      _lastSurfaceTapAt = null;
      final dx = details.localPosition.dx;
      if (dx < width * 0.4) {
        _triggerDoubleTapSeek(-10);
        return;
      }
      if (dx > width * 0.6) {
        _triggerDoubleTapSeek(10);
        return;
      }
    }

    if (!widget.controller.configuration.showControls) return;
    _focusNode.requestFocus();
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) {
      _scheduleAutoHideIfNeeded();
    } else {
      _hideTimer?.cancel();
    }
  }

  void _triggerDoubleTapSeek(int deltaSeconds) {
    _handleInteraction();
    final state = widget.controller.state;
    final next = state.position + Duration(seconds: deltaSeconds);
    final clamped = next < Duration.zero
        ? Duration.zero
        : (state.duration > Duration.zero && next > state.duration
            ? state.duration
            : next);
    unawaited(widget.controller.seekTo(clamped));
    _doubleTapFeedbackTimer?.cancel();
    if (mounted) {
      setState(() => _doubleTapSeekDelta = deltaSeconds);
    }
    _doubleTapFeedbackTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) {
        setState(() => _doubleTapSeekDelta = null);
      }
    });
  }

  void _handleInteraction() {
    if (!widget.controller.configuration.showControls) return;
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _scheduleAutoHideIfNeeded();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final adState = widget.adController?.state;
    if (adState?.isLinearAdActive == true) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final state = widget.controller.state;
    final config = widget.controller.configuration;

    if (key == LogicalKeyboardKey.space || key == LogicalKeyboardKey.keyK) {
      _handleInteraction();
      unawaited(widget.controller.togglePlayPause());
      return KeyEventResult.handled;
    }
    if (config.allowSeeking &&
        (key == LogicalKeyboardKey.arrowLeft ||
            key == LogicalKeyboardKey.keyJ)) {
      _handleInteraction();
      final next = state.position - const Duration(seconds: 10);
      unawaited(
        widget.controller.seekTo(next < Duration.zero ? Duration.zero : next),
      );
      return KeyEventResult.handled;
    }
    if (config.allowSeeking &&
        (key == LogicalKeyboardKey.arrowRight ||
            key == LogicalKeyboardKey.keyL)) {
      _handleInteraction();
      final next = state.position + const Duration(seconds: 10);
      final clamped =
          state.duration > Duration.zero && next > state.duration
              ? state.duration
              : next;
      unawaited(widget.controller.seekTo(clamped));
      return KeyEventResult.handled;
    }
    if (config.allowVolumeControl && key == LogicalKeyboardKey.arrowUp) {
      _handleInteraction();
      unawaited(
        widget.controller.setVolume((state.volume + 0.1).clamp(0.0, 1.0)),
      );
      return KeyEventResult.handled;
    }
    if (config.allowVolumeControl && key == LogicalKeyboardKey.arrowDown) {
      _handleInteraction();
      unawaited(
        widget.controller.setVolume((state.volume - 0.1).clamp(0.0, 1.0)),
      );
      return KeyEventResult.handled;
    }
    if (config.allowVolumeControl && key == LogicalKeyboardKey.keyM) {
      _handleInteraction();
      unawaited(widget.controller.setVolume(state.volume > 0 ? 0.0 : 1.0));
      return KeyEventResult.handled;
    }
    if (config.allowFullscreen && key == LogicalKeyboardKey.keyF) {
      _handleInteraction();
      widget.controller.toggleFullscreen();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.escape && state.isFullscreen) {
      widget.controller.exitFullscreen();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyC &&
        widget.subtitlesAvailable &&
        widget.onToggleSubtitles != null) {
      _handleInteraction();
      widget.onToggleSubtitles?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final state = widget.controller.state;
        final ratio = state.aspectRatio ??
            widget.controller.configuration.aspectRatio ??
            (16 / 9);

        return Focus(
          focusNode: _focusNode,
          onKeyEvent: _handleKeyEvent,
          child: AspectRatio(
            aspectRatio: ratio,
            child: _buildPlayerBody(isFullscreenView: false),
          ),
        );
      },
    );
  }

  Widget _buildPlayerBody({required bool isFullscreenView}) {
    final listenable = widget.adController != null
        ? Listenable.merge([widget.controller, widget.adController!])
        : widget.controller;

    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final state = widget.controller.state;
        final adController = widget.adController;
        final adState = adController?.state ?? const AdEngineState();
        final isLinearAdActive = adState.isLinearAdActive;
        final showControls =
            widget.controller.configuration.showControls && !isLinearAdActive;
        final controlsCurrentlyVisible = _controlsVisible ||
            state.status == PlayerStatus.paused ||
            state.status == PlayerStatus.buffering ||
            state.status == PlayerStatus.completed;
        final isLoading = !isLinearAdActive &&
            (state.status == PlayerStatus.initializing ||
                state.status == PlayerStatus.buffering);
        final isActivePlayback = state.isPlaying &&
            !isLinearAdActive &&
            state.status != PlayerStatus.buffering;

        final showIntroSkip = !isLinearAdActive &&
            widget.controller.configuration.allowSeeking &&
            widget.introSkipStart != null &&
            widget.introSkipEnd != null &&
            state.position >= widget.introSkipStart! &&
            state.position < widget.introSkipEnd!;

        final Widget mainVideoSurface = Stack(
          fit: StackFit.expand,
          children: [
            PlayerSurface(
              key: const ValueKey('sponsorhub_player_surface'),
              controller: widget.controller,
            ),
            if (isLoading)
              widget.loadingBuilder?.call(context) ?? const PlayerLoading(),
            if (!isLinearAdActive && state.hasError && state.error != null)
              widget.errorBuilder?.call(
                    context,
                    state.error!,
                    () => unawaited(widget.controller.retry()),
                  ) ??
                  PlayerErrorView(
                    error: state.error!,
                    onRetry: () => unawaited(widget.controller.retry()),
                  ),
          ],
        );

        final hasLShape = adController != null &&
            !isLinearAdActive &&
            adState.activeOverlayAd?.adFormat == AdFormat.lShape;

        final lShapeAd = hasLShape ? adState.activeOverlayAd : null;
        final lSide = lShapeAd?.metadata['side'] as String? ?? 'left';
        final lSideRatio =
            ((lShapeAd?.metadata['side_bar_width_ratio'] as num?)?.toDouble() ??
                    0.22)
                .clamp(0.16, 0.30);
        final lBottomRatio =
            ((lShapeAd?.metadata['bottom_bar_height_ratio'] as num?)
                        ?.toDouble() ??
                    0.18)
                .clamp(0.13, 0.24);

        return LayoutBuilder(
          builder: (context, constraints) {
            final sideInset =
                hasLShape ? constraints.maxWidth * lSideRatio : 0.0;
            final bottomInset =
                hasLShape ? constraints.maxHeight * lBottomRatio : 0.0;

            return MouseRegion(
              onHover: isLinearAdActive ? null : (_) => _handleInteraction(),
              onExit: isLinearAdActive
                  ? null
                  : (_) {
                      if (widget.controller.state.status ==
                              PlayerStatus.playing &&
                          _controlsVisible &&
                          mounted) {
                        _hideTimer?.cancel();
                        setState(() => _controlsVisible = false);
                      }
                    },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: isLinearAdActive
                    ? null
                    : (details) => _handleSurfaceTapUp(
                          details,
                          constraints.maxWidth,
                        ),
                child: Stack(
                fit: StackFit.expand,
                children: [
                  hasLShape
                      ? LShapeAdOverlay(
                          key: const ValueKey('sponsorhub_l_shape_bg'),
                          adController: adController,
                          ad: lShapeAd!,
                          isActivePlayback: isActivePlayback,
                          videoChild: const SizedBox.shrink(),
                        )
                      : const SizedBox.shrink(
                          key: ValueKey('sponsorhub_l_shape_empty'),
                        ),
                  Positioned(
                    key: const ValueKey('sponsorhub_main_video_slot'),
                    top: 0,
                    left: hasLShape && lSide == 'left' ? sideInset : 0,
                    right: hasLShape && lSide != 'left' ? sideInset : 0,
                    bottom: bottomInset,
                    child: ClipRect(child: mainVideoSurface),
                  ),
                  if (widget.subtitlesEnabled &&
                      widget.activeSubtitleText != null &&
                      widget.activeSubtitleText!.isNotEmpty &&
                      !isLinearAdActive)
                    Positioned(
                      left: 24,
                      right: 24,
                      bottom: showControls && controlsCurrentlyVisible ? 72 : 20,
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            key: const Key('sponsorhub_subtitle_overlay'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xCC000000),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              widget.activeSubtitleText!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (showIntroSkip)
                    Positioned(
                      right: 16,
                      bottom: showControls && controlsCurrentlyVisible ? 74 : 24,
                      child: FilledButton.tonal(
                        key: const Key('sponsorhub_skip_intro_button'),
                        onPressed: () {
                          _handleInteraction();
                          unawaited(
                            widget.controller.seekTo(widget.introSkipEnd!),
                          );
                        },
                        child: const Text('Skip Intro'),
                      ),
                    ),
                  if (adController != null &&
                      !isLinearAdActive &&
                      !hasLShape &&
                      adState.activeTickerAd != null)
                    BottomTickerOverlay(
                      adController: adController,
                      ad: adState.activeTickerAd!,
                      repeatIntervalSeconds:
                          adState.policy.bottomTextRepeatSeconds,
                      isActivePlayback: isActivePlayback,
                      controlsVisible:
                          showControls && controlsCurrentlyVisible,
                    ),
                  if (adController != null &&
                      !isLinearAdActive &&
                      adState.activeOverlayAd?.adFormat ==
                          AdFormat.overlayBanner)
                    OverlayBannerView(
                      adController: adController,
                      ad: adState.activeOverlayAd!,
                      defaultDurationSeconds:
                          adState.policy.bannerDurationSeconds,
                      isActivePlayback: isActivePlayback,
                      controlsVisible:
                          showControls && controlsCurrentlyVisible,
                    ),
                  if (showControls && !state.hasError && state.isInitialized)
                    PlayerControls(
                      controller: widget.controller,
                      state: state,
                      visible: controlsCurrentlyVisible,
                      onInteraction: _handleInteraction,
                      availableQualities: widget.availableQualities,
                      selectedQuality: widget.selectedQuality,
                      onQualitySelected: widget.onQualitySelected,
                      subtitlesAvailable: widget.subtitlesAvailable,
                      subtitlesEnabled: widget.subtitlesEnabled,
                      onToggleSubtitles: widget.onToggleSubtitles,
                      onTogglePictureInPicture: widget.onTogglePictureInPicture,
                      autoplayEnabled: widget.autoplayEnabled,
                      onToggleAutoplay: widget.onToggleAutoplay,
                      onToggleFullscreen: () {
                        if (isFullscreenView) {
                          widget.controller.exitFullscreen();
                        } else {
                          widget.controller.toggleFullscreen();
                        }
                      },
                    ),
                  if (_doubleTapSeekDelta != null && !isLinearAdActive)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      left: _doubleTapSeekDelta! < 0 ? 24 : null,
                      right: _doubleTapSeekDelta! > 0 ? 24 : null,
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            key: const Key('sponsorhub_double_tap_feedback'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xB3000000),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _doubleTapSeekDelta! < 0
                                      ? Icons.fast_rewind_rounded
                                      : Icons.fast_forward_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${_doubleTapSeekDelta!.abs()}s',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (adController != null && isLinearAdActive)
                    LinearAdOverlay(
                      adController: adController,
                      ad: adState.activeLinearAd!,
                      state: adState,
                    ),
                  if (adController != null &&
                      adState.activeCornerLogo != null &&
                      adState.policy.logoVisible)
                    CornerLogoOverlay(
                      adController: adController,
                      ad: adState.activeCornerLogo!,
                    ),
                ],
              ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _doubleTapFeedbackTimer?.cancel();
    _focusNode.dispose();
    widget.controller.removeListener(_onControllerChanged);
    _lifecycleObserver.detach();
    super.dispose();
  }
}