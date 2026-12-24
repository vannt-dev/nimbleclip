import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../core/utils/download_file_name.dart';
import '../core/utils/file_action_result.dart';
import '../l10n/generated/app_localizations.dart';
import '../l10n/quality_descriptor_text.dart';
import '../core/utils/media_selection_helper.dart';
import '../core/utils/quality_helper.dart';
import '../core/utils/trim_range.dart';
import '../models/download_task.dart';
import '../models/download_options.dart';
import '../models/stream_source.dart';
import '../models/merge_source.dart';
import '../models/slideshow_source.dart';
import '../models/video_metadata.dart';
import '../services/download_service.dart';
import '../services/slideshow/slideshow_asset_fetcher.dart';
import '../services/slideshow/slideshow_renderer.dart';
import '../services/extractors/streams/dash_fetcher.dart';
import '../services/extractors/streams/hls_decryptor.dart';
import '../services/extractors/streams/hls_fetcher.dart';
import '../services/extractors/streams/stream_fetcher.dart';
import '../services/background_download_service.dart';
import '../services/download_history_repository.dart';
import '../services/async_work_queue.dart';
import '../services/audio/audio_converter.dart';
import '../services/audio/audio_tagger.dart';
import '../services/audio/audio_tags.dart';
import '../services/keep_alive.dart';
import '../services/lyrics/lrclib_client.dart';
import '../services/lyrics/lyrics_file.dart';
import '../services/lyrics/lyrics_query.dart';
import '../services/connection_monitor.dart';
import '../services/extractors/registry.dart';
import '../services/media_file_actions.dart';
import '../services/storage_service.dart';
import '../services/subtitles/subtitles_file.dart';
import '../services/stream_pair_gateway.dart';
import '../services/trim/video_trimmer.dart';

class DownloadProvider extends ChangeNotifier {
  DownloadProvider({
    DownloadGateway? downloadService,
    StorageService? storageService,
    DownloadHistoryRepository? historyRepository,
    MediaFileActions? fileActions,
    ExtractorRegistry? extractorRegistry,
    SlideshowRenderer? slideshowRenderer,
    Future<Directory> Function()? slideshowWorkspace,
    StreamFetcher? streamFetcher,
    HlsFetcher? hlsFetcher,
    DashFetcher? dashFetcher,
    ConnectionMonitor? connectionMonitor,
    AudioConverter? audioConverter,
    AudioTagger? audioTagger,
    LyricsSource? lyricsSource,
    VideoTrimmer? videoTrimmer,
    ProcessKeepAlive? keepAlive,
    Duration keepAliveLinger = const Duration(seconds: 3),
  }) : _downloadService = downloadService ?? createDefaultDownloadService(),
       _keepAlive = keepAlive ?? createProcessKeepAlive(),
       // ignore: prefer_initializing_formals, the parameter is public, the field is not
       _keepAliveLinger = keepAliveLinger,
       _connectionMonitor = connectionMonitor ?? PlatformConnectionMonitor(),
       _audioConverter = audioConverter ?? createAudioConverter(),
       _audioTagger = audioTagger ?? createAudioTagger(),
       _videoTrimmer = videoTrimmer ?? createVideoTrimmer(),
       // ignore: prefer_initializing_formals, the parameter is public, the field is not
       _lyricsSource = lyricsSource,
       _streamFetcher = streamFetcher ?? _defaultStreamFetcher,
       _hlsFetcher = hlsFetcher ?? _defaultHlsFetcher,
       _dashFetcher = dashFetcher ?? _defaultDashFetcher,
       _storageService = storageService ?? StorageService(),
       _historyRepository =
           historyRepository ?? SharedPreferencesDownloadHistoryRepository(),
       _fileActions = fileActions ?? const PlatformMediaFileActions(),
       _slideshowRenderer = slideshowRenderer ?? createSlideshowRenderer(),
       _slideshowWorkspace = slideshowWorkspace ?? _defaultSlideshowWorkspace {
    _extractorRegistry = extractorRegistry ?? ExtractorRegistry();
    _queue = AsyncWorkQueue<_QueuedDownload>(
      worker: _executeQueued,
      shouldRun: (queued) =>
          queued.task.status == DownloadStatus.queued &&
          _tasks.contains(queued.task),
      canStart: () => networkAllowsDownloads,
      maxConcurrent: defaultMaxConcurrentDownloads,
    );
    _historyReady = _loadHistory();
    // Only the real scratch location: a test hands in its own and owns it.
    if (slideshowWorkspace == null) {
      unawaited(_sweepDefaultWorkspaces(DateTime.now()));
      unawaited(_sweepTrims(DateTime.now()));
    }
  }

  final List<DownloadTask> _tasks = [];
  final DownloadGateway _downloadService;
  final StorageService _storageService;
  final DownloadHistoryRepository _historyRepository;
  final MediaFileActions _fileActions;
  final SlideshowRenderer _slideshowRenderer;
  final Future<Directory> Function() _slideshowWorkspace;
  final StreamFetcher _streamFetcher;
  final HlsFetcher _hlsFetcher;
  final DashFetcher _dashFetcher;

  /// The option a rendered task was built from, so a retry can render it again
  /// rather than re-extracting it. In memory only: after a restart a finished
  /// render is just a file, and a failed one is redone from the post.
  final Map<String, VideoQualityOption> _renderOptions = {};

  /// Ids of renders currently running, so `cancelTask` knows which tasks the
  /// download queue cannot speak for.
  final Set<String> _slideshowRenders = {};

  late final ExtractorRegistry _extractorRegistry;
  final Uuid _uuid = const Uuid();
  late final Future<void> _historyReady;
  late final AsyncWorkQueue<_QueuedDownload> _queue;
  Future<void> _persistenceTail = Future.value();

  /// Changes whenever a finished download's file in the app's own folder
  /// appears or goes away: a download completing, its local copy removed
  /// after a save to the gallery, an MP3 swapped in, an entry deleted.
  ///
  /// Read from the task list without touching the disk, and progress ticks do
  /// not reach this provider, so a listener can compare it on every change
  /// and only measure the folder when it moves.
  int get localFilesSignature => Object.hashAll(
    _tasks
        .where(
          (task) =>
              task.status == DownloadStatus.completed && task.filePath != null,
        )
        .map((task) => task.filePath),
  );

  static const int defaultMaxConcurrentDownloads = 3;
  int get maxConcurrentDownloads => _queue.maxConcurrent;
  set maxConcurrentDownloads(int value) {
    _queue.maxConcurrent = value;
  }

  final AudioConverter _audioConverter;
  final AudioTagger _audioTagger;

  /// Ids of audio downloads being converted to MP3, so `cancelTask` knows the
  /// converter is the one to stop.
  final Set<String> _mp3Conversions = {};

  /// Whether this device can turn a downloaded audio file into an MP3.
  bool get canConvertAudioToMp3 => _audioConverter.isSupported;

  /// The Save audio as MP3 setting. Read when an audio download finishes, so
  /// a change applies to downloads already under way.
  bool convertAudioToMp3 = false;

  /// The Save lyrics setting. Read when an audio download finishes.
  bool saveLyrics = false;

  /// The setting that writes title, artist and cover into audio files. Read
  /// when an audio download finishes.
  bool tagAudioFiles = true;

  /// The Save subtitles setting. Read when a video download finishes.
  bool saveSubtitles = false;

  /// Ids of video downloads whose subtitles also reached the gallery, so
  /// removing the app's own copy does not take the only one away.
  final Set<String> _subtitlesInLibrary = {};

  final VideoTrimmer _videoTrimmer;

  /// The cut now running, if any. One at a time: each is started and watched
  /// from the Trim screen.
  String? _trimJob;

  /// Whether Trim is offered for [task]: a finished video that still has its
  /// file in the app's own folder.
  bool canTrim(DownloadTask task) =>
      _videoTrimmer.isSupported &&
      task.kind == MediaKind.video &&
      task.status == DownloadStatus.completed &&
      task.filePath != null;

  /// Whether the whole video may go once a part of it is saved. Not when it
  /// is in the gallery: that copy is the user's, and the app would only be
  /// forgetting about it.
  bool canDeleteAfterTrim(DownloadTask task) => !task.isSavedToGallery;

  /// Made on first use: most sessions never look lyrics up.
  LyricsSource? _lyricsSource;
  LyricsSource get _lyrics => _lyricsSource ??= LrclibClient();

  /// Ids of audio downloads whose lyrics file also reached the Music library,
  /// so removing the app's own copy does not take the only one away.
  final Set<String> _lyricsInLibrary = {};

  final ConnectionMonitor _connectionMonitor;
  StreamSubscription<bool>? _connectionChanges;
  bool _wifiOnlyDownloads = false;

  /// Assumed until the platform says otherwise: not knowing must not hold
  /// every download back.
  bool _onUnmeteredConnection = true;

  /// Renders waiting for Wi-Fi. They do not go through the queue, so it
  /// cannot count them.
  int _rendersAwaitingNetwork = 0;
  Completer<void>? _networkOpened;

  bool get wifiOnlyDownloads => _wifiOnlyDownloads;

  /// Whether a download may start now: always, unless the Wi-Fi only setting
  /// is on and the device is on mobile data or offline.
  bool get networkAllowsDownloads =>
      !_wifiOnlyDownloads || _onUnmeteredConnection;

  /// How many downloads are held back until Wi-Fi returns.
  int get downloadsAwaitingWifi =>
      networkAllowsDownloads ? 0 : _queue.pending + _rendersAwaitingNetwork;

  /// The Wi-Fi only setting. Downloads not yet started wait in the queue
  /// while the device is off Wi-Fi and start by themselves when it is back;
  /// transfers the system already runs are paused and resumed by it.
  set wifiOnlyDownloads(bool value) {
    if (value == _wifiOnlyDownloads) return;
    _wifiOnlyDownloads = value;
    final gateway = _downloadService;
    if (gateway is NetworkPolicyGateway) {
      unawaited((gateway as NetworkPolicyGateway).setWifiOnly(value));
    }
    if (value) {
      _connectionChanges ??= _connectionMonitor.unmeteredChanges.listen(
        _onConnectionChanged,
      );
      unawaited(_connectionMonitor.isUnmetered().then(_onConnectionChanged));
    }
    _networkPolicyChanged();
  }

