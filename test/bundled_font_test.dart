import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/core/theme/app_theme.dart';
import 'package:nimble_clip/core/utils/bundled_licenses.dart';

// The app's font used to be fetched the first time the app ran: a first start
// without a connection showed another one, and it changed under the reader
// when it did arrive. It comes with the app now.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<int, String>> bundledWeights() async {
    final families =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    final family = families.cast<Map<String, dynamic>>().singleWhere(
      (entry) => entry['family'] == AppTheme.fontFamily,
    );
    return {
      for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>())
        font['weight'] as int: font['asset'] as String,
    };
  }

  test('every weight the app asks for is bundled', () async {
    final asked = {
      400,
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final match in RegExp(
            r'FontWeight\.(?:w(\d00)|(bold))',
          ).allMatches(file.readAsStringSync()))
            int.parse(match[1] ?? '700'),
    };

    expect((await bundledWeights()).keys, containsAll(asked));
  });

  test('each bundled file has the weight it is declared with', () async {
    for (final MapEntry(key: weight, value: asset)
        in (await bundledWeights()).entries) {
      expect(
        _weightInside(await rootBundle.load(asset)),
        weight,
        reason: asset,
      );
    }
  });

  test('all text of both themes uses the bundled font', () {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      final text = theme.textTheme;
      final styles = [
        text.displayLarge,
        text.displayMedium,
        text.displaySmall,
        text.headlineLarge,
        text.headlineMedium,
        text.headlineSmall,
        text.titleLarge,
        text.titleMedium,
        text.titleSmall,
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.labelLarge,
        text.labelMedium,
        text.labelSmall,
        theme.appBarTheme.titleTextStyle,
        theme.elevatedButtonTheme.style?.textStyle?.resolve({}),
      ];
      expect(
        styles.map((style) => style?.fontFamily),
        everyElement(AppTheme.fontFamily),
      );
    }
  });

  test('the licence page carries the licence of the font', () async {
    registerBundledLicenses();

    final font = await LicenseRegistry.licenses
        .where((entry) => entry.packages.contains(AppTheme.fontFamily))
        .toList();

    expect(font, hasLength(1));
    final text = font.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('The Plus Jakarta Sans Project Authors'));
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
  });
}

/// usWeightClass of the OS/2 table of a TrueType file.
int _weightInside(ByteData font) {
  final tables = font.getUint16(4);
  for (var i = 0; i < tables; i++) {
    final entry = 12 + i * 16;
    final tag = String.fromCharCodes([
      for (var c = 0; c < 4; c++) font.getUint8(entry + c),
    ]);
    if (tag == 'OS/2') return font.getUint16(font.getUint32(entry + 8) + 4);
  }
  throw StateError('no OS/2 table');
}
