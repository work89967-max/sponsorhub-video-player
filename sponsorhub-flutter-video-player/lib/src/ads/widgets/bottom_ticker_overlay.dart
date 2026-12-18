import 'dart:async';

import 'package:flutter/material.dart';

import '../lifecycle/ad_controller.dart';
import '../models/ad_item.dart';
import '../renderers/active_time_ticker.dart';

/// Bottom sliding text ticker driven by active playback time.
class BottomTickerOverlay extends StatefulWidget {
  const BottomTickerOverlay({
    super.key,
    required this.adController,
    required this.ad,
    required this.repeatIntervalSeconds,
    required this.isActivePlayback,
    this.controlsVisible = false,
  });

  final SponsorHubAdController adController;
  final AdItem ad;
  final int repeatIntervalSeconds;
  final bool isActivePlayback;
  final bool controlsVisible;

  @override
  State<BottomTickerOverlay> createState() => _BottomTickerOverlayState();
}

class _BottomTickerOverlayState extends State<BottomTickerOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _scrollController;
  late ActiveTimeTicker _displayTicker;
  late ActiveTimeTicker _repeatTicker;
  bool _showing = true;

  @override
  void initState() {
    super.initState();
    final displaySec = widget.ad.durationSeconds ?? 15;

    _scrollController = AnimationController(
      vsync: this,
      duration: Duration(seconds: displaySec > 0 ? displaySec : 15),
    );

    _displayTicker = ActiveTimeTicker(
      targetSeconds: displaySec,
      onElapsed: _hideAndStartRepeat,
    );

    _repeatTicker = ActiveTimeTicker(
      targetSeconds: widget.repeatIntervalSeconds,
      onElapsed: _showAndStartDisplay,
    );

    _syncActiveState();
  }

  @override
  void didUpdateWidget(covariant BottomTickerOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncActiveState();
  }

  void _syncActiveState() {
    final active = widget.isActivePlayback;
    if (_showing) {
      _displayTicker.setActivePlayback(active);
      _repeatTicker.setActivePlayback(false);
      if (active) {
        unawaited(_scrollController.repeat());
      } else {
        _scrollController.stop(canceled: false);
      }
    } else {
      _displayTicker.setActivePlayback(false);
      _repeatTicker.setActivePlayback(active);
      _scrollController.stop(canceled: false);
    }
  }

  void _hideAndStartRepeat() {
    if (!mounted) return;
    setState(() => _showing = false);
    _syncActiveState();
  }

  void _showAndStartDisplay() {
    if (!mounted) return;
    setState(() => _showing = true);
    _syncActiveState();
  }

  @override
  void dispose() {
    _displayTicker.dispose();
    _repeatTicker.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_showing) return const SizedBox.shrink();

    final text = widget.ad.tickerText ?? '';
    if (text.isEmpty) return const SizedBox.shrink();

    return Positioned(
      left: 0,
      right: 0,
      bottom: widget.controlsVisible ? 56 : 8,
      child: GestureDetector(
        key: const Key('sponsorhub_bottom_ticker'),
        onTap: () => unawaited(widget.adController.handleAdClick(widget.ad)),
        child: Container(
          height: 28,
          decoration: const BoxDecoration(color: Color(0xCC000000)),
          alignment: Alignment.centerLeft,
          clipBehavior: Clip.hardEdge,
          child: AnimatedBuilder(
            animation: _scrollController,
            builder: (context, child) {
              return FractionalTranslation(
                translation: Offset(1.0 - (_scrollController.value * 2.0), 0),
                child: child,
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
