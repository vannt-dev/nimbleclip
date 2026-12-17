import '../../models/download_task.dart';
import '../../models/video_platform.dart';
import 'file_name_template.dart';

final RegExp _nonAlphanumeric = RegExp('[^a-zA-Z0-9]');

/// The name a download is saved under.
///
/// By default the platform and a slice of the task id that keeps two saves
/// apart: `tiktok_a474a6364e1b.mp4`. Nothing of the author or the caption
/// goes in: a caption in decorated letters or several lines long made names
/// that were hard to read and to type, and the app's own list already shows
/// the title. A task given a name from the file name template in Settings
/// ([DownloadTask.fileBaseName]) is saved under that name instead.
String downloadFileName(DownloadTask task, {String? extension}) {
  final ext = (extension ?? task.format).replaceAll('.', '').trim();
  final base = task.fileBaseName ?? defaultFileBaseName(task);
  return '$base.${ext.isEmpty ? 'mp4' : ext}';
}

/// The default name of [task]'s file, without extension.
String defaultFileBaseName(DownloadTask task) {
  final compactId = task.id.replaceAll(_nonAlphanumeric, '');
  final idPart = compactId.isEmpty
      ? 'NimbleClip'
      : compactId.substring(0, compactId.length.clamp(0, 12));
  return '${platformFileToken(task.platform)}_$idPart';
}

/// How a platform is written in file names: `youtube`, `tiktok`, `x`.
String platformFileToken(VideoPlatform platform) =>
    platform == VideoPlatform.twitter ? 'x' : platform.name;

/// The name [task] is to be saved under with [template], without extension,
/// or null for the default name: when there is no template, or nothing
/// usable is left of it once filled.
///
/// A name [isTaken] reports as used by another download is numbered
/// (`Sunset (2)`), so two downloads never write to the same file in the
/// app's folder. The gallery numbers a name it already holds on its own.
String? resolveFileBaseName(
  DownloadTask task,
  String? template, {
  required bool Function(String name) isTaken,
}) {
  if (template == null) return null;
  final name = FileNameTemplate.render(
    template,
    title: task.title,
    uploader: task.author,
    platform: platformFileToken(task.platform),
    id: task.videoId,
    date: task.createdAt,
  );
  if (name.isEmpty) return null;
  return FileNameTemplate.unique(name, isTaken);
}
