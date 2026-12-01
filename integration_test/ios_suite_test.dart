import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gal/gal.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nimble_clip/core/utils/platform_file.dart';
import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/services/background_download_service.dart';
import 'package:nimble_clip/services/background_stream_pairs.dart';
import 'package:nimble_clip/services/download_history_repository.dart';
import 'package:nimble_clip/services/download_service.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';

/// Checks of the storage, download and Photos paths on an iOS simulator.
///
/// Run the fixture server on the Mac first; a simulator shares its network:
///
///   node tool/fixture_server.js
///   flutter test integration_test/ios_suite_test.dart -d `<simulator>`
///
/// The Photos group needs access granted beforehand, as no one is there to
/// answer the prompt; tool/run_ios_simulator_ci.sh does that.
const String fixtureHost = String.fromEnvironment(
  'FIXTURE_HOST',
  defaultValue: 'http://127.0.0.1:8097',
);

DownloadTask fixtureTask({
  required String id,
  required String title,
  String path = '/sample.mp4',
  int? partBytes,
}) {
  return DownloadTask(
    id: id,
    videoId: 'fixture',
    title: title,
    author: 'Fixture',
    thumbnailUrl: '',
    downloadUrl: '$fixtureHost$path',
    originalUrl: '$fixtureHost/sample.mp4',
    platform: VideoPlatform.generic,
    qualityLabel: 'Original',
    partBytes: partBytes,
  );
}

