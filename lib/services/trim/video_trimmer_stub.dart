import 'video_trimmer.dart';

/// Fallback for Web, which has no file of a download to cut.
class UnsupportedVideoTrimmer implements VideoTrimmer {
  const UnsupportedVideoTrimmer();

  @override
  bool get isSupported => false;

  @override
  Future<Duration> durationOf(String sourcePath) async =>
      throw const VideoTrimException(VideoTrimFailureKind.unavailable);

  @override
  Future<Duration> keyFrameBefore(String sourcePath, Duration start) async =>
      throw const VideoTrimException(VideoTrimFailureKind.unavailable);

  @override
  Future<TrimmedVideo> trim({
    required String sourcePath,
    required Duration start,
    required Duration? end,
    required String outputPath,
    required String jobId,
    void Function(double progress)? onProgress,
  }) async => throw const VideoTrimException(VideoTrimFailureKind.unavailable);

  /// Nothing can be running, so there is nothing to stop.
  @override
  Future<void> cancel(String jobId) async {}
}

VideoTrimmer createVideoTrimmer() => const UnsupportedVideoTrimmer();
