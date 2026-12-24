import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/core/utils/download_file_name.dart';
import 'package:nimble_clip/core/utils/file_name_template.dart';
import 'package:nimble_clip/core/utils/formatters.dart';
import 'package:nimble_clip/core/utils/trim_range.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/video_platform.dart';

Duration _s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

TrimRange _range(num start, num end) => TrimRange(_s(start), _s(end));

DownloadTask _task(String id, {String? baseName}) => DownloadTask(
  id: id,
  videoId: 'post',
  title: 'Sunset',
  author: 'Ana',
  thumbnailUrl: '',
  downloadUrl: 'https://cdn.example.com/v.mp4',
  originalUrl: 'https://example.com/post',
  platform: VideoPlatform.tiktok,
  qualityLabel: '720p',
  fileBaseName: baseName,
);

void main() {
  group('what a cut may keep', () {
    test('a part inside the video is accepted', () {
      expect(_range(2, 8).problemIn(_s(10)), isNull);
      expect(_range(0, 8).problemIn(_s(10)), isNull);
      expect(_range(2, 10).problemIn(_s(10)), isNull);
      // The shortest part there is.
      expect(_range(2, 3).problemIn(_s(10)), isNull);
    });

    test('a start before the video or an end past it is refused', () {
      expect(_range(-1, 5).problemIn(_s(10)), TrimProblem.outsideVideo);
      expect(_range(2, 10.1).problemIn(_s(10)), TrimProblem.outsideVideo);
    });

    test('an end at or before the start is refused', () {
      expect(_range(5, 5).problemIn(_s(10)), TrimProblem.tooShort);
      expect(_range(6, 5).problemIn(_s(10)), TrimProblem.tooShort);
      expect(_range(5, 5.9).problemIn(_s(10)), TrimProblem.tooShort);
    });

    test('the whole video is not a cut', () {
      expect(TrimRange.whole(_s(10)).problemIn(_s(10)), TrimProblem.nothingCut);
    });

    test('a video of a second or less cannot be cut at all', () {
      expect(TrimRange.canTrim(_s(0)), isFalse);
      expect(TrimRange.canTrim(_s(0.4)), isFalse);
      expect(TrimRange.canTrim(_s(1)), isFalse);
      expect(TrimRange.canTrim(_s(1.2)), isTrue);
      expect(_range(0, 0.4).problemIn(_s(0.4)), TrimProblem.videoTooShort);
    });
  });

  group('moving a handle', () {
    test('it follows the finger inside the video', () {
      expect(_range(0, 10).withStart(_s(3)), _range(3, 10));
      expect(_range(0, 10).withEnd(_s(7), _s(10)), _range(0, 7));
    });

    test('it stops a second short of the other one', () {
      expect(_range(2, 5).withStart(_s(9)), _range(4, 5));
      expect(_range(2, 5).withEnd(_s(0), _s(10)), _range(2, 3));
    });

    test('it stops at the ends of the video', () {
      expect(_range(2, 5).withStart(_s(-3)), _range(0, 5));
      expect(_range(2, 5).withEnd(_s(60), _s(10)), _range(2, 10));
    });

    test('a very short video still gives a part that is allowed', () {
      final video = _s(1.2);
      final whole = TrimRange.whole(video);
      expect(whole.withStart(_s(1)), _range(0.2, 1.2));
      expect(whole.withStart(_s(1)).problemIn(video), isNull);
      expect(whole.withEnd(_s(0), video), _range(0, 1));
      expect(whole.withEnd(_s(0), video).problemIn(video), isNull);
    });
  });

  group('the name of the saved part', () {
    String nameOf(DownloadTask source, [Set<String> taken = const {}]) =>
        trimmedFileBaseName(source, isTaken: taken.contains);

    test('it is the name of the video, marked as trimmed', () {
      expect(
        nameOf(_task('a', baseName: 'Ana - Sunset')),
        'Trimmed - Ana - Sunset',
      );
      expect(
        nameOf(_task('aaaaaaaaaaaaaaaa')),
        'Trimmed - tiktok_aaaaaaaaaaaa',
      );
    });

    test('it never begins like the video or like another part', () {
      // The gallery finds a file by the start of its name, so two files that
      // began alike could be taken for each other.
      const video = 'Sunset';
      final first = nameOf(_task('a', baseName: video));
      final second = nameOf(_task('a', baseName: video), {first});
      expect(second, 'Trimmed 2 - Sunset');
      for (final (name, other) in [
        (first, video),
        (second, video),
        (first, second),
        (second, first),
      ]) {
        expect(name.startsWith(other), isFalse, reason: '$name / $other');
      }
    });

    test('a part cut again is not marked twice', () {
      for (final name in ['Trimmed - Sunset', 'Trimmed 4 - Sunset']) {
        expect(
          nameOf(_task('a', baseName: name), {'Trimmed - Sunset'}),
          'Trimmed 2 - Sunset',
        );
      }
    });

    test('a long name keeps its mark and stays within the limit', () {
      final source = _task('a', baseName: 'ế' * 40);
      final first = nameOf(source);
      final second = nameOf(source, {first});
      expect(first, startsWith('Trimmed - ế'));
      expect(second, startsWith('Trimmed 2 - ế'));
      for (final name in [first, second]) {
        expect(
          FileNameTemplate.utf8Length(name),
          lessThanOrEqualTo(FileNameTemplate.maxNameBytes),
        );
      }
    });
  });

  test('a moment in a video is written to a tenth of a second', () {
    expect(Formatters.formatTimestamp(Duration.zero), '0:00.0');
    expect(Formatters.formatTimestamp(_s(8.25)), '0:08.2');
    expect(Formatters.formatTimestamp(_s(75.99)), '1:15.9');
    expect(Formatters.formatTimestamp(_s(3723.4)), '1:02:03.4');
  });

  group('what the download list remembers', () {
    test('a part and a held video come back after a restart', () {
      final part = _task('part')
        ..trimStartMs = 2000
        ..trimEndMs = 8500;
      final restored = DownloadTask.fromJson(part.toJson());
      expect(restored.isTrimmed, isTrue);
      expect(restored.trimStartMs, 2000);
      expect(restored.trimEndMs, 8500);

      final held = DownloadTask(
        id: 'held',
        videoId: 'post',
        title: 'Sunset',
        author: 'Ana',
        thumbnailUrl: '',
        downloadUrl: 'https://cdn.example.com/v.mp4',
        originalUrl: 'https://example.com/post',
        platform: VideoPlatform.tiktok,
        qualityLabel: '720p',
        heldForTrim: true,
      );
      expect(DownloadTask.fromJson(held.toJson()).heldForTrim, isTrue);
      // A retry replaces the task by a copy with a fresh address.
      expect(
        held.withRefreshedSource(downloadUrl: 'https://x').heldForTrim,
        isTrue,
      );
    });

    test('an ordinary download is stored as before', () {
      final json = _task('plain').toJson();
      expect(json.keys, isNot(contains('trimStartMs')));
      expect(json.keys, isNot(contains('trimEndMs')));
      expect(json.keys, isNot(contains('heldForTrim')));
      final restored = DownloadTask.fromJson(json);
      expect(restored.isTrimmed, isFalse);
      expect(restored.heldForTrim, isFalse);
    });
  });
}
