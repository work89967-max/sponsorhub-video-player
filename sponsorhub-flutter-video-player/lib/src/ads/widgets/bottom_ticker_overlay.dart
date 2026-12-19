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
      duration: const Duration(seconds: 12),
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
      bottom: widget.controlsVisible ? 58 : 0,
      child: GestureDetector(
        key: const Key('sponsorhub_bottom_ticker'),
        onTap: () => unawaited(widget.adController.handleAdClick(widget.ad)),
        child: Container(
          height: 26,
          decoration: const BoxDecoration(
            color: Color(0xD9090D16),
            border: Border(top: BorderSide(color: Color(0x3338BDF8))),
          ),
          clipBehavior: Clip.hardEdge,
          child: Row(
            children: [
              Container(
                height: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                color: const Color(0xFFF59E0B),
                alignment: Alignment.center,
                child: const Text(
                  'AD',
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Expanded(
                child: ClipRect(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final viewportW = constraints.maxWidth;
                      return AnimatedBuilder(
                        animation: _scrollController,
                        builder: (context, child) {
                          final offset = (viewportW * 0.45) -
                              (_scrollController.value * (viewportW + 460));
                          return Transform.translate(
                            offset: Offset(offset, 0),
                            child: child,
                          );
                        },
                        child: OverflowBox(
                          maxWidth: double.infinity,
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              text,
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}