import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'audio_tags.dart';

/// Thrown when a file's layout is not one the writer can tag safely. The
/// file is then left as it is.
class UnsupportedAudioLayout implements Exception {
  const UnsupportedAudioLayout(this.reason);

  final String reason;

  @override
  String toString() => 'UnsupportedAudioLayout($reason)';
}

/// Writes a copy of the audio file at [sourcePath] to [targetPath] with
/// [tags] added, and returns whether it did.
///
/// Returns false, writing nothing, when the file already carries every
/// detail in [tags] or is not an MP3 or MP4. Throws when the file cannot be
/// read or its layout is not one this can tag safely; the source is never
/// changed either way. Fields the file already has are kept: only missing
/// ones are added.
///
/// Synchronous, so it can run whole on a background isolate.
bool writeTaggedCopy(String sourcePath, String targetPath, AudioTags tags) {
  if (tags.isEmpty) return false;
  final source = File(sourcePath).openSync();
  RandomAccessFile? target;
  var written = false;
  try {
    final length = source.lengthSync();
    final container = sniffAudioContainer(
      _readAt(source, 0, length < 16 ? length : 16),
    );
    final plan = switch (container) {
      AudioContainer.mp3 => _planMp3(source, length, tags),
      AudioContainer.mp4 => _planMp4(source, length, tags),
      null => null,
    };
    if (plan == null) return false;
    target = File(targetPath).openSync(mode: FileMode.write);
    for (final piece in plan.pieces) {
      switch (piece) {
        case _Bytes(:final bytes):
          target.writeFromSync(bytes);
        case _Range(:final start, :final end):
          _copyRange(source, target, start, end);
      }
    }
    target.flushSync();
    final expected = plan.expectedLength;
    final actual = target.lengthSync();
    if (actual != expected) {
      throw FileSystemException(
        'Tagged copy is $actual bytes, expected $expected',
        targetPath,
      );
    }
    written = true;
    return true;
  } finally {
    source.closeSync();
    target?.closeSync();
    if (target != null && !written) {
      try {
        File(targetPath).deleteSync();
      } on FileSystemException {
        // Nothing was left behind after all.
      }
    }
  }
}

/// How the tagged copy is put together: new bytes and ranges of the source,
/// in order.
class _Plan {
  _Plan(this.pieces);

  final List<_Piece> pieces;

  int get expectedLength => pieces.fold(
    0,
    (sum, piece) =>
        sum +
        switch (piece) {
          _Bytes(:final bytes) => bytes.length,
          _Range(:final start, :final end) => end - start,
        },
  );
}

sealed class _Piece {}

class _Bytes extends _Piece {
  _Bytes(this.bytes);
  final Uint8List bytes;
}

class _Range extends _Piece {
  _Range(this.start, this.end);
  final int start;
  final int end;
}

const int _copyChunk = 1 << 20;

void _copyRange(
  RandomAccessFile from,
  RandomAccessFile to,
  int start,
  int end,
) {
  from.setPositionSync(start);
  var left = end - start;
  final buffer = Uint8List(left < _copyChunk ? left : _copyChunk);
  while (left > 0) {
    final want = left < buffer.length ? left : buffer.length;
    final read = from.readIntoSync(buffer, 0, want);
    if (read <= 0) {
      throw const FileSystemException('Unexpected end of file');
    }
    to.writeFromSync(buffer, 0, read);
    left -= read;
  }
}

Uint8List _readAt(RandomAccessFile file, int offset, int count) {
  file.setPositionSync(offset);
  final bytes = file.readSync(count);
  if (bytes.length != count) {
    throw const FileSystemException('Unexpected end of file');
  }
  return bytes;
}

// ---------------------------------------------------------------------------
// MP3: an ID3v2 tag at the front of the file.
// ---------------------------------------------------------------------------

/// The largest existing ID3 tag read into memory to keep its frames.
const int _maxExistingId3 = 32 << 20;

