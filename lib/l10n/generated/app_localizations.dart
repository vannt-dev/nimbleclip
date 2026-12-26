import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Fast HD video and audio downloader'**
  String get appTagline;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get navDownloads;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @clipboardVideoDetected.
  ///
  /// In en, this message translates to:
  /// **'Video link detected in your clipboard!'**
  String get clipboardVideoDetected;

  /// No description provided for @pasteAndDownload.
  ///
  /// In en, this message translates to:
  /// **'Paste & Download'**
  String get pasteAndDownload;

  /// No description provided for @downloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Downloading: {title} ({quality})'**
  String downloadStarted(String title, String quality);

  /// No description provided for @duplicateDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Already downloaded'**
  String get duplicateDownloadTitle;

  /// No description provided for @duplicateDownloadMessage.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This file has already been downloaded. Download it again?} other{{count} selected files have already been downloaded. Download them again?}}'**
  String duplicateDownloadMessage(num count);

  /// No description provided for @downloadAgain.
  ///
  /// In en, this message translates to:
  /// **'Download again'**
  String get downloadAgain;

  /// No description provided for @downloadAlreadyInProgress.
  ///
  /// In en, this message translates to:
  /// **'This file is already being downloaded.'**
  String get downloadAlreadyInProgress;

  /// No description provided for @viewProgress.
  ///
  /// In en, this message translates to:
  /// **'View progress'**
  String get viewProgress;

  /// No description provided for @platformSupported.
  ///
  /// In en, this message translates to:
  /// **'High-quality downloads from {platform} are supported!'**
  String platformSupported(String platform);

  /// No description provided for @quickGuide.
  ///
  /// In en, this message translates to:
  /// **'Quick start guide'**
  String get quickGuide;

  /// No description provided for @guideCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'Copy a link'**
  String get guideCopyTitle;

  /// No description provided for @guideCopyDescription.
  ///
  /// In en, this message translates to:
  /// **'Open YouTube, TikTok, Facebook, Threads, or X and choose Copy link.'**
  String get guideCopyDescription;

  /// No description provided for @guidePasteTitle.
  ///
  /// In en, this message translates to:
  /// **'Paste the link into NimbleClip'**
  String get guidePasteTitle;

  /// No description provided for @guidePasteDescription.
  ///
  /// In en, this message translates to:
  /// **'Tap Paste or enter the URL in the field above.'**
  String get guidePasteDescription;

  /// No description provided for @guideDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a quality and download'**
  String get guideDownloadTitle;

  /// No description provided for @guideDownloadDescription.
  ///
  /// In en, this message translates to:
  /// **'Preview the video, then download an available video or audio format.'**
  String get guideDownloadDescription;

  /// No description provided for @clipboardPasted.
  ///
  /// In en, this message translates to:
  /// **'Link pasted from clipboard!'**
  String get clipboardPasted;

  /// No description provided for @pasteVideoLink.
  ///
  /// In en, this message translates to:
  /// **'Paste a link'**
  String get pasteVideoLink;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @paste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get paste;

  /// No description provided for @analyzeAndDownload.
  ///
  /// In en, this message translates to:
  /// **'Analyze & Download'**
  String get analyzeAndDownload;

  /// No description provided for @videoOptions.
  ///
  /// In en, this message translates to:
  /// **'Video ({count})'**
  String videoOptions(int count);

  /// No description provided for @imageOptions.
  ///
  /// In en, this message translates to:
  /// **'Images ({count})'**
  String imageOptions(int count);

  /// No description provided for @imageLabel.
  ///
  /// In en, this message translates to:
  /// **'Image {index}'**
  String imageLabel(int index);

  /// No description provided for @videoLabel.
  ///
  /// In en, this message translates to:
  /// **'Video {index}'**
  String videoLabel(int index);

  /// No description provided for @audioOptions.
  ///
  /// In en, this message translates to:
  /// **'Audio ({count})'**
  String audioOptions(int count);

  /// No description provided for @selectDownloadQuality.
  ///
  /// In en, this message translates to:
  /// **'Choose download quality:'**
  String get selectDownloadQuality;

  /// No description provided for @selectImages.
  ///
  /// In en, this message translates to:
  /// **'Choose images:'**
  String get selectImages;

  /// No description provided for @selectVideos.
  ///
  /// In en, this message translates to:
  /// **'Choose videos:'**
  String get selectVideos;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get selectAll;

  /// No description provided for @deselectAll.
  ///
  /// In en, this message translates to:
  /// **'Deselect all'**
  String get deselectAll;

  /// No description provided for @downloadSelected.
  ///
  /// In en, this message translates to:
  /// **'Download ({count})'**
  String downloadSelected(int count);

  /// No description provided for @batchDownloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Downloading {count} selected media files.'**
  String batchDownloadStarted(int count);

  /// No description provided for @batchResults.
  ///
  /// In en, this message translates to:
  /// **'Analyzed links ({count})'**
  String batchResults(int count);

  /// No description provided for @convertAudioToMp3.
  ///
  /// In en, this message translates to:
  /// **'Save audio as MP3'**
  String get convertAudioToMp3;

  /// No description provided for @convertAudioToMp3Description.
  ///
  /// In en, this message translates to:
  /// **'Audio that arrives in another format (M4A, WebM) is converted to MP3 on this device'**
  String get convertAudioToMp3Description;

  /// No description provided for @mp3ConversionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not convert to MP3 — kept in the original format'**
  String get mp3ConversionFailed;

  /// No description provided for @saveLyrics.
  ///
  /// In en, this message translates to:
  /// **'Save lyrics'**
  String get saveLyrics;

  /// No description provided for @saveLyricsDescription.
  ///
  /// In en, this message translates to:
  /// **'Saves an .lrc lyrics file beside downloaded audio. Track names are sent to lrclib.net'**
  String get saveLyricsDescription;

  /// No description provided for @lyricsSaved.
  ///
  /// In en, this message translates to:
  /// **'Lyrics saved as an .lrc file'**
  String get lyricsSaved;

  /// No description provided for @lyricsSavedPlain.
  ///
  /// In en, this message translates to:
  /// **'Lyrics saved as an .lrc file, without timings'**
  String get lyricsSavedPlain;

  /// No description provided for @quickShareDownload.
  ///
  /// In en, this message translates to:
  /// **'Quick download from the share menu'**
  String get quickShareDownload;

  /// No description provided for @quickShareDownloadDescription.
  ///
  /// In en, this message translates to:
  /// **'Adds Quick download to the share menu: a shared link downloads at your preferred quality without opening the app'**
  String get quickShareDownloadDescription;

  /// No description provided for @quickDownloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Downloading {title}'**
  String quickDownloadStarted(String title);

  /// No description provided for @quickDownloadSaved.
  ///
  /// In en, this message translates to:
  /// **'Downloaded {title}'**
  String quickDownloadSaved(String title);

  /// No description provided for @quickDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed: {title}'**
  String quickDownloadFailed(String title);

  /// No description provided for @quickDownloadUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Could not download this link: {reason}'**
  String quickDownloadUnreadable(String reason);

  /// No description provided for @quickDownloadNoLink.
  ///
  /// In en, this message translates to:
  /// **'There is no link to download in what was shared'**
  String get quickDownloadNoLink;

  /// No description provided for @quickDownloadPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Open NimbleClip to download a playlist'**
  String get quickDownloadPlaylist;

  /// No description provided for @quickDownloadAlreadySaved.
  ///
  /// In en, this message translates to:
  /// **'Already downloaded: {title}'**
  String quickDownloadAlreadySaved(String title);

  /// No description provided for @quickDownloadAlreadyRunning.
  ///
  /// In en, this message translates to:
  /// **'Already downloading: {title}'**
  String quickDownloadAlreadyRunning(String title);

  /// No description provided for @quickDownloadWaitingForWifi.
  ///
  /// In en, this message translates to:
  /// **'{title} will download when Wi-Fi is back'**
  String quickDownloadWaitingForWifi(String title);

  /// No description provided for @saveSubtitles.
  ///
  /// In en, this message translates to:
  /// **'Save subtitles'**
  String get saveSubtitles;

  /// No description provided for @saveSubtitlesDescription.
  ///
  /// In en, this message translates to:
  /// **'Saves an .srt subtitles file beside downloaded videos that have subtitles, such as YouTube videos'**
  String get saveSubtitlesDescription;

  /// No description provided for @subtitlesSaved.
  ///
  /// In en, this message translates to:
  /// **'Subtitles saved as an .srt file'**
  String get subtitlesSaved;

  /// No description provided for @keepAliveTitle.
  ///
  /// In en, this message translates to:
  /// **'NimbleClip is downloading'**
  String get keepAliveTitle;

  /// No description provided for @keepAliveText.
  ///
  /// In en, this message translates to:
  /// **'Your downloads are finished while the app is in the background'**
  String get keepAliveText;

  /// No description provided for @wifiOnlyDownloads.
  ///
  /// In en, this message translates to:
  /// **'Download on Wi-Fi only'**
  String get wifiOnlyDownloads;

  /// No description provided for @wifiOnlyDownloadsDescription.
  ///
  /// In en, this message translates to:
  /// **'On mobile data, downloads wait and start when Wi-Fi is back'**
  String get wifiOnlyDownloadsDescription;

  /// No description provided for @downloadsAwaitingWifi.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 download is waiting for Wi-Fi} other{{count} downloads are waiting for Wi-Fi}}'**
  String downloadsAwaitingWifi(int count);

  /// No description provided for @batchLimitReached.
  ///
  /// In en, this message translates to:
  /// **'Only the first {count} links will be analyzed.'**
  String batchLimitReached(int count);

  /// No description provided for @queueAll.
  ///
  /// In en, this message translates to:
  /// **'Queue all ({count})'**
  String queueAll(int count);

  /// No description provided for @recentLinks.
  ///
  /// In en, this message translates to:
  /// **'Recent links'**
  String get recentLinks;

  /// No description provided for @failedLinks.
  ///
  /// In en, this message translates to:
  /// **'Failed links'**
  String get failedLinks;

  /// No description provided for @removeFailedLink.
  ///
  /// In en, this message translates to:
  /// **'Remove from the list'**
  String get removeFailedLink;

  /// No description provided for @copyDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'Copy diagnostics'**
  String get copyDiagnostics;

  /// No description provided for @diagnosticsCopied.
  ///
  /// In en, this message translates to:
  /// **'Diagnostics copied'**
  String get diagnosticsCopied;

  /// No description provided for @preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get preview;

  /// No description provided for @downloadNow.
  ///
  /// In en, this message translates to:
  /// **'Download now'**
  String get downloadNow;

  /// No description provided for @downloadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Download manager'**
  String get downloadsTitle;

  /// No description provided for @clearFinished.
  ///
  /// In en, this message translates to:
  /// **'Clear finished items'**
  String get clearFinished;

  /// No description provided for @tabAll.
  ///
  /// In en, this message translates to:
  /// **'All ({count})'**
  String tabAll(int count);

  /// No description provided for @tabDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading'**
  String get tabDownloading;

  /// No description provided for @tabDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded ({count})'**
  String tabDownloaded(int count);

  /// No description provided for @confirmDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete download'**
  String get confirmDeleteTitle;

  /// No description provided for @confirmDeleteMessage.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete “{title}”?'**
  String confirmDeleteMessage(String title);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @videoDeleted.
  ///
  /// In en, this message translates to:
  /// **'Video deleted.'**
  String get videoDeleted;

  /// No description provided for @clearFinishedTitle.
  ///
  /// In en, this message translates to:
  /// **'Clear finished items'**
  String get clearFinishedTitle;

  /// No description provided for @clearFinishedMessage.
  ///
  /// In en, this message translates to:
  /// **'Remove all completed, failed, and cancelled items from the list? Downloaded files will remain on your device.'**
  String get clearFinishedMessage;

  /// No description provided for @noActiveDownloads.
  ///
  /// In en, this message translates to:
  /// **'No active downloads'**
  String get noActiveDownloads;

  /// No description provided for @noActiveDownloadsDescription.
  ///
  /// In en, this message translates to:
  /// **'Downloads in progress will appear here.'**
  String get noActiveDownloadsDescription;

  /// No description provided for @noCompletedDownloads.
  ///
  /// In en, this message translates to:
  /// **'No downloaded videos yet'**
  String get noCompletedDownloads;

  /// No description provided for @noCompletedDownloadsDescription.
  ///
  /// In en, this message translates to:
  /// **'Paste a link to start downloading.'**
  String get noCompletedDownloadsDescription;

  /// No description provided for @emptyDownloadList.
  ///
  /// In en, this message translates to:
  /// **'Your download list is empty'**
  String get emptyDownloadList;

  /// No description provided for @emptyDownloadListDescription.
  ///
  /// In en, this message translates to:
  /// **'You have not downloaded any videos yet.'**
  String get emptyDownloadListDescription;

  /// No description provided for @newDownload.
  ///
  /// In en, this message translates to:
  /// **'New download'**
  String get newDownload;

  /// No description provided for @savedToGallery.
  ///
  /// In en, this message translates to:
  /// **'Video saved to your gallery!'**
  String get savedToGallery;

  /// No description provided for @gallerySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save to the gallery. Please check the app permission.'**
  String get gallerySaveFailed;

  /// No description provided for @savedToMusicLibrary.
  ///
  /// In en, this message translates to:
  /// **'Audio saved to your Music library!'**
  String get savedToMusicLibrary;

  /// No description provided for @musicLibrarySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save to the Music library. Please check the app permission.'**
  String get musicLibrarySaveFailed;

  /// No description provided for @resumeDownload.
  ///
  /// In en, this message translates to:
  /// **'Resume download'**
  String get resumeDownload;

  /// No description provided for @pauseDownload.
  ///
  /// In en, this message translates to:
  /// **'Pause download'**
  String get pauseDownload;

  /// No description provided for @cancelDownload.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get cancelDownload;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get downloadFailed;

  /// No description provided for @downloadInterrupted.
  ///
  /// In en, this message translates to:
  /// **'The download was interrupted when the app closed. Try again.'**
  String get downloadInterrupted;

  /// No description provided for @networkTimeout.
  ///
  /// In en, this message translates to:
  /// **'The network request timed out. Check your connection and try again.'**
  String get networkTimeout;

  /// No description provided for @serverConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the server.'**
  String get serverConnectionFailed;

  /// No description provided for @downloadLinkExpired.
  ///
  /// In en, this message translates to:
  /// **'The download link expired ({code}). Analyze the video again.'**
  String downloadLinkExpired(int code);

  /// No description provided for @serverError.
  ///
  /// In en, this message translates to:
  /// **'The server returned error {code}.'**
  String serverError(String code);

  /// No description provided for @unknownNetworkError.
  ///
  /// In en, this message translates to:
  /// **'Unknown network error.'**
  String get unknownNetworkError;

  /// No description provided for @invalidDownloadedMedia.
  ///
  /// In en, this message translates to:
  /// **'The server returned an invalid or unsupported media file.'**
  String get invalidDownloadedMedia;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @browserDownloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Sent to your browser\'s download manager.'**
  String get browserDownloadStarted;

  /// No description provided for @view.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get view;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @saveToGallery.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveToGallery;

  /// No description provided for @saveToMusicLibrary.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveToMusicLibrary;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @shareFromNimbleClip.
  ///
  /// In en, this message translates to:
  /// **'Downloaded with NimbleClip: {title}'**
  String shareFromNimbleClip(String title);

  /// No description provided for @trim.
  ///
  /// In en, this message translates to:
  /// **'Trim'**
  String get trim;

  /// No description provided for @trimBeforeSaving.
  ///
  /// In en, this message translates to:
  /// **'Trim before saving'**
  String get trimBeforeSaving;

  /// No description provided for @trimBeforeSavingDescription.
  ///
  /// In en, this message translates to:
  /// **'The whole video downloads first and stays out of your gallery. Then tap Trim in Downloads and pick the part to save.'**
  String get trimBeforeSavingDescription;

  /// No description provided for @heldForTrimNote.
  ///
  /// In en, this message translates to:
  /// **'Not in your gallery yet. Tap Trim to save a part, or Save to keep the whole video.'**
  String get heldForTrimNote;

  /// No description provided for @trimTitle.
  ///
  /// In en, this message translates to:
  /// **'Trim video'**
  String get trimTitle;

  /// No description provided for @trimStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get trimStart;

  /// No description provided for @trimEnd.
  ///
  /// In en, this message translates to:
  /// **'End'**
  String get trimEnd;

  /// No description provided for @trimEarlier.
  ///
  /// In en, this message translates to:
  /// **'One second earlier'**
  String get trimEarlier;

  /// No description provided for @trimLater.
  ///
  /// In en, this message translates to:
  /// **'One second later'**
  String get trimLater;

  /// No description provided for @trimLength.
  ///
  /// In en, this message translates to:
  /// **'Length: {length}'**
  String trimLength(String length);

  /// No description provided for @trimKeyFrameNote.
  ///
  /// In en, this message translates to:
  /// **'The picture and sound are copied as they are, without losing quality. The start may move back to the nearest key frame, and the end may come up to half a second later.'**
  String get trimKeyFrameNote;

  /// No description provided for @trimRealStart.
  ///
  /// In en, this message translates to:
  /// **'This part will start at {time}.'**
  String trimRealStart(String time);

  /// No description provided for @trimDeleteOriginal.
  ///
  /// In en, this message translates to:
  /// **'Delete the whole video afterwards'**
  String get trimDeleteOriginal;

  /// No description provided for @trimDeleteOriginalDescription.
  ///
  /// In en, this message translates to:
  /// **'It is only in NimbleClip, not in your gallery.'**
  String get trimDeleteOriginalDescription;

  /// No description provided for @trimOriginalKept.
  ///
  /// In en, this message translates to:
  /// **'The whole video in your gallery is not changed.'**
  String get trimOriginalKept;

  /// No description provided for @trimSave.
  ///
  /// In en, this message translates to:
  /// **'Save this part'**
  String get trimSave;

  /// No description provided for @trimming.
  ///
  /// In en, this message translates to:
  /// **'Trimming...'**
  String get trimming;

  /// No description provided for @trimFailed.
  ///
  /// In en, this message translates to:
  /// **'This video could not be trimmed. The whole video is unchanged.'**
  String get trimFailed;

  /// No description provided for @trimOutOfSpace.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space to save this part. The whole video is unchanged.'**
  String get trimOutOfSpace;

  /// No description provided for @trimUnreadable.
  ///
  /// In en, this message translates to:
  /// **'This video cannot be trimmed.'**
  String get trimUnreadable;

  /// No description provided for @trimVideoTooShort.
  ///
  /// In en, this message translates to:
  /// **'This video is too short to trim.'**
  String get trimVideoTooShort;

  /// No description provided for @trimSavedToGallery.
  ///
  /// In en, this message translates to:
  /// **'The trimmed video was saved to your gallery!'**
  String get trimSavedToGallery;

  /// No description provided for @trimSavedInApp.
  ///
  /// In en, this message translates to:
  /// **'The trimmed video is in Downloads. Tap Save to add it to your gallery.'**
  String get trimSavedInApp;

  /// No description provided for @trimmedRange.
  ///
  /// In en, this message translates to:
  /// **'Trimmed: {start} - {end}'**
  String trimmedRange(String start, String end);

  /// No description provided for @openWith.
  ///
  /// In en, this message translates to:
  /// **'Open with'**
  String get openWith;

  /// No description provided for @localFileMissing.
  ///
  /// In en, this message translates to:
  /// **'The downloaded file was not found. It may have been deleted.'**
  String get localFileMissing;

  /// No description provided for @noAppForFile.
  ///
  /// In en, this message translates to:
  /// **'No installed app can open this file type.'**
  String get noAppForFile;

  /// No description provided for @fileOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open this file.'**
  String get fileOpenFailed;

  /// No description provided for @fileShareFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not share this file.'**
  String get fileShareFailed;

  /// No description provided for @noVideoSource.
  ///
  /// In en, this message translates to:
  /// **'No video source is available.'**
  String get noVideoSource;

  /// No description provided for @videoPlaybackError.
  ///
  /// In en, this message translates to:
  /// **'Playback error: {error}'**
  String videoPlaybackError(String error);

  /// No description provided for @downloadThisVideo.
  ///
  /// In en, this message translates to:
  /// **'Download this video'**
  String get downloadThisVideo;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @languageSection.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageSection;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'Use device language'**
  String get languageSystem;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageVietnamese.
  ///
  /// In en, this message translates to:
  /// **'Vietnamese'**
  String get languageVietnamese;

  /// No description provided for @appearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceSection;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Use system theme'**
  String get themeSystem;

  /// No description provided for @qualitySection.
  ///
  /// In en, this message translates to:
  /// **'Preferred video quality'**
  String get qualitySection;

  /// No description provided for @qualityHighestTitle.
  ///
  /// In en, this message translates to:
  /// **'Highest available (1080p / 2K / 4K)'**
  String get qualityHighestTitle;

  /// No description provided for @qualityHighestDescription.
  ///
  /// In en, this message translates to:
  /// **'Automatically choose the sharpest available resolution'**
  String get qualityHighestDescription;

  /// No description provided for @quality720Title.
  ///
  /// In en, this message translates to:
  /// **'HD (720p)'**
  String get quality720Title;

  /// No description provided for @quality720Description.
  ///
  /// In en, this message translates to:
  /// **'Balance quality and file size'**
  String get quality720Description;

  /// No description provided for @quality480Title.
  ///
  /// In en, this message translates to:
  /// **'Data saver (480p SD)'**
  String get quality480Title;

  /// No description provided for @quality480Description.
  ///
  /// In en, this message translates to:
  /// **'Smaller files and faster mobile downloads'**
  String get quality480Description;

  /// No description provided for @quality360Title.
  ///
  /// In en, this message translates to:
  /// **'Maximum data saving (360p)'**
  String get quality360Title;

  /// No description provided for @quality360Description.
  ///
  /// In en, this message translates to:
  /// **'Choose the smallest available video file'**
  String get quality360Description;

  /// No description provided for @qualityAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio only (MP3/M4A)'**
  String get qualityAudioTitle;

  /// No description provided for @qualityAudioDescription.
  ///
  /// In en, this message translates to:
  /// **'Automatically select an available audio format'**
  String get qualityAudioDescription;

  /// No description provided for @downloadStorageSection.
  ///
  /// In en, this message translates to:
  /// **'Downloads & Storage'**
  String get downloadStorageSection;

  /// No description provided for @autoSaveGallery.
  ///
  /// In en, this message translates to:
  /// **'Automatically save to gallery'**
  String get autoSaveGallery;

  /// No description provided for @autoSaveGalleryDescription.
  ///
  /// In en, this message translates to:
  /// **'Add videos and pictures to your gallery, and audio to your Music library, after each download'**
  String get autoSaveGalleryDescription;

  /// No description provided for @removeCacheAfterGallery.
  ///
  /// In en, this message translates to:
  /// **'Remove local copy after saving'**
  String get removeCacheAfterGallery;

  /// No description provided for @removeCacheAfterGalleryDescription.
  ///
  /// In en, this message translates to:
  /// **'Avoid duplicate storage; the Gallery copy stays available'**
  String get removeCacheAfterGalleryDescription;

  /// No description provided for @saveFolder.
  ///
  /// In en, this message translates to:
  /// **'Save folder'**
  String get saveFolder;

  /// No description provided for @saveFolderDefault.
  ///
  /// In en, this message translates to:
  /// **'Default: Pictures, Movies and Music/NimbleClip'**
  String get saveFolderDefault;

  /// No description provided for @saveFolderCustom.
  ///
  /// In en, this message translates to:
  /// **'Pictures/{name}, Movies/{name} and Music/{name}'**
  String saveFolderCustom(String name);

  /// No description provided for @saveFolderHint.
  ///
  /// In en, this message translates to:
  /// **'Folder name, empty for the default'**
  String get saveFolderHint;

  /// No description provided for @saveFolderNote.
  ///
  /// In en, this message translates to:
  /// **'Saved files stay in the gallery and the Music library, in a folder of this name. Files saved before keep their place.'**
  String get saveFolderNote;

  /// No description provided for @saveFolderInvalidCharacters.
  ///
  /// In en, this message translates to:
  /// **'A folder name cannot contain /  : * ? \" < > |'**
  String get saveFolderInvalidCharacters;

  /// No description provided for @saveFolderStartsWithDot.
  ///
  /// In en, this message translates to:
  /// **'A folder name cannot start with a dot'**
  String get saveFolderStartsWithDot;

  /// No description provided for @saveFolderTooLong.
  ///
  /// In en, this message translates to:
  /// **'At most {max} characters'**
  String saveFolderTooLong(int max);

  /// No description provided for @saveFolderSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveFolderSave;

  /// No description provided for @fileNameTemplate.
  ///
  /// In en, this message translates to:
  /// **'File name'**
  String get fileNameTemplate;

  /// No description provided for @fileNameTemplateDefault.
  ///
  /// In en, this message translates to:
  /// **'Default: the site and a short code'**
  String get fileNameTemplateDefault;

  /// No description provided for @fileNameTemplateHint.
  ///
  /// In en, this message translates to:
  /// **'For example {example}'**
  String fileNameTemplateHint(String example);

  /// No description provided for @fileNameTemplateFields.
  ///
  /// In en, this message translates to:
  /// **'{title} title, {uploader} who posted it, {platform} site, {id} post id, {date} day of the download'**
  String fileNameTemplateFields(
    String title,
    String uploader,
    String platform,
    String id,
    String date,
  );

  /// No description provided for @fileNameTemplatePreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get fileNameTemplatePreview;

  /// No description provided for @fileNameTemplateNote.
  ///
  /// In en, this message translates to:
  /// **'Empty for the default names. New downloads only: files saved before keep their names. A name already used gets (2), (3) and so on.'**
  String get fileNameTemplateNote;

  /// No description provided for @fileNameTemplateInvalidCharacters.
  ///
  /// In en, this message translates to:
  /// **'A file name cannot contain / \\ : * ? \" < > |'**
  String get fileNameTemplateInvalidCharacters;

  /// No description provided for @fileNameTemplateUnknownPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Unknown placeholder: {placeholder}'**
  String fileNameTemplateUnknownPlaceholder(String placeholder);

  /// No description provided for @allowExternalServices.
  ///
  /// In en, this message translates to:
  /// **'Allow external extraction services'**
  String get allowExternalServices;

  /// No description provided for @allowExternalServicesDescription.
  ///
  /// In en, this message translates to:
  /// **'Required for TikTok, X, and some Facebook or Instagram posts. The public post URL may be sent to these services.'**
  String get allowExternalServicesDescription;

  /// No description provided for @concurrentDownloads.
  ///
  /// In en, this message translates to:
  /// **'Simultaneous downloads'**
  String get concurrentDownloads;

  /// No description provided for @concurrentDownloadsDescription.
  ///
  /// In en, this message translates to:
  /// **'More downloads can be faster but use more bandwidth and battery'**
  String get concurrentDownloadsDescription;

  /// No description provided for @autoDetectClipboard.
  ///
  /// In en, this message translates to:
  /// **'Detect clipboard links automatically'**
  String get autoDetectClipboard;

  /// No description provided for @autoDetectClipboardDescription.
  ///
  /// In en, this message translates to:
  /// **'Check for a video link when the app opens'**
  String get autoDetectClipboardDescription;

  /// No description provided for @downloadedMediaSize.
  ///
  /// In en, this message translates to:
  /// **'Local copies in NimbleClip'**
  String get downloadedMediaSize;

  /// No description provided for @localCopiesGalleryNotCounted.
  ///
  /// In en, this message translates to:
  /// **'Files saved to your gallery are not counted'**
  String get localCopiesGalleryNotCounted;

  /// No description provided for @clearCacheTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete local copies?'**
  String get clearCacheTitle;

  /// No description provided for @clearCacheMessage.
  ///
  /// In en, this message translates to:
  /// **'Deletes the files NimbleClip keeps in its own folder, including audio, and clears finished downloads from the list. Files saved to your gallery are kept.'**
  String get clearCacheMessage;

  /// No description provided for @deleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all'**
  String get deleteAll;

  /// No description provided for @cacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Local copies deleted. Files in your gallery are kept.'**
  String get cacheCleared;

  /// No description provided for @cleanUp.
  ///
  /// In en, this message translates to:
  /// **'Clean up'**
  String get cleanUp;

  /// No description provided for @aboutSection.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutSection;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @openSourceLicences.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get openSourceLicences;

  /// No description provided for @supportedPlatforms.
  ///
  /// In en, this message translates to:
  /// **'Supported platforms'**
  String get supportedPlatforms;

  /// No description provided for @supportedPlatformsDescription.
  ///
  /// In en, this message translates to:
  /// **'YouTube, TikTok, Facebook, Instagram, X, and direct links'**
  String get supportedPlatformsDescription;

  /// No description provided for @githubSource.
  ///
  /// In en, this message translates to:
  /// **'GitHub source'**
  String get githubSource;

  /// No description provided for @invalidLink.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid http or https video URL.'**
  String get invalidLink;

  /// No description provided for @noDownloadStreams.
  ///
  /// In en, this message translates to:
  /// **'No downloadable stream was found for this link.'**
  String get noDownloadStreams;

  /// No description provided for @youtubeInvalidId.
  ///
  /// In en, this message translates to:
  /// **'No valid YouTube video ID was found in this link.'**
  String get youtubeInvalidId;

  /// No description provided for @videoAndAudioLabel.
  ///
  /// In en, this message translates to:
  /// **'{quality} (Video + Audio)'**
  String videoAndAudioLabel(String quality);

  /// No description provided for @audioM4aLabel.
  ///
  /// In en, this message translates to:
  /// **'M4A audio ({kbps} kbps)'**
  String audioM4aLabel(int kbps);

  /// No description provided for @videoBitrateLabel.
  ///
  /// In en, this message translates to:
  /// **'{quality} ({kbps} kbps)'**
  String videoBitrateLabel(String quality, int kbps);

  /// No description provided for @youtubeLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the YouTube page: {error}'**
  String youtubeLoadFailed(String error);

  /// No description provided for @youtubeNoPlayerData.
  ///
  /// In en, this message translates to:
  /// **'YouTube did not return player data. The video may be private or age-restricted.'**
  String get youtubeNoPlayerData;

  /// No description provided for @youtubeInvalidData.
  ///
  /// In en, this message translates to:
  /// **'YouTube returned invalid data: {error}'**
  String youtubeInvalidData(String error);

  /// No description provided for @youtubePlaybackRejected.
  ///
  /// In en, this message translates to:
  /// **'YouTube refused to play this video: {reason}'**
  String youtubePlaybackRejected(String reason);

  /// No description provided for @youtubeCipherUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This video uses a protected signature stream that the Web build cannot decode. Use the Android, iOS, or Desktop app instead.'**
  String get youtubeCipherUnsupported;

  /// No description provided for @youtubeNoStreams.
  ///
  /// In en, this message translates to:
  /// **'No downloadable stream was found for this YouTube video.'**
  String get youtubeNoStreams;

  /// No description provided for @youtubePlaylistUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No videos were found in this YouTube playlist. It may be private, removed or empty.'**
  String get youtubePlaylistUnavailable;

  /// No description provided for @youtubeTemporarilyUnavailable.
  ///
  /// In en, this message translates to:
  /// **'YouTube is refusing requests from this network for now. Try again later, or switch between Wi-Fi and mobile data.'**
  String get youtubeTemporarilyUnavailable;

  /// No description provided for @xInvalidPost.
  ///
  /// In en, this message translates to:
  /// **'No post ID was found in this X / Twitter link. Use a link like x.com/<account>/status/<id>.'**
  String get xInvalidPost;

  /// No description provided for @xNoVideo.
  ///
  /// In en, this message translates to:
  /// **'This post has no downloadable video, or the account is protected.'**
  String get xNoVideo;

  /// No description provided for @threadsInvalidPost.
  ///
  /// In en, this message translates to:
  /// **'Could not recognize this Threads link. Use a post link like threads.com/@<account>/post/<id>.'**
  String get threadsInvalidPost;

  /// No description provided for @threadsNoMedia.
  ///
  /// In en, this message translates to:
  /// **'No picture or video was found in this Threads post. It may be text only, private, or deleted.'**
  String get threadsNoMedia;

  /// No description provided for @soundcloudNotATrack.
  ///
  /// In en, this message translates to:
  /// **'This SoundCloud link is not a track or a playlist. Open the track or the playlist and copy its link.'**
  String get soundcloudNotATrack;

  /// No description provided for @soundcloudSetUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No tracks were found in this SoundCloud playlist. It may be private, removed or empty.'**
  String get soundcloudSetUnavailable;

  /// No description provided for @soundcloudUnavailable.
  ///
  /// In en, this message translates to:
  /// **'SoundCloud does not offer this track as a complete file. It may be a preview for subscribers only, or unavailable in your country.'**
  String get soundcloudUnavailable;

  /// No description provided for @pinterestNoMedia.
  ///
  /// In en, this message translates to:
  /// **'No picture or video was found in this pin. It may be private or deleted.'**
  String get pinterestNoMedia;

  /// No description provided for @flickrInvalidLink.
  ///
  /// In en, this message translates to:
  /// **'Could not recognize this Flickr link. Use the link of a photo, a video or an album.'**
  String get flickrInvalidLink;

  /// No description provided for @flickrUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Flickr did not provide this photo. It may be private or deleted.'**
  String get flickrUnavailable;

  /// No description provided for @flickrAlbumUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Flickr did not provide this album. It may be private, deleted or empty.'**
  String get flickrAlbumUnavailable;

  /// No description provided for @flickrDownloadDisabled.
  ///
  /// In en, this message translates to:
  /// **'The owner has turned off downloads of these photos on Flickr.'**
  String get flickrDownloadDisabled;

  /// No description provided for @originalMp4.
  ///
  /// In en, this message translates to:
  /// **'MP4 (Original quality)'**
  String get originalMp4;

  /// No description provided for @animatedGif.
  ///
  /// In en, this message translates to:
  /// **'GIF (animated picture)'**
  String get animatedGif;

  /// No description provided for @xPostBy.
  ///
  /// In en, this message translates to:
  /// **'Post by @{handle}'**
  String xPostBy(String handle);

  /// No description provided for @tiktokServiceStatus.
  ///
  /// In en, this message translates to:
  /// **'TikTok returned status {status}. Try again in a few minutes.'**
  String tiktokServiceStatus(int status);

  /// No description provided for @tiktokConnectionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to the TikTok service: {error}'**
  String tiktokConnectionFailed(String error);

  /// No description provided for @tiktokInvalidData.
  ///
  /// In en, this message translates to:
  /// **'Could not read the TikTok video data. The link may have been deleted or made private.'**
  String get tiktokInvalidData;

  /// No description provided for @noWatermark.
  ///
  /// In en, this message translates to:
  /// **'No watermark'**
  String get noWatermark;

  /// No description provided for @withWatermark.
  ///
  /// In en, this message translates to:
  /// **'With TikTok watermark'**
  String get withWatermark;

  /// No description provided for @originalSound.
  ///
  /// In en, this message translates to:
  /// **'Original sound'**
  String get originalSound;

  /// No description provided for @audioMp3Label.
  ///
  /// In en, this message translates to:
  /// **'MP3 audio ({title})'**
  String audioMp3Label(String title);

  /// No description provided for @tiktokNoStreams.
  ///
  /// In en, this message translates to:
  /// **'TikTok did not return any downloadable streams for this video.'**
  String get tiktokNoStreams;

  /// No description provided for @instagramInvalidPost.
  ///
  /// In en, this message translates to:
  /// **'Could not recognize this Instagram link. Use a post, reel, story or highlight link.'**
  String get instagramInvalidPost;

  /// No description provided for @instagramLoginRequired.
  ///
  /// In en, this message translates to:
  /// **'Instagram requires a login for this post. Only public Reels and videos can be downloaded.'**
  String get instagramLoginRequired;

  /// No description provided for @linkAccessFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not access this link: {error}'**
  String linkAccessFailed(String error);

  /// No description provided for @directMediaLink.
  ///
  /// In en, this message translates to:
  /// **'Direct media link'**
  String get directMediaLink;

  /// No description provided for @originalAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio (Original)'**
  String get originalAudio;

  /// No description provided for @originalVideo.
  ///
  /// In en, this message translates to:
  /// **'Video (Original)'**
  String get originalVideo;

  /// No description provided for @genericNoVideo.
  ///
  /// In en, this message translates to:
  /// **'No video, audio or picture was found at this link. Check the URL or paste a direct link to the file.'**
  String get genericNoVideo;

  /// No description provided for @genericStreamOnly.
  ///
  /// In en, this message translates to:
  /// **'This page plays its video as a stream that cannot be downloaded here.'**
  String get genericStreamOnly;

  /// No description provided for @streamLive.
  ///
  /// In en, this message translates to:
  /// **'This is a live stream. It can be downloaded once the broadcast has ended.'**
  String get streamLive;

  /// No description provided for @streamProtected.
  ///
  /// In en, this message translates to:
  /// **'This stream is encrypted and cannot be downloaded.'**
  String get streamProtected;

  /// No description provided for @streamUnreadable.
  ///
  /// In en, this message translates to:
  /// **'The stream was fetched, but this device could not turn it into a video file.'**
  String get streamUnreadable;

  /// No description provided for @embeddedVideo.
  ///
  /// In en, this message translates to:
  /// **'Embedded video (Web)'**
  String get embeddedVideo;

  /// No description provided for @facebookNoVideo.
  ///
  /// In en, this message translates to:
  /// **'Could not extract media from this Facebook post. Make sure it is public; private posts and closed groups require a login.'**
  String get facebookNoVideo;

  /// No description provided for @facebookAgeRestricted.
  ///
  /// In en, this message translates to:
  /// **'Facebook restricts this post to viewers over 18 and serves it only to someone logged in. The post can be public and still be withheld, so its visibility is not the problem.'**
  String get facebookAgeRestricted;

  /// No description provided for @highQuality720.
  ///
  /// In en, this message translates to:
  /// **'HD 720p (High quality)'**
  String get highQuality720;

  /// No description provided for @standardQuality480.
  ///
  /// In en, this message translates to:
  /// **'SD 480p (Standard)'**
  String get standardQuality480;

  /// No description provided for @invalidVideoUrl.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid video URL using http or https.'**
  String get invalidVideoUrl;

  /// No description provided for @unableToAnalyze.
  ///
  /// In en, this message translates to:
  /// **'This link could not be analyzed.'**
  String get unableToAnalyze;

  /// A video rendered on the device from a photo post's images
  ///
  /// In en, this message translates to:
  /// **'Slideshow video ({count} images)'**
  String slideshowLabel(int count);

  /// No description provided for @externalServicesDisabled.
  ///
  /// In en, this message translates to:
  /// **'External extraction services are disabled in Settings. Enable them to download this post.'**
  String get externalServicesDisabled;

  /// No description provided for @galleryMayBeIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Only the cover photo could be read. Turn external services on in Settings to check for the rest.'**
  String get galleryMayBeIncomplete;

  /// No description provided for @galleryCheckUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Only the cover photo could be read, and the service that lists the rest did not answer. This post may hold more.'**
  String get galleryCheckUnavailable;

  /// No description provided for @gallerySomePhotosMissing.
  ///
  /// In en, this message translates to:
  /// **'This post holds more photos than these. Facebook shows only the first ones without a login.'**
  String get gallerySomePhotosMissing;

  /// No description provided for @galleryAlbumPartlyListed.
  ///
  /// In en, this message translates to:
  /// **'This album holds more than these photos. Only the first photos of a long album are listed, and a video in it needs its own link.'**
  String get galleryAlbumPartlyListed;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @slideshowMusicUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The music could not be added, so this slideshow is silent.'**
  String get slideshowMusicUnavailable;

  /// No description provided for @slideshowRenderFailed.
  ///
  /// In en, this message translates to:
  /// **'This slideshow could not be rendered on this device.'**
  String get slideshowRenderFailed;

  /// No description provided for @slideshowOutOfSpace.
  ///
  /// In en, this message translates to:
  /// **'There is not enough free space to render this slideshow.'**
  String get slideshowOutOfSpace;

  /// No description provided for @searchDownloadsHint.
  ///
  /// In en, this message translates to:
  /// **'Search by title'**
  String get searchDownloadsHint;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @filterAllTypes.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAllTypes;

  /// No description provided for @filterVideo.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get filterVideo;

  /// No description provided for @filterAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get filterAudio;

  /// No description provided for @filterImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get filterImages;

  /// No description provided for @noMatchingDownloads.
  ///
  /// In en, this message translates to:
  /// **'No matching downloads'**
  String get noMatchingDownloads;

  /// No description provided for @noMatchingDownloadsDescription.
  ///
  /// In en, this message translates to:
  /// **'Try other words or another type.'**
  String get noMatchingDownloadsDescription;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @copyCaption.
  ///
  /// In en, this message translates to:
  /// **'Copy caption'**
  String get copyCaption;

  /// No description provided for @captionCopied.
  ///
  /// In en, this message translates to:
  /// **'Caption copied'**
  String get captionCopied;

  /// No description provided for @tagAudioFiles.
  ///
  /// In en, this message translates to:
  /// **'Add title, artist and cover to audio'**
  String get tagAudioFiles;

  /// No description provided for @tagAudioFilesDescription.
  ///
  /// In en, this message translates to:
  /// **'Writes them into downloaded MP3 and M4A files so music players show them'**
  String get tagAudioFilesDescription;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
