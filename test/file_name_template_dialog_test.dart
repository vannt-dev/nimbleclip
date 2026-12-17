import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/l10n/generated/app_localizations.dart';
import 'package:nimble_clip/providers/settings_provider.dart';
import 'package:nimble_clip/views/settings/file_name_template_dialog.dart';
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

  Future<SettingsProvider> openDialog(WidgetTester tester) async {
    final settings = (await tester.runAsync(() async {
      final provider = SettingsProvider();
      await provider.initialized;
      return provider;
    }))!;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => FileNameTemplateDialog(
                settings: settings,
                today: DateTime(2026, 12, 17),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return settings;
  }

  Text preview(WidgetTester tester) => tester.widget<Text>(
    find.byKey(const ValueKey('fileNameTemplatePreview')),
  );

  testWidgets('an empty template previews the default name', (tester) async {
    await openDialog(tester);

    expect(preview(tester).data, 'youtube_1a2b3c4d5e6f.mp4');
  });

  testWidgets('the preview follows the template as it is typed', (
    tester,
  ) async {
    await openDialog(tester);

    await tester.enterText(
      find.byKey(const ValueKey('fileNameTemplateField')),
      '{date} {uploader} - {title}',
    );
    await tester.pump();

    expect(preview(tester).data, '2026-12-17 NASA - Sunset over the bay.mp4');
  });

  testWidgets('a placeholder tap adds it to the template', (tester) async {
    await openDialog(tester);

    await tester.tap(find.widgetWithText(ActionChip, '{id}'));
    await tester.pump();

    expect(preview(tester).data, 'dQw4w9WgXcQ.mp4');
  });

  testWidgets('an unknown placeholder is refused in place', (tester) async {
    final settings = await openDialog(tester);

    await tester.enterText(
      find.byKey(const ValueKey('fileNameTemplateField')),
      '{author}',
    );
    await tester.pump();

    expect(find.textContaining('{author}'), findsWidgets);
    expect(find.textContaining('Unknown'), findsOneWidget);
    final save = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(save.onPressed, isNull);
    expect(settings.fileNameTemplate, isNull);
  });

  testWidgets('a valid template is saved and closes the dialog', (
    tester,
  ) async {
    final settings = await openDialog(tester);

    await tester.enterText(
      find.byKey(const ValueKey('fileNameTemplateField')),
      ' {title} ',
    );
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byType(ElevatedButton));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(settings.fileNameTemplate, '{title}');
    expect(find.byType(FileNameTemplateDialog), findsNothing);
  });
}
