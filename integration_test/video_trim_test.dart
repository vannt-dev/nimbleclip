import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nimble_clip/services/trim/video_trimmer.dart';
import 'package:path_provider/path_provider.dart';

import 'support/media_fixtures.dart';

/// On-device checks for cutting a part out of a video with Android's own
/// media classes.
///
///   flutter test integration_test/video_trim_test.dart -d emulator-5554
///
/// The videos are rendered through the slideshow channel, as in the MP3 suite.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const slideshow = MethodChannel('com.vannt.nimbleclip/slideshow');
  final trimmer = createVideoTrimmer();
  late Directory dir;
  late File video;
  late File silent;

  Future<Map<String, dynamic>> probe(File file) async => (await slideshow
      .invokeMapMethod<String, dynamic>('probe', {'path': file.path}))!;

  Future<File> render(
    String name, {
    required int seconds,
    required bool sound,
  }) async {
    final image = File('${dir.path}/frame.png')
      ..writeAsBytesSync(await solidPng());
    final tone = File('${dir.path}/tone.wav')
      ..writeAsBytesSync(
        toneWav(seconds: seconds + 1, sampleRate: 44100, channels: 2),
      );
    final rendered = await slideshow.invokeMapMethod<String, dynamic>(
      'render',
      {
        'imagePaths': [image.path],
        'audioPath': sound ? tone.path : null,
        'perImageMs': seconds * 1000,
        'width': 360,
        'height': 640,
        'outputPath': '${dir.path}/$name',
      },
    );
    return File(rendered!['filePath'] as String);
  }

  File output(String name) {
    final file = File('${dir.path}/$name');
    if (file.existsSync()) file.deleteSync();
    return file;
  }

  Matcher failsWith(VideoTrimFailureKind kind) => throwsA(
    isA<VideoTrimException>().having((error) => error.kind, 'kind', kind),
  );

  setUpAll(() async {
    dir = Directory('${(await getTemporaryDirectory()).path}/trim')
      ..createSync(recursive: true);
    video = await render('video.mp4', seconds: 6, sound: true);
    silent = await render('silent.mp4', seconds: 6, sound: false);
  });
  tearDownAll(() => dir.deleteSync(recursive: true));

  test('a part starts at a key frame and ends where it was asked to', () async {
    final before = video.readAsBytesSync();
    final length = await trimmer.durationOf(video.path);
    expect(length.inMilliseconds, inInclusiveRange(5800, 6200));

    const asked = Duration(milliseconds: 2500);
    final start = await trimmer.keyFrameBefore(video.path, asked);
    // A key frame before the one asked for, and not simply the first.
    expect(start.inMilliseconds, inInclusiveRange(1000, 2500));

    final out = output('part.mp4');
    final progress = <double>[];
    final cut = await trimmer.trim(
      sourcePath: video.path,
      start: asked,
      end: const Duration(milliseconds: 4500),
      outputPath: out.path,
      jobId: 'part',
      onProgress: progress.add,
    );
    expect(cut.start, start);
    expect(cut.format, 'mp4');

    final info = await probe(out);
    expect(info['hasVideo'], isTrue);
    expect(info['hasAudio'], isTrue);
    expect(info['width'], 360);
    expect(info['height'], 640);
    expect(
      info['durationMs'] as int,
      closeTo(4500 - start.inMilliseconds, 150),
    );
    // It can be played from its very first frame.
    expect(
      await trimmer.keyFrameBefore(out.path, Duration.zero),
      Duration.zero,
    );
    expect(progress, isNotEmpty);
    expect(progress.last, greaterThan(0.9));
    expect(video.readAsBytesSync(), before);
  });

  test('without an end it runs to the end of the video', () async {
    final out = output('tail.mp4');
    final cut = await trimmer.trim(
      sourcePath: video.path,
      start: const Duration(seconds: 3),
      end: null,
      outputPath: out.path,
      jobId: 'tail',
    );
    // Both read the same way, sound included.
    final whole = (await probe(video))['durationMs'] as int;
    expect(
      (await probe(out))['durationMs'] as int,
      closeTo(whole - cut.start.inMilliseconds, 150),
    );
  });

  test('a video without sound is cut as well', () async {
    expect((await probe(silent))['hasAudio'], isFalse);
    final out = output('silent_part.mp4');
    final cut = await trimmer.trim(
      sourcePath: silent.path,
      start: const Duration(seconds: 2),
      end: const Duration(seconds: 4),
      outputPath: out.path,
      jobId: 'silent',
    );
    final info = await probe(out);
    expect(info['hasVideo'], isTrue);
    expect(info['hasAudio'], isFalse);
    expect(
      info['durationMs'] as int,
      closeTo(4000 - cut.start.inMilliseconds, 150),
    );
  });

  test('the shortest part, and a part of a part', () async {
    final out = output('short.mp4');
    final cut = await trimmer.trim(
      sourcePath: video.path,
      start: const Duration(milliseconds: 3100),
      end: const Duration(milliseconds: 4100),
      outputPath: out.path,
      jobId: 'short',
    );
    final length = await trimmer.durationOf(out.path);
    expect(
      length.inMilliseconds,
      closeTo(4100 - cut.start.inMilliseconds, 150),
    );

    final again = output('shorter.mp4');
    await trimmer.trim(
      sourcePath: out.path,
      start: Duration.zero,
      end: const Duration(milliseconds: 500),
      outputPath: again.path,
      jobId: 'shorter',
    );
    expect(
      (await trimmer.durationOf(again.path)).inMilliseconds,
      closeTo(500, 100),
    );
  });

  test('a file that is no video fails and leaves nothing behind', () async {
    final garbage = File('${dir.path}/garbage.mp4')
      ..writeAsBytesSync(List.filled(4096, 7));
    final sound = File('${dir.path}/tone_only.wav')
      ..writeAsBytesSync(toneWav(seconds: 3, sampleRate: 44100, channels: 1));
    // The start of a real video, broken off before its index is whole.
    final broken = File('${dir.path}/broken.mp4')
      ..writeAsBytesSync(
        video.readAsBytesSync().sublist(0, video.lengthSync() ~/ 2),
      );
    final missing = File('${dir.path}/missing.mp4');
    for (final file in [garbage, sound, missing, broken]) {
      final out = output('never.mp4');
      if (file != broken) {
        await expectLater(
          trimmer.durationOf(file.path),
          failsWith(VideoTrimFailureKind.failed),
          reason: file.path,
        );
      }
      try {
        await trimmer.trim(
          sourcePath: file.path,
          start: const Duration(seconds: 4),
          end: const Duration(seconds: 6),
          outputPath: out.path,
          jobId: 'never',
        );
        // Only the half that was there can have been readable at all.
        expect(file, broken);
      } on VideoTrimException catch (error) {
        expect(error.kind, VideoTrimFailureKind.failed);
        expect(out.existsSync(), isFalse, reason: file.path);
      }
    }
  });

  /// Stops a cut of [source] and expects it to end as stopped, with nothing
  /// left of it.
  ///
  /// Copying takes a moment only, so a stop can come too late to be heard.
  /// That is no failure; the next attempt is made then.
  Future<void> expectStopped(
    File source, {
    required String name,
    required Future<Object?> Function(String job, File out) cut,
  }) async {
    final before = source.lengthSync();
    Object? error;
    for (var attempt = 0; attempt < 10 && error == null; attempt++) {
      final out = output('$name.mp4');
      // A cut that never comes back would leave the user on a screen that
      // says it is trimming.
      error = await cut(
        '$name$attempt',
        out,
      ).timeout(const Duration(seconds: 10));
      if (error != null) expect(out.existsSync(), isFalse);
    }
    expect(
      error,
      isA<VideoTrimException>().having(
        (error) => error.kind,
        'kind',
        VideoTrimFailureKind.cancelled,
      ),
    );
    expect(source.lengthSync(), before);
  }

  test('a cut stopped as it starts leaves nothing behind', () async {
    await expectStopped(
      video,
      name: 'stopped_early',
      cut: (job, out) async {
        final outcome = trimmer
            .trim(
              sourcePath: video.path,
              start: const Duration(seconds: 1),
              end: const Duration(seconds: 5),
              outputPath: out.path,
              jobId: job,
            )
            .then<Object?>((_) => null, onError: (Object error) => error);
        await trimmer.cancel(job);
        return outcome;
      },
    );
  });

  test('a cut stopped half way leaves nothing behind', () async {
    final watch = Stopwatch()..start();
    final long = await render('long.mp4', seconds: 20, sound: true);
    debugPrint('Rendered the long video in ${watch.elapsed}');
    await expectStopped(
      long,
      name: 'stopped_half_way',
      cut: (job, out) => trimmer
          .trim(
            sourcePath: long.path,
            start: Duration.zero,
            end: null,
            outputPath: out.path,
            jobId: job,
            onProgress: (progress) {
              if (progress > 0.02) unawaited(trimmer.cancel(job));
            },
          )
          .then<Object?>((_) => null, onError: (Object error) => error),
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
