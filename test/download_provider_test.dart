import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/l10n/quality_descriptor_text.dart';
import 'package:nimble_clip/models/quality_descriptor.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/download_options.dart';
import 'package:nimble_clip/models/video_metadata.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/providers/download_provider.dart';
import 'package:nimble_clip/services/connection_monitor.dart';
import 'package:nimble_clip/services/download_service.dart';
import 'package:nimble_clip/services/download_history_repository.dart';
import 'package:nimble_clip/services/media_file_actions.dart';
import 'package:nimble_clip/services/storage_service.dart';

class _ControlledDownloadService implements DownloadGateway {
  final Map<String, Completer<void>> pending = {};
  final List<String> started = [];
  int running = 0;
  int maxRunning = 0;

  @override
  Future<void> startDownload({
    required DownloadTask task,
    required DownloadProgressCallback onProgress,
    required void Function(DownloadTask task, String filePath) onComplete,
    required void Function(DownloadTask task, String error) onError,
    required AppLocalizations l10n,
    bool autoSaveToGallery = true,
  }) async {
    started.add(task.id);
    running++;
    maxRunning = running > maxRunning ? running : maxRunning;
    task.status = DownloadStatus.downloading;
    final completer = Completer<void>();
    pending[task.id] = completer;
    await completer.future;
    pending.remove(task.id);
    running--;
    task
      ..status = DownloadStatus.completed
      ..progress = 1
      ..completedAt = DateTime.now();
    onComplete(task, '/tmp/${task.id}.jpg');
  }

  void finish(String id) => pending[id]?.complete();

  @override
  void cancelDownload(String taskId) {}

