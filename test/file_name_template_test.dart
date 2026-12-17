import 'package:flutter_test/flutter_test.dart';
import 'package:nimble_clip/core/utils/file_name_template.dart';

void main() {
  final day = DateTime(2026, 12, 17, 9, 30);

  String render(
    String template, {
    String title = 'Sunset',
    String uploader = 'nasa',
    String platform = 'youtube',
    String id = 'abc123',
  }) => FileNameTemplate.render(
    template,
    title: title,
    uploader: uploader,
    platform: platform,
    id: id,
    date: day,
  );

  group('FileNameTemplate.problemWith', () {
    test('accepts every placeholder and plain text around them', () {
      expect(
        FileNameTemplate.problemWith(
          '{date} {platform} - {uploader} - {title} [{id}]',
        ),
        isNull,
      );
      expect(FileNameTemplate.problemWith('clip'), isNull);
    });

    test('an empty template means the default names', () {
      expect(FileNameTemplate.problemWith(''), isNull);
      expect(FileNameTemplate.problemWith('   '), isNull);
      expect(FileNameTemplate.normalize('   '), isNull);
      expect(FileNameTemplate.normalize(' {title} '), '{title}');
    });

    test('refuses characters a file name cannot hold', () {
      for (final template in ['{title}/x', r'a\b', 'a:b', 'a*b', 'a?b']) {
        expect(
          FileNameTemplate.problemWith(template),
          FileNameTemplateProblem.invalidCharacters,
          reason: template,
        );
      }
      expect(
        FileNameTemplate.problemWith('a\nb'),
        FileNameTemplateProblem.invalidCharacters,
      );
    });

    test('refuses a placeholder it does not know', () {
      expect(
        FileNameTemplate.problemWith('{title} {author}'),
        FileNameTemplateProblem.unknownPlaceholder,
      );
      expect(
        FileNameTemplate.problemWith('{TITLE}'),
        FileNameTemplateProblem.unknownPlaceholder,
      );
    });

    test('refuses a template longer than the limit', () {
      final limit = FileNameTemplate.maxLength;
      expect(FileNameTemplate.problemWith('a' * limit), isNull);
      expect(
        FileNameTemplate.problemWith('a' * (limit + 1)),
        FileNameTemplateProblem.tooLong,
      );
    });
  });

  group('FileNameTemplate.render', () {
    test('fills every placeholder', () {
      expect(
        render('{date} {platform} - {uploader} - {title} [{id}]'),
        '2026-12-17 youtube - nasa - Sunset [abc123]',
      );
    });

    test('a template without placeholders is used as it is', () {
      expect(render('clip'), 'clip');
    });

    test('keeps accents and emoji', () {
      expect(
        render('{title}', title: 'Hoàng hôn 🌅 Đà Nẵng'),
        'Hoàng hôn 🌅 Đà Nẵng',
      );
    });

    test('turns characters a file name cannot hold into spaces', () {
      expect(
        render('{title}', title: r'AC/DC: Live\Tour *"best"* <1> | a?'),
        'AC DC Live Tour best 1 a',
      );
    });

    test('puts a caption of several lines on one line', () {
      expect(
        render('{title}', title: 'First line\n\nsecond\tline\r\n'),
        'First line second line',
      );
    });

    test('keeps the joiners that build an emoji', () {
      const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}';
      expect(render('{title}', title: family), family);
    });

    test('drops invisible direction marks that could fake an extension', () {
      expect(render('{title}', title: 'clip\u202Egpj.exe'), 'clipgpj.exe');
      expect(render('{title}', title: 'a\u200Bb\uFEFF'), 'ab');
    });

    test('never starts with a dot, which would hide the file', () {
      expect(render('{title}', title: '...hidden'), 'hidden');
      expect(render('{title}', title: '.htaccess.'), 'htaccess');
    });

    test('does not leave a separator dangling around an empty field', () {
      expect(render('{uploader} - {title}', uploader: ''), 'Sunset');
      expect(render('{title} - {uploader}', uploader: '  '), 'Sunset');
    });

    test('is empty when nothing usable is left', () {
      expect(render('{title}', title: '   '), '');
      expect(render('{title}', title: '/:*?'), '');
      expect(render('{uploader}', uploader: '...'), '');
    });

    test('stays within the byte limit, cutting between characters', () {
      final long = render('{title}', title: 'ạ' * 300);
      expect(long, isNotEmpty);
      expect(
        FileNameTemplate.utf8Length(long),
        lessThanOrEqualTo(FileNameTemplate.maxNameBytes),
      );
      expect(long.runes.every((rune) => rune == 'ạ'.runes.single), isTrue);

      final emoji = render('{title}', title: '🌅' * 300);
      expect(
        FileNameTemplate.utf8Length(emoji),
        lessThanOrEqualTo(FileNameTemplate.maxNameBytes),
      );
      expect(emoji.runes.every((rune) => rune == '🌅'.runes.single), isTrue);
    });

    test('a cut does not end on a space or a dot', () {
      final cut = render(
        '{title}',
        title: '${'a' * (FileNameTemplate.maxNameBytes - 1)} b',
      );
      expect(cut, 'a' * (FileNameTemplate.maxNameBytes - 1));
    });

    test('pads the date', () {
      expect(
        FileNameTemplate.render(
          '{date}',
          title: '',
          uploader: '',
          platform: '',
          id: '',
          date: DateTime(2026, 3, 5),
        ),
        '2026-03-05',
      );
    });
  });

  group('FileNameTemplate.unique', () {
    test('keeps a name nothing else uses', () {
      expect(FileNameTemplate.unique('Sunset', (_) => false), 'Sunset');
    });

    test('numbers a name that is taken, ignoring case', () {
      final taken = {'sunset', 'sunset (2)'};
      expect(
        FileNameTemplate.unique(
          'Sunset',
          (name) => taken.contains(name.toLowerCase()),
        ),
        'Sunset (3)',
      );
    });

    test('a numbered name stays within the byte limit', () {
      final long = 'a' * FileNameTemplate.maxNameBytes;
      final numbered = FileNameTemplate.unique(long, (name) => name == long);
      expect(numbered, endsWith(' (2)'));
      expect(
        FileNameTemplate.utf8Length(numbered),
        lessThanOrEqualTo(FileNameTemplate.maxNameBytes),
      );
    });
  });
}
