/// Why a range cannot be cut out of a video.
enum TrimProblem {
  /// The video itself is no longer than the shortest part.
  videoTooShort,

  /// The range starts before the video or ends after it.
  outsideVideo,

  /// The range is shorter than [TrimRange.minimum], or ends before it starts.
  tooShort,

  /// The range is the whole video.
  nothingCut,
}

/// The part of a video to keep, as chosen on the Trim screen.
class TrimRange {
  const TrimRange(this.start, this.end);

  /// All of a video of length [duration].
  const TrimRange.whole(Duration duration) : this(Duration.zero, duration);

  /// The shortest part that can be cut out.
  static const Duration minimum = Duration(seconds: 1);

  final Duration start;
  final Duration end;

  Duration get length => end - start;

  /// Whether a video of length [duration] has a part to cut out at all.
  static bool canTrim(Duration duration) => duration > minimum;

  /// Null when this part can be cut out of a video of length [duration].
  TrimProblem? problemIn(Duration duration) {
    if (!canTrim(duration)) return TrimProblem.videoTooShort;
    if (start < Duration.zero || end > duration) {
      return TrimProblem.outsideVideo;
    }
    if (length < minimum) return TrimProblem.tooShort;
    if (length == duration) return TrimProblem.nothingCut;
    return null;
  }

  /// This range with its start moved to [start], as far as the end and the
  /// beginning of the video allow.
  TrimRange withStart(Duration start) =>
      TrimRange(_clamp(start, Duration.zero, end - minimum), end);

  /// This range with its end moved to [end], as far as the start and the
  /// video, of length [duration], allow.
  TrimRange withEnd(Duration end, Duration duration) =>
      TrimRange(start, _clamp(end, start + minimum, duration));

  static Duration _clamp(Duration value, Duration low, Duration high) =>
      value < low ? low : (value > high ? high : value);

  @override
  bool operator ==(Object other) =>
      other is TrimRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'TrimRange($start - $end)';
}