_Plan? _planMp3(RandomAccessFile source, int length, AudioTags tags) {
  var major = 3;
  var audioStart = 0;
  final kept = <Uint8List>[];
  final present = <String>{};

  final head = _readAt(source, 0, length < 10 ? length : 10);
  if (head.length == 10 &&
      head[0] == 0x49 &&
      head[1] == 0x44 &&
      head[2] == 0x33) {
    major = head[3];
    final flags = head[5];
    if (major != 3 && major != 4) {
      throw UnsupportedAudioLayout('ID3v2.$major tag');
    }
    // Unsynchronisation, an extended header or an experimental tag: keeping
    // the frames would mean decoding them first.
    if (flags & 0xE0 != 0) {
      throw const UnsupportedAudioLayout('ID3 tag flags');
    }
    final size = _syncsafe(head, 6);
    final footer = major == 4 && flags & 0x10 != 0 ? 10 : 0;
    audioStart = 10 + size + footer;
    if (size > _maxExistingId3 || audioStart > length) {
      throw const UnsupportedAudioLayout('ID3 tag size');
    }
    final body = _readAt(source, 10, size);
    var at = 0;
    while (at + 10 <= body.length) {
      if (body[at] == 0) break; // Padding.
      final id = String.fromCharCodes(body, at, at + 4);
      if (!RegExp(r'^[A-Z0-9]{4}$').hasMatch(id)) {
        throw const UnsupportedAudioLayout('ID3 frame id');
      }
      final frameSize = major == 4
          ? _syncsafe(body, at + 4)
          : ByteData.sublistView(body).getUint32(at + 4);
      final end = at + 10 + frameSize;
      if (end > body.length) {
        throw const UnsupportedAudioLayout('ID3 frame size');
      }
      kept.add(Uint8List.sublistView(body, at, end));
      present.add(id);
      at = end;
    }
  }

  if (audioStart + 2 > length) {
    throw const UnsupportedAudioLayout('no audio after the tag');
  }
  final sync = _readAt(source, audioStart, 2);
  if (!isMpegAudioFrameStart(sync[0], sync[1])) {
    throw const UnsupportedAudioLayout('no MPEG frame after the tag');
  }

  final added = <Uint8List>[
    if (tags.title != null && !present.contains('TIT2'))
      _id3Frame('TIT2', _id3Text(tags.title!), major),
    if (tags.artist != null && !present.contains('TPE1'))
      _id3Frame('TPE1', _id3Text(tags.artist!), major),
    if (tags.cover != null && !present.contains('APIC'))
      _id3Frame('APIC', _id3Picture(tags.cover!), major),
  ];
  if (added.isEmpty) return null;

  // Room for later edits by other apps without rewriting the whole file.
  const padding = 1024;
  final frames = BytesBuilder(copy: false);
  for (final frame in [...kept, ...added]) {
    frames.add(frame);
  }
  final size = frames.length + padding;
  final header = Uint8List.fromList([
    0x49, 0x44, 0x33, major, 0, 0, // "ID3", version, flags
    ..._toSyncsafe(size),
  ]);
  return _Plan([
    _Bytes(header),
    _Bytes(frames.takeBytes()),
    _Bytes(Uint8List(padding)),
    _Range(audioStart, length),
  ]);
}

int _syncsafe(Uint8List bytes, int at) =>
    (bytes[at] & 0x7F) << 21 |
    (bytes[at + 1] & 0x7F) << 14 |
    (bytes[at + 2] & 0x7F) << 7 |
    (bytes[at + 3] & 0x7F);

List<int> _toSyncsafe(int value) {
  if (value >= 1 << 28) {
    throw const UnsupportedAudioLayout('ID3 tag too large');
  }
  return [
    (value >> 21) & 0x7F,
    (value >> 14) & 0x7F,
    (value >> 7) & 0x7F,
    value & 0x7F,
  ];
}

Uint8List _id3Frame(String id, Uint8List body, int major) {
  final size = major == 4
      ? _toSyncsafe(body.length)
      : [
          (body.length >> 24) & 0xFF,
          (body.length >> 16) & 0xFF,
          (body.length >> 8) & 0xFF,
          body.length & 0xFF,
        ];
  return Uint8List.fromList([...id.codeUnits, ...size, 0, 0, ...body]);
}

/// A text frame body in UTF-16 with a byte order mark, which every ID3
/// reader takes and which holds any title, Vietnamese included.
Uint8List _id3Text(String text) {
  final bytes = <int>[0x01, 0xFF, 0xFE];
  for (final unit in text.codeUnits) {
    bytes
      ..add(unit & 0xFF)
      ..add(unit >> 8);
  }
  return Uint8List.fromList(bytes);
}

