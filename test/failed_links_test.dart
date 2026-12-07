import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/quality_descriptor.dart';
import 'package:nimble_clip/models/video_metadata.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/providers/analysis_history_provider.dart';
import 'package:nimble_clip/providers/download_provider.dart';
import 'package:nimble_clip/providers/settings_provider.dart';
import 'package:nimble_clip/providers/shared_intent_provider.dart';
import 'package:nimble_clip/providers/video_extractor_provider.dart';
import 'package:nimble_clip/services/extractors/registry.dart';
import 'package:nimble_clip/views/home/home_screen.dart';

import 'support/inert_download_service.dart';

const _url = 'https://www.tiktok.com/@creator/video/1';

/// Fails while [failing] holds, then reads the link.
class _FlakyRegistry extends ExtractorRegistry {
  bool failing = true;

  @override
  Future<VideoMetadata> extract(String rawUrl) async {
    if (failing) throw Exception('The site did not answer');
    return VideoMetadata(
      id: '1',
      originalUrl: rawUrl,
      title: 'A clip',
      author: 'Creator',
      coverUrl: '',
      platform: VideoPlatform.tiktok,
      qualities: const [
        VideoQualityOption.video(
          id: 'v-720',
          label: Hd720(),
          quality: '720p',
          format: 'mp4',
          downloadUrl: 'https://cdn.example.com/clip.mp4',
        ),
      ],
    );
  }
}

/// A link that could not be read used to be gone once another was pasted or
/// the app was closed: it is now kept on the home screen with a Retry.
void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  Future<AnalysisHistoryProvider> pumpHome(
    WidgetTester tester,
    ExtractorRegistry registry,
  ) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final history = AnalysisHistoryProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(
            create: (_) => VideoExtractorProvider(extractorRegistry: registry),
          ),
          ChangeNotifierProvider.value(value: history),
          ChangeNotifierProvider(create: (_) => SharedIntentProvider()),
          ChangeNotifierProvider(
            create: (_) =>
                DownloadProvider(downloadService: InertDownloadService()),
          ),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HomeScreen(onNavigateDownloads: () {}),
        ),
      ),
    );
    await tester.pump();
    return history;
  }

  Future<void> analyze(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
  }

  testWidgets('a link that fails is kept, and a retry that works clears it', (
    tester,
  ) async {
    final registry = _FlakyRegistry();
    final history = await pumpHome(tester, registry);

    await analyze(tester, _url);

    final card = find.byKey(const ValueKey('failed-links-card'));
    expect(card, findsOneWidget);
    expect(find.text('Failed links (1)'), findsOneWidget);
    expect(history.failedLinks.single.url, _url);

    registry.failing = false;
    await tester.tap(
      find.descendant(of: card, matching: find.byTooltip('Retry')),
    );
    await tester.pumpAndSettle();

    expect(history.failedLinks, isEmpty);
    expect(card, findsNothing);
    expect(history.entries.single.originalUrl, _url);
  });

  testWidgets('a failed link can be removed by hand', (tester) async {
    final history = await pumpHome(tester, _FlakyRegistry());
    await analyze(tester, _url);

    await tester.tap(find.byTooltip('Remove from the list'));
    await tester.pumpAndSettle();

    expect(history.failedLinks, isEmpty);
    expect(find.byKey(const ValueKey('failed-links-card')), findsNothing);
  });

  testWidgets('text without a link keeps nothing', (tester) async {
    final history = await pumpHome(tester, _FlakyRegistry());

    await analyze(tester, 'just some words');

    expect(history.failedLinks, isEmpty);
  });
}
