import 'dart:convert';
import 'dart:typed_data';

/// Small audio files built byte by byte, so the tagging tests need no binary
/// fixtures and no encoder: an MP3 of silent MPEG-1 Layer III frames, and
/// M4A files of AAC frames in the layouts the app meets.

/// MPEG-1 Layer III, 128 kbps, 44.1 kHz, mono, no CRC: 417-byte frames.
/// Side information of zeroes decodes as silence; the last byte of each
/// frame (ancillary data) carries its index, so a moved frame is noticed.
Uint8List mp3Frames(int count) {
  const frameLength = 417;
  final bytes = Uint8List(count * frameLength);
  for (var i = 0; i < count; i++) {
    final at = i * frameLength;
    bytes
      ..[at] = 0xFF
      ..[at + 1] = 0xFB
      ..[at + 2] = 0x90
      ..[at + 3] = 0xC0
      ..[at + frameLength - 1] = i & 0xFF;
  }
  return bytes;
}

/// An ID3v2.3 tag holding the given text frames, Latin-1 encoded.
Uint8List id3v23(Map<String, String> frames) {
  final body = BytesBuilder();
  for (final MapEntry(:key, :value) in frames.entries) {
    final text = [0x00, ...latin1.encode(value)];
    body
      ..add(latin1.encode(key))
      ..add(_u32(text.length))
      ..add([0, 0])
      ..add(text);
  }
  final size = body.length;
  return Uint8List.fromList([
    ...latin1.encode('ID3'),
    3,
    0,
    0,
    (size >> 21) & 0x7F,
    (size >> 14) & 0x7F,
    (size >> 7) & 0x7F,
    size & 0x7F,
    ...body.takeBytes(),
  ]);
}

enum M4aLayout {
  /// Movie box ahead of the media data, as a "fast start" file.
  moovFirst,

  /// Media data first, movie box written last.
  moovLast,

  /// Fragmented, each fragment naming its absolute base offset, with a
  /// fragment index (`mfra`) at the end.
  fragmentedExplicitBase,

  /// Fragmented, offsets counted from each fragment, with a segment index
  /// (`sidx`) after the movie box: the shape of a DASH audio stream.
  fragmentedMoofBase,
}

const int _sampleRate = 44100;
const int _samplesPerFrame = 1024;

/// The AAC frames carried by [m4a]: a short silent frame plus its index.
List<Uint8List> aacFrames(int count) => [
  for (var i = 0; i < count; i++)
    Uint8List.fromList([0x21, 0x10, 0x04, 0x60, 0x8C, 0x1C, i & 0xFF]),
];

/// An M4A file of [count] AAC frames in [layout], optionally already
/// carrying an iTunes title.
Uint8List m4a(M4aLayout layout, {int count = 20, String? existingTitle}) {
  final frames = aacFrames(count);
  final payload = Uint8List.fromList([for (final f in frames) ...f]);
  final ftyp = box('ftyp', [
    latin1.encode('M4A '),
    _u32(0),
    latin1.encode('M4A '),
    latin1.encode('mp42'),
    latin1.encode('isom'),
  ]);
  final fragmented =
      layout == M4aLayout.fragmentedExplicitBase ||
      layout == M4aLayout.fragmentedMoofBase;
  final udta = existingTitle == null
      ? null
      : box('udta', [
          box('meta', [
            _u32(0),
            box('hdlr', [
              _u32(0),
              _u32(0),
              latin1.encode('mdir'),
              latin1.encode('appl'),
              _u32(0),
              _u32(0),
              [0],
            ]),
            box('ilst', [
              box('©nam', [
                box('data', [_u32(1), _u32(0), utf8.encode(existingTitle)]),
              ]),
            ]),
          ]),
        ]);

  Uint8List moovWith(int chunkOffset) => box('moov', [
    _mvhd(count),
    _trak(frames, chunkOffset, fragmented: fragmented),
    if (fragmented)
      box('mvex', [
        box('trex', [
          _u32(0),
          _u32(1),
          _u32(1),
          _u32(_samplesPerFrame),
          _u32(0),
          _u32(0),
        ]),
      ]),
    ?udta,
  ]);

  switch (layout) {
    case M4aLayout.moovFirst:
      final moovSize = moovWith(0).length;
      final offset = ftyp.length + moovSize + 8;
      return _join([
        ftyp,
        moovWith(offset),
        box('mdat', [payload]),
      ]);
    case M4aLayout.moovLast:
      final offset = ftyp.length + 8;
      return _join([
        ftyp,
        box('mdat', [payload]),
        moovWith(offset),
      ]);
    case M4aLayout.fragmentedExplicitBase:
      final moov = moovWith(0);
      final moofStart = ftyp.length + moov.length;
      final moof = _moof(frames, explicitBase: moofStart);
      final mdat = box('mdat', [payload]);
      final tfra = box('tfra', [
        [1, 0, 0, 0], // version 1
        _u32(1),
        _u32(0), // one-byte traf, trun and sample numbers
        _u32(1),
        _u64(0),
        _u64(moofStart),
        [1, 1, 1],
      ]);
      final mfroSize = 16;
      final mfraSize = 8 + tfra.length + mfroSize;
      final mfra = box('mfra', [
        tfra,
        box('mfro', [_u32(0), _u32(mfraSize)]),
      ]);
      return _join([ftyp, moov, moof, mdat, mfra]);
    case M4aLayout.fragmentedMoofBase:
      final moov = moovWith(0);
      final moof = _moof(frames);
      final mdat = box('mdat', [payload]);
      final sidx = box('sidx', [
        _u32(0),
        _u32(1),
        _u32(_sampleRate),
        _u32(0), // earliest presentation time
        _u32(0), // first offset: the fragment follows the index
        [0, 0],
        [0, 1],
        _u32(moof.length + mdat.length),
        _u32(count * _samplesPerFrame),
        _u32(0x90000000),
      ]);
      return _join([ftyp, moov, sidx, moof, mdat]);
  }
}