Uint8List _id3Picture(CoverArt cover) {
  final builder = BytesBuilder(copy: false)
    ..addByte(0x00) // Latin-1 description
    ..add(latin1.encode(cover.mimeType))
    ..addByte(0)
    ..addByte(0x03) // Front cover
    ..addByte(0) // Empty description
    ..add(cover.bytes);
  return builder.takeBytes();
}

// ---------------------------------------------------------------------------
// MP4 (M4A): an iTunes-style item list in moov/udta/meta/ilst.
// ---------------------------------------------------------------------------

const int _maxMoov = 64 << 20;
const int _maxFragmentBox = 16 << 20;
const int _maxTopLevelBoxes = 1 << 20;

class _Box {
  _Box(this.type, this.start, this.headerSize, this.size);

  final String type;
  final int start;
  final int headerSize;
  final int size;

  int get contentStart => start + headerSize;
  int get end => start + size;
}

List<_Box> _topLevelBoxes(RandomAccessFile file, int length) {
  final boxes = <_Box>[];
  var at = 0;
  while (at < length) {
    if (boxes.length >= _maxTopLevelBoxes || at + 8 > length) {
      throw const UnsupportedAudioLayout('MP4 box list');
    }
    final header = _readAt(file, at, 8);
    final data = ByteData.sublistView(header);
    var size = data.getUint32(0);
    var headerSize = 8;
    if (size == 1) {
      if (at + 16 > length) throw const UnsupportedAudioLayout('MP4 box size');
      size = ByteData.sublistView(_readAt(file, at + 8, 8)).getUint64(0);
      headerSize = 16;
    } else if (size == 0) {
      size = length - at;
    }
    if (size < headerSize || at + size > length) {
      throw const UnsupportedAudioLayout('MP4 box size');
    }
    boxes.add(_Box(String.fromCharCodes(header, 4, 8), at, headerSize, size));
    at += size;
  }
  return boxes;
}

/// The boxes inside [data] between [from] and [to]; throws when they do not
/// fill that span exactly.
List<_Box> _childBoxes(Uint8List data, int from, int to) {
  final view = ByteData.sublistView(data);
  final boxes = <_Box>[];
  var at = from;
  while (at < to) {
    if (at + 8 > to) throw const UnsupportedAudioLayout('MP4 child box');
    var size = view.getUint32(at);
    var headerSize = 8;
    if (size == 1) {
      if (at + 16 > to) throw const UnsupportedAudioLayout('MP4 child box');
      size = view.getUint64(at + 8);
      headerSize = 16;
    } else if (size == 0) {
      size = to - at;
    }
    if (size < headerSize || at + size > to) {
      throw const UnsupportedAudioLayout('MP4 child box');
    }
    boxes.add(
      _Box(String.fromCharCodes(data, at + 4, at + 8), at, headerSize, size),
    );
    at += size;
  }
  return boxes;
}

_Box? _first(List<_Box> boxes, String type) {
  for (final box in boxes) {
    if (box.type == type) return box;
  }
  return null;
}

Uint8List _mp4Box(String type, List<List<int>> parts) {
  final size = 8 + parts.fold<int>(0, (sum, part) => sum + part.length);
  final builder = BytesBuilder(copy: false)
    ..add(_u32(size))
    ..add(latin1.encode(type));
  for (final part in parts) {
    builder.add(part);
  }
  return builder.takeBytes();
}

Uint8List _u32(int value) =>
    Uint8List(4)..buffer.asByteData().setUint32(0, value);

/// Replaces [old] among [parent]'s children (which span [from] to [to] in
/// [data]) with [replacement], or appends it when [old] is null.
List<List<int>> _withChild(
  Uint8List data,
  int from,
  int to,
  _Box? old,
  Uint8List replacement,
) {
  if (old == null) {
    return [Uint8List.sublistView(data, from, to), replacement];
  }
  return [
    Uint8List.sublistView(data, from, old.start),
    replacement,
    Uint8List.sublistView(data, old.end, to),
  ];
}

const String _titleItem = '©nam';
const String _artistItem = '©ART';

Uint8List _ilstItem(String type, int dataType, List<int> value) =>
    _mp4Box(type, [
      _mp4Box('data', [_u32(dataType), _u32(0), value]),
    ]);

