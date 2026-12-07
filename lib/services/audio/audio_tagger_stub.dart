import 'audio_tagger.dart';
import 'audio_tags.dart';

/// Fallback for Web, where downloads are not files the app keeps.
class UnsupportedAudioTagger implements AudioTagger {
  const UnsupportedAudioTagger();

  @override
  bool get isSupported => false;

  @override
  Future<bool> tag(
    String path,
    AudioTagRequest request, {
    bool Function()? stillWanted,
  }) async => false;
}

AudioTagger createAudioTagger() => const UnsupportedAudioTagger();
