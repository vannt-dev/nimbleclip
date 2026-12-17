import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/core/constants/app_constants.dart';
import 'package:nimble_clip/core/utils/external_service_policy.dart';
import 'package:nimble_clip/core/utils/file_name_template.dart';
import 'package:nimble_clip/core/utils/save_folder_name.dart';
import 'package:nimble_clip/providers/settings_provider.dart';
import 'package:nimble_clip/services/quick_share_channel.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => Directory.systemTemp.path,
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
  });

  test('uses the device locale by default', () async {
    final provider = SettingsProvider();
    await provider.initialized;

    expect(provider.locale, isNull);
  });

  test('Save audio as MP3 is off by default and remembered', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    expect(provider.convertAudioToMp3, isFalse);

    await provider.setConvertAudioToMp3(true);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.keyConvertAudioToMp3), isTrue);
    final restored = SettingsProvider();
    await restored.initialized;
    expect(restored.convertAudioToMp3, isTrue);
  });

  test('Save lyrics is off by default and remembered', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    expect(provider.saveLyrics, isFalse);

    await provider.setSaveLyrics(true);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.keySaveLyrics), isTrue);
    final restored = SettingsProvider();
    await restored.initialized;
    expect(restored.saveLyrics, isTrue);
  });

  test('Audio tagging is on by default and remembered', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    expect(provider.tagAudioFiles, isTrue);

    await provider.setTagAudioFiles(false);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.keyTagAudioFiles), isFalse);
    final restored = SettingsProvider();
    await restored.initialized;
    expect(restored.tagAudioFiles, isFalse);
  });

  test('Quick download is off by default, remembered and sets the share '
      'entry', () async {
    final entry = _RecordingShareEntry();
    final provider = SettingsProvider(quickShare: entry);
    await provider.initialized;
    expect(provider.quickShareDownload, isFalse);
    // Brought in line with the saved choice on every start.
    expect(entry.states, [false]);

    await provider.setQuickShareDownload(true);

    expect(entry.states, [false, true]);
    // Asked while Settings is on screen; the downloads run off screen.
    expect(entry.notificationRequests, 1);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.keyQuickShareDownload), isTrue);
    final restoredEntry = _RecordingShareEntry();
    final restored = SettingsProvider(quickShare: restoredEntry);
    await restored.initialized;
    expect(restored.quickShareDownload, isTrue);
    expect(restoredEntry.states, [true]);
  });

  test('Save subtitles is off by default and remembered', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    expect(provider.saveSubtitles, isFalse);

    await provider.setSaveSubtitles(true);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.keySaveSubtitles), isTrue);
    final restored = SettingsProvider();
    await restored.initialized;
    expect(restored.saveSubtitles, isTrue);
  });

  test(
    'save folder name is unset by default, remembered and clearable',
    () async {
      final provider = SettingsProvider();
      await provider.initialized;
      expect(provider.saveFolderName, isNull);

      expect(await provider.setSaveFolderName('  Clips  '), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppConstants.keySaveFolderName), 'Clips');
      final restored = SettingsProvider();
      await restored.initialized;
      expect(restored.saveFolderName, 'Clips');

      expect(await restored.setSaveFolderName(''), isNull);
      expect(restored.saveFolderName, isNull);
      expect(prefs.getString(AppConstants.keySaveFolderName), isNull);
    },
  );

  test('a save folder name with a path separator is refused', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    await provider.setSaveFolderName('Clips');

    expect(
      await provider.setSaveFolderName('a/b'),
      SaveFolderProblem.invalidCharacters,
    );
    expect(provider.saveFolderName, 'Clips');
  });

  test(
    'the file name template is empty by default, remembered, and handed to downloads',
    () async {
      final provider = SettingsProvider();
      await provider.initialized;
      expect(provider.fileNameTemplate, isNull);
      expect(provider.downloadOptions.fileNameTemplate, isNull);

      expect(
        await provider.setFileNameTemplate('  {uploader} - {title} '),
        isNull,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(AppConstants.keyFileNameTemplate),
        '{uploader} - {title}',
      );
      expect(provider.downloadOptions.fileNameTemplate, '{uploader} - {title}');
      final restored = SettingsProvider();
      await restored.initialized;
      expect(restored.fileNameTemplate, '{uploader} - {title}');

      expect(await restored.setFileNameTemplate(''), isNull);
      expect(restored.fileNameTemplate, isNull);
      expect(prefs.getString(AppConstants.keyFileNameTemplate), isNull);
    },
  );

  test('a file name template with an unknown placeholder is refused', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    await provider.setFileNameTemplate('{title}');

    expect(
      await provider.setFileNameTemplate('{author}'),
      FileNameTemplateProblem.unknownPlaceholder,
    );
    expect(provider.fileNameTemplate, '{title}');
  });

  test(
    'a stored file name template that is no longer valid is ignored',
    () async {
      SharedPreferences.setMockInitialValues({
        AppConstants.keyFileNameTemplate: '{title}/{id}',
      });
      final provider = SettingsProvider();
      await provider.initialized;
      expect(provider.fileNameTemplate, isNull);
    },
  );

  test('Wi-Fi only downloads is off by default and remembered', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    expect(provider.wifiOnlyDownloads, isFalse);

    await provider.setWifiOnlyDownloads(true);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.keyWifiOnlyDownloads), isTrue);
    final restored = SettingsProvider();
    await restored.initialized;
    expect(restored.wifiOnlyDownloads, isTrue);
  });

  test('persists and restores an explicit locale', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    await provider.setLocale(const Locale('vi'));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppConstants.keyLanguageCode), 'vi');

    final restored = SettingsProvider();
    await restored.initialized;
    expect(restored.locale, const Locale('vi'));
  });

  test('clears the preference when device language is selected', () async {
    SharedPreferences.setMockInitialValues({
      AppConstants.keyLanguageCode: 'vi',
    });
    final provider = SettingsProvider();
    await provider.initialized;
    await provider.setLocale(null);

    final prefs = await SharedPreferences.getInstance();
    expect(provider.locale, isNull);
    expect(prefs.containsKey(AppConstants.keyLanguageCode), isFalse);
  });

  test('persists download, storage, and external-service controls', () async {
    final policy = ExtractionPolicy();
    final provider = SettingsProvider(extractionPolicy: policy);
    await provider.initialized;

    await provider.setAllowExternalServices(false);
    await provider.setRemoveCacheAfterGallery(true);
    await provider.setMaxConcurrentDownloads(5);

    final restored = SettingsProvider(extractionPolicy: policy);
    await restored.initialized;
    expect(restored.allowExternalServices, isFalse);
    expect(policy.allowExternalServices, isFalse);
    expect(restored.removeCacheAfterGallery, isTrue);
    expect(restored.maxConcurrentDownloads, 5);
  });

  test('clamps simultaneous downloads to the supported range', () async {
    final provider = SettingsProvider();
    await provider.initialized;
    await provider.setMaxConcurrentDownloads(99);
    expect(provider.maxConcurrentDownloads, 5);
    await provider.setMaxConcurrentDownloads(-1);
    expect(provider.maxConcurrentDownloads, 1);
  });

  test('measures the local copies with the given reader', () async {
    final provider = SettingsProvider(measureLocalCopies: () async => 2048);
    await provider.initialized;

    expect(provider.cacheSizeBytes, 2048);
  });

  test('a refresh asked for mid-measure runs once more, and wins', () async {
    final measures = <Completer<int>>[];
    final provider = SettingsProvider(
      measureLocalCopies: () {
        final measure = Completer<int>();
        measures.add(measure);
        return measure.future;
      },
    );
    await Future<void>.delayed(Duration.zero);
    expect(measures, hasLength(1));

    // Two downloads finishing while the first walk is still running.
    final first = provider.refreshCacheSize();
    final second = provider.refreshCacheSize();
    measures[0].complete(100);
    await Future<void>.delayed(Duration.zero);
    expect(measures, hasLength(2), reason: 'one more walk, not one per ask');
    measures[1].complete(300);
    await Future.wait<void>([first, second, provider.initialized]);

    expect(provider.cacheSizeBytes, 300);
    expect(measures, hasLength(2));
  });

  test('a failed measure keeps the last size instead of throwing', () async {
    var fail = false;
    final provider = SettingsProvider(
      measureLocalCopies: () async {
        if (fail) throw const FileSystemException('gone');
        return 512;
      },
    );
    await provider.initialized;
    fail = true;

    await provider.refreshCacheSize();

    expect(provider.cacheSizeBytes, 512);
  });
}

/// Records what the setting asks of the share-sheet entry.
class _RecordingShareEntry implements QuickShareChannel {
  final List<bool> states = [];

  int notificationRequests = 0;

  @override
  Future<void> setTargetEnabled(bool enabled) async => states.add(enabled);

  @override
  Future<void> requestNotifications() async => notificationRequests++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
