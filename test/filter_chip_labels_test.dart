import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/providers/download_provider.dart';
import 'package:nimble_clip/providers/settings_provider.dart';
import 'package:nimble_clip/services/download_history_repository.dart';
import 'package:nimble_clip/views/downloads/download_filter.dart';
import 'package:nimble_clip/views/downloads/downloads_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/inert_download_service.dart';

/// One finished download: the filters show only when the list has something.
class _OneDownload implements DownloadHistoryRepository {
  @override
  Future<List<DownloadTask>> loadHistory() async => [
    DownloadTask(
      id: '1',
      videoId: 'v1',
      title: 'Clip',
      author: 'Creator',
      thumbnailUrl: '',
      downloadUrl: 'https://cdn.example.com/1.mp4',
      originalUrl: 'https://example.com/1',
      platform: VideoPlatform.facebook,
      qualityLabel: 'HD 720p',
      status: DownloadStatus.completed,
    ),
  ];

  @override
  Future<List<DownloadTask>> loadDownloadReceipts() async => [];

  @override
  Future<void> saveHistory(List<Map<String, dynamic>> snapshots) async {}

  @override
  Future<void> saveDownloadReceipt(Map<String, dynamic> snapshot) async {}

  @override
  Future<void> saveDownloadReceipts(
    Iterable<Map<String, dynamic>> snapshots,
  ) async {}

  @override
  Future<void> removeDownloadReceipts(Set<String> ids) async {}
}

/// Loads one of the SDK's Roboto files as a font of the family `Late`.
Future<void> _load(String file) async {
  final folder = Directory(
    '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts',
  );
  final font = folder.listSync().whereType<File>().firstWhere(
    (entry) => entry.path.toLowerCase().endsWith(file),
  );
  final bytes = ByteData.sublistView(font.readAsBytesSync());
  await (FontLoader('Late')..addFont(Future.value(bytes))).load();
}

// In a file of its own: a font that was loaded stays for the tests after it.
//
// The late font has to be wider than the one that stands in for it, as Plus
// Jakarta Sans is wider than Roboto: a narrower one always fits. The labels ask
// for the medium weight, so they show the light one only until it arrives.
void main() {
  testWidgets('the filters fit their labels when the font arrives late', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});

    Future<void> show() async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(
              create: (_) => DownloadProvider(
                downloadService: InertDownloadService(),
                historyRepository: _OneDownload(),
              ),
            ),
          ],
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Late'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: DownloadsScreen(onNavigateHome: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    List<double> widths() => [
      for (final type in DownloadTypeFilter.values)
        tester.getSize(find.byKey(Key('downloads_type_${type.name}'))).width,
    ];

    await tester.runAsync(() => _load('roboto-light.ttf'));
    await show();
    final beforeTheFont = widths();

    await tester.runAsync(() => _load('roboto-medium.ttf'));
    await tester.pumpAndSettle();
    final whenItArrived = widths();

    // Built from nothing, with the font there from the start.
    await tester.pumpWidget(const SizedBox.shrink());
    await show();
    final withTheFont = widths();

    for (final (index, width) in withTheFont.indexed) {
      expect(width, greaterThan(beforeTheFont[index]));
    }
    expect(whenItArrived, withTheFont);
  });
}
