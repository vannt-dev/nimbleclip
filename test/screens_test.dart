import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/download_options.dart';
import 'package:nimble_clip/models/download_task.dart';
import 'package:nimble_clip/models/quality_descriptor.dart';
import 'package:nimble_clip/models/video_metadata.dart';
import 'package:nimble_clip/providers/download_provider.dart';
import 'package:nimble_clip/providers/settings_provider.dart';
import 'package:nimble_clip/services/download_history_repository.dart';
import 'package:nimble_clip/services/download_service.dart';
import 'package:nimble_clip/services/keep_alive.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/views/downloads/downloads_screen.dart';
import 'package:nimble_clip/views/downloads/widgets/active_download_card.dart';
import 'package:nimble_clip/views/home/media_picker_screen.dart';
import 'package:nimble_clip/views/player/video_player_screen.dart';
import 'package:nimble_clip/views/settings/settings_screen.dart';

import 'support/inert_download_service.dart';

/// Serves a fixed history so a screen can be rendered with real tasks in it.
class _SeededHistoryRepository implements DownloadHistoryRepository {
  _SeededHistoryRepository(Iterable<DownloadTask> tasks)
    : _seed = tasks.map((task) => task.toJson()).toList();

  final List<Map<String, dynamic>> _seed;

  @override
  Future<List<DownloadTask>> loadHistory() async =>
      _seed.map(DownloadTask.fromJson).toList();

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

/// Finishes a download when the test says so, leaving a file behind.
class _FinishingDownloadService extends InertDownloadService {
  final Map<String, Completer<void>> _pending = {};

  @override
  Future<void> startDownload({
    required DownloadTask task,
    required DownloadProgressCallback onProgress,
    required void Function(DownloadTask task, String filePath) onComplete,
    required void Function(DownloadTask task, String error) onError,
    required AppLocalizations l10n,
    bool autoSaveToGallery = true,
  }) async {
    task.status = DownloadStatus.downloading;
    final done = _pending[task.id] = Completer<void>();
    await done.future;
    task
      ..status = DownloadStatus.completed
      ..progress = 1
      ..filePath = '/downloads/${task.id}.mp4'
      ..completedAt = DateTime.now();
    onComplete(task, task.filePath!);
  }

