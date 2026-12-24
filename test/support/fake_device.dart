import 'dart:io';

import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/services/download_history_repository.dart';
import 'package:nimble_clip/services/download_service.dart';
import 'package:nimble_clip/services/media_file_actions.dart';
import 'package:nimble_clip/services/slideshow/slideshow_renderer.dart';
import 'package:nimble_clip/services/storage_service.dart';

/// Finishes every download at once, and records whether it was asked to put
/// the file in the gallery itself.
class InstantGateway implements DownloadGateway {
  InstantGateway(this.directory);

  final Directory directory;
  final List<bool> autoSaves = [];

  /// The first download fails, so a retry can be made of it.
  bool failNext = false;

  @override
  Future<void> startDownload({
    required DownloadTask task,
    required DownloadProgressCallback onProgress,
    required void Function(DownloadTask task, String filePath) onComplete,
    required void Function(DownloadTask task, String error) onError,
    required AppLocalizations l10n,
    bool autoSaveToGallery = true,
  }) async {
    autoSaves.add(autoSaveToGallery);
    if (failNext) {
      failNext = false;
      task
        ..status = DownloadStatus.failed
        ..errorMessage = 'offline';
      onError(task, 'offline');
      return;
    }
    final file = File('${directory.path}/${task.id}.${task.format}')
      ..writeAsBytesSync(List.filled(64, 1));
    task
      ..filePath = file.path
      ..status = DownloadStatus.completed
      ..progress = 1
      ..totalBytes = 64
      ..completedAt = DateTime.now();
    onComplete(task, file.path);
  }

  @override
  void cancelDownload(String taskId) {}

  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A download folder on the real disk beside a gallery that is only a list.
class FakeDevice
    implements StorageService, DownloadHistoryRepository, MediaFileActions {
  FakeDevice(this.directory);

  final Directory directory;
  final List<String> gallery = [];
  bool galleryAccepts = true;

  /// What was last written to the history, by task id.
  Map<String, Map<String, dynamic>> stored = {};

  /// Finds a file in the gallery the way the device does: any name that
  /// starts like this one counts, and the newest wins.
  String? _inGallery(String path) {
    final name = nameOf(path);
    final dot = name.lastIndexOf('.');
    return gallery.reversed
        .where(
          (saved) =>
              saved.startsWith(name.substring(0, dot)) &&
              saved.endsWith(name.substring(dot)),
        )
        .firstOrNull;
  }

  static String nameOf(String path) =>
      path.replaceAll(r'\', '/').split('/').last;

  @override
  Future<String?> getDownloadDirectory() async => directory.path;

  @override
  Future<bool> saveToGallery(
    String filePath, {
    bool isAudio = false,
    bool isImage = false,
  }) async {
    if (galleryAccepts) gallery.add(nameOf(filePath));
    return galleryAccepts;
  }

  @override
  Future<String?> galleryUri(
    String filePath, {
    required bool isImage,
    bool isAudio = false,
  }) async {
    final saved = _inGallery(filePath);
    return saved == null ? null : 'content://media/$saved';
  }

  @override
  Future<bool?> galleryExists(
    String filePath, {
    required bool isImage,
    bool isAudio = false,
  }) async => _inGallery(filePath) != null;

  @override
  bool exists(String filePath) => File(filePath).existsSync();

  @override
  Future<void> delete(String filePath) async {
    final file = File(filePath);
    if (file.existsSync()) file.deleteSync();
  }

  @override
  Future<List<DownloadTask>> loadHistory() async => [];

  @override
  Future<List<DownloadTask>> loadDownloadReceipts() async => [];

  @override
  Future<void> saveHistory(List<Map<String, dynamic>> snapshots) async {
    stored = {
      for (final snapshot in snapshots) snapshot['id'] as String: snapshot,
    };
  }

  @override
  Future<void> saveDownloadReceipt(Map<String, dynamic> snapshot) async {}

  @override
  Future<void> saveDownloadReceipts(
    Iterable<Map<String, dynamic>> snapshots,
  ) async {}

  @override
  Future<void> removeDownloadReceipts(Set<String> ids) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Stands in for the part of the platform that joins picture and sound.
class FakeJoiner implements SlideshowRenderer {
  @override
  bool get isSupported => true;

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
    File(outputPath).writeAsBytesSync(List.filled(64, 1));
    return outputPath;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
