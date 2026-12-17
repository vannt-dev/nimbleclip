import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/core/utils/download_file_name.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/video_platform.dart';

DownloadTask _task({
  String title = 'Sunset',
  String author = 'nasa',
  String videoId = 'abc123',
  VideoPlatform platform = VideoPlatform.youtube,
  String format = 'mp4',
  String? fileBaseName,
}) => DownloadTask(
  id: 'abcdef01-2345-6789-abcd-ef0123456789',
  videoId: videoId,
  title: title,
  author: author,
  thumbnailUrl: '',
  downloadUrl: 'https://cdn.example.com/v.mp4',
  originalUrl: 'https://example.com/watch?v=1',
  platform: platform,
  qualityLabel: '720p',
  format: format,
  fileBaseName: fileBaseName,
  createdAt: DateTime(2026, 12, 17, 23, 59),
);

void main() {
  group('downloadFileName', () {
    test('a task without a chosen name keeps the platform and id name', () {
      expect(downloadFileName(_task()), 'youtube_abcdef012345.mp4');
    });

    test('a task with a chosen name is saved under it', () {
      expect(
        downloadFileName(_task(fileBaseName: 'nasa - Sunset')),
        'nasa - Sunset.mp4',
      );
      expect(
        downloadFileName(
          _task(fileBaseName: 'nasa - Sunset'),
          extension: 'mp3',
        ),
        'nasa - Sunset.mp3',
      );
    });
  });

  group('the chosen name', () {
    test('is kept in history', () {
      final restored = DownloadTask.fromJson(
        _task(fileBaseName: 'Sunset').toJson(),
      );
      expect(restored.fileBaseName, 'Sunset');
    });

    test('is absent from history written before the setting', () {
      final json = _task().toJson()..remove('fileBaseName');
      expect(DownloadTask.fromJson(json).fileBaseName, isNull);
    });

    test('survives a retry with a fresh source', () {
      final refreshed = _task(
        fileBaseName: 'Sunset',
      ).withRefreshedSource(downloadUrl: 'https://cdn.example.com/new.mp4');
      expect(refreshed.fileBaseName, 'Sunset');
    });
  });

  group('resolveFileBaseName', () {
    test('fills the template from the task', () {
      expect(
        resolveFileBaseName(
          _task(),
          '{date} {platform} {uploader} {title} {id}',
          isTaken: (_) => false,
        ),
        '2026-12-17 youtube nasa Sunset abc123',
      );
    });

    test('names X posts x, as the default names do', () {
      expect(
        resolveFileBaseName(
          _task(platform: VideoPlatform.twitter),
          '{platform}',
          isTaken: (_) => false,
        ),
        'x',
      );
    });

    test('an empty result falls back to the default name', () {
      expect(
        resolveFileBaseName(
          _task(title: '???'),
          '{title}',
          isTaken: (_) => false,
        ),
        isNull,
      );
    });

    test('no template means the default name', () {
      expect(resolveFileBaseName(_task(), null, isTaken: (_) => true), isNull);
    });

    test('a name already used is numbered', () {
      expect(
        resolveFileBaseName(
          _task(),
          '{title}',
          isTaken: (name) => name.toLowerCase() == 'sunset',
        ),
        'Sunset (2)',
      );
    });
  });
}
