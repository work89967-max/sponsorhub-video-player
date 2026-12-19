import 'dart:async';

import 'package:flutter/material.dart';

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

/// Main public SponsorHub video player widget with responsive YouTube-like controls
/// and optional server-driven advertisement integration.
class SponsorHubPlayer extends StatefulWidget {
  const SponsorHubPlayer({
    super.key,
    required this.controller,
    this.source,
    this.adController,
    this.loadingBuilder,
    this.errorBuilder,
  });

  final SponsorHubPlayerController controller;
  final VideoSource? source;
  final SponsorHubAdController? adController;
  final WidgetBuilder? loadingBuilder;
  final PlayerErrorWidgetBuilder? errorBuilder;

  @override
  State<SponsorHubPlayer> createState() => _SponsorHubPlayerState();
}

class _SponsorHubPlayerState extends State<SponsorHubPlayer> {
  late PlayerLifecycleObserver _lifecycleObserver;
  Timer? _hideTimer;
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

  void _handleSurfaceTap() {
    if (!widget.controller.configuration.showControls) return;
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) {
      _scheduleAutoHideIfNeeded();
    } else {
      _hideTimer?.cancel();
    }
  }

  void _handleInteraction() {
    if (!widget.controller.configuration.showControls) return;
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _scheduleAutoHideIfNeeded();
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

        return AspectRatio(
          aspectRatio: ratio,
          child: _buildPlayerBody(isFullscreenView: false),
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

        final Widget contentWithControls = Stack(
          fit: StackFit.expand,
          children: [
            PlayerSurface(key: const ValueKey('sponsorhub_player_surface'), controller: widget.controller),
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
            if (showControls && !state.hasError && state.isInitialized)
              PlayerControls(
                controller: widget.controller,
                state: state,
                visible: controlsCurrentlyVisible,
                onInteraction: _handleInteraction,
                onToggleFullscreen: () {
                  if (isFullscreenView) {
                    widget.controller.exitFullscreen();
                  } else {
                    widget.controller.toggleFullscreen();
                  }
                },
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
                    0.24)
                .clamp(0.18, 0.30);
        final lBottomRatio =
            ((lShapeAd?.metadata['bottom_bar_height_ratio'] as num?)
                        ?.toDouble() ??
                    0.17)
                .clamp(0.13, 0.22);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isLinearAdActive ? null : _handleSurfaceTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final sideInset = hasLShape ? constraints.maxWidth * lSideRatio : 0.0;
              final bottomInset =
                  hasLShape ? constraints.maxHeight * lBottomRatio : 0.0;

              return Stack(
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
                    child: ClipRect(child: contentWithControls),
                  ),
              if (adController != null &&
                  !isLinearAdActive &&
                  !hasLShape &&
                  adState.activeTickerAd != null)
                BottomTickerOverlay(
                  adController: adController,
                  ad: adState.activeTickerAd!,
                  repeatIntervalSeconds: adState.policy.bottomTextRepeatSeconds,
                  isActivePlayback: isActivePlayback,
                  controlsVisible: showControls && controlsCurrentlyVisible,
                ),
              if (adController != null &&
                  !isLinearAdActive &&
                  adState.activeOverlayAd?.adFormat == AdFormat.overlayBanner)
                OverlayBannerView(
                  adController: adController,
                  ad: adState.activeOverlayAd!,
                  defaultDurationSeconds: adState.policy.bannerDurationSeconds,
                  isActivePlayback: isActivePlayback,
                  controlsVisible: showControls && controlsCurrentlyVisible,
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
              );
            },
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    widget.controller.removeListener(_onControllerChanged);
    _lifecycleObserver.detach();
    super.dispose();
  }
}
