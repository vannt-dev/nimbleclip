import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// A 440 Hz tone as a 16-bit PCM WAV file.
Uint8List toneWav({
  required int seconds,
  required int sampleRate,
  required int channels,
}) {
  final frames = seconds * sampleRate;
  final dataBytes = frames * channels * 2;
  final bytes = ByteData(44 + dataBytes);
  void ascii(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      bytes.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  bytes.setUint32(4, 36 + dataBytes, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, channels, Endian.little);
  bytes.setUint32(24, sampleRate, Endian.little);
  bytes.setUint32(28, sampleRate * channels * 2, Endian.little);
  bytes.setUint16(32, channels * 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  bytes.setUint32(40, dataBytes, Endian.little);
  for (var frame = 0; frame < frames; frame++) {
    final sample = (math.sin(2 * math.pi * 440 * frame / sampleRate) * 12000)
        .round();
    for (var channel = 0; channel < channels; channel++) {
      bytes.setInt16(
        44 + (frame * channels + channel) * 2,
        sample,
        Endian.little,
      );
    }
  }
  return bytes.buffer.asUint8List();
}

/// The smallest PNG the slideshow encoder accepts: one grey pixel.
Future<Uint8List> solidPng() async {
  const base64Png =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNoaGj4DwAFhAKAjM1mJgAAAABJRU5ErkJggg==';
  return base64Decode(base64Png);
}
