import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/services/audio/audio_tag_writer.dart';
import 'package:nimble_clip/services/audio/audio_tags.dart';

import 'support/audio_fixtures.dart';

/// Tags written into real (if tiny) MP3 and M4A files, read back by an
/// independent parser, with the audio itself checked to be where its index
/// says it is.
void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('nimbleclip_tags_test');
  });
  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  final jpeg = Uint8List.fromList([
    0xFF,
    0xD8,
    0xFF,
    0xE0,
    ...List.filled(60, 7),
    0xFF,
    0xD9,
  ]);
  final tags = AudioTags(
    title: 'Nơi này có anh',
    artist: 'Sơn Tùng M-TP',
    cover: CoverArt(jpeg, isPng: false),
  );

  File write(String name, List<int> bytes) =>
      File('${directory.path}/$name')..writeAsBytesSync(bytes);

  String target(String name) => '${directory.path}/$name.tagged';

  AudioMetadata read(String path) => readMetadata(File(path), getImage: true);

  group('MP3', () {
    test('an untagged MP3 gets a title, artist and cover', () {
      final audio = mp3Frames(40);
      final source = write('song.mp3', audio);

      expect(writeTaggedCopy(source.path, target('song'), tags), isTrue);

      final metadata = read(target('song'));
      expect(metadata.title, 'Nơi này có anh');
      expect(metadata.artist, 'Sơn Tùng M-TP');
      expect(metadata.pictures.single.bytes, jpeg);
      expect(metadata.pictures.single.mimetype, 'image/jpeg');
      // The audio follows the tag byte for byte.
      final tagged = File(target('song')).readAsBytesSync();
      expect(tagged.sublist(tagged.length - audio.length), audio);
      // The source is never touched.
      expect(source.readAsBytesSync(), audio);
    });

    test('details the file already has are kept, missing ones added', () {
      final audio = mp3Frames(10);
      final source = write('song.mp3', [
        ...id3v23({'TIT2': 'Original title', 'TALB': 'Album'}),
        ...audio,
      ]);

      expect(writeTaggedCopy(source.path, target('song'), tags), isTrue);

      final metadata = read(target('song'));
      expect(metadata.title, 'Original title');
      expect(metadata.album, 'Album');
      expect(metadata.artist, 'Sơn Tùng M-TP');
      expect(metadata.pictures, hasLength(1));
      final tagged = File(target('song')).readAsBytesSync();
      expect(tagged.sublist(tagged.length - audio.length), audio);
    });

    test('a file that already has every detail is left alone', () {
      final source = write('song.mp3', [
        ...id3v23({'TIT2': 'T', 'TPE1': 'A'}),
        ...mp3Frames(5),
      ]);

      final changed = writeTaggedCopy(
        source.path,
        target('song'),
        const AudioTags(title: 'New', artist: 'New'),
      );

      expect(changed, isFalse);
      expect(File(target('song')).existsSync(), isFalse);
    });

    test('a tag not followed by MPEG audio is refused', () {
      final source = write('odd.mp3', [
        ...id3v23({'TIT2': 'T'}),
        ...List.filled(100, 0),
      ]);

      expect(
        () => writeTaggedCopy(source.path, target('odd'), tags),
        throwsA(isA<UnsupportedAudioLayout>()),
      );
      expect(File(target('odd')).existsSync(), isFalse);
    });
  });

  group('M4A', () {
    for (final layout in M4aLayout.values) {
      test('${layout.name}: tags read back and every sample stays put', () {
        final original = m4a(layout);
        final source = write('song.m4a', original);

        expect(writeTaggedCopy(source.path, target('song'), tags), isTrue);

        final tagged = File(target('song')).readAsBytesSync();
        final metadata = read(target('song'));
        expect(metadata.title, 'Nơi này có anh');
        expect(metadata.artist, 'Sơn Tùng M-TP');
        expect(metadata.pictures.single.bytes, jpeg);
        expect(samplesOf(tagged), samplesOf(original));
        expect(samplesOf(tagged), aacFrames(20));
        expect(topLevelTypes(tagged), topLevelTypes(original));
        if (layout == M4aLayout.fragmentedExplicitBase) {
          final moofAt = indexedFragments(tagged).single;
          expect(String.fromCharCodes(tagged, moofAt + 4, moofAt + 8), 'moof');
        }
        expect(source.readAsBytesSync(), original);
      });
    }

    test('a title already in the file is kept', () {
      final original = m4a(M4aLayout.moovFirst, existingTitle: 'Original');
      final source = write('song.m4a', original);

      expect(writeTaggedCopy(source.path, target('song'), tags), isTrue);

      final tagged = File(target('song')).readAsBytesSync();
      final metadata = read(target('song'));
      expect(metadata.title, 'Original');
      expect(metadata.artist, 'Sơn Tùng M-TP');
      expect(samplesOf(tagged), samplesOf(original));
    });

    test('a PNG cover is marked as one', () {
      final png = Uint8List.fromList([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        1,
        2,
        3,
      ]);
      final source = write('song.m4a', m4a(M4aLayout.moovLast));

      writeTaggedCopy(
        source.path,
        target('song'),
        AudioTags(cover: CoverArt(png, isPng: true)),
      );

      final picture = read(target('song')).pictures.single;
      expect(picture.bytes, png);
      expect(picture.mimetype, 'image/png');
    });

    test('a damaged file is refused and nothing is left behind', () {
      // The first box inside the movie box claims more than the movie holds.
      final damaged = m4a(M4aLayout.moovFirst)..[36] = 0x7F;
      final source = write('song.m4a', damaged);

      expect(
        () => writeTaggedCopy(source.path, target('song'), tags),
        throwsA(isA<UnsupportedAudioLayout>()),
      );
      expect(File(target('song')).existsSync(), isFalse);
      expect(source.readAsBytesSync(), damaged);
    });
  });

  test('files that are neither MP3 nor MP4 are not tagged', () {
    for (final (name, bytes) in [
      ('clip.webm', [0x1A, 0x45, 0xDF, 0xA3, ...List.filled(40, 0)]),
      ('raw.aac', [0xFF, 0xF1, 0x50, 0x80, ...List.filled(40, 0)]),
      ('text.mp3', 'not audio at all'.codeUnits),
    ]) {
      final source = write(name, bytes);
      expect(
        writeTaggedCopy(source.path, target(name), tags),
        isFalse,
        reason: name,
      );
      expect(File(target(name)).existsSync(), isFalse);
    }
  });
}
