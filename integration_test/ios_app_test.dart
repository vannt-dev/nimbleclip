import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nimble_clip/app_services.dart';
import 'package:nimble_clip/main.dart';
import 'package:nimble_clip/providers/download_provider.dart';
import 'package:provider/provider.dart';

/// The app itself on an iOS simulator: it starts with its real services, every
/// tab draws, and a link typed into the home screen becomes a file.
///
/// In a file of its own because the app makes its own download service, and
/// background_downloader's updates can be listened to once in a process.
const String directLink = String.fromEnvironment(
  'DIRECT_LINK',
  defaultValue:
      'https://raw.githubusercontent.com/mdn/interactive-examples/main/live-examples/media/cc0-videos/flower.mp4',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() done, {
    Duration limit = const Duration(seconds: 60),
  }) async {
    final deadline = DateTime.now().add(limit);
    while (!done() && DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('starts, shows every tab and downloads a direct link', (
    tester,
  ) async {
    await tester.pumpWidget(NimbleClipApp(services: AppServices()));
    await pumpUntil(
      tester,
      () => find.byType(NavigationBar).evaluate().isNotEmpty,
    );
    expect(find.byType(NavigationBar), findsOneWidget);

    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );
    for (final label in ['Downloads', 'Settings', 'Home']) {
      await tester.tap(tab(label));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull, reason: '$label did not draw');
    }

    await tester.enterText(find.byType(TextField).first, directLink);
    await tester.pump();
    final analyze = find.text('Analyze & Download').hitTestable();
    expect(analyze, findsWidgets);
    await tester.tap(analyze.first);

    // Until the result offers its download button.
    final download = find.text('Download now');
    await pumpUntil(tester, () => download.evaluate().isNotEmpty);
    if (download.evaluate().isEmpty) {
      final shown = find
          .byType(Text)
          .evaluate()
          .map((element) => (element.widget as Text).data)
          .nonNulls
          .toList();
      fail('no result for the link; on screen: $shown');
    }
    await tester.ensureVisible(download.first);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(download.first);

    final downloads = tester
        .element(find.byType(NavigationBar))
        .read<DownloadProvider>();
    await pumpUntil(
      tester,
      () => downloads.allTasks.any((task) => task.progress >= 1),
      limit: const Duration(seconds: 90),
    );
    expect(downloads.allTasks, isNotEmpty);
    expect(
      downloads.allTasks.first.errorMessage,
      isNull,
      reason: 'the download failed',
    );
    expect(downloads.allTasks.first.filePath, isNotNull);
  });
}
