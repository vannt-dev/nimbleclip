import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'audio_tag_writer.dart';
import 'audio_tagger.dart';
import 'audio_tags.dart';
import 'cover_art_loader.dart';

/// Tags files on a background isolate: the copy streams through the whole
/// file, which for a long recording is more than a frame's worth of work.
class FileAudioTagger implements AudioTagger {
  FileAudioTagger({CoverArtLoader? coverLoader})
    : _covers = coverLoader ?? CoverArtLoader();

  final CoverArtLoader _covers;

  @override
  bool get isSupported => true;

  @override
  Future<bool> tag(
    String path,
    AudioTagRequest request, {
    bool Function()? stillWanted,
  }) async {
    final temporary = '$path.tagging';
    try {
      // Checked before the cover is fetched: most files that are not MP3 or
      // M4A need no network request to find that out.
      if (_containerOf(path) == null) return false;
      final coverUrl = request.coverUrl;
      final cover = coverUrl == null || coverUrl.isEmpty
          ? null
          : await _covers.load(coverUrl);
      final tags = AudioTags(
        title: _text(request.title),
        artist: _text(request.artist),
        cover: cover,
      );
      if (tags.isEmpty) return false;
      final changed = await _writeInBackground(path, temporary, tags);
      if (!changed) return false;
      if (stillWanted != null && !stillWanted()) {
        await _deleteQuietly(temporary);
        return false;
      }
      await File(temporary).rename(path);
      return true;
    } catch (error) {
      debugPrint('Audio not tagged: $error');
      await _deleteQuietly(temporary);
      return false;
    }
  }

  /// Synchronous on purpose: 16 bytes cost nothing, and the file is closed
  /// again before anything else can run, such as a removal of the download
  /// that Windows refuses while the file is open.
  static AudioContainer? _containerOf(String path) {
    final file = File(path).openSync();
    try {
      return sniffAudioContainer(file.readSync(16));
    } finally {
      file.closeSync();
    }
  }

  static Future<void> _deleteQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}

/// A top-level function, so the closure sent to the isolate carries only
/// its arguments.
Future<bool> _writeInBackground(String source, String target, AudioTags tags) =>
    Isolate.run(() => writeTaggedCopy(source, target, tags));

/// Null for a missing or blank field, and for the placeholder uploader name
/// a stored download falls back to.
String? _text(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty || trimmed == 'Unknown') return null;
  return trimmed;
}

AudioTagger createAudioTagger() => FileAudioTagger();