  void finishAll() {
    for (final done in _pending.values) {
      done.complete();
    }
    _pending.clear();
  }
}

Widget _host(Widget child, {List<SingleChildWidget> providers = const []}) {
  final app = MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
  if (providers.isEmpty) return app;
  return MultiProvider(providers: providers, child: app);
}

VideoQualityOption _image(String id, int index) => VideoQualityOption.image(
  id: id,
  mediaId: id,
  label: ImageIndex(index),
  quality: 'Original',
  format: 'jpg',
  downloadUrl: 'https://cdn.example.com/$id.jpg',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
  });

  group('ActiveDownloadCard', () {
    testWidgets('a progress tick does not rebuild the static header', (
      tester,
    ) async {
      final task = DownloadTask(
        id: 'task-1',
        videoId: 'video',
        title: 'Clip',
        author: 'Creator',
        thumbnailUrl: 'https://cdn.example.com/thumb.jpg',
        downloadUrl: 'https://cdn.example.com/clip.mp4',
        originalUrl: 'https://example.com/post',
        platform: VideoPlatform.facebook,
        qualityLabel: 'HD 720p',
        status: DownloadStatus.downloading,
        totalBytes: 1000,
      );
      addTearDown(task.dispose);

      await tester.pumpWidget(
        _host(
          ActiveDownloadCard(task: task, onCancel: () {}),
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ],
        ),
      );
      await tester.pump();

      CachedNetworkImage thumbnail() =>
          tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
      final before = thumbnail();

      // A running download notifies roughly ten times a second. The thumbnail
      // and title do not change with progress, so they must not be rebuilt.
      task
        ..receivedBytes = 500
        ..progress = 0.5
        ..notifyProgressChanged();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));

      expect(find.textContaining('50%'), findsOneWidget);
      expect(identical(thumbnail(), before), isTrue);
    });
  });

  group('DownloadsScreen', () {
    testWidgets('shows the empty state when nothing has been downloaded', (
      tester,
    ) async {
      final gateway = InertDownloadService();
      await tester.pumpWidget(
        _host(
          DownloadsScreen(onNavigateHome: () {}),
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(
              create: (_) => DownloadProvider(downloadService: gateway),
            ),
          ],
        ),
      );
      await tester.pump();

      expect(find.text('Download manager'), findsOneWidget);
      expect(find.text('Your download list is empty'), findsOneWidget);
    });

    testWidgets('each list entry is keyed by its task id', (tester) async {
      final tasks = [
        DownloadTask(
          id: 'running',
          videoId: 'v1',
          title: 'Running clip',
          author: 'Creator',
          thumbnailUrl: '',
          downloadUrl: 'https://cdn.example.com/1.mp4',
          originalUrl: 'https://example.com/1',
          platform: VideoPlatform.facebook,
          qualityLabel: 'HD 720p',
          status: DownloadStatus.paused,
        ),
        DownloadTask(
          id: 'finished',
          videoId: 'v2',
          title: 'Finished clip',
          author: 'Creator',
          thumbnailUrl: '',
          downloadUrl: 'https://cdn.example.com/2.mp4',
          originalUrl: 'https://example.com/2',
          platform: VideoPlatform.instagram,
          qualityLabel: 'HD 720p',
          status: DownloadStatus.completed,
        ),
      ];

      await tester.pumpWidget(
        _host(
          DownloadsScreen(onNavigateHome: () {}),
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(
              create: (_) => DownloadProvider(
                downloadService: InertDownloadService(),
                historyRepository: _SeededHistoryRepository(tasks),
              ),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();

      // Without stable keys, inserting a new task at the top of the list makes
      // Flutter reuse each element for a different task.
      expect(find.byKey(const ValueKey('download-running')), findsWidgets);
      expect(find.byKey(const ValueKey('download-finished')), findsWidgets);
    });

    testWidgets('only the start of a long title is quoted before deleting', (
      tester,
    ) async {
      final task = DownloadTask(
        id: 'post',
        videoId: 'v1',
        title:
            'Curly-haired crew, this one’s for you!\n\n'
            '${'The rest of the caption goes on for many lines. ' * 10}',
        author: 'Creator',
        thumbnailUrl: '',
        downloadUrl: 'https://cdn.example.com/1.mp4',
        originalUrl: 'https://example.com/1',
        platform: VideoPlatform.facebook,
        qualityLabel: 'HD 720p',
        status: DownloadStatus.completed,
      );
      await tester.pumpWidget(
        _host(
          DownloadsScreen(onNavigateHome: () {}),
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(
              create: (_) => DownloadProvider(
                downloadService: InertDownloadService(),
                historyRepository: _SeededHistoryRepository([task]),
              ),
            ),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byIcon(Icons.delete_outline_rounded));
      await tester.pumpAndSettle();

      // A post's title is its whole caption, which filled half the screen.
      expect(
        find.text(
          'Are you sure you want to delete “Curly-haired crew, this one’s for '
          'you! The rest of the caption goes on for many…”?',
        ),
        findsOneWidget,
      );
    });

    group('search and type filter', () {
      DownloadTask seeded(
        String id,
        String title, {
        MediaKind kind = MediaKind.video,
        DownloadStatus status = DownloadStatus.completed,
      }) => DownloadTask(
        id: id,
        videoId: id,
        title: title,
        author: 'Creator',
        thumbnailUrl: '',
        downloadUrl: 'https://cdn.example.com/$id',
        originalUrl: 'https://example.com/$id',
        platform: VideoPlatform.facebook,
        qualityLabel: 'HD 720p',
        kind: kind,
        format: kind == MediaKind.audio ? 'mp3' : 'mp4',
        status: status,
      );

      Future<void> pumpSeeded(WidgetTester tester) async {
        final tasks = [
          seeded('lesson', 'Học Tiếng Việt cơ bản'),
          seeded('song', 'Bài hát mùa thu', kind: MediaKind.audio),
          seeded('photo', 'Sunset at Đà Lạt', kind: MediaKind.image),
        ];
        await tester.pumpWidget(
          _host(
            DownloadsScreen(onNavigateHome: () {}),
            providers: [
              ChangeNotifierProvider(create: (_) => SettingsProvider()),
              ChangeNotifierProvider(
                create: (_) => DownloadProvider(
                  downloadService: InertDownloadService(),
                  historyRepository: _SeededHistoryRepository(tasks),
                ),
              ),
            ],
          ),
        );
        await tester.pump();
        await tester.pump();
      }

      Finder entry(String id) => find.byKey(ValueKey('download-$id'));

      testWidgets('no search field while the list is empty', (tester) async {
        await tester.pumpWidget(
          _host(
            DownloadsScreen(onNavigateHome: () {}),
            providers: [
              ChangeNotifierProvider(create: (_) => SettingsProvider()),
              ChangeNotifierProvider(
                create: (_) =>
                    DownloadProvider(downloadService: InertDownloadService()),
              ),
            ],
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('downloads_search_field')), findsNothing);
      });

      testWidgets('typing without accents finds a Vietnamese title', (
        tester,
      ) async {
        await pumpSeeded(tester);
        expect(entry('lesson'), findsOneWidget);
        expect(entry('song'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('downloads_search_field')),
          'tieng viet',
        );
        // The list waits for typing to pause before it filters.
        await tester.pump(const Duration(milliseconds: 50));
        expect(entry('song'), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 400));
        expect(entry('lesson'), findsOneWidget);
        expect(entry('song'), findsNothing);
        expect(entry('photo'), findsNothing);
        expect(find.text('All (1)'), findsOneWidget);
      });

      testWidgets('a type chip keeps only that kind', (tester) async {
        await pumpSeeded(tester);

        await tester.tap(find.byKey(const Key('downloads_type_audio')));
        await tester.pump();
        expect(entry('song'), findsOneWidget);
        expect(entry('lesson'), findsNothing);
        expect(entry('photo'), findsNothing);

        await tester.tap(find.byKey(const Key('downloads_type_image')));
        await tester.pump();
        expect(entry('photo'), findsOneWidget);
        expect(entry('song'), findsNothing);

        await tester.tap(find.byKey(const Key('downloads_type_all')));
        await tester.pump();
        expect(entry('lesson'), findsOneWidget);
        expect(entry('song'), findsOneWidget);
        expect(entry('photo'), findsOneWidget);
      });

      testWidgets('nothing matching shows its own empty state', (tester) async {
        await pumpSeeded(tester);

        await tester.enterText(
          find.byKey(const Key('downloads_search_field')),
          'tieng viet',
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byKey(const Key('downloads_type_audio')));
        await tester.pump();

        expect(find.text('No matching downloads'), findsOneWidget);
        expect(find.text('Your download list is empty'), findsNothing);
        expect(entry('lesson'), findsNothing);

        await tester.tap(find.text('Clear filters'));
        await tester.pump();

        expect(find.text('No matching downloads'), findsNothing);
        expect(entry('lesson'), findsOneWidget);
        expect(entry('song'), findsOneWidget);
        final field = tester.widget<TextField>(
          find.byKey(const Key('downloads_search_field')),
        );
        expect(field.controller!.text, isEmpty);
      });

      testWidgets('the clear button empties the search at once', (
        tester,
      ) async {
        await pumpSeeded(tester);

        await tester.enterText(
          find.byKey(const Key('downloads_search_field')),
          'sunset',
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(entry('lesson'), findsNothing);

        await tester.tap(find.byTooltip('Clear search'));
        await tester.pump();
        expect(entry('lesson'), findsOneWidget);
        expect(entry('photo'), findsOneWidget);
      });
    });

    testWidgets('disposing the provider releases the gateway', (tester) async {
      final gateway = InertDownloadService();
      await tester.pumpWidget(
        _host(
          DownloadsScreen(onNavigateHome: () {}),
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(
              create: (_) => DownloadProvider(downloadService: gateway),
            ),
          ],
        ),
      );
      await tester.pump();
      expect(gateway.disposed, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(gateway.disposed, isTrue);
    });
  });

  group('SettingsScreen', () {
    // The screen is one long scroll view; a phone-sized viewport never builds
    // the lower sections, so give the tests room to see all of it at once.
    void useTallViewport(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 4000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets('renders every settings section', (tester) async {
      useTallViewport(tester);
      await tester.pumpWidget(
        _host(
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider(create: (_) => SettingsProvider()),
            ChangeNotifierProvider(
              create: (_) =>
                  DownloadProvider(downloadService: InertDownloadService()),
            ),
          ],
        ),
      );
      await tester.pump();

      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('About'), findsOneWidget);
      expect(find.text('Allow external extraction services'), findsOneWidget);
    });

    testWidgets('toggling auto-save to gallery updates the provider', (
      tester,
    ) async {
      useTallViewport(tester);
      final settings = SettingsProvider();
      await tester.pumpWidget(
        _host(
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(
              create: (_) =>
                  DownloadProvider(downloadService: InertDownloadService()),
            ),
          ],
        ),
      );
      await tester.pump();

      final before = settings.autoSaveGallery;
      await tester.tap(find.text('Automatically save to gallery'));
      await tester.pump();

      expect(settings.autoSaveGallery, isNot(before));
    });

    testWidgets('Audio tagging is on and can be turned off', (tester) async {
      useTallViewport(tester);
      final settings = SettingsProvider();
      await tester.pumpWidget(
        _host(
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(
              create: (_) =>
                  DownloadProvider(downloadService: InertDownloadService()),
            ),
          ],
        ),
      );
      await tester.pump();

      final toggle = find.byKey(const Key('tag_audio_files_switch'));
      expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
      expect(find.text('Add title, artist and cover to audio'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pump();

      expect(settings.tagAudioFiles, isFalse);
    });

    testWidgets('Save lyrics is off and says where track names go', (
      tester,
    ) async {
      useTallViewport(tester);
      final settings = SettingsProvider();
      await tester.pumpWidget(
        _host(
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(
              create: (_) =>
                  DownloadProvider(downloadService: InertDownloadService()),
            ),
          ],
        ),
      );
      await tester.pump();

      final toggle = find.byKey(const Key('save_lyrics_switch'));
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(find.textContaining('lrclib.net'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pump();

      expect(settings.saveLyrics, isTrue);
    });

    testWidgets('Save subtitles is off and says what it saves', (tester) async {
      useTallViewport(tester);
      final settings = SettingsProvider();
      await tester.pumpWidget(
        _host(
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(
              create: (_) =>
                  DownloadProvider(downloadService: InertDownloadService()),
            ),
          ],
        ),
      );
      await tester.pump();

      final toggle = find.byKey(const Key('save_subtitles_switch'));
      await tester.scrollUntilVisible(toggle, 200);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(find.textContaining('.srt'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pump();

      expect(settings.saveSubtitles, isTrue);
    });

    testWidgets('Quick download is off until turned on', (tester) async {
      useTallViewport(tester);
      final settings = SettingsProvider();
      await tester.pumpWidget(
        _host(
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(
              create: (_) =>
                  DownloadProvider(downloadService: InertDownloadService()),
            ),
          ],
        ),
      );
      await tester.pump();

      final toggle = find.byKey(const Key('quick_share_download_switch'));
      await tester.scrollUntilVisible(toggle, 200);
      expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
      expect(find.textContaining('without opening the app'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pump();

      expect(settings.quickShareDownload, isTrue);
    });
    testWidgets('says the size is of local copies, not the gallery', (
      tester,
    ) async {
      useTallViewport(tester);
      await tester.pumpWidget(
        _host(
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider(
              create: (_) =>
                  SettingsProvider(measureLocalCopies: () async => 0),
            ),
            ChangeNotifierProvider(
              create: (_) =>
                  DownloadProvider(downloadService: InertDownloadService()),
            ),
          ],
        ),
      );
      await tester.pump();

      expect(find.text('Local copies in NimbleClip'), findsOneWidget);
      expect(
        find.text('Files saved to your gallery are not counted'),
        findsOneWidget,
      );
    });

    testWidgets('measures again each time the screen is shown', (tester) async {
      useTallViewport(tester);
      var measured = 0;
      var bytes = 0;
      final settings = SettingsProvider(
        measureLocalCopies: () async {
          measured++;
          return bytes;
        },
      );
      final shown = ValueNotifier<int>(0);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder<int>(
            valueListenable: shown,
            builder: (_, index, _) => IndexedStack(
              index: index,
              children: const [SizedBox(), SettingsScreen()],
            ),
          ),
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider(
              create: (_) =>
                  DownloadProvider(downloadService: InertDownloadService()),
            ),
          ],
        ),
      );
      await tester.pump();
      final atLaunch = measured;

      // A download kept in the app while another tab was on screen.
      bytes = 2 * 1024 * 1024;
      shown.value = 1;
      await tester.pump();
      await tester.pump();

      expect(measured, atLaunch + 1);
      expect(find.text('2.0 MB'), findsOneWidget);

      shown.value = 0;
      await tester.pump();
      expect(measured, atLaunch + 1, reason: 'hiding it measures nothing');
    });

    testWidgets('measures again when a download leaves a file', (tester) async {
      useTallViewport(tester);
      var measured = 0;
      final settings = SettingsProvider(
        measureLocalCopies: () async {
          measured++;
          return measured * 1024;
        },
      );
      final gateway = _FinishingDownloadService();
      final downloads = DownloadProvider(
        downloadService: gateway,
        keepAlive: const NoProcessKeepAlive(),
      );
      await tester.pumpWidget(
        _host(
          const SettingsScreen(),
          providers: [
            ChangeNotifierProvider.value(value: settings),
            ChangeNotifierProvider.value(value: downloads),
          ],
        ),
      );
      await tester.pump();
      final before = measured;

      final metadata = VideoMetadata(
        id: 'post',
        originalUrl: 'https://example.com/post',
        title: 'Clip',
        author: 'Creator',
        coverUrl: '',
        platform: VideoPlatform.facebook,
        qualities: const [
          VideoQualityOption.video(
            id: 'clip-hd',
            mediaId: 'clip',
            label: VideoIndex(1),
            quality: '720p',
            format: 'mp4',
            downloadUrl: 'https://cdn.example.com/hd.mp4',
          ),
        ],
      );
      await tester.runAsync(
        () => downloads.startNewDownloads(
          metadata: metadata,
          qualities: metadata.qualities,
          l10n: lookupAppLocalizations(const Locale('en')),
          options: const DownloadOptions(autoSaveToGallery: false),
        ),
      );
      await tester.pump();
      expect(measured, before, reason: 'a started download has no file yet');

      gateway.finishAll();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();

      expect(measured, greaterThan(before));
      expect(find.text('$measured.0 KB'), findsOneWidget);
    });
  });

  group('MediaPickerScreen', () {
    testWidgets('starts from the given selection and can select them all', (
      tester,
    ) async {
      final options = [_image('a', 1), _image('b', 2), _image('c', 3)];
      await tester.pumpWidget(
        _host(
          MediaPickerScreen(
            options: options,
            initiallySelectedIds: const {'a'},
            title: 'Choose images:',
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Choose images:'), findsWidgets);
      expect(find.text('Select all'), findsOneWidget);

      await tester.tap(find.text('Select all'));
      await tester.pump();

      expect(find.text('Deselect all'), findsOneWidget);
    });

    testWidgets('builds only the visible cells of a large post', (
      tester,
    ) async {
      // A highlight can hold far more media than fits on screen. The grid
      // must stay lazy: the quality list it replaced was a plain Column
      // inside a scroll view, whose build cost grew with every extra video.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final many = [
        for (var i = 1; i <= 200; i++)
          VideoQualityOption.video(
            id: 'v$i',
            mediaId: 'v$i',
            label: VideoIndex(i),
            quality: 'Original',
            format: 'mp4',
            downloadUrl: 'https://cdn.example.com/$i.mp4',
            thumbnailUrl: 'https://cdn.example.com/$i.jpg',
          ),
      ];

      await tester.pumpWidget(
        _host(
          MediaPickerScreen(
            options: many,
            initiallySelectedIds: many.map(MediaPickerScreen.keyOf).toSet(),
            title: 'Choose videos:',
          ),
        ),
      );
      await tester.pump();

      final built = tester.widgetList(find.byType(InkWell)).length;
      expect(built, lessThan(40), reason: 'built $built cells of 200');
    });

    testWidgets('checks a video by the id it shares with its qualities', (
      tester,
    ) async {
      // Two qualities of one video are one entry: checking it must not leave
      // the other quality behind as a second, invisible choice.
      const hd = VideoQualityOption.video(
        id: 'clip-hd',
        mediaId: 'clip',
        label: VideoIndex(1),
        quality: '720p',
        format: 'mp4',
        downloadUrl: 'https://cdn.example.com/hd.mp4',
      );

      await tester.pumpWidget(
        _host(
          const MediaPickerScreen(
            options: [hd],
            initiallySelectedIds: {},
            title: 'Choose videos:',
          ),
        ),
      );
      await tester.pump();

      expect(MediaPickerScreen.keyOf(hd), 'clip');

      await tester.tap(find.text('Select all'));
      await tester.pump();

      expect(find.text('Deselect all'), findsOneWidget);
    });
  });

  group('VideoPlayerScreen', () {
    testWidgets('reports a missing source instead of building a player', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const VideoPlayerScreen(title: 'Clip')));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('No video source'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
