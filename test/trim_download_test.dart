import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/core/utils/trim_range.dart';
import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/download_options.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/merge_source.dart';
import 'package:nimble_clip/models/quality_descriptor.dart';
import 'package:nimble_clip/models/video_metadata.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/providers/download_provider.dart';
import 'package:nimble_clip/services/trim/video_trimmer.dart';

import 'support/fake_device.dart';
import 'support/fake_video_trimmer.dart';

const _duration = Duration(seconds: 10);
const _range = TrimRange(Duration(seconds: 3), Duration(seconds: 8));

const _inApp = DownloadOptions(autoSaveToGallery: false);
const _defaults = DownloadOptions(removeCacheAfterGallery: true);

const _post = VideoMetadata(
  id: 'post',
  originalUrl: 'https://example.com/post',
  title: 'Sunset',
  author: 'Ana',
  coverUrl: '',
  platform: VideoPlatform.tiktok,
  qualities: [
    VideoQualityOption.video(
      id: 'hd',
      label: Hd720(),
      quality: '720p',
      format: 'mp4',
      downloadUrl: 'https://cdn.example.com/v.mp4',
    ),
  ],
);

const _joined = VideoQualityOption.merged(
  id: 'joined',
  label: VideoWithAudio('1080p'),
  quality: '1080p',
  source: MergeSource(
    videoUrl: 'https://cdn.example.com/video',
    audioUrl: 'https://cdn.example.com/audio',
    partBytes: 1 << 20,
  ),
);

