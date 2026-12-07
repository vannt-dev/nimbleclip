import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nimble_clip/services/audio/audio_tagger_io.dart';
import 'package:nimble_clip/services/audio/audio_tags.dart';
import 'package:nimble_clip/services/audio/cover_art_loader.dart';

import 'support/audio_fixtures.dart';

/// The tagger as the download list uses it: fetch the cover, tag a copy,
/// swap it in, and leave the file alone whenever anything goes wrong.
void main() {
  late Directory directory;
  final jpeg = Uint8List.fromList([
    0xFF,
    0xD8,
    0xFF,
    0xE0,
    ...List.filled(40, 3),
  ]);
  late List<Uri> requested;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('nimbleclip_tagger_test');
    requested = [];
  });
  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  FileAudioTagger tagger({int status = 200, Uint8List? body}) =>
      FileAudioTagger(
        coverLoader: CoverArtLoader(
          client: MockClient((request) async {
            requested.add(request.url);
            return http.Response.bytes(body ?? jpeg, status);
          }),
        ),
      );

  File write(String name, List<int> bytes) =>
      File('${directory.path}/$name')..writeAsBytesSync(bytes);

  const request = AudioTagRequest(
    title: '  Song  ',
    artist: 'Channel',
    coverUrl: 'https://i.example.com/cover.jpg',
  );

  test('the file is replaced by its tagged copy', () async {
    final file = write('song.m4a', m4a(M4aLayout.fragmentedMoofBase));

    expect(await tagger().tag(file.path, request), isTrue);

    final metadata = readMetadata(file, getImage: true);
    expect(metadata.title, 'Song');
    expect(metadata.artist, 'Channel');
    expect(metadata.pictures.single.bytes, jpeg);
    expect(requested.single.toString(), 'https://i.example.com/cover.jpg');
    expect(directory.listSync(), hasLength(1));
  });

  test('a cover that cannot be fetched still leaves the text tagged', () async {
    final file = write('song.mp3', mp3Frames(10));

    expect(await tagger(status: 404).tag(file.path, request), isTrue);

    final metadata = readMetadata(file, getImage: true);
    expect(metadata.title, 'Song');
    expect(metadata.pictures, isEmpty);
  });

  test('a download removed meanwhile is not brought back', () async {
    final original = mp3Frames(10);
    final file = write('song.mp3', original);

    final tagged = await tagger().tag(
      file.path,
      request,
      stillWanted: () => false,
    );

    expect(tagged, isFalse);
    expect(file.readAsBytesSync(), original);
    expect(directory.listSync(), hasLength(1));
  });

  test('a file it cannot tag is left exactly as it was', () async {
    final damaged = m4a(M4aLayout.moovFirst)..[36] = 0x7F;
    final file = write('song.m4a', damaged);

    expect(await tagger().tag(file.path, request), isFalse);

    expect(file.readAsBytesSync(), damaged);
    expect(directory.listSync(), hasLength(1));
  });

  test('a file that is not MP3 or M4A costs no cover request', () async {
    final file = write('clip.webm', [0x1A, 0x45, 0xDF, 0xA3, 0, 0, 0, 0, 0]);

    expect(await tagger().tag(file.path, request), isFalse);
    expect(requested, isEmpty);
  });

  test('a missing file is no error', () async {
    expect(await tagger().tag('${directory.path}/gone.mp3', request), isFalse);
  });

  group('cover pictures', () {
    test('JPEG and PNG are kept as they are', () async {
      expect((await toCoverArt(jpeg))!.isPng, isFalse);
      final png = Uint8List.fromList([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0,
      ]);
      expect((await toCoverArt(png))!.isPng, isTrue);
    });

    test('another picture format is re-encoded as a PNG', () async {
      final cover = await toCoverArt(_bmp2x2());
      expect(cover, isNotNull);
      expect(cover!.isPng, isTrue);
      expect(cover.bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
    });

    test('something that is not a picture gives none', () async {
      expect(await toCoverArt(Uint8List.fromList('<html>'.codeUnits)), isNull);
    });

    test('an oversized download is not used', () async {
      final loader = CoverArtLoader(
        maxBytes: 10,
        client: MockClient((_) async => http.Response.bytes(jpeg, 200)),
      );
      expect(await loader.load('https://i.example.com/big.jpg'), isNull);
    });

    test('only web addresses are fetched', () async {
      final loader = CoverArtLoader(
        client: MockClient((_) async => http.Response.bytes(jpeg, 200)),
      );
      expect(await loader.load('file:///sdcard/cover.jpg'), isNull);
      expect(await loader.load('https://i.example.com/c.jpg'), isNotNull);
    });
  });
}

/// A 2x2 24-bit BMP, a format music players do not show but the platform
/// decodes, standing in for the WebP thumbnails some sites serve.
Uint8List _bmp2x2() {
  const rowBytes = 8; // 2 pixels * 3 bytes, padded to 4
  const pixels = rowBytes * 2;
  final data = ByteData(54 + pixels)
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, 54 + pixels, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, 2, Endian.little)
    ..setInt32(22, 2, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little)
    ..setUint32(34, pixels, Endian.little);
  for (var i = 54; i < 54 + pixels; i++) {
    data.setUint8(i, 0x80);
  }
  return data.buffer.asUint8List();
}
