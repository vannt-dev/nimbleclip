import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/download_options.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/quality_descriptor.dart';
import 'package:nimble_clip/models/stream_source.dart';
import 'package:nimble_clip/models/video_metadata.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/providers/download_provider.dart';
import 'package:nimble_clip/services/audio/audio_converter.dart';
import 'package:nimble_clip/services/audio/audio_tagger.dart';
import 'package:nimble_clip/services/audio/audio_tags.dart';
import 'package:nimble_clip/services/download_service.dart';
import 'package:nimble_clip/services/slideshow/slideshow_renderer.dart';

import 'support/inert_download_service.dart';
import 'support/memory_storage.dart';

/// When a finished audio download is tagged: after any MP3 conversion and
/// before the Music library gets its copy, and never when it is not wanted.

/// The order things happened in, across the fakes.
final List<String> _events = [];

class _FileDownloadService extends InertDownloadService {
  _FileDownloadService(this.directory);

  final Directory directory;

  @override
  Future<void> startDownload({
    required DownloadTask task,
    required DownloadProgressCallback onProgress,
    required void Function(DownloadTask task, String filePath) onComplete,
    required void Function(DownloadTask task, String error) onError,
    required AppLocalizations l10n,
    bool autoSaveToGallery = true,
  }) async {
    final file = File('${directory.path}/${task.id}.${task.format}');
    await file.writeAsBytes(List.filled(64, 1));
    task
      ..filePath = file.path
      ..status = DownloadStatus.completed
      ..progress = 1
      ..totalBytes = 64
      ..receivedBytes = 64
      ..completedAt = DateTime.now();
    onComplete(task, file.path);
  }
}

class _Library extends MemoryStorage {
  _Library(super.downloadDir);

  @override
  Future<bool> saveToGallery(
    String filePath, {
    bool isAudio = false,
    bool isImage = false,
  }) async {
    _events.add('save ${File(filePath).lengthSync()}');
    return true;
  }

  @override
  Future<String?> galleryUri(
    String filePath, {
    required bool isImage,
    bool isAudio = false,
  }) async => null;
}

/// Grows the file by a few bytes, as a tag would, and records the request.
class _Tagger implements AudioTagger {
  final List<({String path, AudioTagRequest request})> calls = [];
  bool changes = true;

  @override
  bool get isSupported => true;

  @override
  Future<bool> tag(
    String path,
    AudioTagRequest request, {
    bool Function()? stillWanted,
  }) async {
    calls.add((path: path, request: request));
    _events.add('tag');
    if (!changes || (stillWanted != null && !stillWanted())) return false;
    File(path).writeAsBytesSync([9, 9, 9], mode: FileMode.append);
    return true;
  }
}

class _Converter implements AudioConverter {
  @override
  bool get isSupported => true;

  @override
  Future<String> toMp3({
    required String sourcePath,
    required String outputPath,
    required String jobId,
    void Function(double progress)? onProgress,
  }) async {
    _events.add('convert');
    await File(outputPath).writeAsBytes(List.filled(20, 2));
    return outputPath;
  }

  @override
  Future<void> cancel(String jobId) async {}
}

class _Muxer implements SlideshowRenderer {
  @override
  bool get isSupported => true;

  @override
  Future<bool> canMergeStreams() async => true;