Uint8List _mvhd(int count) => box('mvhd', [
  _u32(0),
  _u32(0),
  _u32(0),
  _u32(_sampleRate),
  _u32(count * _samplesPerFrame),
  _u32(0x00010000),
  [1, 0],
  Uint8List(10),
  _matrix,
  Uint8List(24),
  _u32(2),
]);

final List<int> _matrix = [
  ..._u32(0x00010000),
  ..._u32(0),
  ..._u32(0),
  ..._u32(0),
  ..._u32(0x00010000),
  ..._u32(0),
  ..._u32(0),
  ..._u32(0),
  ..._u32(0x40000000),
];

Uint8List _trak(
  List<Uint8List> frames,
  int chunkOffset, {
  required bool fragmented,
}) {
  final count = fragmented ? 0 : frames.length;
  final esds = box('esds', [
    _u32(0),
    [0x03, 25, 0, 1, 0], // ES descriptor, ES_ID 1
    [0x04, 17, 0x40, 0x15, 0, 0, 0], // AAC, audio stream
    _u32(128000),
    _u32(128000),
    [0x05, 2, 0x12, 0x08], // AAC-LC, 44.1 kHz, mono
    [0x06, 1, 0x02],
  ]);
  final mp4a = box('mp4a', [
    Uint8List(6),
    [0, 1],
    Uint8List(8),
    [0, 1], // channels
    [0, 16], // sample size
    [0, 0, 0, 0],
    _u32(_sampleRate << 16),
    esds,
  ]);
  final stbl = box('stbl', [
    box('stsd', [_u32(0), _u32(1), mp4a]),
    box('stts', [
      _u32(0),
      _u32(count == 0 ? 0 : 1),
      if (count > 0) ...[_u32(count), _u32(_samplesPerFrame)],
    ]),
    box('stsc', [
      _u32(0),
      _u32(count == 0 ? 0 : 1),
      if (count > 0) ...[_u32(1), _u32(count), _u32(1)],
    ]),
    box('stsz', [
      _u32(0),
      _u32(0),
      _u32(count),
      for (var i = 0; i < count; i++) _u32(frames[i].length),
    ]),
    box('stco', [
      _u32(0),
      _u32(count == 0 ? 0 : 1),
      if (count > 0) _u32(chunkOffset),
    ]),
  ]);
  return box('trak', [
    box('tkhd', [
      _u32(7),
      _u32(0),
      _u32(0),
      _u32(1),
      _u32(0),
      _u32(frames.length * _samplesPerFrame),
      Uint8List(8),
      [0, 0, 0, 0],
      [1, 0, 0, 0],
      _matrix,
      _u32(0),
      _u32(0),
    ]),
    box('mdia', [
      box('mdhd', [
        _u32(0),
        _u32(0),
        _u32(0),
        _u32(_sampleRate),
        _u32(frames.length * _samplesPerFrame),
        [0x55, 0xC4, 0, 0],
      ]),
      box('hdlr', [
        _u32(0),
        _u32(0),
        latin1.encode('soun'),
        Uint8List(12),
        latin1.encode('SoundHandler\u0000'),
      ]),
      box('minf', [
        box('smhd', [_u32(0), _u32(0)]),
        box('dinf', [
          box('dref', [
            _u32(0),
            _u32(1),
            box('url ', [_u32(1)]),
          ]),
        ]),
        stbl,
      ]),
    ]),
  ]);
}

