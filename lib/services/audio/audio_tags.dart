import 'dart:typed_data';

/// A cover picture ready to go into an audio file: JPEG or PNG, the two
/// formats music players reliably show.
class CoverArt {
  const CoverArt(this.bytes, {required this.isPng});

  final Uint8List bytes;
  final bool isPng;

  String get mimeType => isPng ? 'image/png' : 'image/jpeg';

  /// The picture in [bytes] when it is a JPEG or a PNG; null for anything
  /// else.
  static CoverArt? sniff(Uint8List bytes) {
    if (bytes.length > 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return CoverArt(bytes, isPng: false);
    }
    if (bytes.length > 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return CoverArt(bytes, isPng: true);
    }
    return null;
  }
}

/// What is written into a saved audio file so music players can show it.
class AudioTags {
  const AudioTags({this.title, this.artist, this.cover});

  final String? title;
  final String? artist;
  final CoverArt? cover;

  bool get isEmpty => title == null && artist == null && cover == null;
}

/// The details of a download to tag its file with, before the cover has been
/// fetched.
class AudioTagRequest {
  const AudioTagRequest({this.title, this.artist, this.coverUrl});

  final String? title;
  final String? artist;
  final String? coverUrl;
}

/// The audio containers a tag can be written into.
enum AudioContainer { mp3, mp4 }

/// Tells the container from the first bytes of a file: an MP4 by its `ftyp`
/// box, an MP3 by an ID3 tag or an MPEG audio frame header. Null for
/// anything else (WebM, Ogg, raw AAC), which is left untagged.
AudioContainer? sniffAudioContainer(Uint8List head) {
  if (head.length >= 8 &&
      head[4] == 0x66 && // f
      head[5] == 0x74 && // t
      head[6] == 0x79 && // y
      head[7] == 0x70) {
    // p
    return AudioContainer.mp4;
  }
  if (head.length >= 3 &&
      head[0] == 0x49 &&
      head[1] == 0x44 &&
      head[2] == 0x33) {
    return AudioContainer.mp3;
  }
  if (head.length >= 2 && isMpegAudioFrameStart(head[0], head[1])) {
    return AudioContainer.mp3;
  }
  return null;
}

/// Whether two bytes start an MPEG audio frame. The layer bits must not be
/// zero: that is how an ADTS AAC header, which shares the sync word, looks.
bool isMpegAudioFrameStart(int first, int second) =>
    first == 0xFF && (second & 0xE0) == 0xE0 && (second & 0x06) != 0;
