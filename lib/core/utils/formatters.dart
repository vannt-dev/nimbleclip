import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:intl/intl.dart';

class Formatters {
  /// The start of [title] on one line, at most [longest] characters of it, for
  /// a sentence to quote. The title of a post is its whole caption.
  static String quotedTitle(String title, {required int longest}) {
    final line = title.replaceAll(RegExp(r'\s+'), ' ').trim().characters;
    if (line.length <= longest) return line.string;
    return '${line.take(longest).string.trimRight()}…';
  }

  static String formatBytes(int bytes, [int decimals = 1]) {
    if (bytes <= 0) return '0 B';
    const suffixes = ['B', 'KB', 'MB', 'GB', 'TB'];
    var i = 0;
    double size = bytes.toDouble();
    while (size >= 1024 && i < suffixes.length - 1) {
      size /= 1024;
      i++;
    }
    return '${size.toStringAsFixed(decimals)} ${suffixes[i]}';
  }

  static String formatSpeed(double bytesPerSecond) {
    if (bytesPerSecond <= 0) return '0 KB/s';
    return '${formatBytes(bytesPerSecond.toInt())}/s';
  }

  static String formatDuration(Duration? duration) {
    if (duration == null || duration == Duration.zero) return '--:--';
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// A moment in a video, to a tenth of a second: `0:08.2`, `1:02:03.4`.
  /// Cut off rather than rounded, so it never names a moment past the end.
  static String formatTimestamp(Duration at) {
    final hours = at.inHours;
    final minutes = at.inMinutes.remainder(60);
    final seconds = at.inSeconds.remainder(60).toString().padLeft(2, '0');
    final tenths = at.inMilliseconds.remainder(1000) ~/ 100;
    return hours > 0
        ? '$hours:${minutes.toString().padLeft(2, '0')}:$seconds.$tenths'
        : '$minutes:$seconds.$tenths';
  }

  static String formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }

  static String formatDate(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays == 0) {
      return DateFormat('HH:mm').format(dateTime);
    } else if (difference.inDays < 7) {
      return DateFormat('E, HH:mm').format(dateTime);
    } else {
      return DateFormat('dd/MM/yyyy').format(dateTime);
    }
  }
}
