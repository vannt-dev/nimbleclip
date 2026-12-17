import 'package:flutter/material.dart';

import '../../core/utils/download_file_name.dart';
import '../../core/utils/file_name_template.dart';
import '../../l10n/l10n.dart';
import '../../models/download_task.dart';
import '../../models/video_platform.dart';
import '../../providers/settings_provider.dart';

/// Asks for the pattern new downloads are named by, with a preview of the
/// name an example video would get. An empty template restores the default
/// names; a refused template keeps the dialog open with the reason under the
/// field.
class FileNameTemplateDialog extends StatefulWidget {
  const FileNameTemplateDialog({super.key, required this.settings, this.today});

  final SettingsProvider settings;

  /// The day the preview's `{date}` shows; today when not given.
  final DateTime? today;

  @override
  State<FileNameTemplateDialog> createState() => _FileNameTemplateDialogState();
}

class _FileNameTemplateDialogState extends State<FileNameTemplateDialog> {
  static const String _example = '{uploader} - {title}';

  late final TextEditingController _controller = TextEditingController(
    text: widget.settings.fileNameTemplate ?? '',
  );
  late final DownloadTask _sample = DownloadTask(
    id: '1a2b3c4d-5e6f-4a7b-8c9d-0e1f2a3b4c5d',
    videoId: 'dQw4w9WgXcQ',
    title: 'Sunset over the bay',
    author: 'NASA',
    thumbnailUrl: '',
    downloadUrl: '',
    originalUrl: '',
    platform: VideoPlatform.youtube,
    qualityLabel: '',
    createdAt: widget.today,
  );
  FileNameTemplateProblem? _problem;

  @override
  void dispose() {
    _sample.dispose();
    _controller.dispose();
    super.dispose();
  }

  String _preview() {
    _sample.fileBaseName = resolveFileBaseName(
      _sample,
      FileNameTemplate.normalize(_controller.text),
      isTaken: (_) => false,
    );
    return downloadFileName(_sample);
  }

  String? _problemText(BuildContext context) {
    final l10n = context.l10n;
    return switch (_problem) {
      null => null,
      FileNameTemplateProblem.invalidCharacters =>
        l10n.fileNameTemplateInvalidCharacters,
      FileNameTemplateProblem.unknownPlaceholder =>
        l10n.fileNameTemplateUnknownPlaceholder(
          FileNameTemplate.unknownPlaceholder(_controller.text) ?? '',
        ),
      FileNameTemplateProblem.tooLong => l10n.saveFolderTooLong(
        FileNameTemplate.maxLength,
      ),
    };
  }

  void _changed() =>
      setState(() => _problem = FileNameTemplate.problemWith(_controller.text));

  /// Puts `{name}` where the cursor is, or at the end.
  void _insert(String name) {
    final text = _controller.text;
    final selection = _controller.selection;
    final start = selection.isValid ? selection.start : text.length;
    final end = selection.isValid ? selection.end : text.length;
    final placeholder = '{$name}';
    _controller.value = TextEditingValue(
      text: text.replaceRange(start, end, placeholder),
      selection: TextSelection.collapsed(offset: start + placeholder.length),
    );
    _changed();
  }

  Future<void> _save() async {
    final problem = await widget.settings.setFileNameTemplate(_controller.text);
    if (!mounted) return;
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l10n.fileNameTemplate),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const ValueKey('fileNameTemplateField'),
              controller: _controller,
              autofocus: true,
              maxLength: FileNameTemplate.maxLength,
              decoration: InputDecoration(
                hintText: l10n.fileNameTemplateHint(_example),
                errorText: _problemText(context),
                errorMaxLines: 2,
              ),
              onChanged: (_) => _changed(),
              onSubmitted: (_) => _save(),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in FileNameTemplate.placeholders)
                  ActionChip(
                    label: Text('{$name}'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _insert(name),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.fileNameTemplateFields(
                '{title}',
                '{uploader}',
                '{platform}',
                '{id}',
                '{date}',
              ),
              style: const TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.fileNameTemplatePreview,
              style: theme.textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Text(
              _preview(),
              key: const ValueKey('fileNameTemplatePreview'),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.fileNameTemplateNote,
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        ElevatedButton(
          onPressed: _problem == null ? _save : null,
          child: Text(l10n.saveFolderSave),
        ),
      ],
    );
  }
}