Uint8List _moof(List<Uint8List> frames, {int? explicitBase}) {
  Uint8List build(int dataOffset) => box('moof', [
    box('mfhd', [_u32(0), _u32(1)]),
    box('traf', [
      box('tfhd', [
        _u32(explicitBase != null ? 0x000001 : 0x020000),
        _u32(1),
        if (explicitBase != null) _u64(explicitBase),
      ]),
      box('trun', [
        _u32(0x000201),
        _u32(frames.length),
        _u32(dataOffset),
        for (final frame in frames) _u32(frame.length),
      ]),
    ]),
  ]);
  return build(build(0).length + 8);
}

Uint8List box(String type, List<List<int>> parts) {
  final size = 8 + parts.fold<int>(0, (sum, part) => sum + part.length);
  return _join([_u32(size), latin1.encode(type), ...parts]);
}

Uint8List _join(List<List<int>> parts) {
  final builder = BytesBuilder(copy: false);
  for (final part in parts) {
    builder.add(part);
  }
  return builder.takeBytes();
}

Uint8List _u32(int value) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, value);

Uint8List _u64(int value) =>
    Uint8List(8)..buffer.asByteData().setUint64(0, value);

// ---------------------------------------------------------------------------
// Reading the samples back, to prove the audio did not move under its index.
// ---------------------------------------------------------------------------

class _Found {
  _Found(this.type, this.start, this.end);
  final String type;
  final int start;
  final int end;
  int get content => start + 8;
}

List<_Found> _boxes(Uint8List data, int from, int to) {
  final view = ByteData.sublistView(data);
  final found = <_Found>[];
  var at = from;
  while (at < to) {
    final size = view.getUint32(at);
    final end = size == 0 ? to : at + size;
    found.add(_Found(String.fromCharCodes(data, at + 4, at + 8), at, end));
    at = end;
  }
  return found;
}

_Found _child(Uint8List data, _Found parent, String type, {int skip = 0}) =>
    _boxes(
      data,
      parent.content + skip,
      parent.end,
    ).firstWhere((b) => b.type == type);

/// The audio frames of an M4A file, located through its own sample tables
/// or fragment headers, the way a player finds them.
List<Uint8List> samplesOf(Uint8List file) {
  final view = ByteData.sublistView(file);
  final top = _boxes(file, 0, file.length);
  final moov = top.firstWhere((b) => b.type == 'moov');
  final stbl = _child(
    file,
    _child(file, _child(file, _child(file, moov, 'trak'), 'mdia'), 'minf'),
    'stbl',
  );
  final stsz = _child(file, stbl, 'stsz');
  final count = view.getUint32(stsz.content + 8);
  final samples = <Uint8List>[];
  if (count > 0) {
    final stco = _child(file, stbl, 'stco');
    var offset = view.getUint32(stco.content + 8);
    for (var i = 0; i < count; i++) {
      final size = view.getUint32(stsz.content + 12 + i * 4);
      samples.add(Uint8List.sublistView(file, offset, offset + size));
      offset += size;
    }
    return samples;
  }
  for (final moof in top.where((b) => b.type == 'moof')) {
    final traf = _child(file, moof, 'traf');
    final tfhd = _child(file, traf, 'tfhd');
    final trun = _child(file, traf, 'trun');
    final flags = view.getUint32(tfhd.content) & 0xFFFFFF;
    final base = flags & 1 != 0 ? view.getUint64(tfhd.content + 8) : moof.start;
    final runCount = view.getUint32(trun.content + 4);
    var offset = base + view.getInt32(trun.content + 8);
    for (var i = 0; i < runCount; i++) {
      final size = view.getUint32(trun.content + 12 + i * 4);
      samples.add(Uint8List.sublistView(file, offset, offset + size));
      offset += size;
    }
  }
  return samples;
}

/// The `moof` offsets the fragment index (`mfra`) points at, each checked
/// to land on a `moof`.
List<int> indexedFragments(Uint8List file) {
  final view = ByteData.sublistView(file);
  final mfra = _boxes(file, 0, file.length).firstWhere((b) => b.type == 'mfra');
  final tfra = _child(file, mfra, 'tfra');
  final count = view.getUint32(tfra.content + 12);
  return [
    for (var i = 0; i < count; i++)
      view.getUint64(tfra.content + 16 + i * 19 + 8),
  ];
}

/// The top-level box types of an MP4 file, in order.
List<String> topLevelTypes(Uint8List file) =>
    _boxes(file, 0, file.length).map((b) => b.type).toList();
