import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/quality_descriptor.dart';
import 'package:nimble_clip/models/slideshow_source.dart';
import 'package:nimble_clip/models/video_metadata.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/providers/analysis_history_provider.dart';
import 'package:nimble_clip/providers/download_provider.dart';
import 'package:nimble_clip/providers/settings_provider.dart';
import 'package:nimble_clip/providers/shared_intent_provider.dart';
import 'package:nimble_clip/providers/video_extractor_provider.dart';
import 'package:nimble_clip/services/extractors/registry.dart';
import 'package:nimble_clip/services/trim/video_trimmer.dart';
import 'package:nimble_clip/views/downloads/downloads_screen.dart';
import 'package:nimble_clip/views/home/home_screen.dart';
import 'package:nimble_clip/views/trim/trim_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_device.dart';
import 'support/fake_video_trimmer.dart';

const _video = VideoQualityOption.video(
  id: 'hd',
  label: Hd720(),
  quality: '720p',
  format: 'mp4',
  downloadUrl: 'https://cdn.example.com/v.mp4',
);

const _audio = VideoQualityOption.audio(
  id: 'audio',
  label: AudioM4a(128),
  quality: 'Audio',
  format: 'm4a',
  downloadUrl: 'https://cdn.example.com/a.m4a',
);

VideoMetadata _post(String id, List<VideoQualityOption> qualities) =>
    VideoMetadata(
      id: id,
      originalUrl: 'https://www.youtube.com/watch?v=$id',
      title: 'Sunset',
      author: 'Ana',
      coverUrl: '',
      platform: VideoPlatform.youtube,
      qualities: qualities,
    );

class _Registry extends ExtractorRegistry {
  _Registry(this.metadata);

  VideoMetadata metadata;

