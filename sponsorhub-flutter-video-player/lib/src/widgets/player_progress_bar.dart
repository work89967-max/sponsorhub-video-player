import 'package:flutter/material.dart';

import '../utils/duration_formatter.dart';

/// Seekable YouTube-style timeline displaying played, buffered, thumb, and drag seek preview.
class PlayerProgressBar extends StatefulWidget {
  const PlayerProgressBar({
    super.key,
    required this.position,
    required this.duration,
    required this.buffered,
    required this.allowSeeking,
    required this.onSeek,
    this.onDragStart,
    this.onDragEnd,
    this.activeColor = const Color(0xFFFF1744),
  });

  final Duration position;
  final Duration duration;
  final Duration buffered;
  final bool allowSeeking;
  final ValueChanged<Duration> onSeek;
  final VoidCallback? onDragStart;
  final VoidCallback? onDragEnd;
  final Color activeColor;

  @override
  State<PlayerProgressBar> createState() => _PlayerProgressBarState();
}

class _PlayerProgressBarState extends State<PlayerProgressBar> {
  double? _dragFraction;

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.duration.inMilliseconds;
    final playedFraction = totalMs > 0
        ? (widget.position.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;
    final bufferedFraction = totalMs > 0
        ? (widget.buffered.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;
    final displayedFraction = _dragFraction ?? playedFraction;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth <= 0 ? 1.0 : constraints.maxWidth;

        void updateDrag(double localDx) {
          if (!widget.allowSeeking || totalMs <= 0) return;
          final fraction = (localDx / width).clamp(0.0, 1.0);
          setState(() => _dragFraction = fraction);
        }

        void commitDrag() {
          final fraction = _dragFraction;
          if (fraction == null) return;
          setState(() => _dragFraction = null);
          widget.onSeek(
            Duration(milliseconds: (totalMs * fraction).round()),
          );
          widget.onDragEnd?.call();
        }

        final previewDuration = _dragFraction != null && totalMs > 0
            ? Duration(milliseconds: (totalMs * _dragFraction!).round())
            : null;
        final previewLeft = ((width * displayedFraction) - 24)
            .clamp(0.0, (width - 48).clamp(0.0, double.infinity));

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: widget.allowSeeking && totalMs > 0
              ? (details) {
                  widget.onDragStart?.call();
                  final fraction =
                      (details.localPosition.dx / width).clamp(0.0, 1.0);
                  widget.onSeek(
                    Duration(milliseconds: (totalMs * fraction).round()),
                  );
                  widget.onDragEnd?.call();
                }
              : null,
          onHorizontalDragStart: widget.allowSeeking && totalMs > 0
              ? (details) {
                  widget.onDragStart?.call();
                  updateDrag(details.localPosition.dx);
                }
              : null,
          onHorizontalDragUpdate: widget.allowSeeking && totalMs > 0
              ? (details) => updateDrag(details.localPosition.dx)
              : null,
          onHorizontalDragEnd:
              widget.allowSeeking && totalMs > 0 ? (_) => commitDrag() : null,
          child: SizedBox(
            height: 22,
            child: Center(
              child: SizedBox(
                height: _dragFraction != null ? 5 : 3.5,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (previewDuration != null)
                      Positioned(
                        left: previewLeft,
                        top: -32,
                        child: Container(
                          key: const Key('sponsorhub_seek_preview'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xE60F172A),
                            borderRadius: BorderRadius.circular(4),
                            border:
                                Border.all(color: const Color(0x33FFFFFF)),
                          ),
                          child: Text(
                            DurationFormatter.format(previewDuration),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0x4DFFFFFF),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: bufferedFraction,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0x88FFFFFF),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: displayedFraction,
                      child: Container(
                        decoration: BoxDecoration(
                          color: widget.activeColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    if (widget.allowSeeking && totalMs > 0)
                      Positioned(
                        left: (width * displayedFraction) - 6,
                        top: _dragFraction != null ? -4 : -4.5,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: widget.activeColor,
                            shape: BoxShape.circle,
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x66000000),
                                blurRadius: 4,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}