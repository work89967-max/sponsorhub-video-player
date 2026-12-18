/// Formats [Duration] values into human-readable playback timestamps.
abstract final class DurationFormatter {
  static String format(Duration duration) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final hours = safe.inHours;
    final minutes = safe.inMinutes.remainder(60);
    final seconds = safe.inSeconds.remainder(60);

    final twoDigitSeconds = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final twoDigitMinutes = minutes.toString().padLeft(2, '0');
      return '$hours:$twoDigitMinutes:$twoDigitSeconds';
    }
    return '$minutes:$twoDigitSeconds';
  }
}