  void _onConnectionChanged(bool unmetered) {
    if (_isDisposed || unmetered == _onUnmeteredConnection) return;
    _onUnmeteredConnection = unmetered;
    _networkPolicyChanged();
  }

  void _networkPolicyChanged() {
    if (networkAllowsDownloads) {
      _networkOpened?.complete();
      _networkOpened = null;
      _queue.resume();
    }
    // Deferred: the setting is pushed from a provider's update callback,
    // which runs while the widget tree is building.
    scheduleMicrotask(() {
      if (!_isDisposed) notifyListeners();
    });
  }

  /// Completes once a download may start. A render calls this before it
  /// begins, because it is not started by the queue.
  Future<void> _whenNetworkAllows() async {
    while (!networkAllowsDownloads && !_isDisposed) {
      _rendersAwaitingNetwork++;
      notifyListeners();
      try {
        await (_networkOpened ??= Completer<void>()).future;
      } finally {
        _rendersAwaitingNetwork--;
      }
    }
  }

  bool _isDisposed = false;

  List<DownloadTask> get allTasks => List.unmodifiable(_tasks);
  List<DownloadTask> get activeTasks =>
      _tasks.where((t) => t.isActive).toList();
  List<DownloadTask> get pausedTasks =>
      _tasks.where((t) => t.status == DownloadStatus.paused).toList();
  List<DownloadTask> get completedTasks => _tasks
      .where(
        (t) =>
            t.status == DownloadStatus.completed ||
            t.status == DownloadStatus.handedOff,
      )
      .toList();

  /// Count of in-flight tasks without materialising a list.
  ///
  /// The navigation badge selector reads this on every notification; going
  /// through `activeTasks.length` allocated a throwaway list each time just to
  /// read its length.
  int get activeTaskCount {
    var count = 0;
    for (final task in _tasks) {
      if (task.isActive) count++;
    }
    return count;
  }

  /// True when any task is still queued, running or paused. Used to gate
  /// destructive actions without building the three bucket lists.
  bool get hasUnfinishedTasks {
    for (final task in _tasks) {
      if (task.isActive || task.status == DownloadStatus.paused) return true;
    }
    return false;
  }

  /// True when at least one task has reached a terminal state.
  bool get hasFinishedTasks {
    for (final task in _tasks) {
      if (task.isDone) return true;
    }
    return false;
  }

  final ProcessKeepAlive _keepAlive;

  /// How long the process is kept after the last piece of work ends, so that
  /// one download following another does not take the notification down and
  /// put it up again.
  final Duration _keepAliveLinger;
  int _activeWork = 0;
  bool _keptAlive = false;
  Timer? _keepAliveRelease;

  /// Runs [work] with the process kept working, also off screen.
  ///
  /// The transfers the system makes carry on without the app; this is for
  /// what follows them and needs it: joining a video's parts, converting to
  /// MP3, a stream fetched here, a slideshow. Started as the work starts,
  /// which is when the user asked for it and the app is in front: the system
  /// refuses to start it from the background.
  Future<T> _keepingAlive<T>(
    AppLocalizations l10n,
    Future<T> Function() work,
  ) async {
    _activeWork++;
    _syncKeepAlive(l10n);
    try {
      return await work();
    } finally {
      _activeWork--;
      _syncKeepAlive(l10n);
    }
  }

  /// Runs [work] with the process kept working while the app is off screen,
  /// counted with the downloads' own work. For work that starts without the
  /// app on screen and must not be cut off half way, such as Quick download.
  Future<T> keepingAlive<T>(AppLocalizations l10n, Future<T> Function() work) =>
      _keepingAlive(l10n, work);