  @override
  Future<VideoMetadata> extract(String rawUrl) async => metadata;
}

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late FakeDevice device;
  late InstantGateway gateway;

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    directory = Directory.systemTemp.createTempSync('nimbleclip_trim_ui');
    device = FakeDevice(directory);
    gateway = InstantGateway(directory);
  });
  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  DownloadProvider providerWith(FakeVideoTrimmer trimmer) => DownloadProvider(
    downloadService: gateway,
    storageService: device,
    historyRepository: device,
    fileActions: device,
    videoTrimmer: trimmer,
    slideshowRenderer: FakeJoiner(),
    slideshowWorkspace: () async => directory,
  );

  /// A provider holding one finished video.
  Future<(DownloadProvider, DownloadTask)> finished(
    WidgetTester tester,
    FakeVideoTrimmer trimmer, {
    bool heldForTrim = true,
  }) async {
    final provider = providerWith(trimmer);
    final task = (await tester.runAsync(() async {
      final tasks = await provider.startNewDownloads(
        metadata: _post('one', const [_video]),
        qualities: const [_video],
        l10n: _en,
        holdForTrim: heldForTrim,
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return tasks.single;
    }))!;
    return (provider, task);
  }

  Future<void> pumpApp(
    WidgetTester tester,
    DownloadProvider provider,
    Widget home, {
    Locale locale = const Locale('en'),
    TextScaler textScaler = TextScaler.noScaling,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider.value(value: provider),
        ],
        child: MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: child!,
          ),
          home: home,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// Lets the file work of a cut finish, which the test's own clock cannot.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Finder earlier(String point) => find.descendant(
    of: find.byKey(Key(point)),
    matching: find.byTooltip('One second earlier'),
  );
  Finder later(String point) => find.descendant(
    of: find.byKey(Key(point)),
    matching: find.byTooltip('One second later'),
  );

  bool canSave(WidgetTester tester) =>
      tester
          .widget<ButtonStyleButton>(find.byKey(const Key('trim_save')))
          .onPressed !=
      null;

  group('Trim before saving on the result card', () {
    Future<(DownloadProvider, VideoExtractorProvider, _Registry)> pumpHome(
      WidgetTester tester, {
      required VideoMetadata metadata,
      bool supported = true,
    }) async {
      // No app has shared a link.
      tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(
          const MethodChannel('com.vannt.nimbleclip/shared_intent'),
          (_) async => null,
        )
        ..setMockStreamHandler(
          const EventChannel('com.vannt.nimbleclip/shared_intent_events'),
          MockStreamHandler.inline(onListen: (_, _) {}),
        );
      final trimmer = FakeVideoTrimmer(supported: supported);
      final provider = providerWith(trimmer);
      final registry = _Registry(metadata);
      final extractor = VideoExtractorProvider(extractorRegistry: registry);
      await extractor.analyzeUrl(metadata.originalUrl, l10n: _en);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider.value(value: extractor),
            ChangeNotifierProvider(create: (_) => AnalysisHistoryProvider()),
            ChangeNotifierProvider(create: (_) => SharedIntentProvider()),
            ChangeNotifierProvider.value(value: provider),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: HomeScreen(
              onNavigateDownloads: () {},
              slideshowRenderer: FakeJoiner(),
              videoTrimmer: trimmer,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      return (provider, extractor, registry);
    }

    final trimSwitch = find.byKey(const Key('trim_before_saving'));
    bool isOn(WidgetTester tester) =>
        tester.widget<SwitchListTile>(trimSwitch).value;

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await settle(tester);
    }

    testWidgets('off, the video goes to the gallery as before', (tester) async {
      final (provider, _, _) = await pumpHome(
        tester,
        metadata: _post('one', const [_video]),
      );
      expect(isOn(tester), isFalse);
      await tap(tester, find.text('Download now'));
      expect(gateway.autoSaves, [true]);
      expect(provider.allTasks.single.heldForTrim, isFalse);
    });

    testWidgets('on, the video waits in the app', (tester) async {
      final (provider, _, _) = await pumpHome(
        tester,
        metadata: _post('one', const [_video]),
      );
      await tap(tester, trimSwitch);
      expect(isOn(tester), isTrue);
      await tap(tester, find.text('Download now'));
      expect(gateway.autoSaves, [false]);
      expect(provider.allTasks.single.heldForTrim, isTrue);
    });

    testWidgets('it is off again for the next video', (tester) async {
      final (_, extractor, registry) = await pumpHome(
        tester,
        metadata: _post('one', const [_video]),
      );
      await tap(tester, trimSwitch);
      registry.metadata = _post('two', const [_video]);
      await extractor.analyzeUrl(registry.metadata.originalUrl, l10n: _en);
      await settle(tester);
      expect(isOn(tester), isFalse);
      await tap(tester, find.text('Download now'));
      expect(gateway.autoSaves, [true]);
    });

    testWidgets('not offered for sound, a slideshow, or on a device that '
        'cannot cut', (tester) async {
      await pumpHome(tester, metadata: _post('one', const [_audio]));
      expect(trimSwitch, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());

      await pumpHome(
        tester,
        metadata: _post('two', const [
          VideoQualityOption.slideshow(
            id: 'slides',
            label: SlideshowVideo(2),
            quality: 'Slideshow',
            source: SlideshowSource(imageUrls: ['https://a', 'https://b']),
          ),
        ]),
      );
      expect(trimSwitch, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());

      await pumpHome(
        tester,
        metadata: _post('three', const [_video]),
        supported: false,
      );
      expect(trimSwitch, findsNothing);
    });
  });

  testWidgets('from a held video in Downloads to the saved part', (
    tester,
  ) async {
    final trimmer = FakeVideoTrimmer(
      keyFrame: const Duration(milliseconds: 1500),
    );
    final (provider, video) = await finished(tester, trimmer);
    await pumpApp(tester, provider, DownloadsScreen(onNavigateHome: () {}));
    expect(find.textContaining('Not in your gallery yet'), findsOneWidget);

    await tester.tap(find.text('Trim'));
    await settle(tester);
    expect(find.byType(TrimScreen), findsOneWidget);
    // The whole video is no cut.
    expect(canSave(tester), isFalse);
    expect(find.textContaining('nearest key frame'), findsOneWidget);

    await tester.tap(later('trim_start'));
    await tester.pump();
    await tester.tap(later('trim_start'));
    await tester.tap(earlier('trim_end'));
    await settle(tester);
    expect(find.text('0:02.0'), findsOneWidget);
    expect(find.text('0:09.0'), findsOneWidget);
    expect(find.text('Length: 0:07.0'), findsOneWidget);
    expect(find.text('This part will start at 0:01.5.'), findsOneWidget);

    final delete = find.byKey(const Key('trim_delete_original'));
    expect(tester.widget<CheckboxListTile>(delete).value, isTrue);
    await tester.tap(find.byKey(const Key('trim_save')));
    await settle(tester);

    expect(find.byType(TrimScreen), findsNothing);
    expect(
      find.text('The trimmed video was saved to your gallery!'),
      findsOneWidget,
    );
    expect(find.text('Trimmed: 0:01.5 - 0:09.0'), findsOneWidget);
    expect(provider.allTasks.single.isTrimmed, isTrue);
    expect(provider.allTasks, isNot(contains(video)));
    expect(device.gallery, [startsWith('Trimmed - ')]);
    // Nothing is left to trim in the app, and nothing waits for the gallery.
    expect(find.text('Trim'), findsNothing);
    expect(find.textContaining('Not in your gallery yet'), findsNothing);
  });

  testWidgets('unticked, the whole video stays beside the part', (
    tester,
  ) async {
    final (provider, video) = await finished(tester, FakeVideoTrimmer());
    await pumpApp(tester, provider, DownloadsScreen(onNavigateHome: () {}));
    await tester.tap(find.text('Trim'));
    await settle(tester);
    await tester.tap(later('trim_start'));
    await tester.tap(find.byKey(const Key('trim_delete_original')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('trim_save')));
    await settle(tester);

    expect(provider.allTasks, contains(video));
    expect(provider.allTasks, hasLength(2));
    expect(File(video.filePath!).existsSync(), isTrue);
    expect(find.textContaining('Not in your gallery yet'), findsOneWidget);
  });

  testWidgets('a video already in the gallery is promised to stay', (
    tester,
  ) async {
    final (provider, video) = await finished(
      tester,
      FakeVideoTrimmer(),
      heldForTrim: false,
    );
    await tester.runAsync(() => provider.saveToGalleryManually(video));
    await pumpApp(tester, provider, TrimScreen(task: video));
    expect(find.byKey(const Key('trim_delete_original')), findsNothing);
    expect(
      find.text('The whole video in your gallery is not changed.'),
      findsOneWidget,
    );
  });

  testWidgets('a gallery that refuses the part is not reported as saved', (
    tester,
  ) async {
    device.galleryAccepts = false;
    final (provider, _) = await finished(tester, FakeVideoTrimmer());
    await pumpApp(tester, provider, DownloadsScreen(onNavigateHome: () {}));
    await tester.tap(find.text('Trim'));
    await settle(tester);
    await tester.tap(later('trim_start'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('trim_save')));
    await settle(tester);
    expect(find.textContaining('Tap Save to add it'), findsOneWidget);
    expect(File(provider.allTasks.single.filePath!).existsSync(), isTrue);
  });

  testWidgets('dragging a handle looks its key frame up once, on release', (
    tester,
  ) async {
    final trimmer = FakeVideoTrimmer();
    final (provider, video) = await finished(tester, trimmer);
    await pumpApp(tester, provider, TrimScreen(task: video));
    final slider = tester.getRect(find.byKey(const Key('trim_slider')));

    final gesture = await tester.startGesture(
      Offset(slider.left + 24, slider.center.dy),
    );
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    // A tremble too small to change the time.
    await gesture.moveBy(const Offset(0.2, 0));
    await tester.pump();
    expect(trimmer.lookups, isEmpty);
    await gesture.up();
    await settle(tester);
    expect(trimmer.lookups, hasLength(1));
    expect(trimmer.lookups.single, greaterThan(const Duration(seconds: 1)));
    expect(trimmer.lookups.single.inMilliseconds % 100, 0);

    await tester.dragFrom(
      Offset(slider.right - 24, slider.center.dy),
      const Offset(-100, 0),
    );
    await settle(tester);
    expect(trimmer.lookups, hasLength(1));
    expect(canSave(tester), isTrue);
  });

  testWidgets('a running cut can be stopped, by Cancel or by Back', (
    tester,
  ) async {
    for (final back in [false, true]) {
      final trimmer = FakeVideoTrimmer()..gate = Completer<void>();
      final (provider, video) = await finished(tester, trimmer);
      await pumpApp(tester, provider, TrimScreen(task: video));
      await tester.tap(later('trim_start'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('trim_save')));
      await tester.pump();
      expect(find.text('Trimming...'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        0.5,
      );

      if (back) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byKey(const Key('trim_cancel')));
      }
      await settle(tester);
      expect(find.byType(TrimScreen), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(canSave(tester), isTrue);
      expect(provider.allTasks, [video]);
      expect(device.gallery, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('a failed cut says so and leaves the choice as it was', (
    tester,
  ) async {
    for (final (kind, message) in [
      (VideoTrimFailureKind.failed, _en.trimFailed),
      (VideoTrimFailureKind.outOfSpace, _en.trimOutOfSpace),
    ]) {
      final (provider, video) = await finished(
        tester,
        FakeVideoTrimmer(failure: kind),
      );
      await pumpApp(tester, provider, TrimScreen(task: video));
      await tester.tap(later('trim_start'));
      await tester.pump();
      await tester.tap(find.byKey(const Key('trim_save')));
      await settle(tester);
      expect(find.text(message), findsOneWidget);
      expect(find.text('0:01.0'), findsOneWidget);
      expect(canSave(tester), isTrue);
      expect(provider.allTasks, [video]);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('a video that is too short or cannot be read offers no cut', (
    tester,
  ) async {
    for (final (length, message) in [
      (const Duration(milliseconds: 900), _en.trimVideoTooShort),
      (null, _en.trimUnreadable),
    ]) {
      final (provider, video) = await finished(
        tester,
        FakeVideoTrimmer(duration: length),
      );
      await pumpApp(tester, provider, TrimScreen(task: video));
      expect(find.text(message), findsOneWidget);
      expect(find.byKey(const Key('trim_save')), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('the screen fits a small phone with large Vietnamese text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final (provider, video) = await finished(
      tester,
      FakeVideoTrimmer(duration: const Duration(hours: 2)),
    );
    await pumpApp(
      tester,
      provider,
      TrimScreen(task: video),
      locale: const Locale('vi'),
      textScaler: const TextScaler.linear(1.5),
    );
    expect(tester.takeException(), isNull);
  });
}