  @override
  bool pauseDownload(String taskId) => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecoveringDownloadService extends _ControlledDownloadService
    implements RecoverableDownloadGateway {
  final List<String> recovered = [];

  @override
  Future<void> recoverDownloads({
    required Iterable<DownloadTask> tasks,
    required void Function(DownloadTask task) onChanged,
    required void Function(DownloadTask task) onTerminal,
  }) async {
    for (final task in tasks) {
      recovered.add(task.id);
      task
        ..status = DownloadStatus.completed
        ..progress = 1
        ..filePath = '/tmp/${task.id}.jpg'
        ..completedAt = DateTime.now();
      onTerminal(task);
    }
  }
}

/// Leaves a file behind on completion, as the real downloaders do.
class _FileDownloadService extends _ControlledDownloadService {
  @override
  Future<void> startDownload({
    required DownloadTask task,
    required DownloadProgressCallback onProgress,
    required void Function(DownloadTask task, String filePath) onComplete,
    required void Function(DownloadTask task, String error) onError,
    required AppLocalizations l10n,
    bool autoSaveToGallery = true,
  }) => super.startDownload(
    task: task,
    onProgress: onProgress,
    onComplete: (task, filePath) {
      task.filePath = filePath;
      onComplete(task, filePath);
    },
    onError: onError,
    l10n: l10n,
    autoSaveToGallery: autoSaveToGallery,
  );
}

class _MemoryStorageService
    implements StorageService, DownloadHistoryRepository, MediaFileActions {
  List<Map<String, dynamic>> history = [];
  List<Map<String, dynamic>> receipts = [];
  bool downloadsCleared = false;
  bool? galleryExistsResult;
  int historySaveCount = 0;
  int concurrentSaves = 0;
  int maxConcurrentSaves = 0;

  /// Seeds the stored history from live tasks, the way a previous run would
  /// have left it.
  void seedHistory(Iterable<DownloadTask> tasks) {
    history = tasks.map((task) => task.toJson()).toList();
  }

  void seedReceipts(Iterable<DownloadTask> tasks) {
    receipts = tasks.map((task) => task.toJson()).toList();
  }

  @override
  Future<List<DownloadTask>> loadHistory() async =>
      history.map(DownloadTask.fromJson).toList();

  @override
  Future<void> saveHistory(List<Map<String, dynamic>> snapshots) async {
    historySaveCount++;
    concurrentSaves++;
    maxConcurrentSaves = concurrentSaves > maxConcurrentSaves
        ? concurrentSaves
        : maxConcurrentSaves;
    await Future<void>.delayed(const Duration(milliseconds: 1));
    history = snapshots.toList();
    concurrentSaves--;
  }

  @override
  Future<List<DownloadTask>> loadDownloadReceipts() async =>
      receipts.map(DownloadTask.fromJson).toList();

  @override
  Future<void> saveDownloadReceipt(Map<String, dynamic> snapshot) async {
    receipts.removeWhere((entry) => entry['id'] == snapshot['id']);
    receipts.add(snapshot);
  }

  @override
  Future<void> saveDownloadReceipts(
    Iterable<Map<String, dynamic>> snapshots,
  ) async {
    for (final snapshot in snapshots) {
      await saveDownloadReceipt(snapshot);
    }
  }

  @override
  Future<void> removeDownloadReceipts(Set<String> ids) async {
    receipts.removeWhere((entry) => ids.contains(entry['id']));
  }

  @override
  Future<bool?> galleryExists(
    String filePath, {
    required bool isImage,
    bool isAudio = false,
  }) async => galleryExistsResult;

  /// Files the test puts in the download folder, by path.
  final Set<String> files = {};
  String? downloadDirectory;

  @override
  Future<String?> getDownloadDirectory() async => downloadDirectory;

  @override
  bool exists(String filePath) => files.contains(filePath);

  @override
  Future<void> clearDownloads() async {
    downloadsCleared = true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DownloadProvider _provider(
  DownloadGateway downloads,
  _MemoryStorageService storage, {
  ConnectionMonitor? connection,
}) => DownloadProvider(
  downloadService: downloads,
  storageService: storage,
  historyRepository: storage,
  fileActions: storage,
  connectionMonitor: connection,
);

/// A connection the test switches between Wi-Fi and mobile data.
class _FakeConnection implements ConnectionMonitor {
  _FakeConnection({required this.unmetered});

  bool unmetered;
  int checks = 0;
  int listeners = 0;
  late final StreamController<bool> _changes = StreamController<bool>.broadcast(
    onListen: () => listeners++,
  );

  void set(bool unmetered) {
    this.unmetered = unmetered;
    _changes.add(unmetered);
  }

  @override
  Future<bool> isUnmetered() async {
    checks++;
    return unmetered;
  }

  @override
  Stream<bool> get unmeteredChanges => _changes.stream;
}

class _PolicyDownloadService extends _ControlledDownloadService
    implements NetworkPolicyGateway {
  final List<bool> wifiOnlyCalls = [];

  @override
  Future<void> setWifiOnly(bool wifiOnly) async => wifiOnlyCalls.add(wifiOnly);
}

VideoMetadata _metadata(int count) => VideoMetadata(
  id: 'post',
  originalUrl: 'https://example.com/post',
  title: 'Post',
  author: 'Author',
  coverUrl: '',
  platform: VideoPlatform.instagram,
  qualities: List.generate(
    count,
    (index) => VideoQualityOption(
      id: 'image-${index + 1}',
      label: ImageIndex(index + 1),
      quality: 'Image ${index + 1}',
      format: 'jpg',
      downloadUrl: 'https://cdn.example.com/${index + 1}.jpg',
      kind: MediaKind.image,
    ),
  ),
);

Future<void> _flush() async {
  await Future<void>.delayed(const Duration(milliseconds: 10));
}

Future<void> _waitUntil(bool Function() condition) async {
  for (var attempt = 0; attempt < 50 && !condition(); attempt++) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  test(
    'restores an interrupted task from the native downloader database',
    () async {
      final downloads = _RecoveringDownloadService();
      final storage = _MemoryStorageService();
      storage.seedHistory([
        DownloadTask(
          id: 'native-task',
          videoId: 'video',
          title: 'Recovered',
          author: 'Author',
          thumbnailUrl: '',
          downloadUrl: 'https://cdn.example.com/recovered.jpg',
          originalUrl: 'https://example.com/post',
          platform: VideoPlatform.generic,
          qualityLabel: 'Original',
          format: 'jpg',
          kind: MediaKind.image,
          status: DownloadStatus.downloading,
        ),
      ]);

      final provider = _provider(downloads, storage);
      await _waitUntil(() => provider.allTasks.isNotEmpty);
      await _waitUntil(
        () => provider.allTasks.single.status == DownloadStatus.completed,
      );

      expect(downloads.recovered, ['native-task']);
      expect(provider.completedTasks.single.filePath, '/tmp/native-task.jpg');
    },
  );

  test('a started download persists its label as rendered text', () async {
    // The extractors now hand over a QualityDescriptor rather than a string,
    // but DownloadTask.qualityLabel is written to storage and read back by
    // builds that predate descriptors. It must stay the rendered sentence, not
    // a descriptor token, so no history migration is needed.
    final provider = _provider(
      _ControlledDownloadService(),
      _MemoryStorageService(),
    );

    final tasks = await provider.startNewDownloads(
      metadata: _metadata(1),
      qualities: _metadata(1).qualities,
      l10n: l10n,
      options: const DownloadOptions(autoSaveToGallery: false),
    );

    expect(tasks.single.qualityLabel, l10n.imageLabel(1));
    expect(tasks.single.qualityLabel, 'Image 1');
  });

  test(
    'without a file name template, downloads keep the default names',
    () async {
      final provider = _provider(
        _ControlledDownloadService(),
        _MemoryStorageService(),
      );

      final tasks = await provider.startNewDownloads(
        metadata: _metadata(1),
        qualities: _metadata(1).qualities,
        l10n: l10n,
        options: const DownloadOptions(autoSaveToGallery: false),
      );

      expect(tasks.single.fileBaseName, isNull);
    },
  );

  test(
    'a file name template names each download once, numbering repeats',
    () async {
      final storage = _MemoryStorageService();
      storage.seedHistory([
        DownloadTask(
          id: 'older',
          videoId: 'post',
          title: 'Post',
          author: 'Author',
          thumbnailUrl: '',
          downloadUrl: 'https://cdn.example.com/old.jpg',
          originalUrl: 'https://example.com/post',
          platform: VideoPlatform.instagram,
          qualityLabel: 'Image 1',
          format: 'jpg',
          kind: MediaKind.image,
          status: DownloadStatus.completed,
          fileBaseName: 'Author',
        ),
      ]);
      final provider = _provider(_ControlledDownloadService(), storage);

      final tasks = await provider.startNewDownloads(
        metadata: _metadata(2),
        qualities: _metadata(2).qualities,
        l10n: l10n,
        options: const DownloadOptions(
          autoSaveToGallery: false,
          fileNameTemplate: '{uploader}',
        ),
      );

      expect(tasks.map((task) => task.fileBaseName), [
        'Author (2)',
        'Author (3)',
      ]);
      final saved = storage.history.map(DownloadTask.fromJson);
      expect(
        saved.map((task) => task.fileBaseName),
        containsAll(['Author', 'Author (2)', 'Author (3)']),
      );
    },
  );

  test(
    'a name is numbered when the folder holds the MP3 a conversion would write',
    () async {
      final storage = _MemoryStorageService()
        ..downloadDirectory = '/downloads'
        ..files.add('/downloads/Author.mp3');
      final provider = _provider(_ControlledDownloadService(), storage)
        ..convertAudioToMp3 = true;
      final post = VideoMetadata(
        id: 'song',
        originalUrl: 'https://example.com/song',
        title: 'Song',
        author: 'Author',
        coverUrl: '',
        platform: VideoPlatform.soundcloud,
        qualities: const [
          VideoQualityOption(
            id: 'audio',
            label: OriginalAudio(),
            quality: 'Audio',
            format: 'm4a',
            downloadUrl: 'https://cdn.example.com/song.m4a',
            kind: MediaKind.audio,
          ),
        ],
      );

      final tasks = await provider.startNewDownloads(
        metadata: post,
        qualities: post.qualities,
        l10n: l10n,
        options: const DownloadOptions(
          autoSaveToGallery: false,
          fileNameTemplate: '{uploader}',
        ),
      );

      expect(tasks.single.fileBaseName, 'Author (2)');
    },
  );

  test('a picture is titled with its label as rendered text', () async {
    // The title is shown in the download list. Interpolating the descriptor
    // itself put "Instance of 'ImageIndex'" there.
    final provider = _provider(
      _ControlledDownloadService(),
      _MemoryStorageService(),
    );

    final tasks = await provider.startNewDownloads(
      metadata: _metadata(1),
      qualities: _metadata(1).qualities,
      l10n: l10n,
      options: const DownloadOptions(autoSaveToGallery: false),
    );

    expect(tasks.single.title, 'Post - Image 1');
  });

  test(
    'queue caps concurrency globally and skips a cancelled queued task',
    () async {
      final downloads = _ControlledDownloadService();
      final storage = _MemoryStorageService();
      final provider = _provider(downloads, storage);

      final tasks = await provider.startNewDownloads(
        metadata: _metadata(5),
        qualities: _metadata(5).qualities,
        l10n: l10n,
        options: const DownloadOptions(autoSaveToGallery: false),
      );
      await _flush();

      expect(downloads.started, hasLength(3));
      expect(downloads.maxRunning, provider.maxConcurrentDownloads);

      provider.cancelTask(tasks[3].id);
      for (final id in downloads.started.toList()) {
        downloads.finish(id);
      }
      await _waitUntil(() => downloads.started.contains(tasks[4].id));

      expect(downloads.started, contains(tasks[4].id));
      expect(downloads.started, isNot(contains(tasks[3].id)));
      downloads.finish(tasks[4].id);
      await _flush();
      expect(downloads.maxRunning, provider.maxConcurrentDownloads);
      expect(storage.maxConcurrentSaves, 1);
    },
  );

  test('history is persisted as a snapshot taken at save time', () async {
    final downloads = _ControlledDownloadService();
    final storage = _MemoryStorageService();
    final provider = _provider(downloads, storage);
    final metadata = _metadata(1);

    final tasks = await provider.startNewDownloads(
      metadata: metadata,
      qualities: metadata.qualities,
      l10n: l10n,
      options: const DownloadOptions(autoSaveToGallery: false),
    );
    await _flush();
    downloads.finish(tasks.single.id);
    await _waitUntil(() => storage.history.single['status'] == 'completed');

    // The repository writes asynchronously. Whatever the task becomes after the
    // handover must not leak into the record that was handed over.
    tasks.single.status = DownloadStatus.cancelled;
    await _flush();

    expect(storage.history.single['status'], 'completed');
  });

  test('activeTaskCount tracks queued and running tasks', () async {
    final downloads = _ControlledDownloadService();
    final storage = _MemoryStorageService();
    final provider = _provider(downloads, storage);

    expect(provider.activeTaskCount, 0);

    final tasks = await provider.startNewDownloads(
      metadata: _metadata(4),
      qualities: _metadata(4).qualities,
      l10n: l10n,
      options: const DownloadOptions(autoSaveToGallery: false),
    );
    await _flush();

    // Three running plus one still queued.
    expect(provider.activeTaskCount, 4);

    for (final id in downloads.started.toList()) {
      downloads.finish(id);
    }
    await _waitUntil(() => downloads.started.contains(tasks[3].id));
    downloads.finish(tasks[3].id);
    await _flush();

    expect(provider.activeTaskCount, 0);
    expect(provider.activeTaskCount, provider.activeTasks.length);
  });

  test(
    'the local files signature moves only when a file comes or goes',
    () async {
      final downloads = _FileDownloadService();
      final storage = _MemoryStorageService();
      final provider = _provider(downloads, storage);
      final metadata = _metadata(1);
      final empty = provider.localFilesSignature;

      final tasks = await provider.startNewDownloads(
        metadata: metadata,
        qualities: metadata.qualities,
        l10n: l10n,
        options: const DownloadOptions(autoSaveToGallery: false),
      );
      tasks.single
        ..receivedBytes = 10
        ..notifyProgressChanged();
      expect(
        provider.localFilesSignature,
        empty,
        reason: 'nothing on disk yet',
      );

      downloads.finish(tasks.single.id);
      await _flush();
      expect(provider.localFilesSignature, isNot(empty));

      await provider.deleteTask(tasks.single.id, deleteLocalFile: false);
      expect(provider.localFilesSignature, empty);
    },
  );

  test('clear downloaded files also clears finished history', () async {
    final downloads = _ControlledDownloadService();
    final storage = _MemoryStorageService();
    final provider = _provider(downloads, storage);
    final metadata = _metadata(1);
    final tasks = await provider.startNewDownloads(
      metadata: metadata,
      qualities: metadata.qualities,
      l10n: l10n,
      options: const DownloadOptions(autoSaveToGallery: false),
    );
    downloads.finish(tasks.single.id);
    await _flush();

    expect(await provider.clearDownloadedFiles(), isTrue);
    expect(storage.downloadsCleared, isTrue);
    expect(provider.allTasks, isEmpty);
  });

  test('persists history once when a download completes', () async {
    final downloads = _ControlledDownloadService();
    final storage = _MemoryStorageService();
    final provider = _provider(downloads, storage);
    final metadata = _metadata(1);
    final tasks = await provider.startNewDownloads(
      metadata: metadata,
      qualities: metadata.qualities,
      l10n: l10n,
      options: const DownloadOptions(autoSaveToGallery: false),
    );
    expect(storage.historySaveCount, 1);

    downloads.finish(tasks.single.id);
    await _flush();

    expect(storage.historySaveCount, 2);
    expect(storage.receipts, hasLength(1));
  });

  test('clear downloaded files is rejected while a task is active', () async {
    final downloads = _ControlledDownloadService();
    final storage = _MemoryStorageService();
    final provider = _provider(downloads, storage);
    final metadata = _metadata(1);
    final tasks = await provider.startNewDownloads(
      metadata: metadata,
      qualities: metadata.qualities,
      l10n: l10n,
      options: const DownloadOptions(autoSaveToGallery: false),
    );

    expect(await provider.clearDownloadedFiles(), isFalse);
    expect(storage.downloadsCleared, isFalse);
    downloads.finish(tasks.single.id);
  });

  test(
    'does not queue the same source option twice while it is active',
    () async {
      final downloads = _ControlledDownloadService();
      final provider = _provider(downloads, _MemoryStorageService());
      final metadata = _metadata(1);

      final first = await provider.startNewDownloads(
        metadata: metadata,
        qualities: metadata.qualities,
        l10n: l10n,
        options: const DownloadOptions(autoSaveToGallery: false),
      );
      final duplicate = await provider.startNewDownloads(
        metadata: metadata,
        qualities: metadata.qualities,
        l10n: l10n,
        options: const DownloadOptions(autoSaveToGallery: false),
      );

      expect(first, hasLength(1));
      expect(duplicate, isEmpty);
      expect(downloads.started, hasLength(1));
      downloads.finish(first.single.id);
    },
  );

  test(
    'marks a missing local file as failed and removes its receipt',
    () async {
      final metadata = _metadata(1);
      final missing = DownloadTask(
        id: 'missing-local',
        videoId: metadata.id,
        title: metadata.title,
        author: metadata.author,
        thumbnailUrl: '',
        downloadUrl: metadata.qualities.single.downloadUrl,
        originalUrl: metadata.originalUrl,
        platform: metadata.platform,
        sourceOptionId: metadata.qualities.single.id,
        qualityLabel: describeQuality(metadata.qualities.single.label, l10n),
        format: 'jpg',
        kind: MediaKind.image,
        status: DownloadStatus.completed,
        filePath: 'Z:/nimbleclip/definitely-missing.jpg',
      );
      final storage = _MemoryStorageService()
        ..seedHistory([missing])
        ..seedReceipts([missing]);
      final provider = _provider(_ControlledDownloadService(), storage);
      await _waitUntil(() => provider.allTasks.isNotEmpty);
      final restored = provider.allTasks.single;

      expect(await provider.ensureLocalFileAvailable(restored), isFalse);
      expect(restored.status, DownloadStatus.failed);
      expect(restored.errorMessage, 'local_file_missing');
      expect(restored.filePath, isNull);
      expect(storage.receipts, isEmpty);
    },
  );

  test('finds an already downloaded source option', () async {
    final metadata = _metadata(1);
    final existing = DownloadTask(
      id: 'existing',
      videoId: metadata.id,
      title: metadata.title,
      author: metadata.author,
      thumbnailUrl: '',
      downloadUrl: metadata.qualities.single.downloadUrl,
      originalUrl: metadata.originalUrl,
      platform: metadata.platform,
      sourceOptionId: metadata.qualities.single.id,
      qualityLabel: describeQuality(metadata.qualities.single.label, l10n),
      format: metadata.qualities.single.format,
      kind: metadata.qualities.single.kind,
      status: DownloadStatus.completed,
      isSavedToGallery: true,
    );
    final storage = _MemoryStorageService()..seedHistory([existing]);
    final provider = _provider(_ControlledDownloadService(), storage);

    final matches = await provider.findExistingDownloads(
      metadata: metadata,
      qualities: metadata.qualities,
      l10n: l10n,
    );

    expect(matches, hasLength(1));
    expect(matches.single.id, existing.id);
  });

  test('finds a receipt after visible history was cleared', () async {
    final metadata = _metadata(1);
    final receipt = DownloadTask(
      id: 'receipt',
      videoId: metadata.id,
      title: metadata.title,
      author: metadata.author,
      thumbnailUrl: '',
      downloadUrl: metadata.qualities.single.downloadUrl,
      originalUrl: metadata.originalUrl,
      platform: metadata.platform,
      sourceOptionId: metadata.qualities.single.id,
      qualityLabel: describeQuality(metadata.qualities.single.label, l10n),
      format: 'jpg',
      kind: MediaKind.image,
      status: DownloadStatus.completed,
      filePath: '/deleted/local/receipt.jpg',
      isSavedToGallery: true,
    );
    final storage = _MemoryStorageService()
      ..seedReceipts([receipt])
      ..galleryExistsResult = true;
    final provider = _provider(_ControlledDownloadService(), storage);

    expect(
      await provider.findExistingDownloads(
        metadata: metadata,
        qualities: metadata.qualities,
        l10n: l10n,
      ),
      hasLength(1),
    );
  });

  test(
    'purges a receipt when both local and Gallery copies are gone',
    () async {
      final metadata = _metadata(1);
      final receipt = DownloadTask(
        id: 'stale',
        videoId: metadata.id,
        title: metadata.title,
        author: metadata.author,
        thumbnailUrl: '',
        downloadUrl: metadata.qualities.single.downloadUrl,
        originalUrl: metadata.originalUrl,
        platform: metadata.platform,
        sourceOptionId: metadata.qualities.single.id,
        qualityLabel: describeQuality(metadata.qualities.single.label, l10n),
        format: 'jpg',
        kind: MediaKind.image,
        status: DownloadStatus.completed,
        filePath: '/deleted/local/stale.jpg',
        isSavedToGallery: true,
      );
      final storage = _MemoryStorageService()
        ..seedReceipts([receipt])
        ..galleryExistsResult = false;
      final provider = _provider(_ControlledDownloadService(), storage);

      expect(
        await provider.findExistingDownloads(
          metadata: metadata,
          qualities: metadata.qualities,
          l10n: l10n,
        ),
        isEmpty,
      );
      expect(storage.receipts, isEmpty);
    },
  );

  group('Wi-Fi only downloads', () {
    Future<List<DownloadTask>> start(DownloadProvider provider, int count) {
      final metadata = _metadata(count);
      return provider.startNewDownloads(
        metadata: metadata,
        qualities: metadata.qualities,
        l10n: l10n,
        options: const DownloadOptions(autoSaveToGallery: false),
      );
    }

    test(
      'downloads wait off Wi-Fi and start by themselves when it is back',
      () async {
        final downloads = _ControlledDownloadService();
        final connection = _FakeConnection(unmetered: false);
        final provider = _provider(
          downloads,
          _MemoryStorageService(),
          connection: connection,
        );
        var notified = 0;
        provider.addListener(() => notified++);
        provider.wifiOnlyDownloads = true;
        await _flush();

        final tasks = await start(provider, 2);
        await _flush();

        expect(downloads.started, isEmpty);
        expect(
          tasks.map((task) => task.status),
          everyElement(DownloadStatus.queued),
        );
        expect(provider.networkAllowsDownloads, isFalse);
        expect(provider.downloadsAwaitingWifi, 2);

        final before = notified;
        connection.set(true);
        await _waitUntil(() => downloads.started.length == 2);

        expect(downloads.started, [tasks[0].id, tasks[1].id]);
        expect(provider.downloadsAwaitingWifi, 0);
        expect(notified, greaterThan(before));
        for (final id in downloads.started.toList()) {
          downloads.finish(id);
        }
        await _flush();
      },
    );

    test('turning the setting off releases what was waiting', () async {
      final downloads = _ControlledDownloadService();
      final connection = _FakeConnection(unmetered: false);
      final provider = _provider(
        downloads,
        _MemoryStorageService(),
        connection: connection,
      );
      provider.wifiOnlyDownloads = true;
      await _flush();
      final tasks = await start(provider, 1);
      await _flush();
      expect(downloads.started, isEmpty);

      provider.wifiOnlyDownloads = false;
      await _waitUntil(() => downloads.started.isNotEmpty);

      expect(downloads.started, [tasks.single.id]);
      expect(provider.downloadsAwaitingWifi, 0);
      downloads.finish(tasks.single.id);
      await _flush();
    });

    test('with the setting off the connection is never asked about', () async {
      final downloads = _ControlledDownloadService();
      final connection = _FakeConnection(unmetered: false);
      final provider = _provider(
        downloads,
        _MemoryStorageService(),
        connection: connection,
      );

      final tasks = await start(provider, 1);
      await _waitUntil(() => downloads.started.isNotEmpty);

      expect(downloads.started, [tasks.single.id]);
      expect(connection.checks, 0);
      expect(connection.listeners, 0);
      downloads.finish(tasks.single.id);
      await _flush();
    });

    test(
      'a download cancelled while it waits does not start when Wi-Fi returns',
      () async {
        final downloads = _ControlledDownloadService();
        final connection = _FakeConnection(unmetered: false);
        final provider = _provider(
          downloads,
          _MemoryStorageService(),
          connection: connection,
        );
        provider.wifiOnlyDownloads = true;
        await _flush();
        final tasks = await start(provider, 2);
        await _flush();

        provider.cancelTask(tasks[0].id);
        connection.set(true);
        await _waitUntil(() => downloads.started.isNotEmpty);
        await _flush();

        expect(downloads.started, [tasks[1].id]);
        downloads.finish(tasks[1].id);
        await _flush();
      },
    );

    test(
      'losing Wi-Fi holds the next download, not the one already running',
      () async {
        final downloads = _ControlledDownloadService();
        final connection = _FakeConnection(unmetered: true);
        final provider = _provider(
          downloads,
          _MemoryStorageService(),
          connection: connection,
        );
        provider.maxConcurrentDownloads = 1;
        provider.wifiOnlyDownloads = true;
        await _flush();
        final tasks = await start(provider, 2);
        await _waitUntil(() => downloads.started.length == 1);

        connection.set(false);
        await _flush();
        downloads.finish(tasks[0].id);
        await _flush();

        expect(downloads.started, [tasks[0].id]);
        expect(provider.downloadsAwaitingWifi, 1);

        connection.set(true);
        await _waitUntil(() => downloads.started.length == 2);
        expect(downloads.started.last, tasks[1].id);
        downloads.finish(tasks[1].id);
        await _flush();
      },
    );

    test(
      'the native gateway is told, so the system holds its own transfers',
      () async {
        final downloads = _PolicyDownloadService();
        final provider = _provider(
          downloads,
          _MemoryStorageService(),
          connection: _FakeConnection(unmetered: true),
        );

        provider.wifiOnlyDownloads = true;
        provider.wifiOnlyDownloads = true;
        provider.wifiOnlyDownloads = false;
        await _flush();

        expect(downloads.wifiOnlyCalls, [true, false]);
      },
    );
  });
}