/// The `hdlr` an iTunes metadata box carries: handler `mdir`, maker `appl`.
final Uint8List _mdirHandler = _mp4Box('hdlr', [
  _u32(0), // version and flags
  _u32(0), // pre_defined
  latin1.encode('mdir'),
  latin1.encode('appl'),
  _u32(0),
  _u32(0),
  [0], // empty name
]);

/// Returns the moov box rebuilt with the missing items added, or null when
/// it already has them all.
Uint8List? _moovWithTags(Uint8List moov, _Box moovBox, AudioTags tags) {
  final moovChildren = _childBoxes(moov, moovBox.headerSize, moov.length);
  final udta = _first(moovChildren, 'udta');
  final udtaChildren = udta == null
      ? <_Box>[]
      : _childBoxes(moov, udta.contentStart, udta.end);
  final meta = _first(udtaChildren, 'meta');

  List<_Box> metaChildren = [];
  _Box? ilst;
  var items = <String>{};
  if (meta != null) {
    // A QuickTime-style meta has no version and flags before its children.
    if (meta.contentStart + 4 > meta.end ||
        ByteData.sublistView(moov).getUint32(meta.contentStart) != 0) {
      throw const UnsupportedAudioLayout('meta box style');
    }
    metaChildren = _childBoxes(moov, meta.contentStart + 4, meta.end);
    final hdlr = _first(metaChildren, 'hdlr');
    if (hdlr == null ||
        hdlr.contentStart + 12 > hdlr.end ||
        String.fromCharCodes(
              moov,
              hdlr.contentStart + 8,
              hdlr.contentStart + 12,
            ) !=
            'mdir') {
      throw const UnsupportedAudioLayout('meta handler');
    }
    ilst = _first(metaChildren, 'ilst');
    if (ilst != null) {
      items = _childBoxes(
        moov,
        ilst.contentStart,
        ilst.end,
      ).map((b) => b.type).toSet();
    }
  }

  final added = <Uint8List>[
    if (tags.title != null && !items.contains(_titleItem))
      _ilstItem(_titleItem, 1, utf8.encode(tags.title!)),
    if (tags.artist != null && !items.contains(_artistItem))
      _ilstItem(_artistItem, 1, utf8.encode(tags.artist!)),
    if (tags.cover != null && !items.contains('covr'))
      _ilstItem('covr', tags.cover!.isPng ? 14 : 13, tags.cover!.bytes),
  ];
  if (added.isEmpty) return null;

  final newIlst = _mp4Box('ilst', [
    if (ilst != null) Uint8List.sublistView(moov, ilst.contentStart, ilst.end),
    ...added,
  ]);
  final newMeta = meta == null
      ? _mp4Box('meta', [_u32(0), _mdirHandler, newIlst])
      : _mp4Box('meta', [
          _u32(0),
          ..._withChild(moov, meta.contentStart + 4, meta.end, ilst, newIlst),
        ]);
  final newUdta = udta == null
      ? _mp4Box('udta', [newMeta])
      : _mp4Box(
          'udta',
          _withChild(moov, udta.contentStart, udta.end, meta, newMeta),
        );
  return _mp4Box(
    'moov',
    _withChild(moov, moovBox.headerSize, moov.length, udta, newUdta),
  );
}

/// Moves every chunk offset in [moov] that points at or past [from] on by
/// [delta].
void _shiftChunkOffsets(Uint8List moov, int from, int delta) {
  final view = ByteData.sublistView(moov);
  void walk(int start, int end) {
    for (final box in _childBoxes(moov, start, end)) {
      switch (box.type) {
        case 'trak' || 'mdia' || 'minf' || 'stbl':
          walk(box.contentStart, box.end);
        case 'stco' || 'co64':
          final wide = box.type == 'co64';
          final count = view.getUint32(box.contentStart + 4);
          final entries = box.contentStart + 8;
          if (entries + count * (wide ? 8 : 4) > box.end) {
            throw const UnsupportedAudioLayout('chunk offset table');
          }
          for (var i = 0; i < count; i++) {
            if (wide) {
              final at = entries + i * 8;
              final offset = view.getUint64(at);
              if (offset >= from) view.setUint64(at, offset + delta);
            } else {
              final at = entries + i * 4;
              final offset = view.getUint32(at);
              if (offset >= from) {
                final moved = offset + delta;
                if (moved > 0xFFFFFFFF) {
                  throw const UnsupportedAudioLayout('chunk offset overflow');
                }
                view.setUint32(at, moved);
              }
            }
          }
      }
    }
  }

  final moovBoxes = _childBoxes(moov, 0, moov.length);
  walk(moovBoxes.single.contentStart, moov.length);
}

