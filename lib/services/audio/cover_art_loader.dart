import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;

import 'audio_tags.dart';

/// Fetches a download's thumbnail as a cover picture for its audio file.
///
/// Best effort: a slow, missing or oversized picture gives null, and the
/// file is tagged without one.
class CoverArtLoader {
  CoverArtLoader({
    http.Client? client,
    this.timeout = const Duration(seconds: 8),
    this.maxBytes = 4 << 20,
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;
  final int maxBytes;

  /// The longest side of a picture that has to be re-encoded.
  static const int maxSide = 1000;

  Future<CoverArt?> load(String url) async {
    try {
      final uri = Uri.parse(url);
      if (uri.scheme != 'https' && uri.scheme != 'http') return null;
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) return null;
      final bytes = response.bodyBytes;
      if (bytes.isEmpty || bytes.length > maxBytes) return null;
      return await toCoverArt(bytes);
    } catch (_) {
      return null;
    }
  }
}

/// JPEG and PNG are kept as they are. Anything else the platform can decode
/// (WebP, mostly) is re-encoded as a PNG, since music players do not all
/// show other formats; null when it cannot be decoded.
Future<CoverArt?> toCoverArt(Uint8List bytes) async {
  final direct = CoverArt.sniff(bytes);
  if (direct != null) return direct;
  try {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final longest = descriptor.width > descriptor.height
        ? descriptor.width
        : descriptor.height;
    final scale = longest > CoverArtLoader.maxSide
        ? CoverArtLoader.maxSide / longest
        : 1.0;
    final codec = await descriptor.instantiateCodec(
      targetWidth: (descriptor.width * scale).round(),
      targetHeight: (descriptor.height * scale).round(),
    );
    final frame = await codec.getNextFrame();
    final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    descriptor.dispose();
    buffer.dispose();
    if (png == null) return null;
    return CoverArt(png.buffer.asUint8List(), isPng: true);
  } catch (_) {
    return null;
  }
}
