import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/models/video_metadata.dart';
import 'package:nimble_clip/models/video_platform.dart';
import 'package:nimble_clip/views/home/widgets/result_metadata_summary.dart';

/// The result card offers the post's text for copying: its caption, or its
/// title when it has no caption, and nothing when it has neither.
void main() {
  String? copied;

  setUp(() {
    copied = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  VideoMetadata post({required String title, String? description}) =>
      VideoMetadata(
        id: 'post',
        originalUrl: 'https://example.com/post',
        title: title,
        description: description,
        author: 'Creator',
        coverUrl: '',
        platform: VideoPlatform.tiktok,
        qualities: const [],
      );

  Widget host(VideoMetadata metadata) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: ResultMetadataSummary(metadata: metadata)),
  );

  testWidgets('copies the caption and says so', (tester) async {
    await tester.pumpWidget(
      host(
        post(
          title: 'Short title',
          description: '  Sunset at the beach #travel\nSecond line  ',
        ),
      ),
    );

    await tester.tap(find.byTooltip('Copy caption'));
    await tester.pump();

    expect(copied, 'Sunset at the beach #travel\nSecond line');
    expect(find.text('Caption copied'), findsOneWidget);
  });

  testWidgets('copies the title when the post has no caption', (tester) async {
    await tester.pumpWidget(host(post(title: 'Bài hát hay', description: ' ')));

    await tester.tap(find.byTooltip('Copy caption'));
    await tester.pump();

    expect(copied, 'Bài hát hay');
    expect(find.text('Caption copied'), findsOneWidget);
  });

  testWidgets('offers nothing to copy when the post has no text', (
    tester,
  ) async {
    await tester.pumpWidget(host(post(title: '   ')));

    expect(find.byTooltip('Copy caption'), findsNothing);
  });

  test('captionToCopy prefers the caption, then the title', () {
    expect(captionToCopy(post(title: 'T', description: 'D')), 'D');
    expect(captionToCopy(post(title: ' T ')), 'T');
    expect(captionToCopy(post(title: '', description: '')), isNull);
  });
}
