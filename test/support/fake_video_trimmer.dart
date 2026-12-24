import 'dart:async';
import 'dart:io';

import 'package:nimble_clip/services/trim/video_trimmer.dart';

typedef TrimCall = ({
  String sourcePath,
  Duration start,
  Duration? end,
  String outputPath,
  String jobId,
});

/// Stands in for a device that can cut videos: writes a small file, or fails,
/// or waits to be released, and starts each part at [keyFrame] when it is set.
class FakeVideoTrimmer implements VideoTrimmer {
  FakeVideoTrimmer({
    this.supported = true,
    this.failure,
    this.keyFrame,
    this.duration = const Duration(seconds: 10),
    this.format = 'mp4',
    this.written = 20,
  });

  final bool supported;
  VideoTrimFailureKind? failure;
  Duration? keyFrame;

  /// The length every video has, or null for a file that cannot be read.
  final Duration? duration;
  final String format;

  /// How many bytes a cut writes, before it fails if it is to fail.
  final int written;

  final List<TrimCall> calls = [];
  final List<Duration> lookups = [];
  final List<String> cancelled = [];
  Completer<void>? gate;

  @override
  bool get isSupported => supported;

  @override
  Future<Duration> durationOf(String sourcePath) async =>
      duration ?? (throw const VideoTrimException(VideoTrimFailureKind.failed));

  @override
  Future<Duration> keyFrameBefore(String sourcePath, Duration start) async {
    lookups.add(start);
    return keyFrame ?? start;
  }

  @override
  Future<TrimmedVideo> trim({
    required String sourcePath,
    required Duration start,
    required Duration? end,
    required String outputPath,
    required String jobId,
    void Function(double progress)? onProgress,
  }) async {
    calls.add((
      sourcePath: sourcePath,
      start: start,
      end: end,
      outputPath: outputPath,
      jobId: jobId,
    ));
    File(outputPath).writeAsBytesSync(List.filled(written, 2));
    onProgress?.call(0.5);
    await gate?.future;
    if (cancelled.contains(jobId)) {
      throw const VideoTrimException(VideoTrimFailureKind.cancelled);
    }
    final kind = failure;
    if (kind != null) throw VideoTrimException(kind);
    onProgress?.call(1);
    return (start: keyFrame ?? start, format: format);
  }

  @override
  Future<void> cancel(String jobId) async {
    cancelled.add(jobId);
    gate?.complete();
  }
}
