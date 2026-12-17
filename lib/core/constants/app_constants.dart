class AppConstants {
  static const String appName = 'NimbleClip';
  static const String appTagline = 'Fast HD Video & Audio Downloader';
  static const String appRepoUrl = 'https://github.com/vannt-dev/nimbleclip';

  // Storage keys
  static const String keyThemeMode = 'theme_mode';
  static const String keyAutoSaveGallery = 'auto_save_gallery';
  static const String keyAutoPasteClipboard = 'auto_paste_clipboard';
  static const String keyPreferredQuality = 'preferred_quality';
  static const String keyLanguageCode = 'language_code';
  static const String keyDownloadHistory = 'download_history_list';
  static const String keyDownloadReceipts = 'download_receipts_list';
  static const String keyAllowExternalServices = 'allow_external_services';
  static const String keyRemoveCacheAfterGallery = 'remove_cache_after_gallery';
  static const String keyMaxConcurrentDownloads = 'max_concurrent_downloads';
  static const String keyWifiOnlyDownloads = 'wifi_only_downloads';
  static const String keyConvertAudioToMp3 = 'convert_audio_to_mp3';
  static const String keySaveFolderName = 'save_folder_name';
  static const String keyFileNameTemplate = 'file_name_template';
  static const String keySaveLyrics = 'save_lyrics';
  static const String keyTagAudioFiles = 'tag_audio_files';
  static const String keySaveSubtitles = 'save_subtitles';
  static const String keyQuickShareDownload = 'quick_share_download';

  // Network timeouts
  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 60);

  // User Agents
  static const String defaultUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36';

  /// What a search engine's crawler sends. Threads puts a post's media in the
  /// page only for crawlers; see `ThreadsExtractor`.
  static const String searchCrawlerUserAgent =
      'Mozilla/5.0 (compatible; bingbot/2.0; +http://www.bing.com/bingbot.htm)';
  static const String mobileUserAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1';
}
