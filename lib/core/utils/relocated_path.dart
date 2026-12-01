/// Where a file the app saved earlier is now.
///
/// iOS may move an app's folder when the app is updated, so a path stored in
/// full no longer leads to the file. [stored] is moved onto [directory], the
/// download folder as it is now, when it lies in an earlier place of that
/// folder; any other path is returned as it is.
String relocateDownloadPath(String stored, String directory) {
  if (stored.startsWith('$directory/')) return stored;
  const folder = '/Documents/NimbleClip';
  if (!directory.endsWith(folder)) return stored;
  final at = stored.indexOf('$folder/');
  if (at < 0) return stored;
  return '$directory${stored.substring(at + folder.length)}';
}