/// Moves the absolute offsets in a fragment's boxes: a track fragment's
/// explicit base data offset, and the fragment offsets in `mfra`.
void _shiftFragmentOffsets(Uint8List box, int from, int delta) {
  final view = ByteData.sublistView(box);
  final top = _childBoxes(box, 0, box.length).single;
  for (final child in _childBoxes(box, top.contentStart, top.end)) {
    if (top.type == 'moof' && child.type == 'traf') {
      for (final inner in _childBoxes(box, child.contentStart, child.end)) {
        if (inner.type != 'tfhd') continue;
        final flags = view.getUint32(inner.contentStart) & 0xFFFFFF;
        if (flags & 0x01 == 0) continue;
        final at = inner.contentStart + 8;
        if (at + 8 > inner.end) throw const UnsupportedAudioLayout('tfhd');
        final offset = view.getUint64(at);
        if (offset >= from) view.setUint64(at, offset + delta);
      }
    } else if (top.type == 'mfra' && child.type == 'tfra') {
      final version = view.getUint8(child.contentStart);
      final sizes = view.getUint32(child.contentStart + 8);
      final count = view.getUint32(child.contentStart + 12);
      final tail =
          ((sizes >> 4) & 3) + 1 + ((sizes >> 2) & 3) + 1 + (sizes & 3) + 1;
      final wide = version == 1;
      final entrySize = (wide ? 16 : 8) + tail;
      var at = child.contentStart + 16;
      if (at + count * entrySize > child.end) {
        throw const UnsupportedAudioLayout('tfra');
      }
      for (var i = 0; i < count; i++, at += entrySize) {
        if (wide) {
          final offset = view.getUint64(at + 8);
          if (offset >= from) view.setUint64(at + 8, offset + delta);
        } else {
          final offset = view.getUint32(at + 4);
          if (offset >= from) {
            final moved = offset + delta;
            if (moved > 0xFFFFFFFF) throw const UnsupportedAudioLayout('tfra');
            view.setUint32(at + 4, moved);
          }
        }
      }
    }
  }
}

_Plan? _planMp4(RandomAccessFile source, int length, AudioTags tags) {
  final boxes = _topLevelBoxes(source, length);
  final moovs = boxes.where((box) => box.type == 'moov').toList();
  if (moovs.length != 1) throw const UnsupportedAudioLayout('moov count');
  final moovBox = moovs.single;
  if (moovBox.size > _maxMoov) throw const UnsupportedAudioLayout('moov size');

  final moov = _readAt(source, moovBox.start, moovBox.size);
  final local = _Box(moovBox.type, 0, moovBox.headerSize, moovBox.size);
  final newMoov = _moovWithTags(moov, local, tags);
  if (newMoov == null) return null;

  final delta = newMoov.length - moovBox.size;
  final after = boxes.where((box) => box.start > moovBox.start).toList();
  if (after.isNotEmpty && delta != 0) {
    // An index ahead of the movie box counts its distance to fragments
    // behind it, which would change.
    if (boxes.any((box) => box.type == 'sidx' && box.start < moovBox.start)) {
      throw const UnsupportedAudioLayout('sidx before moov');
    }
    _shiftChunkOffsets(newMoov, moovBox.end, delta);
  }

  final pieces = <_Piece>[];
  for (final box in boxes) {
    if (identical(box, moovBox)) {
      pieces.add(_Bytes(newMoov));
    } else if (delta != 0 &&
        box.start > moovBox.start &&
        (box.type == 'moof' || box.type == 'mfra')) {
      if (box.size > _maxFragmentBox) {
        throw const UnsupportedAudioLayout('fragment box size');
      }
      final bytes = _readAt(source, box.start, box.size);
      if (box.headerSize != 8) {
        throw const UnsupportedAudioLayout('fragment box header');
      }
      _shiftFragmentOffsets(bytes, moovBox.end, delta);
      pieces.add(_Bytes(bytes));
    } else {
      pieces.add(_Range(box.start, box.end));
    }
  }
  return _Plan(pieces);
}