  @override
  Future<String> mux({
    required String videoPath,
    required String audioPath,
    required String outputPath,
    String? renderId,
    bool audioOptional = false,
    bool audioOnly = false,
    void Function(double progress)? onProgress,
  }) async {
    await File(outputPath).writeAsString('m4a');
    return outputPath;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

VideoMetadata _post({bool audio = true}) => VideoMetadata(
  id: 'post',
  originalUrl: 'https://example.com/post',
  title: 'Song',
  author: 'Channel',
  coverUrl: 'https://i.example.com/cover.jpg',
  platform: VideoPlatform.youtube,
  qualities: [
    if (audio)
      VideoQualityOption.audio(
        id: 'audio',
        label: const AudioM4a(128),
        quality: 'Audio',
        format: 'm4a',
        downloadUrl: 'https://cdn.example.com/a.m4a',
      )
    else
      VideoQualityOption(
        id: 'video',
        label: const VideoWithAudio('720p'),
        quality: '720p',
        format: 'mp4',
        downloadUrl: 'https://cdn.example.com/v.mp4',
      ),
  ],
);

VideoMetadata _streamedSound() => VideoMetadata(
  id: 'clip',
  originalUrl: 'https://video.example/watch/42',
  title: 'A clip',
  author: 'video.example',
  coverUrl: 'https://video.example/cover.jpg',
  platform: VideoPlatform.generic,
  qualities: [
    VideoQualityOption.stream(
      id: 'stream_audio',
      label: const OriginalAudio(),
      quality: 'Audio AAC',
      format: 'm4a',
      kind: MediaKind.audio,
      source: const HlsSource(
        videoPlaylistUrl: 'https://cdn.example/audio/en.m3u8',
      ),
    ),
  ],
);

Future<void> _until(bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 15));
  while (!done() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  late Directory root;
  late _Library library;
  late _Tagger tagger;

  setUp(() {
    _events.clear();
    root = Directory.systemTemp.createTempSync('nimbleclip_tagging');
    library = _Library(Directory('${root.path}/downloads')..createSync());
    tagger = _Tagger();
  });
  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  DownloadProvider provider({bool toMp3 = false, bool tagging = true}) =>
      DownloadProvider(
          downloadService: _FileDownloadService(library.downloadDir),
          storageService: library,
          historyRepository: library,
          fileActions: library,
          audioConverter: _Converter(),
          audioTagger: tagger,
          slideshowRenderer: _Muxer(),
          hlsFetcher: (url, into, {onProgress, isCancelled}) =>
              into.writeAsString('sound'),
          slideshowWorkspace: () async =>
              Directory('${root.path}/work')..createSync(recursive: true),
        )
        ..convertAudioToMp3 = toMp3
        ..tagAudioFiles = tagging;

  Future<DownloadTask> start(
    DownloadProvider downloads, {
    VideoMetadata? metadata,
    bool save = true,
  }) async {
    final post = metadata ?? _post();
    await downloads.startNewDownloads(
      metadata: post,
      qualities: post.qualities,
      l10n: l10n,
      options: DownloadOptions(autoSaveToGallery: save),
    );
    // The newest first: a later provider also restores the earlier ones.
    return downloads.allTasks.first;
  }

  test('an audio download is tagged before the library gets it', () async {
    final task = await start(provider());
    await _until(() => _events.contains('save 67'));

    final call = tagger.calls.single;
    expect(call.path, task.filePath);
    expect(call.request.title, 'Song');
    expect(call.request.artist, 'Channel');
    expect(call.request.coverUrl, 'https://i.example.com/cover.jpg');
    // The library copy is the tagged file, three bytes longer.
    expect(_events, ['tag', 'save 67']);
    expect(task.status, DownloadStatus.completed);
    expect(task.totalBytes, 67);
    expect(task.receivedBytes, 67);
    expect(task.errorMessage, isNull);
  });

  test('the MP3 made on the device is the file that is tagged', () async {
    final task = await start(provider(toMp3: true));
    await _until(() => _events.contains('save 23'));

    expect(_events, ['convert', 'tag', 'save 23']);
    expect(tagger.calls.single.path, endsWith('.mp3'));
    expect(tagger.calls.single.path, task.filePath);
  });

  test('sound joined from a stream is tagged too', () async {
    final task = await start(provider(), metadata: _streamedSound());
    await _until(() => _events.any((e) => e.startsWith('save')));

    expect(_events.first, 'tag');
    expect(tagger.calls.single.path, task.filePath);
    expect(tagger.calls.single.request.title, 'A clip');
  });

  test('nothing is tagged when the setting is off, or for a video', () async {
    for (final (metadata, tagging) in [
      (_post(), false),
      (_post(audio: false), true),
    ]) {
      final task = await start(
        provider(tagging: tagging),
        metadata: metadata,
        save: false,
      );
      await _until(() => task.status == DownloadStatus.completed);
      await _settle();
    }

    expect(tagger.calls, isEmpty);
  });

  test('a file that could not be tagged still completes as it was', () async {
    tagger.changes = false;
    final task = await start(provider(), save: false);
    await _until(() => tagger.calls.isNotEmpty);
    await _settle();

    expect(task.status, DownloadStatus.completed);
    expect(task.totalBytes, 64);
    expect(task.errorMessage, isNull);
    expect(File(task.filePath!).lengthSync(), 64);
  });
}