/// Waits for [done] to hold, for a transfer that takes a moment to start.
Future<void> _until(bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (!done() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

Future<List<int>> _fetch(String path) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse('$fixtureHost$path'));
    final response = await request.close();
    return [await for (final chunk in response) ...chunk];
  } on SocketException {
    return const [];
  } finally {
    client.close();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final l10n = lookupAppLocalizations(const Locale('en'));

  final service = DownloadService();
  late String downloadDir;
  late List<int> fixtureBytes;

  setUpAll(() async {
    downloadDir = (await PlatformFileHelper.getDownloadDirectoryPath())!;
    fixtureBytes = await _fetch('/sample.mp4');
    expect(
      fixtureBytes.length,
      greaterThan(100000),
      reason:
          'fixture server not reachable at $fixtureHost; '
          'start it with `node tool/fixture_server.js`',
    );
  });

  group('storage', () {
    test('the download directory is in the app\'s Documents', () async {
      expect(downloadDir, endsWith('/Documents/NimbleClip'));
      final probe = File('$downloadDir/.probe');
      await probe.writeAsString('ok');
      expect(await probe.readAsString(), 'ok');
      await probe.delete();
    });

    // The folder before an update, as iOS names it; see container.log of
    // tool/run_ios_simulator_ci.sh for the move itself.
    test('a file saved before the app was moved is found', () async {
      final file = File('$downloadDir/moved_probe.mp4');
      await file.writeAsString('ok');
      final stored = file.path.replaceFirst(
        RegExp(r'/Application/[^/]+/'),
        '/Application/00000000-0000-0000-0000-000000000000/',
      );
      expect(File(stored).existsSync(), isFalse);
      final task = fixtureTask(id: 'aaaaaa07-move', title: 'Moved')
        ..status = DownloadStatus.completed
        ..filePath = stored;

      SharedPreferences.setMockInitialValues({});
      await SharedPreferencesDownloadHistoryRepository().saveHistory([
        task.toJson(),
      ]);
      final loaded = await SharedPreferencesDownloadHistoryRepository()
          .loadHistory();
      expect(loaded.single.filePath, file.path);
      expect(File(loaded.single.filePath!).existsSync(), isTrue);
      await file.delete();
    });

    test('reports and clears the download directory', () async {
      final file = File('$downloadDir/cache_probe.bin');
      await file.writeAsBytes(List.filled(4096, 0));
      expect(
        await PlatformFileHelper.calculateCacheSize(downloadDir),
        greaterThanOrEqualTo(4096),
      );
      await PlatformFileHelper.clearDownloads(downloadDir);
      expect(file.existsSync(), isFalse);
    });
  });

  group('foreground download', () {
    Future<String?> run(DownloadTask task, {bool saveToPhotos = false}) async {
      String? failure;
      await service.startDownload(
        task: task,
        l10n: l10n,
        autoSaveToGallery: saveToPhotos,
        onProgress: (_, _, _, _, _) {},
        onComplete: (_, _) {},
        onError: (_, error) => failure = error,
      );
      return failure;
    }

    test('a whole file arrives and plays', () async {
      final task = fixtureTask(id: 'aaaaaa01-full', title: 'Full');
      expect(await run(task), isNull);
      expect(task.status, DownloadStatus.completed);
      final file = File(task.filePath!);
      expect(await file.readAsBytes(), fixtureBytes);

      final player = VideoPlayerController.file(file);
      await player.initialize();
      expect(player.value.duration, greaterThan(Duration.zero));
      await player.dispose();
      await file.delete();
    });

    test('an HTML page in place of the video is rejected', () async {
      final task = fixtureTask(
        id: 'aaaaaa06-html',
        title: 'Invalid',
        path: '/invalid.mp4',
      );
      expect(await run(task), contains('invalid or unsupported'));
      expect(task.status, DownloadStatus.failed);
      expect(File(task.filePath!).existsSync(), isFalse);
    });

    test('a partial file is resumed', () async {
      final task = fixtureTask(id: 'aaaaaa02-resu', title: 'Resumable');
      final savePath = '$downloadDir/${service.buildFileName(task)}';
      await File(
        savePath,
      ).writeAsBytes(fixtureBytes.sublist(0, fixtureBytes.length ~/ 3));
      task.filePath = savePath;
      expect(await run(task), isNull);
      expect(await File(savePath).readAsBytes(), fixtureBytes);
      await File(savePath).delete();
    });

    test('a server without ranges starts the file over', () async {
      final task = fixtureTask(
        id: 'aaaaaa03-nora',
        title: 'No range',
        path: '/sample.mp4?norange',
      );
      final savePath = '$downloadDir/${service.buildFileName(task)}';
      await File(savePath).writeAsBytes(List.filled(1000, 0x41));
      task.filePath = savePath;
      expect(await run(task), isNull);
      expect(await File(savePath).readAsBytes(), fixtureBytes);
      await File(savePath).delete();
    });
  });

  group('background download', () {
    // One for the group: background_downloader's updates can be listened to
    // once in a process, so a second service would hear nothing.
    late BackgroundDownloadService background;
    late Directory scratch;

    setUpAll(() async {
      scratch = Directory(
        '${(await getApplicationSupportDirectory()).path}/parts_test',
      );
      background = BackgroundDownloadService(
        requestNotificationPermission: false,
        streamPairs: BackgroundStreamPairs(root: () async => scratch),
      );
    });
    tearDownAll(() => background.dispose());

    Future<String?> run(DownloadTask task) async {
      String? failure;
      await background.startDownload(
        task: task,
        l10n: l10n,
        autoSaveToGallery: false,
        onProgress: (_, _, _, _, _) {},
        onComplete: (_, _) {},
        onError: (_, error) => failure = error,
      );
      return failure;
    }

    List<FileSystemEntity> leftovers() =>
        scratch.existsSync() ? scratch.listSync() : const <FileSystemEntity>[];

    test('one transfer arrives whole', () async {
      final task = fixtureTask(id: 'aaaaaa00-back', title: 'Background');
      expect(await run(task), isNull);
      expect(task.status, DownloadStatus.completed);
      expect(await File(task.filePath!).readAsBytes(), fixtureBytes);
      await File(task.filePath!).delete();
    });

    test('a download in parts arrives whole', () async {
      final task = fixtureTask(
        id: 'aaaaaa00-part',
        title: 'In parts',
        partBytes: fixtureBytes.length ~/ 4 + 1,
      );
      expect(await run(task), isNull);
      expect(await File(task.filePath!).readAsBytes(), fixtureBytes);
      expect(File('${task.filePath}.part').existsSync(), isFalse);
      expect(leftovers(), isEmpty);
      await File(task.filePath!).delete();
    });

    test('a cancelled download in parts leaves nothing', () async {
      final task = fixtureTask(
        id: 'aaaaaa00-pcan',
        title: 'Cancelled',
        path: '/sample.mp4?slow=1',
        partBytes: fixtureBytes.length ~/ 4 + 1,
      );
      final done = run(task);
      await _until(() => background.isRunning(task.id));
      final path = task.filePath!;
      background.cancelDownload(task.id);
      await done;
      expect(task.status, DownloadStatus.cancelled);
      expect(File(path).existsSync(), isFalse);
      expect(leftovers(), isEmpty);
    });

    test('a paused download in parts carries on', () async {
      final task = fixtureTask(
        id: 'aaaaaa00-ppau',
        title: 'Paused',
        path: '/sample.mp4?slow=1',
        partBytes: fixtureBytes.length ~/ 4 + 1,
      );
      final first = run(task);
      await _until(() => background.isRunning(task.id));
      expect(background.pauseDownload(task.id), isTrue);
      await first;
      expect(task.status, DownloadStatus.paused);

      task.status = DownloadStatus.queued;
      expect(await run(task), isNull);
      expect(await File(task.filePath!).readAsBytes(), fixtureBytes);
      await File(task.filePath!).delete();
    });
  });

  group('Photos', () {
    late File video;
    late File picture;

    setUpAll(() async {
      video = File('$downloadDir/photos_probe.mp4');
      await video.writeAsBytes(fixtureBytes);
      picture = File('$downloadDir/photos_probe.png');
      await picture.writeAsBytes(await _fetch('/large.png'));
    });
    tearDownAll(() async {
      await video.delete();
      await picture.delete();
    });

    const limit = Timeout(Duration(seconds: 60));

    test('a video is saved', () async {
      expect(await PlatformFileHelper.saveToGallery(video.path), isTrue);
    }, timeout: limit);

    test('a picture is saved', () async {
      expect(
        await PlatformFileHelper.saveToGallery(picture.path, isImage: true),
        isTrue,
      );
    }, timeout: limit);

    test('a picture is saved to an album, twice', () async {
      // A prompt nobody answers would hold the test up until it times out.
      expect(
        await Gal.hasPermission(toAlbum: true),
        isTrue,
        reason: 'the simulator did not take the Photos access given to it',
      );
      for (var i = 0; i < 2; i++) {
        expect(
          await PlatformFileHelper.saveToGallery(
            picture.path,
            isImage: true,
            folder: 'NimbleClip test',
          ),
          isTrue,
        );
      }
    }, timeout: limit);

    test('audio is not offered to a shared library', () async {
      expect(PlatformFileHelper.canSaveAudioToLibrary, isFalse);
      expect(
        await PlatformFileHelper.saveToGallery(video.path, isAudio: true),
        isFalse,
      );
    });
  });
}
