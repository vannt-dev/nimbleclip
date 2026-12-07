import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/analysis_history_entry.dart';
import '../models/failed_link.dart';
import '../models/video_metadata.dart';

/// The links analysed lately, and the ones that could not be read.
class AnalysisHistoryProvider extends ChangeNotifier {
  AnalysisHistoryProvider() {
    _ready = _load();
  }

  static const _storageKey = 'analysis_history_v1';
  static const _failedStorageKey = 'failed_links_v1';
  static const _maximumEntries = 20;
  static const _maximumFailed = 10;

  final List<AnalysisHistoryEntry> _entries = [];
  final List<FailedLink> _failed = [];
  late final Future<void> _ready;

  List<AnalysisHistoryEntry> get entries => List.unmodifiable(_entries);

  /// Links that could not be read, newest first, until they are read or
  /// removed.
  List<FailedLink> get failedLinks => List.unmodifiable(_failed);
  Future<void> get ready => _ready;

  Future<void> add(VideoMetadata metadata) async {
    await _ready;
    _entries.removeWhere((entry) => entry.originalUrl == metadata.originalUrl);
    _entries.insert(
      0,
      AnalysisHistoryEntry.fromMetadata(metadata, analyzedAt: DateTime.now()),
    );
    if (_entries.length > _maximumEntries) {
      _entries.removeRange(_maximumEntries, _entries.length);
    }
    await _save();
    // Read at last: no longer one to try again.
    if (_failed.any((link) => link.url == metadata.originalUrl)) {
      _failed.removeWhere((link) => link.url == metadata.originalUrl);
      await _saveFailed();
    }
    notifyListeners();
  }

  Future<void> remove(String originalUrl) async {
    await _ready;
    _entries.removeWhere((entry) => entry.originalUrl == originalUrl);
    await _save();
    notifyListeners();
  }

  Future<void> clear() async {
    await _ready;
    _entries.clear();
    await _save();
    notifyListeners();
  }

  /// Keeps [url] as a link that could not be read, at the top of the list.
  Future<void> addFailed(String url) async {
    await _ready;
    _failed
      ..removeWhere((link) => link.url == url)
      ..insert(0, FailedLink(url: url, failedAt: DateTime.now()));
    if (_failed.length > _maximumFailed) {
      _failed.removeRange(_maximumFailed, _failed.length);
    }
    await _saveFailed();
    notifyListeners();
  }

  Future<void> removeFailed(String url) async {
    await _ready;
    final before = _failed.length;
    _failed.removeWhere((link) => link.url == url);
    if (_failed.length == before) return;
    await _saveFailed();
    notifyListeners();
  }

  Future<void> clearFailed() async {
    await _ready;
    _failed.clear();
    await _saveFailed();
    notifyListeners();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _loadFailed(prefs);
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      if (_failed.isNotEmpty) notifyListeners();
      return;
    }
    try {
      final values = jsonDecode(raw) as List<dynamic>;
      _entries
        ..clear()
        ..addAll(
          values.whereType<Map<String, dynamic>>().map(
            AnalysisHistoryEntry.fromJson,
          ),
        );
      // Rewrite legacy entries immediately so temporary signed CDN URLs do
      // not remain in local preferences until the next analysis. Only legacy
      // entries carry the nested `metadata` object; rewriting an already
      // compact store re-encoded the whole list and wrote preferences on every
      // app start for no gain.
      final hasLegacyEntries = values.any(
        (value) => value is Map<String, dynamic> && value['metadata'] is Map,
      );
      if (hasLegacyEntries) await _save();
    } catch (_) {
      await prefs.remove(_storageKey);
    }
    notifyListeners();
  }

  void _loadFailed(SharedPreferences prefs) {
    final raw = prefs.getString(_failedStorageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final values = jsonDecode(raw) as List<dynamic>;
      _failed
        ..clear()
        ..addAll(
          values
              .whereType<Map<String, dynamic>>()
              .map(FailedLink.fromJson)
              .nonNulls,
        );
    } catch (_) {
      // A list that cannot be read is not worth failing the history for.
      _failed.clear();
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_entries.map((entry) => entry.toJson()).toList()),
    );
  }

  Future<void> _saveFailed() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _failedStorageKey,
      jsonEncode(_failed.map((link) => link.toJson()).toList()),
    );
  }
}