Future<void> _until(bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (!done() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  late Directory directory;
  late FakeDevice device;
  late InstantGateway gateway;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('nimbleclip_trim_test');
    device = FakeDevice(directory);
    gateway = InstantGateway(directory);
  });
  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  DownloadProvider providerWith(FakeVideoTrimmer trimmer) {
    final provider = DownloadProvider(
      downloadService: gateway,
      storageService: device,
      historyRepository: device,
      fileActions: device,
      videoTrimmer: trimmer,
      slideshowRenderer: FakeJoiner(),
      streamFetcher: (url, into, {onBytes, isCancelled}) async {
        into.writeAsBytesSync([1, 2, 3]);
        onBytes?.call(3);
      },
      slideshowWorkspace: () async =>
          Directory.systemTemp.createTempSync('nimbleclip_trim_work'),
    );
    addTearDown(provider.dispose);
    return provider;
  }

  Future<DownloadTask> download(
    DownloadProvider provider, {
    DownloadOptions options = _inApp,
    bool holdForTrim = false,
  }) async {
    final task = (await provider.startNewDownloads(
      metadata: _post,
      qualities: _post.qualities,
      l10n: l10n,
      options: options,
      holdForTrim: holdForTrim,
    )).single;
    await _until(() => task.isDone);
    // Whatever follows the transfer: the gallery copy, removing the app's own.
    await Future<void>.delayed(const Duration(milliseconds: 30));
    return task;
  }

  List<String> files() =>
      [for (final entry in directory.listSync()) FakeDevice.nameOf(entry.path)]
        ..sort();

  group('a part of a finished video', () {
    test('becomes a download of its own and leaves the video alone', () async {
      final trimmer = FakeVideoTrimmer();
      final provider = providerWith(trimmer);
      final video = await download(provider);
      final progress = <double>[];

      final part = await provider.trimVideo(
        video,
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
        onProgress: progress.add,
      );

      final call = trimmer.calls.single;
      expect(call.sourcePath, video.filePath);
      expect(call.start, _range.start);
      expect(call.end, _range.end);
      expect(progress, [0.5, 1]);

      expect(part.status, DownloadStatus.completed);
      expect(part.id, isNot(video.id));
      expect(part.title, 'Sunset');
      expect(part.qualityLabel, video.qualityLabel);
      expect(part.isTrimmed, isTrue);
      expect(part.trimStartMs, 3000);
      expect(part.trimEndMs, 8000);
      expect(part.durationSeconds, 5);
      expect(part.totalBytes, 20);
      expect(File(part.filePath!).lengthSync(), 20);

      expect(provider.allTasks, [part, video]);
      expect(device.stored.keys, unorderedEquals([part.id, video.id]));
      expect(DownloadTask.fromJson(device.stored[part.id]!).isTrimmed, isTrue);
      expect(File(video.filePath!).lengthSync(), 64);
      expect(files(), hasLength(2));
      expect(device.gallery, isEmpty);
    });

    test('says where it really starts when that is a key frame', () async {
      final provider = providerWith(
        FakeVideoTrimmer(keyFrame: const Duration(milliseconds: 1500)),
      );
      final part = await provider.trimVideo(
        await download(provider),
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
      );
      expect(part.trimStartMs, 1500);
      expect(part.trimEndMs, 8000);
      expect(part.durationSeconds, 7);
    });

    test('runs to the end of the video when the end was not moved', () async {
      final trimmer = FakeVideoTrimmer();
      final provider = providerWith(trimmer);
      await provider.trimVideo(
        await download(provider),
        range: const TrimRange(Duration(seconds: 3), _duration),
        duration: _duration,
        l10n: l10n,
        options: _inApp,
      );
      // Asked for by name the last frame could be lost: a length in whole
      // milliseconds is a little shorter than the video.
      expect(trimmer.calls.single.end, isNull);
    });

    test('is saved as the settings say, the video stays as it was', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(provider);
      final part = await provider.trimVideo(
        video,
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _defaults,
      );
      expect(device.gallery, [startsWith('Trimmed - ')]);
      expect(part.isSavedToGallery, isTrue);
      expect(part.galleryUri, 'content://media/${device.gallery.single}');
      // Remove local copy after saving applies to the part, not to the video.
      expect(part.filePath, isNull);
      expect(files(), [FakeDevice.nameOf(video.filePath!)]);
      expect(video.isSavedToGallery, isFalse);
    });

    test('stays in the app when the gallery refuses it', () async {
      device.galleryAccepts = false;
      final provider = providerWith(FakeVideoTrimmer());
      final part = await provider.trimVideo(
        await download(provider),
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _defaults,
      );
      expect(part.isSavedToGallery, isFalse);
      expect(File(part.filePath!).existsSync(), isTrue);
    });

    test('keeps the container the cut was written in', () async {
      final provider = providerWith(FakeVideoTrimmer(format: 'webm'));
      final part = await provider.trimVideo(
        await download(provider),
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
      );
      expect(part.format, 'webm');
      expect(part.filePath, endsWith('.webm'));
    });

    test('never takes the name of another file', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(provider);
      video.fileBaseName = 'Sunset';
      // Left by something the list does not know.
      final stranger = File('${directory.path}/Trimmed - Sunset.mp4')
        ..writeAsStringSync('mine');

      final names = <String>[];
      for (var i = 0; i < 2; i++) {
        final part = await provider.trimVideo(
          video,
          range: _range,
          duration: _duration,
          l10n: l10n,
          options: _inApp,
        );
        names.add(FakeDevice.nameOf(part.filePath!));
      }
      expect(names, ['Trimmed 2 - Sunset.mp4', 'Trimmed 3 - Sunset.mp4']);
      expect(stranger.readAsStringSync(), 'mine');
    });

    test('a name whose file moved to the gallery stays taken', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(provider);
      video.fileBaseName = 'Sunset';
      for (var i = 0; i < 2; i++) {
        await provider.trimVideo(
          video,
          range: _range,
          duration: _duration,
          l10n: l10n,
          options: _defaults,
        );
      }
      expect(device.gallery, [
        'Trimmed - Sunset.mp4',
        'Trimmed 2 - Sunset.mp4',
      ]);
    });

    test('a part of a part is measured on the whole video', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final part = await provider.trimVideo(
        await download(provider),
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
      );
      final smaller = await provider.trimVideo(
        part,
        range: const TrimRange(Duration(seconds: 1), Duration(seconds: 3)),
        duration: const Duration(seconds: 5),
        l10n: l10n,
        options: _inApp,
      );
      expect(smaller.trimStartMs, 4000);
      expect(smaller.trimEndMs, 6000);
    });
  });

  test('the whole video is never taken for its part in the gallery', () async {
    final provider = providerWith(FakeVideoTrimmer());
    for (final name in ['Sunset', null]) {
      final video = await download(provider);
      video.fileBaseName = name;
      await provider.trimVideo(
        video,
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _defaults,
      );
      final savedAs =
          name ?? FakeDevice.nameOf(video.filePath!).split('.').first;
      expect(await device.galleryUri('$savedAs.mp4', isImage: false), isNull);
    }
    expect(device.gallery, hasLength(2));
  });

  group('the whole video afterwards', () {
    test('goes when it was only in the app and that was asked for', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(provider);
      expect(provider.canDeleteAfterTrim(video), isTrue);

      final part = await provider.trimVideo(
        video,
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
        deleteOriginal: true,
      );
      expect(provider.allTasks, [part]);
      expect(device.stored.keys, [part.id]);
      expect(files(), [FakeDevice.nameOf(part.filePath!)]);
    });

    test('is never deleted once it is in the gallery', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(provider);
      await provider.saveToGalleryManually(video);
      expect(provider.canDeleteAfterTrim(video), isFalse);

      await provider.trimVideo(
        video,
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
        deleteOriginal: true,
      );
      expect(provider.allTasks, contains(video));
      expect(File(video.filePath!).existsSync(), isTrue);
      expect(device.gallery, hasLength(1));
    });

    test('stays when the cut fails or is stopped', () async {
      for (final stop in [false, true]) {
        final trimmer = stop
            ? (FakeVideoTrimmer()..gate = Completer<void>())
            : FakeVideoTrimmer(failure: VideoTrimFailureKind.failed);
        final provider = providerWith(trimmer);
        final video = await download(provider);
        final cutting = provider.trimVideo(
          video,
          range: _range,
          duration: _duration,
          l10n: l10n,
          options: _inApp,
          deleteOriginal: true,
        );
        final outcome = expectLater(
          cutting,
          throwsA(isA<VideoTrimException>()),
        );
        if (stop) {
          await _until(() => trimmer.calls.isNotEmpty);
          await provider.cancelTrim();
        }
        await outcome;
        expect(File(video.filePath!).lengthSync(), 64);
        expect(provider.allTasks, contains(video));
      }
    });
  });

  group('a cut that does not finish', () {
    test('leaves no file and no entry when it fails', () async {
      for (final kind in [
        VideoTrimFailureKind.failed,
        VideoTrimFailureKind.outOfSpace,
        VideoTrimFailureKind.sourceMissing,
      ]) {
        final provider = providerWith(FakeVideoTrimmer(failure: kind));
        final video = await download(provider);
        final before = files();
        await expectLater(
          provider.trimVideo(
            video,
            range: _range,
            duration: _duration,
            l10n: l10n,
            options: _defaults,
          ),
          throwsA(
            isA<VideoTrimException>().having((e) => e.kind, 'kind', kind),
          ),
        );
        expect(files(), before);
        expect(provider.allTasks, [video]);
        expect(device.gallery, isEmpty);
      }
    });

    test('leaves no file and no entry when it is stopped', () async {
      final trimmer = FakeVideoTrimmer()..gate = Completer<void>();
      final provider = providerWith(trimmer);
      final video = await download(provider);
      final before = files();

      final cutting = provider.trimVideo(
        video,
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _defaults,
      );
      final outcome = expectLater(
        cutting,
        throwsA(
          isA<VideoTrimException>().having(
            (e) => e.kind,
            'kind',
            VideoTrimFailureKind.cancelled,
          ),
        ),
      );
      await _until(() => trimmer.calls.isNotEmpty);
      // While it runs, what is on the disk does not pass for a video.
      expect(files().where((name) => name.endsWith('.mp4')), [
        FakeDevice.nameOf(video.filePath!),
      ]);
      await provider.cancelTrim();
      await outcome;

      expect(trimmer.cancelled, [trimmer.calls.single.jobId]);
      expect(files(), before);
      expect(provider.allTasks, [video]);
      expect(device.gallery, isEmpty);
    });

    test('a stop that comes as the last bytes land still counts', () async {
      // The cut finishes all the same: the platform was past the last point
      // where it looks for a stop.
      final trimmer = _DeafTrimmer()..gate = Completer<void>();
      final provider = providerWith(trimmer);
      final video = await download(provider);
      final before = files();
      final outcome = expectLater(
        provider.trimVideo(
          video,
          range: _range,
          duration: _duration,
          l10n: l10n,
          options: _inApp,
        ),
        throwsA(isA<VideoTrimException>()),
      );
      await _until(() => trimmer.calls.isNotEmpty);
      await provider.cancelTrim();
      await outcome;
      expect(files(), before);
      expect(provider.allTasks, [video]);
    });

    test('an empty file is a failure, not a video', () async {
      final provider = providerWith(FakeVideoTrimmer(written: 0));
      final video = await download(provider);
      final before = files();
      await expectLater(
        provider.trimVideo(
          video,
          range: _range,
          duration: _duration,
          l10n: l10n,
          options: _inApp,
        ),
        throwsA(isA<VideoTrimException>()),
      );
      expect(files(), before);
    });

    test('another one can be made after it', () async {
      final trimmer = FakeVideoTrimmer(failure: VideoTrimFailureKind.failed);
      final provider = providerWith(trimmer);
      final video = await download(provider);
      Future<DownloadTask> cut() => provider.trimVideo(
        video,
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
      );
      await expectLater(cut(), throwsA(isA<VideoTrimException>()));
      trimmer.failure = null;
      expect((await cut()).status, DownloadStatus.completed);
    });

    test('a file the last run left half written is swept', () async {
      final leftover = File('${directory.path}/abc$trimPartSuffix')
        ..writeAsBytesSync([1, 2, 3]);
      final kept = File('${directory.path}/clip.mp4')..writeAsBytesSync([1]);
      final after = DateTime.now().add(const Duration(minutes: 1));

      expect(
        await sweepLeftoverTrims(
          directory,
          writtenBefore: DateTime.now().subtract(const Duration(hours: 1)),
        ),
        0,
      );
      expect(leftover.existsSync(), isTrue);

      expect(await sweepLeftoverTrims(directory, writtenBefore: after), 1);
      expect(leftover.existsSync(), isFalse);
      expect(kept.existsSync(), isTrue);
    });
  });

  test('a range that cannot be cut never reaches the platform', () async {
    final trimmer = FakeVideoTrimmer();
    final provider = providerWith(trimmer);
    final video = await download(provider);
    for (final (range, duration) in [
      (const TrimRange.whole(_duration), _duration),
      (const TrimRange(Duration(seconds: 5), Duration(seconds: 5)), _duration),
      (const TrimRange(Duration(seconds: 5), Duration(seconds: 20)), _duration),
      (
        const TrimRange(Duration.zero, Duration(milliseconds: 500)),
        const Duration(milliseconds: 900),
      ),
    ]) {
      await expectLater(
        provider.trimVideo(video, range: range, duration: duration, l10n: l10n),
        throwsArgumentError,
      );
    }
    expect(trimmer.calls, isEmpty);
    expect(files(), hasLength(1));
  });

  test(
    'Trim is offered for finished videos on a device that can cut',
    () async {
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(provider);
      expect(provider.canTrim(video), isTrue);
      video.status = DownloadStatus.failed;
      expect(provider.canTrim(video), isFalse);

      DownloadTask finished(MediaKind kind) => DownloadTask(
        id: kind.name,
        videoId: 'post',
        title: 'Sunset',
        author: 'Ana',
        thumbnailUrl: '',
        downloadUrl: 'https://cdn.example.com/x',
        originalUrl: 'https://example.com/post',
        platform: VideoPlatform.tiktok,
        qualityLabel: 'x',
        kind: kind,
        status: DownloadStatus.completed,
        filePath: '/x',
      );
      expect(provider.canTrim(finished(MediaKind.audio)), isFalse);
      expect(provider.canTrim(finished(MediaKind.image)), isFalse);
      expect(provider.canTrim(finished(MediaKind.video)), isTrue);
      expect(
        providerWith(
          FakeVideoTrimmer(supported: false),
        ).canTrim(finished(MediaKind.video)),
        isFalse,
      );
    },
  );

  group('Trim before saving', () {
    test('keeps the whole video out of the gallery', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(
        provider,
        options: _defaults,
        holdForTrim: true,
      );
      expect(gateway.autoSaves, [false]);
      expect(video.heldForTrim, isTrue);
      expect(video.status, DownloadStatus.completed);
      expect(File(video.filePath!).existsSync(), isTrue);

      final part = await provider.trimVideo(
        video,
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _defaults,
        deleteOriginal: true,
      );
      // The part is the only thing that reached the gallery, and the only
      // thing left of the download.
      expect(device.gallery, [startsWith('Trimmed - ')]);
      expect(provider.allTasks, [part]);
      expect(files(), isEmpty);
    });

    test('a video nobody trims waits in the app and can be saved', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(
        provider,
        options: _defaults,
        holdForTrim: true,
      );
      expect(device.gallery, isEmpty);
      expect(DownloadTask.fromJson(device.stored[video.id]!).heldForTrim, true);
      expect(await provider.saveToGalleryManually(video), isTrue);
      expect(device.gallery, [FakeDevice.nameOf(video.filePath!)]);
      expect(File(video.filePath!).existsSync(), isTrue);
    });

    test('holds a video joined on the device as well', () async {
      final provider = providerWith(FakeVideoTrimmer());
      Future<DownloadTask> join({required bool holdForTrim}) async {
        await provider.startNewDownloads(
          metadata: _post,
          qualities: const [_joined],
          l10n: l10n,
          options: _defaults,
          holdForTrim: holdForTrim,
        );
        await _until(() => provider.allTasks.any((task) => task.isDone));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        return provider.allTasks.first;
      }

      final held = await join(holdForTrim: true);
      expect(held.status, DownloadStatus.completed);
      expect(held.heldForTrim, isTrue);
      expect(device.gallery, isEmpty);
      expect(File(held.filePath!).existsSync(), isTrue);

      await provider.deleteTask(held.id);
      final ordinary = await join(holdForTrim: false);
      expect(ordinary.isSavedToGallery, isTrue);
      expect(device.gallery, hasLength(1));
      expect(ordinary.filePath, isNull);
    });

    test('still holds after a failed download is retried', () async {
      gateway.failNext = true;
      final provider = providerWith(FakeVideoTrimmer());
      final video = await download(
        provider,
        options: _defaults,
        holdForTrim: true,
      );
      expect(video.status, DownloadStatus.failed);
      await provider.retryTask(video, l10n: l10n, options: _defaults);
      await _until(
        () => provider.allTasks.single.status == DownloadStatus.completed,
      );
      expect(gateway.autoSaves, [false, false]);
      expect(provider.allTasks.single.heldForTrim, isTrue);
    });

    test('an ordinary download is saved as before', () async {
      final provider = providerWith(FakeVideoTrimmer());
      await download(provider, options: _defaults);
      expect(gateway.autoSaves, [true]);
    });
  });

  group('a part is not the video', () {
    test('so the video does not count as downloaded', () async {
      final provider = providerWith(FakeVideoTrimmer());
      await provider.trimVideo(
        await download(provider),
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
        deleteOriginal: true,
      );
      expect(
        await provider.findExistingDownloads(
          metadata: _post,
          qualities: _post.qualities,
          l10n: l10n,
        ),
        isEmpty,
      );
    });

    test('and a retry does not fetch the video in its place', () async {
      final provider = providerWith(FakeVideoTrimmer());
      final part = await provider.trimVideo(
        await download(provider),
        range: _range,
        duration: _duration,
        l10n: l10n,
        options: _inApp,
      );
      part.status = DownloadStatus.failed;
      await provider.retryTask(part, l10n: l10n, options: _inApp);
      expect(gateway.autoSaves, hasLength(1));
      expect(part.status, DownloadStatus.failed);
    });
  });
}

/// Hears a stop too late: the cut comes back whole.
class _DeafTrimmer extends FakeVideoTrimmer {
  @override
  Future<void> cancel(String jobId) async => gate?.complete();
}
