// `dart.library.io` is the only usable discriminator, as for the audio
// converter: it also covers iOS and desktop, which the runtime
// `Platform.isAndroid` check in the native file turns away.
import 'video_trimmer_stub.dart'
    if (dart.library.io) 'video_trimmer_android.dart'
    as impl;

enum VideoTrimFailureKind {
  /// This platform cannot cut a video.
  unavailable,

  /// [VideoTrimmer.cancel] was called for the job.
  cancelled,
  outOfSpace,

  /// The video is no longer there.
  sourceMissing,

  /// The video could not be read, or holds something that cannot be copied
  /// into a new file.
  failed,
}

class VideoTrimException implements Exception {
  const VideoTrimException(this.kind, {this.detail});

  final VideoTrimFailureKind kind;

  /// What the platform said, for the log; never shown to the user.
  final String? detail;

  @override
  String toString() =>
      'VideoTrimException(${kind.name}${detail == null ? '' : ': $detail'})';
}

/// What a cut produced: the start it really has, and the container it was
/// written in (`mp4` or `webm`).
typedef TrimmedVideo = ({Duration start, String format});

/// Cuts a part out of a video without encoding it again.
///
/// The picture and sound are copied as they are, so nothing is lost and a cut
/// takes seconds. The price is where it can start: a video can only be shown
/// from a key frame on, so the part begins at the last one at or before the
/// start asked for.
///
/// Implementations are platform-specific and selected via conditional import;
/// see [createVideoTrimmer].
abstract interface class VideoTrimmer {
  /// Whether this platform can cut at all.
  bool get isSupported;

  /// The length of the video in [sourcePath], read from the file itself.
  Future<Duration> durationOf(String sourcePath);

  /// Where a part asked to start at [start] would really start.
  Future<Duration> keyFrameBefore(String sourcePath, Duration start);

  /// Writes the part of the video in [sourcePath] from [start] to [end], or
  /// to its end when [end] is null, to [outputPath]. The video is left alone.
  ///
  /// [jobId] names the job so [cancel] can address it; [onProgress] is called
  /// with a fraction from 0 to 1. Throws a [VideoTrimException] on failure,
  /// after removing whatever part of the output it wrote.
  Future<TrimmedVideo> trim({
    required String sourcePath,
    required Duration start,
    required Duration? end,
    required String outputPath,
    required String jobId,
    void Function(double progress)? onProgress,
  });

  /// Asks the cut started under [jobId] to stop. Its [trim] future then fails
  /// with [VideoTrimFailureKind.cancelled]. A job that is not running is not
  /// an error.
  Future<void> cancel(String jobId);
}

/// Creates the trimmer for the current platform.
VideoTrimmer createVideoTrimmer() => impl.createVideoTrimmer();
