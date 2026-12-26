// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTagline => 'Fast HD video and audio downloader';

  @override
  String get navHome => 'Home';

  @override
  String get navDownloads => 'Downloads';

  @override
  String get navSettings => 'Settings';

  @override
  String get clipboardVideoDetected => 'Video link detected in your clipboard!';

  @override
  String get pasteAndDownload => 'Paste & Download';

  @override
  String downloadStarted(String title, String quality) {
    return 'Downloading: $title ($quality)';
  }

  @override
  String get duplicateDownloadTitle => 'Already downloaded';

  @override
  String duplicateDownloadMessage(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count selected files have already been downloaded. Download them again?',
      one: 'This file has already been downloaded. Download it again?',
    );
    return '$_temp0';
  }

  @override
  String get downloadAgain => 'Download again';

  @override
  String get downloadAlreadyInProgress =>
      'This file is already being downloaded.';

  @override
  String get viewProgress => 'View progress';

  @override
  String platformSupported(String platform) {
    return 'High-quality downloads from $platform are supported!';
  }

  @override
  String get quickGuide => 'Quick start guide';

  @override
  String get guideCopyTitle => 'Copy a link';

  @override
  String get guideCopyDescription =>
      'Open YouTube, TikTok, Facebook, Threads, or X and choose Copy link.';

  @override
  String get guidePasteTitle => 'Paste the link into NimbleClip';

  @override
  String get guidePasteDescription =>
      'Tap Paste or enter the URL in the field above.';

  @override
  String get guideDownloadTitle => 'Choose a quality and download';

  @override
  String get guideDownloadDescription =>
      'Preview the video, then download an available video or audio format.';

  @override
  String get clipboardPasted => 'Link pasted from clipboard!';

  @override
  String get pasteVideoLink => 'Paste a link';

  @override
  String get clear => 'Clear';

  @override
  String get paste => 'Paste';

  @override
  String get analyzeAndDownload => 'Analyze & Download';

  @override
  String videoOptions(int count) {
    return 'Video ($count)';
  }

  @override
  String imageOptions(int count) {
    return 'Images ($count)';
  }

  @override
  String imageLabel(int index) {
    return 'Image $index';
  }

  @override
  String videoLabel(int index) {
    return 'Video $index';
  }

  @override
  String audioOptions(int count) {
    return 'Audio ($count)';
  }

  @override
  String get selectDownloadQuality => 'Choose download quality:';

  @override
  String get selectImages => 'Choose images:';

  @override
  String get selectVideos => 'Choose videos:';

  @override
  String get selectAll => 'Select all';

  @override
  String get deselectAll => 'Deselect all';

  @override
  String downloadSelected(int count) {
    return 'Download ($count)';
  }

  @override
  String batchDownloadStarted(int count) {
    return 'Downloading $count selected media files.';
  }

  @override
  String batchResults(int count) {
    return 'Analyzed links ($count)';
  }

  @override
  String get convertAudioToMp3 => 'Save audio as MP3';

  @override
  String get convertAudioToMp3Description =>
      'Audio that arrives in another format (M4A, WebM) is converted to MP3 on this device';

  @override
  String get mp3ConversionFailed =>
      'Could not convert to MP3 — kept in the original format';

  @override
  String get saveLyrics => 'Save lyrics';

  @override
  String get saveLyricsDescription =>
      'Saves an .lrc lyrics file beside downloaded audio. Track names are sent to lrclib.net';

  @override
  String get lyricsSaved => 'Lyrics saved as an .lrc file';

  @override
  String get lyricsSavedPlain =>
      'Lyrics saved as an .lrc file, without timings';

  @override
  String get quickShareDownload => 'Quick download from the share menu';

  @override
  String get quickShareDownloadDescription =>
      'Adds Quick download to the share menu: a shared link downloads at your preferred quality without opening the app';

  @override
  String quickDownloadStarted(String title) {
    return 'Downloading $title';
  }

  @override
  String quickDownloadSaved(String title) {
    return 'Downloaded $title';
  }

  @override
  String quickDownloadFailed(String title) {
    return 'Download failed: $title';
  }

  @override
  String quickDownloadUnreadable(String reason) {
    return 'Could not download this link: $reason';
  }

  @override
  String get quickDownloadNoLink =>
      'There is no link to download in what was shared';

  @override
  String get quickDownloadPlaylist => 'Open NimbleClip to download a playlist';

  @override
  String quickDownloadAlreadySaved(String title) {
    return 'Already downloaded: $title';
  }

  @override
  String quickDownloadAlreadyRunning(String title) {
    return 'Already downloading: $title';
  }

  @override
  String quickDownloadWaitingForWifi(String title) {
    return '$title will download when Wi-Fi is back';
  }

  @override
  String get saveSubtitles => 'Save subtitles';

  @override
  String get saveSubtitlesDescription =>
      'Saves an .srt subtitles file beside downloaded videos that have subtitles, such as YouTube videos';

  @override
  String get subtitlesSaved => 'Subtitles saved as an .srt file';

  @override
  String get keepAliveTitle => 'NimbleClip is downloading';

  @override
  String get keepAliveText =>
      'Your downloads are finished while the app is in the background';

  @override
  String get wifiOnlyDownloads => 'Download on Wi-Fi only';

  @override
  String get wifiOnlyDownloadsDescription =>
      'On mobile data, downloads wait and start when Wi-Fi is back';

  @override
  String downloadsAwaitingWifi(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count downloads are waiting for Wi-Fi',
      one: '1 download is waiting for Wi-Fi',
    );
    return '$_temp0';
  }

  @override
  String batchLimitReached(int count) {
    return 'Only the first $count links will be analyzed.';
  }

  @override
  String queueAll(int count) {
    return 'Queue all ($count)';
  }

  @override
  String get recentLinks => 'Recent links';

  @override
  String get failedLinks => 'Failed links';

  @override
  String get removeFailedLink => 'Remove from the list';

  @override
  String get copyDiagnostics => 'Copy diagnostics';

  @override
  String get diagnosticsCopied => 'Diagnostics copied';

  @override
  String get preview => 'Preview';

  @override
  String get downloadNow => 'Download now';

  @override
  String get downloadsTitle => 'Download manager';

  @override
  String get clearFinished => 'Clear finished items';

  @override
  String tabAll(int count) {
    return 'All ($count)';
  }

  @override
  String get tabDownloading => 'Downloading';

  @override
  String tabDownloaded(int count) {
    return 'Downloaded ($count)';
  }

  @override
  String get confirmDeleteTitle => 'Delete download';

  @override
  String confirmDeleteMessage(String title) {
    return 'Are you sure you want to delete “$title”?';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get videoDeleted => 'Video deleted.';

  @override
  String get clearFinishedTitle => 'Clear finished items';

  @override
  String get clearFinishedMessage =>
      'Remove all completed, failed, and cancelled items from the list? Downloaded files will remain on your device.';

  @override
  String get noActiveDownloads => 'No active downloads';

  @override
  String get noActiveDownloadsDescription =>
      'Downloads in progress will appear here.';

  @override
  String get noCompletedDownloads => 'No downloaded videos yet';

  @override
  String get noCompletedDownloadsDescription =>
      'Paste a link to start downloading.';

  @override
  String get emptyDownloadList => 'Your download list is empty';

  @override
  String get emptyDownloadListDescription =>
      'You have not downloaded any videos yet.';

  @override
  String get newDownload => 'New download';

  @override
  String get savedToGallery => 'Video saved to your gallery!';

  @override
  String get gallerySaveFailed =>
      'Could not save to the gallery. Please check the app permission.';

  @override
  String get savedToMusicLibrary => 'Audio saved to your Music library!';

  @override
  String get musicLibrarySaveFailed =>
      'Could not save to the Music library. Please check the app permission.';

  @override
  String get resumeDownload => 'Resume download';

  @override
  String get pauseDownload => 'Pause download';

  @override
  String get cancelDownload => 'Cancel download';

  @override
  String get paused => 'Paused';

  @override
  String get downloadFailed => 'Download failed';

  @override
  String get downloadInterrupted =>
      'The download was interrupted when the app closed. Try again.';

  @override
  String get networkTimeout =>
      'The network request timed out. Check your connection and try again.';

  @override
  String get serverConnectionFailed => 'Could not connect to the server.';

  @override
  String downloadLinkExpired(int code) {
    return 'The download link expired ($code). Analyze the video again.';
  }

  @override
  String serverError(String code) {
    return 'The server returned error $code.';
  }

  @override
  String get unknownNetworkError => 'Unknown network error.';

  @override
  String get invalidDownloadedMedia =>
      'The server returned an invalid or unsupported media file.';

  @override
  String get retry => 'Retry';

  @override
  String get browserDownloadStarted =>
      'Sent to your browser\'s download manager.';

  @override
  String get view => 'View';

  @override
  String get saved => 'Saved';

  @override
  String get saveToGallery => 'Save';

  @override
  String get saveToMusicLibrary => 'Save';

  @override
  String get share => 'Share';

  @override
  String shareFromNimbleClip(String title) {
    return 'Downloaded with NimbleClip: $title';
  }

  @override
  String get trim => 'Trim';

  @override
  String get trimBeforeSaving => 'Trim before saving';

  @override
  String get trimBeforeSavingDescription =>
      'The whole video downloads first and stays out of your gallery. Then tap Trim in Downloads and pick the part to save.';

  @override
  String get heldForTrimNote =>
      'Not in your gallery yet. Tap Trim to save a part, or Save to keep the whole video.';

  @override
  String get trimTitle => 'Trim video';

  @override
  String get trimStart => 'Start';

  @override
  String get trimEnd => 'End';

  @override
  String get trimEarlier => 'One second earlier';

  @override
  String get trimLater => 'One second later';

  @override
  String trimLength(String length) {
    return 'Length: $length';
  }

  @override
  String get trimKeyFrameNote =>
      'The picture and sound are copied as they are, without losing quality. The start may move back to the nearest key frame, and the end may come up to half a second later.';

  @override
  String trimRealStart(String time) {
    return 'This part will start at $time.';
  }

  @override
  String get trimDeleteOriginal => 'Delete the whole video afterwards';

  @override
  String get trimDeleteOriginalDescription =>
      'It is only in NimbleClip, not in your gallery.';

  @override
  String get trimOriginalKept =>
      'The whole video in your gallery is not changed.';

  @override
  String get trimSave => 'Save this part';

  @override
  String get trimming => 'Trimming...';

  @override
  String get trimFailed =>
      'This video could not be trimmed. The whole video is unchanged.';

  @override
  String get trimOutOfSpace =>
      'Not enough free space to save this part. The whole video is unchanged.';

  @override
  String get trimUnreadable => 'This video cannot be trimmed.';

  @override
  String get trimVideoTooShort => 'This video is too short to trim.';

  @override
  String get trimSavedToGallery =>
      'The trimmed video was saved to your gallery!';

  @override
  String get trimSavedInApp =>
      'The trimmed video is in Downloads. Tap Save to add it to your gallery.';

  @override
  String trimmedRange(String start, String end) {
    return 'Trimmed: $start - $end';
  }

  @override
  String get openWith => 'Open with';

  @override
  String get localFileMissing =>
      'The downloaded file was not found. It may have been deleted.';

  @override
  String get noAppForFile => 'No installed app can open this file type.';

  @override
  String get fileOpenFailed => 'Could not open this file.';

  @override
  String get fileShareFailed => 'Could not share this file.';

  @override
  String get noVideoSource => 'No video source is available.';

  @override
  String videoPlaybackError(String error) {
    return 'Playback error: $error';
  }

  @override
  String get downloadThisVideo => 'Download this video';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get languageSection => 'Language';

  @override
  String get languageSystem => 'Use device language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageVietnamese => 'Vietnamese';

  @override
  String get appearanceSection => 'Appearance';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeSystem => 'Use system theme';

  @override
  String get qualitySection => 'Preferred video quality';

  @override
  String get qualityHighestTitle => 'Highest available (1080p / 2K / 4K)';

  @override
  String get qualityHighestDescription =>
      'Automatically choose the sharpest available resolution';

  @override
  String get quality720Title => 'HD (720p)';

  @override
  String get quality720Description => 'Balance quality and file size';

  @override
  String get quality480Title => 'Data saver (480p SD)';

  @override
  String get quality480Description =>
      'Smaller files and faster mobile downloads';

  @override
  String get quality360Title => 'Maximum data saving (360p)';

  @override
  String get quality360Description =>
      'Choose the smallest available video file';

  @override
  String get qualityAudioTitle => 'Audio only (MP3/M4A)';

  @override
  String get qualityAudioDescription =>
      'Automatically select an available audio format';

  @override
  String get downloadStorageSection => 'Downloads & Storage';

  @override
  String get autoSaveGallery => 'Automatically save to gallery';

  @override
  String get autoSaveGalleryDescription =>
      'Add videos and pictures to your gallery, and audio to your Music library, after each download';

  @override
  String get removeCacheAfterGallery => 'Remove local copy after saving';

  @override
  String get removeCacheAfterGalleryDescription =>
      'Avoid duplicate storage; the Gallery copy stays available';

  @override
  String get saveFolder => 'Save folder';

  @override
  String get saveFolderDefault =>
      'Default: Pictures, Movies and Music/NimbleClip';

  @override
  String saveFolderCustom(String name) {
    return 'Pictures/$name, Movies/$name and Music/$name';
  }

  @override
  String get saveFolderHint => 'Folder name, empty for the default';

  @override
  String get saveFolderNote =>
      'Saved files stay in the gallery and the Music library, in a folder of this name. Files saved before keep their place.';

  @override
  String get saveFolderInvalidCharacters =>
      'A folder name cannot contain /  : * ? \" < > |';

  @override
  String get saveFolderStartsWithDot => 'A folder name cannot start with a dot';

  @override
  String saveFolderTooLong(int max) {
    return 'At most $max characters';
  }

  @override
  String get saveFolderSave => 'Save';

  @override
  String get fileNameTemplate => 'File name';

  @override
  String get fileNameTemplateDefault => 'Default: the site and a short code';

  @override
  String fileNameTemplateHint(String example) {
    return 'For example $example';
  }

  @override
  String fileNameTemplateFields(
    String title,
    String uploader,
    String platform,
    String id,
    String date,
  ) {
    return '$title title, $uploader who posted it, $platform site, $id post id, $date day of the download';
  }

  @override
  String get fileNameTemplatePreview => 'Preview';

  @override
  String get fileNameTemplateNote =>
      'Empty for the default names. New downloads only: files saved before keep their names. A name already used gets (2), (3) and so on.';

  @override
  String get fileNameTemplateInvalidCharacters =>
      'A file name cannot contain / \\ : * ? \" < > |';

  @override
  String fileNameTemplateUnknownPlaceholder(String placeholder) {
    return 'Unknown placeholder: $placeholder';
  }

  @override
  String get allowExternalServices => 'Allow external extraction services';

  @override
  String get allowExternalServicesDescription =>
      'Required for TikTok, X, and some Facebook or Instagram posts. The public post URL may be sent to these services.';

  @override
  String get concurrentDownloads => 'Simultaneous downloads';

  @override
  String get concurrentDownloadsDescription =>
      'More downloads can be faster but use more bandwidth and battery';

  @override
  String get autoDetectClipboard => 'Detect clipboard links automatically';

  @override
  String get autoDetectClipboardDescription =>
      'Check for a video link when the app opens';

  @override
  String get downloadedMediaSize => 'Local copies in NimbleClip';

  @override
  String get localCopiesGalleryNotCounted =>
      'Files saved to your gallery are not counted';

  @override
  String get clearCacheTitle => 'Delete local copies?';

  @override
  String get clearCacheMessage =>
      'Deletes the files NimbleClip keeps in its own folder, including audio, and clears finished downloads from the list. Files saved to your gallery are kept.';

  @override
  String get deleteAll => 'Delete all';

  @override
  String get cacheCleared =>
      'Local copies deleted. Files in your gallery are kept.';

  @override
  String get cleanUp => 'Clean up';

  @override
  String get aboutSection => 'About';

  @override
  String get version => 'Version';

  @override
  String get openSourceLicences => 'Open-source licences';

  @override
  String get supportedPlatforms => 'Supported platforms';

  @override
  String get supportedPlatformsDescription =>
      'YouTube, TikTok, Facebook, Instagram, X, and direct links';

  @override
  String get githubSource => 'GitHub source';

  @override
  String get invalidLink => 'Enter a valid http or https video URL.';

  @override
  String get noDownloadStreams =>
      'No downloadable stream was found for this link.';

  @override
  String get youtubeInvalidId =>
      'No valid YouTube video ID was found in this link.';

  @override
  String videoAndAudioLabel(String quality) {
    return '$quality (Video + Audio)';
  }

  @override
  String audioM4aLabel(int kbps) {
    return 'M4A audio ($kbps kbps)';
  }

  @override
  String videoBitrateLabel(String quality, int kbps) {
    return '$quality ($kbps kbps)';
  }

  @override
  String youtubeLoadFailed(String error) {
    return 'Could not load the YouTube page: $error';
  }

  @override
  String get youtubeNoPlayerData =>
      'YouTube did not return player data. The video may be private or age-restricted.';

  @override
  String youtubeInvalidData(String error) {
    return 'YouTube returned invalid data: $error';
  }

  @override
  String youtubePlaybackRejected(String reason) {
    return 'YouTube refused to play this video: $reason';
  }

  @override
  String get youtubeCipherUnsupported =>
      'This video uses a protected signature stream that the Web build cannot decode. Use the Android, iOS, or Desktop app instead.';

  @override
  String get youtubeNoStreams =>
      'No downloadable stream was found for this YouTube video.';

  @override
  String get youtubePlaylistUnavailable =>
      'No videos were found in this YouTube playlist. It may be private, removed or empty.';

  @override
  String get youtubeTemporarilyUnavailable =>
      'YouTube is refusing requests from this network for now. Try again later, or switch between Wi-Fi and mobile data.';

  @override
  String get xInvalidPost =>
      'No post ID was found in this X / Twitter link. Use a link like x.com/<account>/status/<id>.';

  @override
  String get xNoVideo =>
      'This post has no downloadable video, or the account is protected.';

  @override
  String get threadsInvalidPost =>
      'Could not recognize this Threads link. Use a post link like threads.com/@<account>/post/<id>.';

  @override
  String get threadsNoMedia =>
      'No picture or video was found in this Threads post. It may be text only, private, or deleted.';

  @override
  String get soundcloudNotATrack =>
      'This SoundCloud link is not a track or a playlist. Open the track or the playlist and copy its link.';

  @override
  String get soundcloudSetUnavailable =>
      'No tracks were found in this SoundCloud playlist. It may be private, removed or empty.';

  @override
  String get soundcloudUnavailable =>
      'SoundCloud does not offer this track as a complete file. It may be a preview for subscribers only, or unavailable in your country.';

  @override
  String get pinterestNoMedia =>
      'No picture or video was found in this pin. It may be private or deleted.';

  @override
  String get flickrInvalidLink =>
      'Could not recognize this Flickr link. Use the link of a photo, a video or an album.';

  @override
  String get flickrUnavailable =>
      'Flickr did not provide this photo. It may be private or deleted.';

  @override
  String get flickrAlbumUnavailable =>
      'Flickr did not provide this album. It may be private, deleted or empty.';

  @override
  String get flickrDownloadDisabled =>
      'The owner has turned off downloads of these photos on Flickr.';

  @override
  String get originalMp4 => 'MP4 (Original quality)';

  @override
  String get animatedGif => 'GIF (animated picture)';

  @override
  String xPostBy(String handle) {
    return 'Post by @$handle';
  }

  @override
  String tiktokServiceStatus(int status) {
    return 'TikTok returned status $status. Try again in a few minutes.';
  }

  @override
  String tiktokConnectionFailed(String error) {
    return 'Could not connect to the TikTok service: $error';
  }

  @override
  String get tiktokInvalidData =>
      'Could not read the TikTok video data. The link may have been deleted or made private.';

  @override
  String get noWatermark => 'No watermark';

  @override
  String get withWatermark => 'With TikTok watermark';

  @override
  String get originalSound => 'Original sound';

  @override
  String audioMp3Label(String title) {
    return 'MP3 audio ($title)';
  }

  @override
  String get tiktokNoStreams =>
      'TikTok did not return any downloadable streams for this video.';

  @override
  String get instagramInvalidPost =>
      'Could not recognize this Instagram link. Use a post, reel, story or highlight link.';

  @override
  String get instagramLoginRequired =>
      'Instagram requires a login for this post. Only public Reels and videos can be downloaded.';

  @override
  String linkAccessFailed(String error) {
    return 'Could not access this link: $error';
  }

  @override
  String get directMediaLink => 'Direct media link';

  @override
  String get originalAudio => 'Audio (Original)';

  @override
  String get originalVideo => 'Video (Original)';

  @override
  String get genericNoVideo =>
      'No video, audio or picture was found at this link. Check the URL or paste a direct link to the file.';

  @override
  String get genericStreamOnly =>
      'This page plays its video as a stream that cannot be downloaded here.';

  @override
  String get streamLive =>
      'This is a live stream. It can be downloaded once the broadcast has ended.';

  @override
  String get streamProtected =>
      'This stream is encrypted and cannot be downloaded.';

  @override
  String get streamUnreadable =>
      'The stream was fetched, but this device could not turn it into a video file.';

  @override
  String get embeddedVideo => 'Embedded video (Web)';

  @override
  String get facebookNoVideo =>
      'Could not extract media from this Facebook post. Make sure it is public; private posts and closed groups require a login.';

  @override
  String get facebookAgeRestricted =>
      'Facebook restricts this post to viewers over 18 and serves it only to someone logged in. The post can be public and still be withheld, so its visibility is not the problem.';

  @override
  String get highQuality720 => 'HD 720p (High quality)';

  @override
  String get standardQuality480 => 'SD 480p (Standard)';

  @override
  String get invalidVideoUrl => 'Enter a valid video URL using http or https.';

  @override
  String get unableToAnalyze => 'This link could not be analyzed.';

  @override
  String slideshowLabel(int count) {
    return 'Slideshow video ($count images)';
  }

  @override
  String get externalServicesDisabled =>
      'External extraction services are disabled in Settings. Enable them to download this post.';

  @override
  String get galleryMayBeIncomplete =>
      'Only the cover photo could be read. Turn external services on in Settings to check for the rest.';

  @override
  String get galleryCheckUnavailable =>
      'Only the cover photo could be read, and the service that lists the rest did not answer. This post may hold more.';

  @override
  String get gallerySomePhotosMissing =>
      'This post holds more photos than these. Facebook shows only the first ones without a login.';

  @override
  String get galleryAlbumPartlyListed =>
      'This album holds more than these photos. Only the first photos of a long album are listed, and a video in it needs its own link.';

  @override
  String get copyLink => 'Copy link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get slideshowMusicUnavailable =>
      'The music could not be added, so this slideshow is silent.';

  @override
  String get slideshowRenderFailed =>
      'This slideshow could not be rendered on this device.';

  @override
  String get slideshowOutOfSpace =>
      'There is not enough free space to render this slideshow.';

  @override
  String get searchDownloadsHint => 'Search by title';

  @override
  String get clearSearch => 'Clear search';

  @override
  String get filterAllTypes => 'All';

  @override
  String get filterVideo => 'Video';

  @override
  String get filterAudio => 'Audio';

  @override
  String get filterImages => 'Images';

  @override
  String get noMatchingDownloads => 'No matching downloads';

  @override
  String get noMatchingDownloadsDescription =>
      'Try other words or another type.';

  @override
  String get clearFilters => 'Clear filters';

  @override
  String get copyCaption => 'Copy caption';

  @override
  String get captionCopied => 'Caption copied';

  @override
  String get tagAudioFiles => 'Add title, artist and cover to audio';

  @override
  String get tagAudioFilesDescription =>
      'Writes them into downloaded MP3 and M4A files so music players show them';
}
