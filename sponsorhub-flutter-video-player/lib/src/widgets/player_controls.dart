import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/player_controller.dart';
import '../core/player_state.dart';
import '../utils/duration_formatter.dart';
import 'player_progress_bar.dart';

enum _SettingsPage { root, speed, quality, sleep }

/// Modern YouTube-style responsive SponsorHub video player controls with
/// an in-player frosted-glass Settings popover anchored at the bottom-right.
class PlayerControls extends StatefulWidget {
  const PlayerControls({
    super.key,
    required this.controller,
    required this.state,
    required this.visible,
    required this.onInteraction,
    required this.onToggleFullscreen,
    this.availableQualities = const <String>[],
    this.selectedQuality,
    this.onQualitySelected,
    this.subtitlesAvailable = false,
    this.subtitlesEnabled = false,
    this.onToggleSubtitles,
    this.onTogglePictureInPicture,
    this.autoplayEnabled = false,
    this.onToggleAutoplay,
  });

  final SponsorHubPlayerController controller;
  final SponsorHubPlayerState state;
  final bool visible;
  final VoidCallback onInteraction;
  final VoidCallback onToggleFullscreen;
  final List<String> availableQualities;
  final String? selectedQuality;
  final ValueChanged<String>? onQualitySelected;
  final bool subtitlesAvailable;
  final bool subtitlesEnabled;
  final VoidCallback? onToggleSubtitles;
  final VoidCallback? onTogglePictureInPicture;
  final bool autoplayEnabled;
  final VoidCallback? onToggleAutoplay;

  static const List<double> speedOptions = [
    0.25,
    0.5,
    0.75,
    1.0,
    1.25,
    1.5,
    1.75,
    2.0,
  ];

  @override
  State<PlayerControls> createState() => _PlayerControlsState();
}

class _PlayerControlsState extends State<PlayerControls> {
  bool _showRemainingTime = false;
  bool _settingsOpen = false;
  _SettingsPage _settingsPage = _SettingsPage.root;
  bool _ambientMode = true;
  bool _loopVideo = false;
  int _sleepMinutes = 0;
  Timer? _sleepTimer;

  @override
  void dispose() {
    _sleepTimer?.cancel();
    super.dispose();
  }

