import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/local_video_source.dart';
import '../../core/utils/trim_range.dart';
import '../../l10n/l10n.dart';
import '../../models/download_task.dart';
import '../../providers/download_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/trim/video_trimmer.dart';

/// Picks the part of a finished video to keep and saves it.
///
/// Pops with the saved part, or with nothing when the screen was left.
class TrimScreen extends StatefulWidget {
  const TrimScreen({super.key, required this.task});

  final DownloadTask task;

  @override
  State<TrimScreen> createState() => _TrimScreenState();
}

class _TrimScreenState extends State<TrimScreen> {
  static const _nudge = Duration(seconds: 1);

  late final DownloadProvider _downloads = context.read<DownloadProvider>();

  /// Null until the preview can play, and for good when it cannot: the part is
  /// picked and saved without it.
  VideoPlayerController? _player;

  Duration? _duration;
  bool _isUnreadable = false;
  TrimRange _range = const TrimRange(Duration.zero, Duration.zero);

  /// Where the part will really start, once looked up for the chosen start.
  Duration? _realStart;
  int _startLookups = 0;

  /// Which handle of the slider is being dragged.
  bool _isDraggingStart = false;

  late final bool _canDeleteOriginal = _downloads.canDeleteAfterTrim(
    widget.task,
  );

  /// On to begin with only for a video downloaded to be trimmed, where the
  /// part is all that was asked for.
  late bool _deleteOriginal = _canDeleteOriginal && widget.task.heldForTrim;

  /// How far the cut has come, or null while none runs.
  double? _progress;

  @override
  void initState() {
    super.initState();
    unawaited(_readDuration());
    unawaited(_openPreview());
  }

  @override
  void dispose() {
    unawaited(_player?.dispose());
    super.dispose();
  }

  Future<void> _readDuration() async {
    Duration? duration;
    try {
      duration = await _downloads.trimDurationOf(widget.task);
    } on VideoTrimException catch (error) {
      debugPrint('Video length not read: $error');
    }
    if (!mounted) return;
    setState(() {
      _duration = duration;
      _isUnreadable = duration == null;
      if (duration != null) _range = TrimRange.whole(duration);
    });
  }

  Future<void> _openPreview() async {
    final path = widget.task.filePath;
    if (path == null || !localPlaybackSupported(path)) return;
    final player = createLocalVideoController(path);
    try {
      await player.initialize();
    } catch (error) {
      debugPrint('No preview while trimming: $error');
      unawaited(player.dispose());
      return;
    }
    if (!mounted) {
      unawaited(player.dispose());
      return;
    }
    player.addListener(_stopAtEnd);
    setState(() => _player = player);
  }

  /// Playing shows the part, not what follows it.
  void _stopAtEnd() {
    final player = _player;
    if (player == null || !player.value.isPlaying) return;
    if (player.value.position >= _range.end) unawaited(player.pause());
  }

  Future<void> _togglePlay() async {
    final player = _player;
    if (player == null) return;
    if (player.value.isPlaying) {
      await player.pause();
      return;
    }
    final position = player.value.position;
    if (position < _range.start || position >= _range.end) {
      await player.seekTo(_range.start);
    }
    await player.play();
  }

  /// Slider positions are kept to a tenth of a second, which is what the
  /// screen shows; the end of the video stays exactly that.
  Duration _snap(double milliseconds) {
    final duration = _duration!;
    return milliseconds >= duration.inMilliseconds
        ? duration
        : Duration(milliseconds: (milliseconds / 100).round() * 100);
  }

  void _onSliderChanged(RangeValues values) {
    final start = _snap(values.start);
    final end = _snap(values.end);
    setState(() {
      // A move too small to change either says nothing new.
      if (start != _range.start) {
        _isDraggingStart = true;
        _range = _range.withStart(start);
        _realStart = null;
      } else if (end != _range.end) {
        _isDraggingStart = false;
        _range = _range.withEnd(end, _duration!);
      }
    });
  }

  void _moveStart(Duration by) {
    setState(() {
      _range = _range.withStart(_range.start + by);
      _realStart = null;
    });
    _showStart();
  }

  void _moveEnd(Duration by) {
    setState(() => _range = _range.withEnd(_range.end + by, _duration!));
    unawaited(_player?.seekTo(_range.end));
  }

  void _showStart() {
    unawaited(_player?.seekTo(_range.start));
    unawaited(_lookUpStart());
  }