  void _syncKeepAlive(AppLocalizations l10n) {
    if (!_keepAlive.isSupported || _isDisposed) return;
    if (_activeWork > 0) {
      _keepAliveRelease?.cancel();
      _keepAliveRelease = null;
      if (_keptAlive) return;
      _keptAlive = true;
      unawaited(
        _keepAlive.start(title: l10n.keepAliveTitle, text: l10n.keepAliveText),
      );
    } else if (_keptAlive && _keepAliveRelease == null) {
      _keepAliveRelease = Timer(_keepAliveLinger, () {
        _keepAliveRelease = null;
        _keptAlive = false;
        unawaited(_keepAlive.stop());
      });
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _keepAliveRelease?.cancel();
    if (_keptAlive) unawaited(_keepAlive.stop());
    unawaited(_connectionChanges?.cancel());
    // Lets a render waiting for Wi-Fi fall out of its wait.
    _networkOpened?.complete();
    _networkOpened = null;
    _queue.clear();
    for (final task in _tasks) {
      task.dispose();
    }
    _downloadService.dispose();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (_isDisposed) return;
    super.notifyListeners();
  }

  Future<void> _loadHistory() async {
    final loaded = await _historyRepository.loadHistory();
    _tasks
      ..clear()
      ..addAll(loaded);

    if (_downloadService is RecoverableDownloadGateway) {
      final recoverable = _downloadService as RecoverableDownloadGateway;
      final interrupted = loaded.where(
        (task) =>
            task.status == DownloadStatus.failed && task.errorMessage == null,
      );
      await recoverable.recoverDownloads(
        tasks: interrupted,
        onChanged: (_) => notifyListeners(),
        onTerminal: (task) {
          notifyListeners();
          unawaited(
            _saveHistory(
              receipt: task.status == DownloadStatus.completed ? task : null,
            ),
          );
        },
      );
    }
    _resumeMerges();
    for (final task in loaded) {
      // fromJson already demotes interrupted downloads to `failed`; give them a
      // message so the UI explains why they need a retry.
      if (task.status == DownloadStatus.failed && task.errorMessage == null) {
        task.errorMessage = 'download_interrupted';
      }
    }
    await _historyRepository.saveDownloadReceipts(
      loaded
          .where((task) => task.status == DownloadStatus.completed)
          .map((task) => task.toJson()),
    );
    notifyListeners();
  }

  /// Picks up the merges the previous process left fetching.
  ///
  /// Their parts kept arriving without the app, but joining them needs it. A
  /// merge whose task is gone, or is no longer the interrupted one, is thrown
  /// away rather than resumed.
  void _resumeMerges() {
    final gateway = _streamPairs;
    if (gateway == null) return;
    for (final transfer in gateway.takeRecoveredStreamPairs()) {
      final task = _findTask(transfer.taskId);
      if (task == null ||
          task.status != DownloadStatus.failed ||
          task.errorMessage != null) {
        unawaited(transfer.discard());
        continue;
      }
      task
        ..status = DownloadStatus.downloading
        ..progress = 0;
      // The locale is not known this early; history recovery reports in
      // English for the same reason.
      unawaited(
        _resumeMerge(
          task,
          transfer,
          lookupAppLocalizations(const Locale('en')),
        ),
      );
    }
  }

  Future<void> _saveHistory({DownloadTask? receipt}) {
    // `toJson` alone freezes the state; the previous `fromJson(toJson())` round
    // trip rebuilt a whole ChangeNotifier per task purely to throw it away
    // after serialization.
    final snapshot = _tasks
        .map((task) => task.toJson())
        .toList(growable: false);
    final receiptSnapshot = receipt?.toJson();
    _persistenceTail = _persistenceTail.then((_) async {
      if (receiptSnapshot != null) {
        await _historyRepository.saveDownloadReceipt(receiptSnapshot);
      }
      await _historyRepository.saveHistory(snapshot);
    });
    return _persistenceTail;
  }

  /// Finds selected media that already has a completed local or Gallery copy.
  /// The source option id is stable across re-analysis; older history entries
  /// fall back to quality and media kind when that id was not persisted.
  Future<List<DownloadTask>> findExistingDownloads({
    required VideoMetadata metadata,
    required List<VideoQualityOption> qualities,
    required AppLocalizations l10n,
  }) async {
    await _historyReady;
    final receipts = await _historyRepository.loadDownloadReceipts();
    final candidates = <String, DownloadTask>{
      for (final task in _tasks) task.id: task,
      // A receipt represents a verified device/Gallery copy and should win over
      // a visible history entry that may since have lost its app-local file.
      for (final receipt in receipts) receipt.id: receipt,
    }.values;
    final receiptIds = receipts.map((receipt) => receipt.id).toSet();
    final matches = <DownloadTask>[];
    final staleReceiptIds = <String>{};
    var historyChanged = false;

    for (final task in candidates) {
      if (task.status != DownloadStatus.completed ||
          !_matchesSelection(task, metadata, qualities, l10n)) {
        continue;
      }
      final localExists =
          task.filePath != null && _fileActions.exists(task.filePath!);
      var galleryExists = task.isSavedToGallery && task.filePath == null;
      if (task.isSavedToGallery && task.filePath != null) {
        final checked = await _fileActions.galleryExists(
          task.filePath!,
          isImage: task.isImage,
          isAudio: task.isAudioOnly,
        );
        galleryExists = checked ?? true;
        if (checked == false) {
          task.isSavedToGallery = false;
          historyChanged = _tasks.contains(task) || historyChanged;
        }
      }
      if (localExists || galleryExists) {
        matches.add(task);
      } else if (receiptIds.contains(task.id)) {
        staleReceiptIds.add(task.id);
      }
    }

    if (staleReceiptIds.isNotEmpty) {
      await _historyRepository.removeDownloadReceipts(staleReceiptIds);
    }
    if (historyChanged) await _saveHistory();
    return matches;
  }

  /// Whether every one of [qualities] of [metadata] is already queued,
  /// running or paused, so starting them again would add nothing.
  ///
  /// Asked before [startNewDownloads] rather than read from its result: that
  /// returns only what entered the URL queue, so an option joined or rendered
  /// on the device comes back empty even when it has just started.
  bool isInProgress({
    required VideoMetadata metadata,
    required List<VideoQualityOption> qualities,
    required AppLocalizations l10n,
  }) =>
      qualities.isNotEmpty &&
      qualities.every((quality) => _isInFlight(metadata, quality, l10n));

  /// The queued or running tasks for [qualities] of [metadata], whichever
  /// path, URL or render, they were started on.
  List<DownloadTask> activeTasksFor({
    required VideoMetadata metadata,
    required List<VideoQualityOption> qualities,
    required AppLocalizations l10n,
  }) => _tasks
      .where(
        (task) =>
            task.isActive && _matchesSelection(task, metadata, qualities, l10n),
      )
      .toList();

  /// Whether [quality] of [metadata] is already queued, running or paused.
  bool _isInFlight(
    VideoMetadata metadata,
    VideoQualityOption quality,
    AppLocalizations l10n,
  ) => _tasks.any(
    (task) =>
        (task.isActive || task.status == DownloadStatus.paused) &&
        _matchesSelection(task, metadata, [quality], l10n),
  );

  bool _matchesSelection(
    DownloadTask task,
    VideoMetadata metadata,
    List<VideoQualityOption> qualities,
    AppLocalizations l10n,
  ) {
    // A part does not stand in for the whole video.
    if (task.isTrimmed) return false;
    final sameSource =
        task.platform == metadata.platform &&
        (task.videoId == metadata.id ||
            (task.originalUrl.isNotEmpty &&
                task.originalUrl == metadata.originalUrl));
    if (!sameSource) return false;
    return qualities.any((quality) {
      if (task.sourceOptionId.isNotEmpty && quality.id.isNotEmpty) {
        return task.sourceOptionId == quality.id;
      }
      return task.qualityLabel == describeQuality(quality.label, l10n) &&
          task.kind == quality.kind;
    });
  }

  Future<List<DownloadTask>> startNewDownloads({
    required VideoMetadata metadata,
    required List<VideoQualityOption> qualities,
    required AppLocalizations l10n,
    DownloadOptions options = const DownloadOptions(),
    // Trim before saving: see [DownloadTask.heldForTrim].
    bool holdForTrim = false,
  }) async {
    // Do not let the asynchronous history restore clear a task that the user
    // starts immediately after launch.
    await _historyReady;
    // Looked up before anything is checked: from here until the tasks are in
    // the list nothing may wait, or a second start could slip in between.
    // Without a template nothing is awaited, so a start without one runs as
    // it did before the setting existed.
    final nameDirectory = options.fileNameTemplate == null
        ? null
        : await _directoryForNames();

    // A slideshow or a merged video has no single URL to fetch: it is produced
    // on the device first, and the finished file enters history as a file that
    // already exists. Splitting it off here keeps the URL path below untouched.
    final renderable = qualities
        .where((q) => q.needsRendering && !_isInFlight(metadata, q, l10n))
        .toList();
    if (renderable.isNotEmpty) {
      unawaited(
        _renderAll(
          renderable,
          metadata,
          l10n,
          options,
          nameDirectory,
          holdForTrim: holdForTrim,
        ),
      );
    }
    qualities = qualities.where((q) => !q.needsRendering).toList();

    if (qualities.isEmpty) return [];
    final pendingQualities = qualities.where(
      (quality) => !_isInFlight(metadata, quality, l10n),
    );
    final tasks = pendingQualities
        .map(
          (quality) => DownloadTask(
            id: _uuid.v4(),
            videoId: metadata.id,
            title: quality.isImage
                ? '${metadata.title} - ${describeQuality(quality.label, l10n)}'
                : metadata.title,
            author: metadata.author,
            thumbnailUrl: quality.isImage
                ? quality.thumbnailUrl ?? quality.downloadUrl
                : metadata.coverUrl,
            downloadUrl: quality.downloadUrl,
            originalUrl: metadata.originalUrl,
            platform: metadata.platform,
            sourceOptionId: quality.id,
            qualityLabel: describeQuality(quality.label, l10n),
            format: quality.format,
            kind: quality.kind,
            headers: quality.headers,
            partBytes: quality.partBytes,
            durationSeconds: metadata.duration?.inSeconds,
            totalBytes: quality.sizeBytes ?? 0,
            heldForTrim:
                holdForTrim && MediaSelectionHelper.isTrimmable(quality),
          ),
        )
        .toList();

    if (tasks.isEmpty) return [];
    for (final (index, task) in tasks.indexed) {
      _nameFile(
        task,
        options.fileNameTemplate,
        nameDirectory,
        alsoTaken: tasks.take(index),
      );
    }

    _tasks.insertAll(0, tasks.reversed);
    notifyListeners();
    await _saveHistory();

    for (final task in tasks) {
      _queue.add(_QueuedDownload(task: task, l10n: l10n, options: options));
    }
    return tasks;
  }

  /// Renders each slideshow or merged option in turn.
  ///
  /// Sequentially, not concurrently: a render holds a hardware encoder and the
  /// decoded frames of a 1080x1920 canvas, and two at once is how a mid-range
  /// device runs out of memory. A merge is lighter but fetches two large
  /// streams, which gain nothing from competing for the same connection.
  Future<void> _renderAll(
    List<VideoQualityOption> renderable,
    VideoMetadata metadata,
    AppLocalizations l10n,
    DownloadOptions options,
    // Looked up by the caller: an await here would let a turn of the event
    // loop pass before the first render is listed.
    String? nameDirectory, {
    required bool holdForTrim,
  }) async {
    for (final quality in renderable) {
      // Only when there is something to wait for: an await that has nothing
      // to wait for still lets a turn of the event loop pass, and a render
      // is expected to have started by the time its caller looks.
      if (!networkAllowsDownloads) {
        await _whenNetworkAllows();
        if (_isDisposed) return;
      }
      // Checked again per option: tasks are created one at a time, so a second
      // batch started meanwhile may already be producing this one.
      if (_isInFlight(metadata, quality, l10n)) continue;
      final task = DownloadTask(
        id: _uuid.v4(),
        videoId: metadata.id,
        title: metadata.title,
        author: metadata.author,
        thumbnailUrl: metadata.coverUrl,
        // The post is the closest thing a rendered file has to a source URL.
        // An empty one here is exactly the shape that would 404 if anything
        // ever fetched it, so the provenance goes in instead.
        downloadUrl: metadata.originalUrl,
        originalUrl: metadata.originalUrl,
        platform: metadata.platform,
        sourceOptionId: quality.id,
        qualityLabel: describeQuality(quality.label, l10n),
        format: quality.format,
        kind: quality.kind,
        durationSeconds: metadata.duration?.inSeconds,
        totalBytes: quality.sizeBytes ?? 0,
        heldForTrim: holdForTrim && MediaSelectionHelper.isTrimmable(quality),
        status: DownloadStatus.downloading,
      );
      _nameFile(task, options.fileNameTemplate, nameDirectory, rendered: true);
      _renderOptions[task.id] = quality;
      _tasks.insert(0, task);
      notifyListeners();
      // Persisted before anything runs: a merge fetches outside the app, and a
      // launch that finds its parts but not its task throws them away.
      await _saveHistory();
      await _render(task, quality, l10n, options);
    }
  }

  /// The folder downloads are written to, looked up only when a file name
  /// template is to be applied. Null when it is unknown.
  Future<String?> _directoryForNames() async {
    try {
      return await _storageService.getDownloadDirectory();
    } catch (_) {
      return null;
    }
  }

  /// Gives [task] its file name from [template], once, before it is listed.
  ///
  /// The name may not be one another download in the list already uses, nor
  /// one of [alsoTaken] (the rest of the same batch), nor that of a file
  /// already in [directory]: two downloads writing to one file would spoil
  /// both, and a download takes a file it finds under its name for its own
  /// unfinished part.
  void _nameFile(
    DownloadTask task,
    String? template,
    String? directory, {
    Iterable<DownloadTask> alsoTaken = const [],
    bool rendered = false,
  }) {
    if (template == null) return;
    // Every extension the file may end up with: as fetched, the MP4 a render
    // writes, and the MP3 a conversion swaps in after the download.
    final extensions = {
      task.format.replaceAll('.', '').trim(),
      if (rendered && !task.isAudioOnly) 'mp4',
      if (task.isAudioOnly && convertAudioToMp3) 'mp3',
    };
    task.fileBaseName = resolveFileBaseName(
      task,
      template,
      isTaken: _nameTaken(directory, extensions, alsoTaken),
    );
  }

  /// Tells whether a name is used by a download in the list, by one of
  /// [alsoTaken], or by a file in [directory] with one of [extensions].
  bool Function(String name) _nameTaken(
    String? directory,
    Set<String> extensions, [
    Iterable<DownloadTask> alsoTaken = const [],
  ]) {
    final taken = {
      for (final other in [..._tasks, ...alsoTaken])
        (other.fileBaseName ?? defaultFileBaseName(other)).toLowerCase(),
    };
    return (name) =>
        taken.contains(name.toLowerCase()) ||
        (directory != null &&
            extensions.any(
              (extension) =>
                  _fileActions.exists('$directory/$name.$extension') ||
                  _fileActions.exists('$directory/$name.$extension.part'),
            ));
  }

  /// Clears the previous attempt off [task] and renders it again.
  Future<void> _retryRender(
    DownloadTask task,
    VideoQualityOption option,
    AppLocalizations l10n,
    DownloadOptions options,
  ) async {
    if (!networkAllowsDownloads) {
      await _whenNetworkAllows();
      if (_isDisposed || !_tasks.contains(task)) return;
    }
    if (task.filePath != null) {
      await _fileActions.delete(task.filePath!);
      await _deleteLyricsBeside(task, task.filePath!);
      await _deleteSubtitlesBeside(task, task.filePath!);
    }
    task
      ..status = DownloadStatus.downloading
      ..progress = 0.0
      ..receivedBytes = 0
      ..errorMessage = null
      ..filePath = null;
    notifyListeners();
    // The stored failure has to go before the parts start: a launch resumes
    // only a merge whose task was interrupted, not one that had failed.
    await _saveHistory();
    await _render(task, option, l10n, options);
  }

  /// Produces [option]'s file in the download directory and records the
  /// result on [task].
  Future<void> _render(
    DownloadTask task,
    VideoQualityOption option,
    AppLocalizations l10n,
    DownloadOptions options,
  ) async {
    Directory? workspace;
    Future<Directory> scratch() async =>
        workspace ??= await _slideshowWorkspace();
    // Images and music are megabytes apiece; one leaked scratch directory per
    // render fills the cache up silently. Deleted inside [produce], so it is
    // gone by the time the task reads as finished.
    void deleteScratch() {
      final scratchDir = workspace;
      if (scratchDir == null) return;
      try {
        if (scratchDir.existsSync()) scratchDir.deleteSync(recursive: true);
      } catch (_) {
        // A locked file is not worth failing a finished render over.
      }
    }

    final merge = option.merge;
    final stream = option.stream;
    await _produceRendered(
      task,
      l10n,
      isMerge: merge != null || stream != null,
      autoSaveToGallery: options.autoSaveToGallery,
      removeCacheAfterGallery: options.removeCacheAfterGallery,
      produce: (outputPath) async {
        try {
          if (stream != null) {
            final path = await _joinStream(
              task,
              stream,
              await scratch(),
              outputPath,
            );
            return (filePath: path, note: null);
          }
          if (merge != null) {
            final gateway = _streamPairs;
            if (gateway == null) {
              final path = await _mergeStreams(
                task,
                merge,
                await scratch(),
                outputPath,
              );
              return (filePath: path, note: null);
            }
            final transfer = await gateway.startStreamPair(
              taskId: task.id,
              title: task.title,
              source: merge,
              autoSaveToGallery: options.autoSaveToGallery,
            );
            final path = await _muxTransfer(task, transfer, outputPath);
            return (filePath: path, note: null);
          }
          final result = await _renderSlideshow(
            task,
            option.slideshow!,
            await scratch(),
            outputPath,
          );
          // Music that could not be transcoded is a note on a finished
          // download, not a failure: the video is there and it plays.
          return (
            filePath: result.filePath,
            note: result.audioSkipped ? l10n.slideshowMusicUnavailable : null,
          );
        } finally {
          deleteScratch();
        }
      },
    );
  }

  /// Joins the streams of a merge the previous process left fetching.
  Future<void> _resumeMerge(
    DownloadTask task,
    StreamPairTransfer transfer,
    AppLocalizations l10n,
  ) => _produceRendered(
    task,
    l10n,
    isMerge: true,
    autoSaveToGallery: transfer.autoSaveToGallery,
    // The transfer does not record this setting; keeping the app's copy is
    // the choice that cannot lose a file.
    removeCacheAfterGallery: false,
    produce: (outputPath) async =>
        (filePath: await _muxTransfer(task, transfer, outputPath), note: null),
  );

  /// Runs [produce] against [task]'s file in the download directory and
  /// records the outcome on [task].
  ///
  /// Nothing here throws: a render is started without anyone awaiting it, so an
  /// escaping error would surface as an unhandled asynchronous exception with
  /// the task left stuck at `downloading` forever.
  Future<void> _produceRendered(
    DownloadTask task,
    AppLocalizations l10n, {
    required bool isMerge,
    required bool autoSaveToGallery,
    required bool removeCacheAfterGallery,
    required Future<({String filePath, String? note})> Function(
      String outputPath,
    )
    produce,
  }) => _keepingAlive(
    l10n,
    () => _runRendered(
      task,
      l10n,
      isMerge: isMerge,
      autoSaveToGallery: autoSaveToGallery && !task.heldForTrim,
      removeCacheAfterGallery: removeCacheAfterGallery,
      produce: produce,
    ),
  );

  Future<void> _runRendered(
    DownloadTask task,
    AppLocalizations l10n, {
    required bool isMerge,
    required bool autoSaveToGallery,
    required bool removeCacheAfterGallery,
    required Future<({String filePath, String? note})> Function(
      String outputPath,
    )
    produce,
  }) async {
    String? outputPath;
    _slideshowRenders.add(task.id);
    try {
      final downloadDir = await _storageService.getDownloadDirectory();
      if (downloadDir == null) {
        throw const SlideshowException(SlideshowFailureKind.encoderUnavailable);
      }
      // Rendered straight into its final home rather than moved there
      // afterwards: the temp and download directories can sit on different
      // filesystems, where a rename fails and a copy doubles the disk cost of
      // a file the encoder is already writing whole.
      outputPath = '$downloadDir/${_slideshowFileName(task)}';
      final result = await produce(outputPath);
      // A cancel that landed after the last cancellable step: the file is
      // whole, but the user asked not to have it.
      if (task.status == DownloadStatus.cancelled) {
        throw const SlideshowException(SlideshowFailureKind.cancelled);
      }
      task
        ..filePath = result.filePath
        ..status = DownloadStatus.completed
        ..progress = 1
        ..downloadSpeed = 0
        ..completedAt = DateTime.now()
        ..errorMessage = result.note;
      if (isMerge) {
        final size = await File(result.filePath).length();
        task
          ..totalBytes = size
          ..receivedBytes = size;
        // Before the gallery save, which takes them along.
        await _saveSubtitles(task, l10n);
        if (autoSaveToGallery && !task.isAudioOnly) {
          // Best effort, as for a fetched download: the file is complete in
          // the app either way, and Save to gallery stays on offer.
          await saveToGalleryManually(task).catchError((_) => false);
        }
      }
      // Sound joined from a stream is converted like a fetched download, so
      // the setting means the same whichever way a track arrived.
      if (_wantsMp3(task)) await _convertToMp3(task, l10n);
      await _tagAudio(task);
      await _saveLyrics(task, l10n);
      if (isMerge && autoSaveToGallery) await _autoSaveAudio(task);
      if (isMerge && task.isSavedToGallery) {
        // As for a fetched download: the gallery copy is the one kept.
        if (removeCacheAfterGallery) {
          await _removeLocalCopyAfterGallery(task, l10n);
        }
        _lyricsInLibrary.remove(task.id);
        _subtitlesInLibrary.remove(task.id);
      }
    } catch (error) {
      // A cancel is the user's own decision, already recorded on the task by
      // cancelTask. Overwriting it with `failed` would report their choice back
      // to them as an error.
      final cancelled =
          task.status == DownloadStatus.cancelled ||
          (error is SlideshowException &&
              error.kind == SlideshowFailureKind.cancelled);
      task
        ..status = cancelled ? DownloadStatus.cancelled : DownloadStatus.failed
        ..progress = 0
        ..downloadSpeed = 0
        ..filePath = null
        ..errorMessage = cancelled ? null : _slideshowFailureText(error, l10n);
      // A partial file would show up in the list as a playable download.
      if (outputPath != null) {
        await _fileActions.delete(outputPath).catchError((_) {});
      }
    } finally {
      _slideshowRenders.remove(task.id);
    }
    notifyListeners();
    await _saveHistory(
      receipt: task.status == DownloadStatus.completed ? task : null,
    );
  }

  Future<SlideshowResult> _renderSlideshow(
    DownloadTask task,
    SlideshowSource source,
    Directory workspace,
    String outputPath,
  ) async {
    final assets = await fetchSlideshowAssets(source, into: workspace);
    return _slideshowRenderer.render(
      imagePaths: assets.imagePaths,
      audioPath: assets.audioPath,
      perImage: source.perImage,
      width: source.width,
      height: source.height,
      outputPath: outputPath,
      renderId: task.id,
      onProgress: (fraction) => _reportRenderProgress(task, fraction),
    );
  }

  /// The gateway that fetches a merge's streams as operating-system
  /// transfers, when the platform has one; otherwise the streams are fetched
  /// here, and only while the app is running.
  StreamPairGateway? get _streamPairs {
    final gateway = _downloadService;
    return gateway is StreamPairGateway ? gateway as StreamPairGateway : null;
  }

  /// Share of a merged task's bar given to fetching; joining the two files
  /// only copies samples, so it takes the last sliver.
  static const double _mergeFetchShare = 0.95;

  /// Waits for [transfer]'s two streams and joins them at [outputPath].
  ///
  /// The transfer's files are deleted however this ends, except when the
  /// process itself ends part-way: then the next launch finishes the join.
  Future<String> _muxTransfer(
    DownloadTask task,
    StreamPairTransfer transfer,
    String outputPath,
  ) async {
    bool stopped() => task.status != DownloadStatus.downloading;
    try {
      // A cancel that landed while the parts were being queued found nothing
      // to stop yet.
      if (stopped()) {
        throw const SlideshowException(SlideshowFailureKind.cancelled);
      }
      task.totalBytes = transfer.totalBytes;
      transfer.onProgress = (received, bytesPerSecond) {
        if (stopped()) return;
        task
          ..receivedBytes = received
          ..downloadSpeed = bytesPerSecond
          ..progress = transfer.totalBytes > 0
              ? (received / transfer.totalBytes * _mergeFetchShare).clamp(
                  0.0,
                  _mergeFetchShare,
                )
              : 0.0;
        task.notifyProgressChanged();
      };
      final files = await transfer.files;
      if (stopped()) {
        throw const SlideshowException(SlideshowFailureKind.cancelled);
      }
      task.downloadSpeed = 0;
      return await _slideshowRenderer.mux(
        videoPath: files.videoPath,
        audioPath: files.audioPath,
        outputPath: outputPath,
        renderId: task.id,
        onProgress: (fraction) => _reportRenderProgress(
          task,
          _mergeFetchShare + fraction * (1 - _mergeFetchShare),
        ),
      );
    } finally {
      transfer.onProgress = null;
      await transfer.discard();
    }
  }

  /// Fetches [source]'s two streams into [workspace] and joins them at
  /// [outputPath].
  Future<String> _mergeStreams(
    DownloadTask task,
    MergeSource source,
    Directory workspace,
    String outputPath,
  ) async {
    final videoFile = File('${workspace.path}/video.mp4');
    final audioFile = File('${workspace.path}/audio.m4a');
    final expected = (source.videoBytes ?? 0) + (source.audioBytes ?? 0);
    bool stopped() => task.status != DownloadStatus.downloading;
    void reportBytes(int received) {
      if (stopped()) return;
      task.receivedBytes = received;
      if (expected > 0) {
        task.progress = (received / expected * _mergeFetchShare).clamp(
          0.0,
          _mergeFetchShare,
        );
      }
      task.notifyProgressChanged();
    }

    var videoReceived = 0, audioReceived = 0;
    await _fetchSideBySide(stopped, [
      (isCancelled) => _streamFetcher(
        source.videoUrl,
        videoFile,
        onBytes: (received) =>
            reportBytes((videoReceived = received) + audioReceived),
        isCancelled: isCancelled,
      ),
      (isCancelled) => _streamFetcher(
        source.audioUrl,
        audioFile,
        onBytes: (received) =>
            reportBytes(videoReceived + (audioReceived = received)),
        isCancelled: isCancelled,
      ),
    ]);
    if (stopped()) {
      throw const SlideshowException(SlideshowFailureKind.cancelled);
    }
    return _slideshowRenderer.mux(
      videoPath: videoFile.path,
      audioPath: audioFile.path,
      outputPath: outputPath,
      renderId: task.id,
      onProgress: (fraction) => _reportRenderProgress(
        task,
        _mergeFetchShare + fraction * (1 - _mergeFetchShare),
      ),
    );
  }

  /// Share of a stream's fetch given to the picture when the sound is a
  /// playlist of its own; sound is a small fraction of the bytes.
  static const double _streamVideoShare = 0.9;

  /// Fetches the segments of [source]'s stream into [workspace] and joins
  /// them at [outputPath].
  ///
  /// Only while the app is running: a stream is hundreds of small requests
  /// against addresses read from a playlist, which the system's downloader
  /// has no way to be handed in one piece.
  Future<String> _joinStream(
    DownloadTask task,
    StreamSource source,
    Directory workspace,
    String outputPath,
  ) async {
    // The picture, and the sound when it is served apart: each a fetch into
    // one file, whichever kind of stream it is.
    final (fetchVideo, fetchAudio) = switch (source) {
      HlsSource(:final videoPlaylistUrl, :final audioPlaylistUrl) => (
        _trackFetch(
          (into, onProgress, isCancelled) => _hlsFetcher(
            videoPlaylistUrl,
            into,
            onProgress: onProgress,
            isCancelled: isCancelled,
          ),
        ),
        audioPlaylistUrl == null
            ? null
            : _trackFetch(
                (into, onProgress, isCancelled) => _hlsFetcher(
                  audioPlaylistUrl,
                  into,
                  onProgress: onProgress,
                  isCancelled: isCancelled,
                ),
              ),
      ),
      DashSource(:final manifestUrl, :final videoId, :final audioId) => (
        _trackFetch(
          (into, onProgress, isCancelled) => _dashFetcher(
            manifestUrl,
            videoId,
            into,
            onProgress: onProgress,
            isCancelled: isCancelled,
          ),
        ),
        audioId == null
            ? null
            : _trackFetch(
                (into, onProgress, isCancelled) => _dashFetcher(
                  manifestUrl,
                  audioId,
                  into,
                  onProgress: onProgress,
                  isCancelled: isCancelled,
                ),
              ),
      ),
    };

    final videoFile = File('${workspace.path}/video.stream');
    final audioFile = fetchAudio == null
        ? null
        : File('${workspace.path}/audio.stream');
    final videoShare = audioFile == null ? 1.0 : _streamVideoShare;
    bool stopped() => task.status != DownloadStatus.downloading;
    final clock = Stopwatch()..start();
    void report(double fraction, int received) {
      if (stopped()) return;
      // Averaged over the whole fetch: segments are reported whole, as each
      // one lands, so the rate between two reports swings between nothing
      // and a burst.
      final seconds = clock.elapsedMilliseconds / 1000;
      task
        ..receivedBytes = received
        ..downloadSpeed = seconds > 0 ? received / seconds : 0
        ..progress = (fraction * _mergeFetchShare).clamp(0.0, _mergeFetchShare);
      task.notifyProgressChanged();
    }

    // Picture and sound come down side by side: the sound no longer waits
    // for the last picture segment. A failure in either stops the other.
    var videoFraction = 0.0, videoBytes = 0;
    var audioFraction = 0.0, audioBytes = 0;
    void reportBoth() => report(
      videoFraction * videoShare + audioFraction * (1 - videoShare),
      videoBytes + audioBytes,
    );
    await _fetchSideBySide(stopped, [
      (isCancelled) => fetchVideo(videoFile, (fraction, received) {
        videoFraction = fraction;
        videoBytes = received;
        reportBoth();
      }, isCancelled),
      if (audioFile != null)
        (isCancelled) => fetchAudio!(audioFile, (fraction, received) {
          audioFraction = fraction;
          audioBytes = received;
          reportBoth();
        }, isCancelled),
    ]);
    if (stopped()) {
      throw const SlideshowException(SlideshowFailureKind.cancelled);
    }
    task.downloadSpeed = 0;
    try {
      // Segments that hold both picture and sound are one file read twice,
      // once for each track - and may hold no sound at all. A stream of sound
      // alone has no picture, and is nothing without its sound.
      return await _slideshowRenderer.mux(
        videoPath: videoFile.path,
        audioPath: (audioFile ?? videoFile).path,
        audioOptional: audioFile == null && !task.isAudioOnly,
        audioOnly: task.isAudioOnly,
        outputPath: outputPath,
        renderId: task.id,
        onProgress: (fraction) => _reportRenderProgress(
          task,
          _mergeFetchShare + fraction * (1 - _mergeFetchShare),
        ),
      );
    } on SlideshowException catch (error) {
      if (error.kind != SlideshowFailureKind.encodeFailed) rethrow;
      throw SlideshowException(
        SlideshowFailureKind.streamUnreadable,
        detail: error.detail,
      );
    }
  }

  // Only names the shape, so the two kinds of stream above read alike.
  static _TrackFetch _trackFetch(_TrackFetch fetch) => fetch;

  /// Runs [fetches] at the same time. When one fails, the others are told to
  /// stop through their cancel check; all of them have ended before the first
  /// failure is rethrown, so none still writes into the workspace.
  static Future<void> _fetchSideBySide(
    bool Function() stopped,
    List<Future<void> Function(bool Function() isCancelled)> fetches,
  ) async {
    Object? failure;
    StackTrace? failureTrace;
    bool cancelled() => failure != null || stopped();
    await Future.wait([
      for (final fetch in fetches)
        fetch(cancelled).catchError((Object error, StackTrace trace) {
          failure ??= error;
          failureTrace ??= trace;
        }),
    ]);
    final error = failure;
    if (error != null) Error.throwWithStackTrace(error, failureTrace!);
  }

  void _reportRenderProgress(DownloadTask task, double fraction) {
    // Only while it is still running: a cancel already moved the task on, and
    // a late event would drag its bar back up.
    if (task.status != DownloadStatus.downloading) return;
    task.progress = fraction;
    task.notifyProgressChanged();
  }

  /// Mirrors the download services' naming so a rendered file sits alongside
  /// fetched ones rather than standing out in the folder. Sound joined from a
  /// stream keeps its own format; everything else rendered is an MP4.
  String _slideshowFileName(DownloadTask task) =>
      downloadFileName(task, extension: task.isAudioOnly ? null : 'mp4');

  String _slideshowFailureText(Object error, AppLocalizations l10n) {
    if (error is SlideshowException) {
      return switch (error.kind) {
        SlideshowFailureKind.outOfSpace => l10n.slideshowOutOfSpace,
        SlideshowFailureKind.fetchFailed => l10n.downloadFailed,
        SlideshowFailureKind.streamLive => l10n.streamLive,
        SlideshowFailureKind.streamProtected => l10n.streamProtected,
        SlideshowFailureKind.streamUnreadable => l10n.streamUnreadable,
        _ => l10n.slideshowRenderFailed,
      };
    }
    return l10n.slideshowRenderFailed;
  }

  Future<void> _executeQueued(_QueuedDownload queued) =>
      _executeDownload(queued.task, l10n: queued.l10n, options: queued.options);

  Future<void> _executeDownload(
    DownloadTask task, {
    required AppLocalizations l10n,
    DownloadOptions options = const DownloadOptions(),
  }) => _keepingAlive(
    l10n,
    () => _runDownload(task, l10n: l10n, options: options),
  );

  Future<void> _runDownload(
    DownloadTask task, {
    required AppLocalizations l10n,
    DownloadOptions options = const DownloadOptions(),
  }) async {
    await _downloadService.startDownload(
      task: task,
      l10n: l10n,
      autoSaveToGallery: options.autoSaveToGallery && !task.heldForTrim,
      onProgress: (changedTask, _, _, _, _) =>
          changedTask.notifyProgressChanged(),
      onComplete: (_, _) {
        // A download about to be converted is not finished yet: announcing
        // it here would show it as done for the moment before it goes back
        // to converting.
        if (!_wantsMp3(task)) notifyListeners();
      },
      onError: (_, _) {
        notifyListeners();
      },
    );
    if (task.status == DownloadStatus.completed && _wantsMp3(task)) {
      await _convertToMp3(task, l10n);
    }
    await _tagAudio(task);
    await _saveLyrics(task, l10n);
    await _saveSubtitles(task, l10n);
    if (options.autoSaveToGallery) await _autoSaveAudio(task);
    final localPath = task.filePath;
    if (task.status == DownloadStatus.completed &&
        task.isSavedToGallery &&
        localPath != null) {
      task.galleryUri = await _fileActions.galleryUri(
        localPath,
        isImage: task.isImage,
        isAudio: task.isAudioOnly,
      );
      // The download saved the video to the gallery itself; its subtitles
      // follow it there before the app's own copy may be removed.
      await _copySubtitlesToLibrary(task);
      // Only remove the app-local copy when Android returned a durable
      // MediaStore URI. This keeps Open/Share functional and avoids data loss
      // on platforms where Gallery cannot be addressed directly.
      if (options.removeCacheAfterGallery) {
        await _removeLocalCopyAfterGallery(task, l10n);
      }
      _lyricsInLibrary.remove(task.id);
      _subtitlesInLibrary.remove(task.id);
    }
    // Covers the pause / cancel paths, which finish without a callback.
    notifyListeners();
    await _saveHistory(
      receipt: task.status == DownloadStatus.completed ? task : null,
    );
  }

  /// Removes [task]'s app copy, with the lyrics and subtitles beside it, once
  /// the file is in the gallery.
  ///
  /// Only when Android returned a durable MediaStore URI: that keeps Open and
  /// Share working and avoids data loss where the gallery cannot be addressed
  /// directly.
  Future<void> _removeLocalCopyAfterGallery(
    DownloadTask task,
    AppLocalizations l10n,
  ) async {
    final localPath = task.filePath;
    if (localPath == null || task.galleryUri == null) return;
    await _fileActions.delete(localPath);
    if (await _deleteLyricsBeside(task, localPath) &&
        !_lyricsInLibrary.contains(task.id) &&
        _isLyricsNote(task.errorMessage, l10n)) {
      // The lyrics never reached the library and went with this copy.
      task.errorMessage = null;
    }
    if (await _deleteSubtitlesBeside(task, localPath) &&
        !_subtitlesInLibrary.contains(task.id) &&
        task.errorMessage == l10n.subtitlesSaved) {
      // Likewise for the subtitles.
      task.errorMessage = null;
    }
    task.filePath = null;
  }

  /// Adds a finished audio download to the device's Music library.
  ///
  /// Audio is saved here rather than by the download itself, as a video is,
  /// because the file that should reach the library is the one left after an
  /// MP3 conversion, not the one that was fetched. Best effort: the download
  /// is whole in the app either way, and Save stays on offer.
  Future<void> _autoSaveAudio(DownloadTask task) async {
    if (!task.isAudioOnly ||
        task.status != DownloadStatus.completed ||
        task.isSavedToGallery) {
      return;
    }
    await saveToGalleryManually(task).catchError((_) => false);
  }

  /// Writes the title, uploader and cover into a finished audio download, so
  /// music players show them.
  ///
  /// Runs after any MP3 conversion and before the Music library gets its
  /// copy, so the copy there carries them. Best effort: a file that cannot be
  /// tagged stays exactly as it was downloaded, with no note on the task.
  Future<void> _tagAudio(DownloadTask task) async {
    final path = task.filePath;
    if (!tagAudioFiles ||
        !_audioTagger.isSupported ||
        !task.isAudioOnly ||
        task.status != DownloadStatus.completed ||
        path == null) {
      return;
    }
    try {
      final tagged = await _audioTagger.tag(
        path,
        AudioTagRequest(
          title: task.title,
          artist: task.author,
          coverUrl: task.thumbnailUrl,
        ),
        // Removed or replaced while the cover was fetched: the file is not
        // to be brought back.
        stillWanted: () =>
            task.status == DownloadStatus.completed &&
            task.filePath == path &&
            _tasks.contains(task),
      );
      if (!tagged) return;
      final size = await File(path).length();
      task
        ..totalBytes = size
        ..receivedBytes = size;
    } catch (error) {
      // The download is whole either way; a tag is never worth failing it.
      debugPrint('Audio not tagged: $error');
    }
  }

  /// Looks up lyrics for a finished audio download and writes them beside
  /// its file as an `.lrc`, when Save lyrics is on.
  ///
  /// Best effort: the lookup has a short time limit, nothing here fails or
  /// holds back the download, and a track without lyrics is left as it was.
  /// A note says the lyrics were saved, unless the task already has one.
  Future<void> _saveLyrics(DownloadTask task, AppLocalizations l10n) async {
    final audioPath = task.filePath;
    if (!saveLyrics ||
        !task.isAudioOnly ||
        task.status != DownloadStatus.completed ||
        audioPath == null) {
      return;
    }
    try {
      final seconds = task.durationSeconds;
      final query = LyricsQuery.forDownload(
        title: task.title,
        author: task.author,
        duration: seconds == null ? null : Duration(seconds: seconds),
      );
      if (query == null) return;
      final lyrics = await _lyrics.find(query);
      // Removed or replaced while the lookup ran: the file is not there.
      if (lyrics == null ||
          task.status != DownloadStatus.completed ||
          task.filePath != audioPath ||
          !_tasks.contains(task)) {
        return;
      }
      await writeLyricsBeside(audioPath, lyrics);
      task.errorMessage ??= lyrics.synced
          ? l10n.lyricsSaved
          : l10n.lyricsSavedPlain;
    } catch (error) {
      debugPrint('Lyrics not saved: $error');
    }
  }

  bool _isLyricsNote(String? note, AppLocalizations l10n) =>
      note != null &&
      (note == l10n.lyricsSaved || note == l10n.lyricsSavedPlain);

  /// Removes the lyrics file beside an audio download's local copy. Returns
  /// whether there was one.
  Future<bool> _deleteLyricsBeside(DownloadTask task, String audioPath) async {
    if (!task.isAudioOnly) return false;
    try {
      final file = File(lyricsPathFor(audioPath));
      if (!await file.exists()) return false;
      await file.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Puts the lyrics file of an audio download beside its copy in the Music
  /// library, so music players find it there as well.
  ///
  /// Only while Save lyrics is on: with it off, saving works exactly as
  /// before, with no extra look at the disk.
  Future<void> _copyLyricsToLibrary(DownloadTask task) async {
    final audioPath = task.filePath;
    final audioUri = task.galleryUri;
    if (!saveLyrics ||
        !task.isAudioOnly ||
        audioPath == null ||
        audioUri == null) {
      return;
    }
    try {
      final lyricsPath = lyricsPathFor(audioPath);
      if (!await File(lyricsPath).exists()) return;
      final saved = await _storageService.saveLyricsToLibrary(
        lyricsPath,
        audioUri: audioUri,
      );
      if (saved) _lyricsInLibrary.add(task.id);
    } catch (error) {
      debugPrint('Lyrics not added to the library: $error');
    }
  }

  /// Fetches a finished video download's subtitles, when its source has
  /// some, and writes them beside its file as an `.srt`, when Save subtitles
  /// is on.
  ///
  /// Best effort, like lyrics: nothing here fails or holds back the download,
  /// and a video without subtitles is left as it was.
  Future<void> _saveSubtitles(DownloadTask task, AppLocalizations l10n) async {
    final videoPath = task.filePath;
    if (!saveSubtitles ||
        task.kind != MediaKind.video ||
        task.status != DownloadStatus.completed ||
        videoPath == null ||
        task.originalUrl.isEmpty) {
      return;
    }
    try {
      final subtitles = await _extractorRegistry.subtitlesFor(
        task.originalUrl,
        languageCode: l10n.localeName,
      );
      // Removed or replaced while the lookup ran: the file is not there.
      if (subtitles == null ||
          task.status != DownloadStatus.completed ||
          task.filePath != videoPath ||
          !_tasks.contains(task)) {
        return;
      }
      final written = await writeSubtitlesBeside(videoPath, subtitles);
      if (written != null) task.errorMessage ??= l10n.subtitlesSaved;
    } catch (error) {
      debugPrint('Subtitles not saved: $error');
    }
  }

  /// Removes the subtitles file beside a video download's local copy.
  /// Returns whether there was one.
  Future<bool> _deleteSubtitlesBeside(
    DownloadTask task,
    String videoPath,
  ) async {
    if (task.kind != MediaKind.video) return false;
    try {
      final file = File(subtitlesPathFor(videoPath));
      if (!await file.exists()) return false;
      await file.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Puts the subtitles file of a video download beside its copy in the
  /// gallery, so video players find it there as well.
  ///
  /// Only while Save subtitles is on: with it off, saving works exactly as
  /// before, with no extra look at the disk.
  Future<void> _copySubtitlesToLibrary(DownloadTask task) async {
    final videoPath = task.filePath;
    final videoUri = task.galleryUri;
    if (!saveSubtitles ||
        task.kind != MediaKind.video ||
        videoPath == null ||
        videoUri == null) {
      return;
    }
    try {
      final subtitlesPath = subtitlesPathFor(videoPath);
      if (!await File(subtitlesPath).exists()) return;
      final saved = await _storageService.saveSubtitlesToLibrary(
        subtitlesPath,
        videoUri: videoUri,
      );
      if (saved) _subtitlesInLibrary.add(task.id);
    } catch (error) {
      debugPrint('Subtitles not added to the gallery: $error');
    }
  }

  bool _wantsMp3(DownloadTask task) =>
      convertAudioToMp3 &&
      _audioConverter.isSupported &&
      task.isAudioOnly &&
      task.filePath != null &&
      task.format.toLowerCase() != 'mp3';

  /// Re-encodes a finished audio download as an MP3 and swaps the file.
  ///
  /// The download is already whole when this runs, so a conversion that
  /// cannot be done never fails it: the file stays as it was fetched and the
  /// task says so. Only a cancel removes it, as it would mid-download.
  Future<void> _convertToMp3(DownloadTask task, AppLocalizations l10n) async {
    final sourcePath = task.filePath!;
    final separator = sourcePath.lastIndexOf(RegExp(r'[/\\]'));
    final outputPath =
        '${sourcePath.substring(0, separator + 1)}'
        '${downloadFileName(task, extension: 'mp3')}';
    task
      ..status = DownloadStatus.downloading
      ..progress = 0
      ..downloadSpeed = 0;
    _mp3Conversions.add(task.id);
    notifyListeners();
    String? note;
    try {
      await _audioConverter.toMp3(
        sourcePath: sourcePath,
        outputPath: outputPath,
        jobId: task.id,
        onProgress: (fraction) => _reportRenderProgress(task, fraction),
      );
      if (task.status != DownloadStatus.cancelled) {
        final size = await File(outputPath).length();
        await _fileActions.delete(sourcePath).catchError((_) {});
        task
          ..filePath = outputPath
          ..format = 'mp3'
          ..totalBytes = size
          ..receivedBytes = size;
      }
    } catch (error) {
      // Whatever went wrong, the fetched file is still there and still plays.
      if (task.status != DownloadStatus.cancelled) {
        note = l10n.mp3ConversionFailed;
        debugPrint('MP3 conversion failed: $error');
      }
    } finally {
      _mp3Conversions.remove(task.id);
    }
    if (task.status == DownloadStatus.cancelled) {
      await _fileActions.delete(sourcePath).catchError((_) {});
      await _fileActions.delete(outputPath).catchError((_) {});
      task
        ..filePath = null
        ..progress = 0;
      return;
    }
    task
      ..status = DownloadStatus.completed
      ..progress = 1
      ..errorMessage = note;
    notifyListeners();
  }

  /// The length of [task]'s video, read from its file.
  Future<Duration> trimDurationOf(DownloadTask task) =>
      _videoTrimmer.durationOf(task.filePath!);

  /// Where a part of [task]'s video asked to start at [start] would start.
  Future<Duration> trimStartFor(DownloadTask task, Duration start) =>
      _videoTrimmer.keyFrameBefore(task.filePath!, start);

  /// Cuts [range] out of [source]'s video, which is [duration] long, into a
  /// download of its own, saved as the settings in [options] say.
  ///
  /// [source] is left as it is, unless [deleteOriginal] is set and
  /// [canDeleteAfterTrim] allows it: then it goes, but only once the part is
  /// there. A cut that fails or is stopped with [cancelTrim] throws a
  /// [VideoTrimException] and leaves neither a file nor an entry behind.
  Future<DownloadTask> trimVideo(
    DownloadTask source, {
    required TrimRange range,
    required Duration duration,
    required AppLocalizations l10n,
    DownloadOptions options = const DownloadOptions(),
    bool deleteOriginal = false,
    void Function(double progress)? onProgress,
  }) async {
    final problem = range.problemIn(duration);
    if (problem != null) {
      throw ArgumentError.value(range, 'range', problem.name);
    }
    return _keepingAlive(l10n, () async {
      final part = await _cutPart(source, range, duration, onProgress);
      _tasks.insert(0, part);
      notifyListeners();
      await _saveHistory(receipt: part);
      if (options.autoSaveToGallery) {
        // Best effort, as for a download: the part is whole in the app.
        await saveToGalleryManually(part).catchError((_) => false);
        if (part.isSavedToGallery && options.removeCacheAfterGallery) {
          await _removeLocalCopyAfterGallery(part, l10n);
          notifyListeners();
          await _saveHistory(receipt: part);
        }
      }
      if (deleteOriginal && canDeleteAfterTrim(source)) {
        await deleteTask(source.id);
      }
      return part;
    });
  }

  Future<DownloadTask> _cutPart(
    DownloadTask source,
    TrimRange range,
    Duration duration,
    void Function(double progress)? onProgress,
  ) async {
    final sourcePath = source.filePath;
    if (sourcePath == null || !_fileActions.exists(sourcePath)) {
      throw const VideoTrimException(VideoTrimFailureKind.sourceMissing);
    }
    final separator = sourcePath.lastIndexOf(RegExp(r'[/\\]'));
    final directory = sourcePath.substring(0, separator);
    final job = _uuid.v4();
    // Under a name that is no video's until it is whole.
    final unfinished = '$directory/$job$trimPartSuffix';
    _trimJob = job;
    try {
      final cut = await _videoTrimmer.trim(
        sourcePath: sourcePath,
        start: range.start,
        // Asked for by name the last frame could be lost: the length is in
        // whole milliseconds, a little less than the video really has.
        end: range.end == duration ? null : range.end,
        outputPath: unfinished,
        jobId: job,
        onProgress: onProgress,
      );
      // Stopped as the last bytes landed: the file is whole, but the user
      // asked not to have it.
      if (_trimJob != job) {
        throw const VideoTrimException(VideoTrimFailureKind.cancelled);
      }
      final size = await File(unfinished).length();
      if (size == 0) {
        throw const VideoTrimException(VideoTrimFailureKind.failed);
      }
      // A part of a part is measured on the video the first was cut from.
      final offset = source.trimStartMs ?? 0;
      final part = DownloadTask(
        id: job,
        videoId: source.videoId,
        title: source.title,
        author: source.author,
        thumbnailUrl: source.thumbnailUrl,
        downloadUrl: source.downloadUrl,
        originalUrl: source.originalUrl,
        platform: source.platform,
        sourceOptionId: source.sourceOptionId,
        qualityLabel: source.qualityLabel,
        format: cut.format,
        durationSeconds: ((range.end - cut.start).inMilliseconds / 1000)
            .round(),
        fileBaseName: trimmedFileBaseName(
          source,
          isTaken: _nameTaken(directory, {cut.format}),
        ),
        trimStartMs: offset + cut.start.inMilliseconds,
        trimEndMs: offset + range.end.inMilliseconds,
        status: DownloadStatus.completed,
        progress: 1,
        totalBytes: size,
        receivedBytes: size,
        completedAt: DateTime.now(),
      );
      // Named and moved without a pause in between, so that nothing else can
      // take the name.
      final path = '$directory/${downloadFileName(part)}';
      File(unfinished).renameSync(path);
      part.filePath = path;
      return part;
    } on FileSystemException catch (error) {
      throw VideoTrimException(
        VideoTrimFailureKind.failed,
        detail: error.message,
      );
    } finally {
      if (_trimJob == job) _trimJob = null;
      // Gone already when the cut went well.
      await _fileActions.delete(unfinished).catchError((_) {});
    }
  }

  /// Stops the cut started by [trimVideo], if one is running.
  Future<void> cancelTrim() async {
    final job = _trimJob;
    if (job == null) return;
    _trimJob = null;
    await _videoTrimmer.cancel(job);
  }

  void cancelTask(String taskId) {
    _queue.removeWhere((queued) => queued.task.id == taskId);
    // A render never entered the queue and the download gateway has never
    // heard of it, so neither line below can stop one. Only the renderer can,
    // and it has to be told before the status is set: the render's own catch
    // reads that status to tell a cancel apart from a failure.
    _stopRender(taskId);
    if (_mp3Conversions.contains(taskId)) {
      unawaited(_audioConverter.cancel(taskId));
    }
    _downloadService.cancelDownload(taskId);
    final task = _findTask(taskId);
    if (task == null) return;
    task.status = DownloadStatus.cancelled;
    task.downloadSpeed = 0.0;
    notifyListeners();
    unawaited(_saveHistory());
  }

  /// Stops a running render or merge, including any stream parts still
  /// arriving outside the app.
  void _stopRender(String taskId) {
    if (!_slideshowRenders.contains(taskId)) return;
    unawaited(_slideshowRenderer.cancel(taskId));
    _streamPairs?.cancelStreamPair(taskId);
  }

  /// Suspends a running download, keeping the bytes already written.
  void pauseTask(String taskId) {
    final task = _findTask(taskId);
    if (task == null || task.status != DownloadStatus.downloading) return;
    if (_downloadService.pauseDownload(taskId)) {
      task.downloadSpeed = 0.0;
      notifyListeners();
    }
  }

  /// Continues a paused download, appending to the partial file when the source
  /// supports byte ranges.
  Future<void> resumeTask(
    DownloadTask task, {
    required AppLocalizations l10n,
    DownloadOptions options = const DownloadOptions(),
  }) async {
    if (task.status != DownloadStatus.paused) return;
    task.status = DownloadStatus.queued;
    task.errorMessage = null;
    notifyListeners();
    _queue.add(_QueuedDownload(task: task, l10n: l10n, options: options));
    await _saveHistory();
  }

  /// Retries a failed or cancelled task.
  ///
  /// Download URLs from YouTube, Facebook and Instagram carry short-lived
  /// signatures, so a stored URL is usually dead by the time a retry happens.
  /// The source link is re-extracted first and only falls back to the stored URL
  /// if that fails.
  Future<void> retryTask(
    DownloadTask task, {
    DownloadOptions options = const DownloadOptions(),
    required AppLocalizations l10n,
  }) async {
    // A part was cut here: fetching its address would bring the whole video.
    if (task.isTrimmed) return;
    // A rendered task has no URL to re-fetch. Re-extracting it hands back the
    // slideshow option, whose downloadUrl is empty by construction, and the
    // queue below would then try to download nothing at all.
    //
    // The remembered source is only a shortcut past that round trip. It cannot
    // be the whole answer: the map lives in memory, while a failed task is
    // persisted and comes back on the next launch, so a retry after a restart
    // has to fall through to re-extraction — see `_retrySlideshow`.
    //
    // A merged YouTube option is the exception to the shortcut: its stream
    // URLs are signed and expire within hours, so it is always re-extracted.
    // So is a stream, whose playlist address is often signed the same way.
    final remembered = _renderOptions[task.id];
    if (remembered != null &&
        remembered.merge == null &&
        remembered.stream == null) {
      await _retryRender(task, remembered, l10n, options);
      return;
    }

    task.status = DownloadStatus.queued;
    task.progress = 0.0;
    task.receivedBytes = 0;
    task.downloadSpeed = 0.0;
    task.errorMessage = null;
    notifyListeners();

    if (task.filePath != null) {
      await _fileActions.delete(task.filePath!);
      await _deleteLyricsBeside(task, task.filePath!);
      await _deleteSubtitlesBeside(task, task.filePath!);
    }

    final refreshedUrl = await _refreshDownloadUrl(task, l10n);

    // Re-extraction is what makes a retry survive a restart: the option comes
    // back with a live source, even though nothing about the stored task could
    // have said how to render it.
    if (refreshedUrl != null && refreshedUrl.needsRendering) {
      _renderOptions[task.id] = refreshedUrl;
      await _retryRender(task, refreshedUrl, l10n, options);
      return;
    }
    if (refreshedUrl == null && remembered != null) {
      // Re-extraction failed; the remembered streams are the only lead left.
      await _retryRender(task, remembered, l10n, options);
      return;
    }

    if (refreshedUrl != null) {
      final index = _tasks.indexWhere((t) => t.id == task.id);
      final refreshed = task.withRefreshedSource(
        downloadUrl: refreshedUrl.downloadUrl,
        headers: refreshedUrl.headers,
        partBytes: refreshedUrl.partBytes,
      );
      if (index != -1) {
        _tasks[index] = refreshed;
        task.dispose();
      }
      notifyListeners();
      _queue.add(
        _QueuedDownload(task: refreshed, l10n: l10n, options: options),
      );
      await _saveHistory();
      return;
    }

    _queue.add(_QueuedDownload(task: task, l10n: l10n, options: options));
    await _saveHistory();
  }

  /// Re-extracts [task]'s source link and returns the option matching the
  /// quality originally chosen, or null when re-extraction is not possible.
  Future<VideoQualityOption?> _refreshDownloadUrl(
    DownloadTask task,
    AppLocalizations l10n,
  ) async {
    if (task.originalUrl.isEmpty) return null;
    try {
      final metadata = await _extractorRegistry.extract(task.originalUrl);
      if (task.sourceOptionId.isNotEmpty) {
        for (final option in metadata.qualities) {
          if (option.id == task.sourceOptionId) return option;
        }
      }
      for (final option in metadata.qualities) {
        if (describeQuality(option.label, l10n) == task.qualityLabel) {
          return option;
        }
      }
      return QualityHelper.bestMatch(
        metadata.qualities,
        task.isAudioOnly ? 'Audio' : task.qualityLabel,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> deleteTask(String taskId, {bool deleteLocalFile = true}) async {
    final index = _tasks.indexWhere((t) => t.id == taskId);
    if (index == -1) return;

    final task = _tasks[index];
    _queue.removeWhere((queued) => queued.task.id == taskId);
    if (task.isActive || task.status == DownloadStatus.paused) {
      _downloadService.cancelDownload(taskId);
    }
    if (_slideshowRenders.contains(taskId)) {
      _stopRender(taskId);
      // Silences the render's progress callbacks, which only report while a
      // task is downloading; the task is disposed below.
      task.status = DownloadStatus.cancelled;
    }
    if (deleteLocalFile && task.filePath != null) {
      await _fileActions.delete(task.filePath!);
      await _deleteLyricsBeside(task, task.filePath!);
      await _deleteSubtitlesBeside(task, task.filePath!);
    }
    _tasks.removeAt(index);
    task.dispose();
    notifyListeners();
    await _saveHistory();
  }

  /// Removes every finished entry, leaving running downloads alone.
  Future<void> clearFinished({bool deleteLocalFiles = false}) async {
    final finished = _tasks.where((t) => t.isDone).toList();
    for (final task in finished) {
      if (deleteLocalFiles && task.filePath != null) {
        await _fileActions.delete(task.filePath!);
        await _deleteLyricsBeside(task, task.filePath!);
        await _deleteSubtitlesBeside(task, task.filePath!);
        await _deleteSubtitlesBeside(task, task.filePath!);
      }
    }
    _tasks.removeWhere((t) => t.isDone);
    for (final task in finished) {
      task.dispose();
    }
    notifyListeners();
    await _saveHistory();
  }

  /// Clears downloaded files and their finished history entries. Active and
  /// paused transfers are deliberately left alone; callers should disable the
  /// action while any transfer is in flight.
  Future<bool> clearDownloadedFiles() async {
    await _historyReady;
    if (hasUnfinishedTasks) return false;
    await _storageService.clearDownloads();
    final finished = _tasks.where((task) => task.isDone).toList();
    _tasks.removeWhere((task) => task.isDone);
    for (final task in finished) {
      task.dispose();
    }
    notifyListeners();
    await _saveHistory();
    return true;
  }

  /// Copies [task]'s file to the gallery, or to the Music library for audio.
  Future<bool> saveToGalleryManually(DownloadTask task) async {
    if (task.filePath == null) return false;
    final success = await _storageService.saveToGallery(
      task.filePath!,
      isAudio: task.isAudioOnly,
      isImage: task.isImage,
    );
    if (success) {
      task.isSavedToGallery = true;
      task.galleryUri = await _fileActions.galleryUri(
        task.filePath!,
        isImage: task.isImage,
        isAudio: task.isAudioOnly,
      );
      await _copyLyricsToLibrary(task);
      await _copySubtitlesToLibrary(task);
      notifyListeners();
      await _saveHistory(receipt: task);
    }
    return success;
  }

  Future<bool> ensureLocalFileAvailable(DownloadTask task) async {
    await _historyReady;
    final filePath = task.filePath;
    if (filePath != null && _fileActions.exists(filePath)) {
      return true;
    }
    await _markLocalFileMissing(task);
    return false;
  }

  Future<FileActionResult> openFile(DownloadTask task) async {
    if (task.galleryUri != null &&
        (task.filePath == null || !_fileActions.exists(task.filePath!))) {
      return _fileActions.openGallery(task.galleryUri!);
    }
    if (!await ensureLocalFileAvailable(task)) {
      return FileActionResult.fileMissing;
    }
    final result = await _fileActions.openLocal(task.filePath!);
    if (result == FileActionResult.fileMissing) {
      await _markLocalFileMissing(task);
    }
    return result;
  }

  Future<FileActionResult> shareFile(DownloadTask task, String message) async {
    if (task.galleryUri != null &&
        (task.filePath == null || !_fileActions.exists(task.filePath!))) {
      return _fileActions.shareGallery(task.galleryUri!, text: message);
    }
    if (!await ensureLocalFileAvailable(task)) {
      return FileActionResult.fileMissing;
    }
    final result = await _fileActions.shareLocal(task.filePath!, text: message);
    if (result == FileActionResult.fileMissing) {
      await _markLocalFileMissing(task);
    }
    return result;
  }

  Future<void> _markLocalFileMissing(DownloadTask task) async {
    final missingPath = task.filePath;
    task
      ..status = DownloadStatus.failed
      ..errorMessage = 'local_file_missing'
      ..filePath = null
      ..downloadSpeed = 0;

    var galleryStillExists = false;
    if (task.isSavedToGallery && missingPath != null) {
      final checked = await _fileActions.galleryExists(
        missingPath,
        isImage: task.isImage,
        isAudio: task.isAudioOnly,
      );
      galleryStillExists = checked ?? true;
      if (checked == false) {
        task.isSavedToGallery = false;
      }
    }
    if (!galleryStillExists) {
      await _historyRepository.removeDownloadReceipts({task.id});
    }
    notifyListeners();
    await _saveHistory();
  }

  Future<void> _sweepTrims(DateTime startedAt) async {
    try {
      final path = await _storageService.getDownloadDirectory();
      if (path == null) return;
      await sweepLeftoverTrims(Directory(path), writtenBefore: startedAt);
    } catch (_) {
      // No folder to look in: nothing was left there either.
    }
  }

  DownloadTask? _findTask(String taskId) {
    for (final task in _tasks) {
      if (task.id == taskId) return task;
    }
    return null;
  }
}

/// A fresh scratch directory under the OS temp directory, one per render, so
/// two runs of the same post cannot read each other's half-written images.
/// Fetches one stream of a merged video to a local file; injectable so tests
/// can stand in for the network.
typedef StreamFetcher =
    Future<void> Function(
      String url,
      File into, {
      void Function(int receivedBytes)? onBytes,
      bool Function()? isCancelled,
    });

Future<void> _defaultStreamFetcher(
  String url,
  File into, {
  void Function(int receivedBytes)? onBytes,
  bool Function()? isCancelled,
}) => fetchStreamToFile(url, into, onBytes: onBytes, isCancelled: isCancelled);

/// Fetches the segments of one playlist of a stream into a local file;
/// injectable so tests can stand in for the network.
typedef HlsFetcher =
    Future<void> Function(
      String playlistUrl,
      File into, {
      void Function(double fraction, int receivedBytes)? onProgress,
      bool Function()? isCancelled,
    });

/// Fetches the segments of one representation of a DASH manifest into a
/// local file; injectable so tests can stand in for the network.
typedef DashFetcher =
    Future<void> Function(
      String manifestUrl,
      String representationId,
      File into, {
      void Function(double fraction, int receivedBytes)? onProgress,
      bool Function()? isCancelled,
    });

Future<void> _defaultDashFetcher(
  String manifestUrl,
  String representationId,
  File into, {
  void Function(double fraction, int receivedBytes)? onProgress,
  bool Function()? isCancelled,
}) => fetchDashToFile(
  manifestUrl,
  representationId,
  into,
  onProgress: onProgress,
  isCancelled: isCancelled,
);

/// One track of a stream fetched into [into].
typedef _TrackFetch =
    Future<void> Function(
      File into,
      void Function(double fraction, int receivedBytes) onProgress,
      bool Function() isCancelled,
    );

Future<void> _defaultHlsFetcher(
  String playlistUrl,
  File into, {
  void Function(double fraction, int receivedBytes)? onProgress,
  bool Function()? isCancelled,
}) => fetchHlsToFile(
  playlistUrl,
  into,
  decryptor: platformHlsDecryptor(),
  onProgress: onProgress,
  isCancelled: isCancelled,
);

const String _workspacePrefix = 'slideshow_';

Future<Directory> _defaultSlideshowWorkspace() async {
  final temp = await getTemporaryDirectory();
  return Directory(
    '${temp.path}/$_workspacePrefix${DateTime.now().microsecondsSinceEpoch}',
  )..createSync(recursive: true);
}

Future<void> _sweepDefaultWorkspaces(DateTime startedAt) async {
  try {
    await sweepLeftoverWorkspaces(
      await getTemporaryDirectory(),
      createdBefore: startedAt,
    );
  } catch (_) {
    // No temp directory to look in, as on Web: nothing was left there either.
  }
}

/// Deletes the scratch directories an earlier run of the app left in [temp].
///
/// A render deletes its own scratch when it ends, but not when the process is
/// ended under it: the images, the two streams of a merge or the segments of
/// a stream then stay behind, hundreds of megabytes that nothing will read
/// again. Nothing made before this run can still be in use, since every
/// render dies with its process; anything made after [createdBefore] is this
/// run's own and is left alone.
Future<int> sweepLeftoverWorkspaces(
  Directory temp, {
  required DateTime createdBefore,
}) async {
  var removed = 0;
  if (!temp.existsSync()) return removed;
  await for (final entry in temp.list(followLinks: false)) {
    if (entry is! Directory) continue;
    final name = entry.uri.pathSegments.lastWhere(
      (segment) => segment.isNotEmpty,
      orElse: () => '',
    );
    if (!name.startsWith(_workspacePrefix)) continue;
    // The name carries the moment the directory was made.
    final made = int.tryParse(name.substring(_workspacePrefix.length));
    if (made == null || made >= createdBefore.microsecondsSinceEpoch) continue;
    try {
      await entry.delete(recursive: true);
      removed++;
    } catch (_) {
      // Locked or already gone; the next launch tries again.
    }
  }
  return removed;
}

/// What a cut writes to until it is whole.
const String trimPartSuffix = '.trim.part';

/// Deletes the unfinished cuts an earlier run of the app left in [directory].
///
/// A cut removes its own file when it ends, but not when the process is ended
/// under it. Anything written after [writtenBefore] is this run's own.
Future<int> sweepLeftoverTrims(
  Directory directory, {
  required DateTime writtenBefore,
}) async {
  var removed = 0;
  if (!directory.existsSync()) return removed;
  await for (final entry in directory.list(followLinks: false)) {
    if (entry is! File || !entry.path.endsWith(trimPartSuffix)) continue;
    try {
      if (!entry.lastModifiedSync().isBefore(writtenBefore)) continue;
      await entry.delete();
      removed++;
    } catch (_) {
      // Locked or already gone; the next launch tries again.
    }
  }
  return removed;
}

class _QueuedDownload {
  const _QueuedDownload({
    required this.task,
    required this.l10n,
    required this.options,
  });

  final DownloadTask task;
  final AppLocalizations l10n;
  final DownloadOptions options;
}