  void _setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    setState(() {
      _sleepMinutes = minutes;
      _settingsOpen = false;
      _settingsPage = _SettingsPage.root;
    });
    if (minutes > 0) {
      _sleepTimer = Timer(Duration(minutes: minutes), () {
        if (mounted && widget.controller.state.isPlaying) {
          unawaited(widget.controller.pause());
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant PlayerControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible && _settingsOpen) {
      _settingsOpen = false;
      _settingsPage = _SettingsPage.root;
    }
    if (_loopVideo &&
        oldWidget.state.status != PlayerStatus.completed &&
        widget.state.status == PlayerStatus.completed) {
      unawaited(widget.controller.seekTo(Duration.zero).then((_) => widget.controller.play()));
    }
  }

  void _seekRelative(int deltaSeconds) {
    widget.onInteraction();
    final target = widget.state.position + Duration(seconds: deltaSeconds);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (widget.state.duration > Duration.zero &&
                target > widget.state.duration
            ? widget.state.duration
            : target);
    unawaited(widget.controller.seekTo(clamped));
  }

  void _toggleSettingsPopover() {
    widget.onInteraction();
    setState(() {
      _settingsOpen = !_settingsOpen;
      _settingsPage = _SettingsPage.root;
    });
  }

  Widget _buildGlassSettingsPopover(BuildContext context) {
    final config = widget.controller.configuration;
    final state = widget.state;

    Widget rowItem({
      required IconData icon,
      required String label,
      String? trailingText,
      Widget? trailing,
      required VoidCallback onTap,
    }) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 17),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (trailing != null)
                trailing
              else if (trailingText != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      trailingText,
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Color(0xFF94A3B8),
                      size: 16,
                    ),
                  ],
                ),
            ],
          ),
        ),
      );
    }

    Widget header(String title, {bool showBack = false}) {
      return InkWell(
        onTap: showBack
            ? () {
                widget.onInteraction();
                setState(() => _settingsPage = _SettingsPage.root);
              }
            : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: Color(0x26FFFFFF))),
          ),
          child: Row(
            children: [
              if (showBack) ...[
                const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: Colors.white,
                  size: 13,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget content;
    if (_settingsPage == _SettingsPage.speed) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          header('Playback speed', showBack: true),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: PlayerControls.speedOptions.map((s) {
                final selected = state.playbackSpeed == s;
                return rowItem(
                  icon: selected ? Icons.check_rounded : Icons.speed_rounded,
                  label: s == 1.0 ? 'Normal (1x)' : '${s}x',
                  onTap: () {
                    widget.onInteraction();
                    unawaited(widget.controller.setPlaybackSpeed(s));
                    setState(() {
                      _settingsOpen = false;
                      _settingsPage = _SettingsPage.root;
                    });
                  },
                );
              }).toList(),
            ),
          ),
        ],
      );
    } else if (_settingsPage == _SettingsPage.sleep) {
      const options = [0, 10, 15, 30, 45, 60];
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          header('Sleep timer', showBack: true),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: options.map((m) {
                final selected = _sleepMinutes == m;
                return rowItem(
                  icon: selected ? Icons.check_rounded : Icons.bedtime_outlined,
                  label: m == 0 ? 'Off' : (m == 60 ? '1 hour' : '$m minutes'),
                  onTap: () {
                    widget.onInteraction();
                    _setSleepTimer(m);
                  },
                );
              }).toList(),
            ),
          ),
        ],
      );
    } else if (_settingsPage == _SettingsPage.quality) {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          header('Quality', showBack: true),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 190),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: widget.availableQualities.map((q) {
                final selected = widget.selectedQuality == q;
                return rowItem(
                  icon: selected ? Icons.check_rounded : Icons.tune_rounded,
                  label: q,
                  onTap: () {
                    widget.onInteraction();
                    widget.onQualitySelected?.call(q);
                    setState(() {
                      _settingsOpen = false;
                      _settingsPage = _SettingsPage.root;
                    });
                  },
                );
              }).toList(),
            ),
          ),
        ],
      );
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          header('Playback Settings'),
          rowItem(
            icon: Icons.bedtime_outlined,
            label: 'Sleep timer',
            trailingText: _sleepMinutes == 0
                ? 'Off'
                : (_sleepMinutes == 60 ? '1h' : '${_sleepMinutes}m'),
            onTap: () {
              widget.onInteraction();
              setState(() => _settingsPage = _SettingsPage.sleep);
            },
          ),
          if (config.allowPlaybackSpeedControl)
            rowItem(
              icon: Icons.slow_motion_video_rounded,
              label: 'Playback speed',
              trailingText: state.playbackSpeed == 1.0
                  ? 'Normal'
                  : '${state.playbackSpeed}x',
              onTap: () {
                widget.onInteraction();
                setState(() => _settingsPage = _SettingsPage.speed);
              },
            ),
          if (widget.subtitlesAvailable && widget.onToggleSubtitles != null)
            rowItem(
              icon: Icons.closed_caption_outlined,
              label: 'Subtitles/CC',
              trailingText: widget.subtitlesEnabled ? 'On' : 'Off',
              onTap: () {
                widget.onInteraction();
                widget.onToggleSubtitles?.call();
              },
            ),
          rowItem(
            icon: Icons.auto_awesome_outlined,
            label: 'Ambient mode',
            trailing: _pillSwitch(_ambientMode),
            onTap: () {
              widget.onInteraction();
              setState(() => _ambientMode = !_ambientMode);
            },
          ),
          rowItem(
            icon: Icons.repeat_rounded,
            label: 'Loop video',
            trailing: _pillSwitch(_loopVideo),
            onTap: () {
              widget.onInteraction();
              setState(() => _loopVideo = !_loopVideo);
            },
          ),
          if (widget.availableQualities.isNotEmpty &&
              widget.onQualitySelected != null)
            rowItem(
              icon: Icons.tune_rounded,
              label: 'Quality',
              trailingText:
                  widget.selectedQuality ?? widget.availableQualities.first,
              onTap: () {
                widget.onInteraction();
                setState(() => _settingsPage = _SettingsPage.quality);
              },
            ),
        ],
      );
    }

    return Positioned(
      right: 12,
      bottom: 60,
      child: ClipRRect(
        key: const Key('sponsorhub_settings_popover'),
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Material(
            color: const Color(0xCC0F172A),
            child: Container(
              width: 256,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x33FFFFFF)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 20,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }

  Widget _pillSwitch(bool on) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 32,
      height: 18,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFFF1744) : const Color(0x47FFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 180),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 14,
          height: 14,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }

  Widget _pill({required List<Widget> children}) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: const Color(0xB30F172A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x26FFFFFF)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.controller.configuration;
    final state = widget.state;
    final remaining = state.duration > state.position
        ? state.duration - state.position
        : Duration.zero;
    final timeLabel = _showRemainingTime
        ? '-${DurationFormatter.format(remaining)} / ${DurationFormatter.format(state.duration)}'
        : '${DurationFormatter.format(state.position)} / ${DurationFormatter.format(state.duration)}';

    return IgnorePointer(
      ignoring: !widget.visible,
      child: AnimatedOpacity(
        opacity: widget.visible ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 200),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 540;

            return Stack(
              children: [
                const Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x55000000),
                            Color(0x00000000),
                            Color(0xB8000000),
                          ],
                          stops: [0.0, 0.55, 1.0],
                        ),
                      ),
                    ),
                  ),
                ),

                // Center Play/Pause + Seek -10s / +10s
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (config.allowSeeking)
                        IconButton(
                          key: const Key('sponsorhub_seek_backward'),
                          iconSize: 30,
                          color: Colors.white,
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0x73000000),
                          ),
                          tooltip: 'Rewind 10s (j)',
                          onPressed: () => _seekRelative(-10),
                          icon: const Icon(Icons.replay_10_rounded),
                        ),
                      if (config.allowSeeking) const SizedBox(width: 18),
                      IconButton(
                        key: const Key('sponsorhub_center_play_pause'),
                        tooltip: state.isPlaying ? 'Pause (k)' : 'Play (k)',
                        iconSize: 48,
                        color: Colors.white,
                        style: IconButton.styleFrom(
                          backgroundColor: const Color(0x88000000),
                        ),
                        onPressed: () {
                          widget.onInteraction();
                          unawaited(widget.controller.togglePlayPause());
                        },
                        icon: Icon(_centerIcon(state.status)),
                      ),
                      if (config.allowSeeking) const SizedBox(width: 18),
                      if (config.allowSeeking)
                        IconButton(
                          key: const Key('sponsorhub_seek_forward'),
                          iconSize: 30,
                          color: Colors.white,
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0x73000000),
                          ),
                          tooltip: 'Forward 10s (l)',
                          onPressed: () => _seekRelative(10),
                          icon: const Icon(Icons.forward_10_rounded),
                        ),
                    ],
                  ),
                ),

                // In-player frosted-glass YouTube Settings popover
                if (_settingsOpen) _buildGlassSettingsPopover(context),

                // Bottom YouTube-Style Seek Bar & Pill Controls
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 6,
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PlayerProgressBar(
                          position: state.position,
                          duration: state.duration,
                          buffered: state.buffered,
                          allowSeeking: config.allowSeeking,
                          onDragStart: widget.onInteraction,
                          onDragEnd: widget.onInteraction,
                          onSeek: (target) {
                            widget.onInteraction();
                            unawaited(widget.controller.seekTo(target));
                          },
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            _pill(
                              children: [
                                IconButton(
                                  key: const Key('sponsorhub_bottom_play_pause'),
                                  tooltip: state.isPlaying ? 'Pause (k)' : 'Play (k)',
                                  iconSize: 20,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  color: Colors.white,
                                  onPressed: () {
                                    widget.onInteraction();
                                    unawaited(
                                        widget.controller.togglePlayPause());
                                  },
                                  icon: Icon(
                                    state.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                  ),
                                ),
                                if (config.allowVolumeControl)
                                  IconButton(
                                    key: const Key('sponsorhub_volume_toggle'),
                                    tooltip: state.volume > 0 ? 'Mute (m)' : 'Unmute (m)',
                                    iconSize: 19,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    color: Colors.white,
                                    onPressed: () {
                                      widget.onInteraction();
                                      unawaited(
                                        widget.controller.setVolume(
                                          state.volume > 0 ? 0.0 : 1.0,
                                        ),
                                      );
                                    },
                                    icon: Icon(
                                      state.volume == 0
                                          ? Icons.volume_off_rounded
                                          : (state.volume < 0.5
                                              ? Icons.volume_down_rounded
                                              : Icons.volume_up_rounded),
                                    ),
                                  ),
                                if (config.allowVolumeControl && isWide)
                                  SizedBox(
                                    width: 64,
                                    child: SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        trackHeight: 2.0,
                                        thumbShape: const RoundSliderThumbShape(
                                          enabledThumbRadius: 4.5,
                                        ),
                                        overlayShape:
                                            const RoundSliderOverlayShape(
                                          overlayRadius: 9,
                                        ),
                                        activeTrackColor: Colors.white,
                                        inactiveTrackColor:
                                            const Color(0x4DFFFFFF),
                                        thumbColor: Colors.white,
                                      ),
                                      child: Slider(
                                        key: const Key(
                                            'sponsorhub_volume_slider'),
                                        value: state.volume.clamp(0.0, 1.0),
                                        onChanged: (v) {
                                          widget.onInteraction();
                                          unawaited(
                                              widget.controller.setVolume(v));
                                        },
                                      ),
                                    ),
                                  ),
                                GestureDetector(
                                  onTap: () {
                                    widget.onInteraction();
                                    setState(() => _showRemainingTime =
                                        !_showRemainingTime);
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8),
                                    child: Text(
                                      timeLabel,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        fontFeatures: [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            _pill(
                              children: [
                                if (widget.onToggleAutoplay != null)
                                  Tooltip(
                                    message: widget.autoplayEnabled
                                        ? 'Autoplay is on'
                                        : 'Autoplay is off',
                                    child: GestureDetector(
                                      key: const Key(
                                          'sponsorhub_autoplay_toggle'),
                                      onTap: () {
                                        widget.onInteraction();
                                        widget.onToggleAutoplay?.call();
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6),
                                        child: AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 180),
                                          width: 34,
                                          height: 18,
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            color: widget.autoplayEnabled
                                                ? const Color(0xCCFFFFFF)
                                                : const Color(0x4DFFFFFF),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: AnimatedAlign(
                                            duration: const Duration(
                                                milliseconds: 180),
                                            alignment: widget.autoplayEnabled
                                                ? Alignment.centerRight
                                                : Alignment.centerLeft,
                                            child: Container(
                                              width: 14,
                                              height: 14,
                                              decoration: const BoxDecoration(
                                                color: Color(0xFF0F172A),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                widget.autoplayEnabled
                                                    ? Icons.play_arrow_rounded
                                                    : Icons.pause_rounded,
                                                size: 10,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (widget.subtitlesAvailable &&
                                    widget.onToggleSubtitles != null)
                                  IconButton(
                                    key: const Key('sponsorhub_cc_toggle'),
                                    iconSize: 19,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    color: widget.subtitlesEnabled
                                        ? const Color(0xFFFF1744)
                                        : Colors.white,
                                    tooltip: 'Subtitles/CC (c)',
                                    onPressed: () {
                                      widget.onInteraction();
                                      widget.onToggleSubtitles?.call();
                                    },
                                    icon: Icon(
                                      widget.subtitlesEnabled
                                          ? Icons.closed_caption_rounded
                                          : Icons.closed_caption_off_rounded,
                                    ),
                                  ),
                                if (config.allowPlaybackSpeedControl)
                                  Tooltip(
                                    message: 'Playback speed',
                                    child: InkWell(
                                      key: const Key('sponsorhub_speed_selector'),
                                      borderRadius: BorderRadius.circular(14),
                                      onTap: () {
                                        widget.onInteraction();
                                        setState(() {
                                          _settingsOpen = true;
                                          _settingsPage = _SettingsPage.speed;
                                        });
                                      },
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 6,
                                        ),
                                        child: Text(
                                          '${state.playbackSpeed}x',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  key: const Key('sponsorhub_settings_button'),
                                  iconSize: 19,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  color: _settingsOpen
                                      ? const Color(0xFFFF1744)
                                      : Colors.white,
                                  tooltip: 'Settings',
                                  onPressed: _toggleSettingsPopover,
                                  icon: const Icon(Icons.settings_rounded),
                                ),
                                if (widget.onTogglePictureInPicture != null)
                                  IconButton(
                                    key: const Key('sponsorhub_pip_toggle'),
                                    iconSize: 19,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    color: Colors.white,
                                    tooltip: 'Picture-in-Picture',
                                    onPressed: () {
                                      widget.onInteraction();
                                      widget.onTogglePictureInPicture?.call();
                                    },
                                    icon: const Icon(
                                      Icons.picture_in_picture_alt_rounded,
                                    ),
                                  ),
                                if (config.allowFullscreen)
                                  IconButton(
                                    key: const Key('sponsorhub_fullscreen_toggle'),
                                    tooltip: state.isFullscreen ? 'Exit full screen (f)' : 'Full screen (f)',
                                    iconSize: 20,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 32,
                                      minHeight: 32,
                                    ),
                                    color: Colors.white,
                                    onPressed: () {
                                      widget.onInteraction();
                                      widget.onToggleFullscreen();
                                    },
                                    icon: Icon(
                                      state.isFullscreen
                                          ? Icons.fullscreen_exit_rounded
                                          : Icons.fullscreen_rounded,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  IconData _centerIcon(PlayerStatus status) {
    return switch (status) {
      PlayerStatus.playing => Icons.pause_rounded,
      PlayerStatus.completed => Icons.replay_rounded,
      _ => Icons.play_arrow_rounded,
    };
  }
}