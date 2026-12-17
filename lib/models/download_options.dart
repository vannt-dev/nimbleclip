class DownloadOptions {
  final bool autoSaveToGallery;
  final bool removeCacheAfterGallery;

  /// The file name template chosen in Settings, or null for the default
  /// names. Applied when a download is created.
  final String? fileNameTemplate;

  const DownloadOptions({
    this.autoSaveToGallery = true,
    this.removeCacheAfterGallery = false,
    this.fileNameTemplate,
  });
}
