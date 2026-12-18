import 'package:flutter/material.dart';

/// Interactive timeline scrubber showing buffered and played progress.
class PlayerProgressBar extends StatelessWidget {
  const PlayerProgressBar({
    super.key,
    required this.position,
    required this.duration,
    required this.buffered,
    required this.allowSeeking,
    required this.onSeek,
    this.onDragStart,
    this.onDragEnd,
  });

  final Duration position;
  final Duration duration;
  final Duration buffered;
  final bool allowSeeking;
  final ValueChanged<Duration> onSeek;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    final totalMs = duration.inMilliseconds;
    final posMs = position.inMilliseconds.clamp(0, totalMs > 0 ? totalMs : 0);
    final bufMs = buffered.inMilliseconds.clamp(0, totalMs > 0 ? totalMs : 0);

    final playedFraction = totalMs > 0 ? posMs / totalMs : 0.0;
    final bufferedFraction = totalMs > 0 ? bufMs / totalMs : 0.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        void seekAtLocalDx(double dx) {
          if (!allowSeeking || totalMs <= 0 || width <= 0) return;
          final fraction = (dx / width).clamp(0.0, 1.0);
          onSeek(Duration(milliseconds: (totalMs * fraction).round()));
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: allowSeeking
              ? (details) => seekAtLocalDx(details.localPosition.dx)
              : null,
          onHorizontalDragStart: allowSeeking
              ? (details) {
                  onDragStart?.call();
                  seekAtLocalDx(details.localPosition.dx);
                }
              : null,
          onHorizontalDragUpdate: allowSeeking
              ? (details) => seekAtLocalDx(details.localPosition.dx)
              : null,
          onHorizontalDragEnd: allowSeeking ? (_) => onDragEnd?.call() : null,
          child: SizedBox(
            height: 24,
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                // Track background
                Container(
                  height: 3.5,
                  width: width,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Buffered track
                Container(
                  height: 3.5,
                  width: width * bufferedFraction,
                  decoration: BoxDecoration(
                    color: Colors.white54,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Played track
                Container(
                  height: 3.5,
                  width: width * playedFraction,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                // Thumb
                if (allowSeeking)
                  Positioned(
                    left: (width * playedFraction - 6)
                        .clamp(0.0, (width - 12).clamp(0.0, width)),
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
