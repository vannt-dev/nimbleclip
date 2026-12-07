// As for the MP3 converter, `dart.library.io` is the discriminator: Web has
// no files of its own to tag.
import 'audio_tagger_stub.dart'
    if (dart.library.io) 'audio_tagger_io.dart'
    as impl;
import 'audio_tags.dart';

/// Writes a download's title, uploader and cover into its audio file, so
/// music players show them.
abstract interface class AudioTagger {
  /// Whether this platform can tag files at all.
  bool get isSupported;

  /// Adds the details in [request] to the MP3 or M4A file at [path], keeping
  /// the ones the file already has, and returns whether the file changed.
  ///
  /// Never throws: a file it cannot tag is left exactly as it was. The new
  /// file replaces the old one only if [stillWanted] still says yes once it
  /// is ready, so a download removed meanwhile is not brought back.
  Future<bool> tag(
    String path,
    AudioTagRequest request, {
    bool Function()? stillWanted,
  });
}

/// Creates the tagger for the current platform.
AudioTagger createAudioTagger() => impl.createAudioTagger();