  Future<void> _lookUpStart() async {
    final lookup = ++_startLookups;
    final Duration start;
    try {
      start = await _downloads.trimStartFor(widget.task, _range.start);
    } on VideoTrimException {
      // The note about key frames stands on its own.
      return;
    }
    // A later move has its own answer coming.
    if (!mounted || lookup != _startLookups) return;
    setState(() => _realStart = start);
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    unawaited(_player?.pause());
    setState(() => _progress = 0);
    try {
      final part = await _downloads.trimVideo(
        widget.task,
        range: _range,
        duration: _duration!,
        l10n: l10n,
        options: context.read<SettingsProvider>().downloadOptions,
        deleteOriginal: _deleteOriginal,
        onProgress: (progress) {
          if (mounted) setState(() => _progress = progress);
        },
      );
      if (mounted) Navigator.pop(context, part);
    } on VideoTrimException catch (error) {
      if (!mounted) return;
      setState(() => _progress = null);
      final message = switch (error.kind) {
        VideoTrimFailureKind.cancelled => null,
        VideoTrimFailureKind.outOfSpace => l10n.trimOutOfSpace,
        VideoTrimFailureKind.sourceMissing => l10n.localFileMissing,
        _ => l10n.trimFailed,
      };
      if (message == null) return;
      debugPrint('Trim failed: $error');
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final duration = _duration;
    final isCutting = _progress != null;
    return PopScope(
      // Leaving stops the cut first; the next Back leaves the screen.
      canPop: !isCutting,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_downloads.cancelTrim());
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.trimTitle)),
        body: SafeArea(
          child: duration == null && !_isUnreadable
              ? const Center(child: CircularProgressIndicator())
              : duration == null || !TrimRange.canTrim(duration)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      duration == null
                          ? l10n.trimUnreadable
                          : l10n.trimVideoTooShort,
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_player != null) ...[
                      _buildPreview(context, _player!),
                      const SizedBox(height: 16),
                    ],
                    // Nothing may move while the part is being written.
                    AbsorbPointer(
                      absorbing: isCutting,
                      child: Opacity(
                        opacity: isCutting ? 0.5 : 1,
                        child: _buildPicker(context, duration),
                      ),
                    ),
                  ],
                ),
        ),
        bottomNavigationBar: duration == null || !TrimRange.canTrim(duration)
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: isCutting
                      ? _buildProgress(context)
                      : ElevatedButton.icon(
                          key: const Key('trim_save'),
                          onPressed: _range.problemIn(duration) == null
                              ? () => unawaited(_save())
                              : null,
                          icon: const Icon(Icons.content_cut_rounded, size: 18),
                          label: Text(l10n.trimSave),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                ),
              ),
      ),
    );
  }

  Widget _buildPreview(BuildContext context, VideoPlayerController player) {
    return Semantics(
      button: true,
      label: context.l10n.preview,
      child: GestureDetector(
        onTap: () => unawaited(_togglePlay()),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.4,
          ),
          color: Colors.black,
          alignment: Alignment.center,
          child: AspectRatio(
            aspectRatio: player.value.aspectRatio > 0
                ? player.value.aspectRatio
                : 16 / 9,
            child: Stack(
              alignment: Alignment.center,
              children: [
                VideoPlayer(player),
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: player,
                  builder: (context, value, _) => value.isPlaying
                      ? const SizedBox.shrink()
                      : const Icon(
                          Icons.play_circle_fill_rounded,
                          size: 56,
                          color: Colors.white70,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPicker(BuildContext context, Duration duration) {
    final l10n = context.l10n;
    final small = Theme.of(context).textTheme.bodySmall;
    final realStart = _realStart;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RangeSlider(
          key: const Key('trim_slider'),
          max: duration.inMilliseconds.toDouble(),
          values: RangeValues(
            _range.start.inMilliseconds.toDouble(),
            _range.end.inMilliseconds.toDouble(),
          ),
          semanticFormatterCallback: (value) =>
              Formatters.formatTimestamp(Duration(milliseconds: value.round())),
          onChanged: _onSliderChanged,
          onChangeEnd: (_) {
            if (_isDraggingStart) {
              _showStart();
            } else {
              unawaited(_player?.seekTo(_range.end));
            }
          },
        ),
        _TrimPoint(
          key: const Key('trim_start'),
          label: l10n.trimStart,
          at: _range.start,
          onEarlier: () => _moveStart(-_nudge),
          onLater: () => _moveStart(_nudge),
        ),
        _TrimPoint(
          key: const Key('trim_end'),
          label: l10n.trimEnd,
          at: _range.end,
          onEarlier: () => _moveEnd(-_nudge),
          onLater: () => _moveEnd(_nudge),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.trimLength(Formatters.formatTimestamp(_range.length)),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Text(l10n.trimKeyFrameNote, style: small),
        if (realStart != null && _range.start - realStart >= _shownShift) ...[
          const SizedBox(height: 4),
          Text(
            l10n.trimRealStart(Formatters.formatTimestamp(realStart)),
            key: const Key('trim_real_start'),
            style: small?.copyWith(
              color: AppColors.info,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (_canDeleteOriginal)
          CheckboxListTile(
            key: const Key('trim_delete_original'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _deleteOriginal,
            onChanged: (value) =>
                setState(() => _deleteOriginal = value ?? false),
            title: Text(l10n.trimDeleteOriginal),
            subtitle: Text(l10n.trimDeleteOriginalDescription),
          )
        else
          Text(l10n.trimOriginalKept, style: small),
      ],
    );
  }

  /// A smaller move than this reads the same on the screen.
  static const _shownShift = Duration(milliseconds: 100);

  Widget _buildProgress(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.l10n.trimming),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: _progress),
            ],
          ),
        ),
        const SizedBox(width: 12),
        TextButton(
          key: const Key('trim_cancel'),
          onPressed: () => unawaited(_downloads.cancelTrim()),
          child: Text(context.l10n.cancel),
        ),
      ],
    );
  }
}

/// One end of the part: where it is, and a second either way for videos too
/// long for the slider to be exact.
class _TrimPoint extends StatelessWidget {
  const _TrimPoint({
    super.key,
    required this.label,
    required this.at,
    required this.onEarlier,
    required this.onLater,
  });

  final String label;
  final Duration at;
  final VoidCallback onEarlier;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          icon: const Icon(Icons.remove_rounded),
          tooltip: context.l10n.trimEarlier,
          onPressed: onEarlier,
        ),
        Text(
          Formatters.formatTimestamp(at),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.add_rounded),
          tooltip: context.l10n.trimLater,
          onPressed: onLater,
        ),
      ],
    );
  }
}
