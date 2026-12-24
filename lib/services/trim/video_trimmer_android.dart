import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'video_trimmer.dart';

/// Cuts through Android's own media classes behind
/// `com.vannt.nimbleclip/trim`.
class MethodChannelVideoTrimmer implements VideoTrimmer {
  const MethodChannelVideoTrimmer();

  static const MethodChannel _channel = MethodChannel(
    'com.vannt.nimbleclip/trim',
  );

  /// Progress listeners by job id; static because the channel's one handler
  /// is, and keyed so a late event from a finished job reaches nobody.
  static final Map<String, void Function(double)> _listeners = {};
  static bool _handlerInstalled = false;

  static void _installHandler() {
    if (_handlerInstalled) return;
    _handlerInstalled = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'progress') return null;
      final arguments = call.arguments;
      if (arguments is! Map) return null;
      final id = arguments['jobId'] as String?;
      final progress = (arguments['progress'] as num?)?.toDouble();
      if (id == null || progress == null) return null;
      _listeners[id]?.call(progress.clamp(0.0, 1.0));
      return null;
    });
  }

  /// This file is also what iOS and desktop import, so the runtime check is
  /// what keeps the option away from them.
  @override
  bool get isSupported => !kIsWeb && Platform.isAndroid;

  @override
  Future<Duration> durationOf(String sourcePath) =>
      _askTime('duration', {'sourcePath': sourcePath});

  @override
  Future<Duration> keyFrameBefore(String sourcePath, Duration start) =>
      _askTime('keyFrameBefore', {
        'sourcePath': sourcePath,
        'startMs': start.inMilliseconds,
      });

  @override
  Future<TrimmedVideo> trim({
    required String sourcePath,
    required Duration start,
    required Duration? end,
    required String outputPath,
    required String jobId,
    void Function(double progress)? onProgress,
  }) async {
    if (onProgress != null) {
      _installHandler();
      _listeners[jobId] = onProgress;
    }
    try {
      final result = await _ask<Map<Object?, Object?>>('trim', {
        'sourcePath': sourcePath,
        'startMs': start.inMilliseconds,
        'endMs': end?.inMilliseconds,
        'outputPath': outputPath,
        'jobId': jobId,
      });
      final startMs = result?['startMs'] as int?;
      final format = result?['format'] as String?;
      if (startMs == null || format == null) {
        throw const VideoTrimException(
          VideoTrimFailureKind.failed,
          detail: 'the trimmer did not say what it wrote',
        );
      }
      return (start: Duration(milliseconds: startMs), format: format);
    } finally {
      _listeners.remove(jobId);
    }
  }

  @override
  Future<void> cancel(String jobId) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('cancel', {'jobId': jobId});
    } on PlatformException {
      // The job ended on its own between the tap and this call.
    } on MissingPluginException {
      // An older build without the channel has nothing to stop.
    }
  }

  Future<Duration> _askTime(
    String method,
    Map<String, Object?> arguments,
  ) async {
    final milliseconds = await _ask<int>(method, arguments);
    if (milliseconds == null) {
      throw const VideoTrimException(VideoTrimFailureKind.failed);
    }
    return Duration(milliseconds: milliseconds);
  }

  Future<T?> _ask<T>(String method, Map<String, Object?> arguments) async {
    if (!isSupported) {
      throw const VideoTrimException(VideoTrimFailureKind.unavailable);
    }
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (error) {
      throw VideoTrimException(switch (error.code) {
        'cancelled' => VideoTrimFailureKind.cancelled,
        'out_of_space' => VideoTrimFailureKind.outOfSpace,
        _ => VideoTrimFailureKind.failed,
      }, detail: error.message);
    } on MissingPluginException catch (error) {
      throw VideoTrimException(
        VideoTrimFailureKind.unavailable,
        detail: error.message,
      );
    }
  }
}

VideoTrimmer createVideoTrimmer() => const MethodChannelVideoTrimmer();
