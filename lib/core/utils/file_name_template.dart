import 'dart:convert';

/// Why a file name template was refused.
enum FileNameTemplateProblem { invalidCharacters, unknownPlaceholder, tooLong }

/// The pattern saved files are named by, such as `{uploader} - {title}`.
///
/// No template means the default names (`youtube_1a2b3c4d5e6f.mp4`). The
/// template itself may hold only what a file name can hold; the values put
/// into it (a title, an uploader) are cleaned instead, because they come from
/// the post and cannot be refused.
class FileNameTemplate {
  FileNameTemplate._();

  /// The placeholders a template may use, in the order Settings offers them.
  static const List<String> placeholders = [
    'title',
    'uploader',
    'platform',
    'id',
    'date',
  ];

  /// The longest template accepted, in characters.
  static const int maxLength = 100;

  /// The longest name produced, in UTF-8 bytes and without the extension.
  ///
  /// Android allows 255 bytes for a file name. The rest is left for the
  /// extension, a ` (2)` that keeps two files apart, and the `.part`, `.srt`
  /// and `.lrc` files written beside a download.
  static const int maxNameBytes = 120;

  static final RegExp _invalidInTemplate = RegExp(r'[/\\:*?"<>|\x00-\x1F\x7F]');
  static final RegExp _placeholder = RegExp(r'\{([^{}]*)\}');

  /// Characters a file name cannot hold on Android's storage, line breaks
  /// and other control characters included. They become spaces.
  static final RegExp _invalidInName = RegExp(r'[/\\:*?"<>|\x00-\x1F\x7F]');

  /// Invisible characters: zero-width ones and the marks that change the
  /// direction of text, which can make `clip<RLO>4pm.exe` look like a video.
  /// The joiners that build emoji and some scripts are kept.
  static final RegExp _invisible = RegExp(
    '[\u00AD\u200B\u200E\u200F\u202A-\u202E\u2060\u2066-\u2069\uFEFF]',
  );
  static final RegExp _spaces = RegExp(r'\s+');

  /// Spaces, dots, dashes and underscores at either end: what is left of a
  /// separator next to an empty field, and the leading dot that would hide
  /// the file.
  static final RegExp _edges = RegExp(r'^[\s._-]+|[\s._-]+$');

  /// Null when [input] can be used (an empty template included).
  static FileNameTemplateProblem? problemWith(String input) {
    final template = input.trim();
    if (template.isEmpty) return null;
    if (_invalidInTemplate.hasMatch(template)) {
      return FileNameTemplateProblem.invalidCharacters;
    }
    if (template.length > maxLength) return FileNameTemplateProblem.tooLong;
    if (unknownPlaceholder(template) != null) {
      return FileNameTemplateProblem.unknownPlaceholder;
    }
    return null;
  }

  /// The first `{...}` in [template] that is not one of [placeholders], as
  /// written, or null when there is none.
  static String? unknownPlaceholder(String template) {
    for (final match in _placeholder.allMatches(template)) {
      if (!placeholders.contains(match.group(1))) return match.group(0);
    }
    return null;
  }

  /// The trimmed template, or null for the default names. Only for a
  /// template [problemWith] accepts.
  static String? normalize(String input) {
    final template = input.trim();
    return template.isEmpty ? null : template;
  }

  /// [template] with its placeholders filled, cleaned into a file name
  /// without extension. Empty when nothing usable is left: the caller then
  /// uses the default name.
  static String render(
    String template, {
    required String title,
    required String uploader,
    required String platform,
    required String id,
    required DateTime date,
  }) {
    final values = {
      'title': title,
      'uploader': uploader,
      'platform': platform,
      'id': id,
      'date': _formatDate(date),
    };
    final filled = template.replaceAllMapped(
      _placeholder,
      (match) => values[match.group(1)] ?? match.group(0)!,
    );
    return _clean(filled);
  }

  /// [name], or the first of `name (2)`, `name (3)`... that [isTaken] does
  /// not report, still within [maxNameBytes].
  static String unique(String name, bool Function(String name) isTaken) {
    if (!isTaken(name)) return name;
    for (var n = 2; ; n++) {
      final suffix = ' ($n)';
      final room = maxNameBytes - utf8Length(suffix);
      final candidate = '${_trimEnd(_cut(name, room))}$suffix';
      if (!isTaken(candidate)) return candidate;
    }
  }

  /// [name] with [prefix] before it, shortened at its end to stay within
  /// [maxNameBytes].
  static String withPrefix(String prefix, String name) =>
      _trimEnd(_cut('$prefix$name', maxNameBytes));

  static int utf8Length(String text) => utf8.encode(text).length;

  static String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _clean(String raw) {
    final cleaned = raw
        .replaceAll(_invisible, '')
        .replaceAll(_invalidInName, ' ')
        .replaceAll(_spaces, ' ')
        .replaceAll(_edges, '');
    return _trimEnd(_cut(cleaned, maxNameBytes));
  }

  static String _trimEnd(String text) => text.replaceAll(_edges, '');

  /// The longest start of [text] within [maxBytes] bytes, cut between
  /// characters, never inside one.
  static String _cut(String text, int maxBytes) {
    if (utf8Length(text) <= maxBytes) return text;
    final kept = StringBuffer();
    var bytes = 0;
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final size = utf8Length(char);
      if (bytes + size > maxBytes) break;
      kept.write(char);
      bytes += size;
    }
    return kept.toString();
  }
}
