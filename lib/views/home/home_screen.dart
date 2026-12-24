import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/media_selection_helper.dart';
import '../../core/utils/url_helper.dart';
import '../../l10n/l10n.dart';
import '../../models/video_metadata.dart';
import '../../providers/download_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/video_extractor_provider.dart';
import '../../providers/analysis_history_provider.dart';
import '../../providers/shared_intent_provider.dart';
import '../../services/slideshow/slideshow_renderer.dart';
import '../../services/trim/video_trimmer.dart';
import '../player/video_player_screen.dart';
import 'widgets/batch_results_card.dart';
import 'widgets/download_feedback.dart';
import 'widgets/failed_links_card.dart';
import 'widgets/media_preview_dialog.dart';
import 'widgets/how_to_guide_card.dart';
import 'widgets/platform_badges.dart';
import 'widgets/recent_links_card.dart';
import 'widgets/url_input_card.dart';
import 'widgets/video_result_card.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onNavigateDownloads;

  /// Passed on to the result card, which uses it to decide whether options
  /// joined on the device are offered. Null means the real one for this
  /// platform; a widget test sets it to stand in for Android.
  final SlideshowRenderer? slideshowRenderer;

  /// Decides whether Trim before saving is offered, in the same way.
  final VideoTrimmer? videoTrimmer;

  const HomeScreen({
    super.key,
    required this.onNavigateDownloads,
    this.slideshowRenderer,
    this.videoTrimmer,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final TextEditingController _urlController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _urlFocusNode = FocusNode();
  bool _handlingSharedIntent = false;

  /// The result Trim before saving was switched on for. Another result starts
  /// with it off again.
  VideoMetadata? _trimFor;

  late final VideoTrimmer _videoTrimmer =
      widget.videoTrimmer ?? createVideoTrimmer();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkClipboardAutoPaste());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _urlController.dispose();
    _scrollController.dispose();
    _urlFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkClipboardAutoPaste());
    }
  }

  Future<void> _checkClipboardAutoPaste() async {
    final settings = context.read<SettingsProvider>();
    if (!settings.autoPasteClipboard) return;
    if (context.read<VideoExtractorProvider>().hasResult) return;

    try {
      final data = await Clipboard.getData('text/plain');
      final text = data?.text ?? '';
      final clean = UrlHelper.extractCleanUrl(text);

      if (UrlHelper.isValidVideoUrl(clean) && clean != _urlController.text) {
        if (mounted) {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.link_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.l10n.clipboardVideoDetected)),
                ],
              ),
              action: SnackBarAction(
                label: context.l10n.pasteAndDownload,
                textColor: AppColors.tiktokAccent,
                onPressed: () {
                  _urlController.text = clean;
                  unawaited(_onAnalyze());
                },
              ),
              duration: const Duration(seconds: 4),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (_) {
      // Ignore clipboard permission errors on browser
    }
  }

  Future<void> _onAnalyze() async {
    final text = _urlController.text.trim();
    final urls = UrlHelper.extractUrls(text);
    if (urls.isNotEmpty) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      FocusScope.of(context).unfocus();
      final preferred = context.read<SettingsProvider>().preferredQuality;
      final extractor = context.read<VideoExtractorProvider>();
      final overLimit = urls.length > VideoExtractorProvider.maximumBatchUrls;
      if (overLimit) _showBatchLimitNotice();
      // A playlist link is one link that stands for many videos, so it takes
      // the batch path even when it is the only thing pasted.
      final isPlaylist = VideoExtractorProvider.isPlaylistLink(urls.first);
      if (urls.length == 1 && !isPlaylist) {
        final history = context.read<AnalysisHistoryProvider>();
        final url = UrlHelper.extractCleanUrl(urls.single);
        final ok = await extractor.analyzeUrl(
          urls.single,
          preferredQuality: preferred,
          l10n: context.l10n,
        );
        if (!mounted) return;
        if (ok && extractor.metadata != null) {
          await history.add(extractor.metadata!);
          // Read under another address than the one pasted, the pasted one
          // still has to leave the list of links to try again.
          await history.removeFailed(url);
        } else if (_failedToRead(extractor, url)) {
          await history.addFailed(url);
        }
      } else {
        final results = await extractor.analyzeUrls(
          urls,
          preferredQuality: preferred,
          l10n: context.l10n,
        );
        if (!mounted) return;
        // Only the playlist's own length can still be news here: too many
        // pasted links were already announced before the analysis began.
        if (extractor.batchTruncated && !overLimit) _showBatchLimitNotice();
        final history = context.read<AnalysisHistoryProvider>();
        for (final result in results) {
          if (result.metadata != null) {
            await history.add(result.metadata!);
            await history.removeFailed(result.url);
          } else if (result.error != null) {
            await history.addFailed(result.url);
          }
        }
      }
    }
  }

  /// Whether the analysis of [url] that just returned failed on its own
  /// account: not a newer analysis taking over, not text that is no link.
  static bool _failedToRead(VideoExtractorProvider extractor, String url) =>
      !extractor.isAnalyzing &&
      extractor.errorMessage != null &&
      extractor.currentUrl == url &&
      UrlHelper.isValidVideoUrl(url);

  void _retryFailedLink(String url) {
    _urlController.text = url;
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    unawaited(_onAnalyze());
  }

  void _showBatchLimitNotice() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.l10n.batchLimitReached(
            VideoExtractorProvider.maximumBatchUrls,
          ),
        ),
      ),
    );
  }

  void _consumeSharedIntent() {
    if (_handlingSharedIntent) return;
    final shared = context.read<SharedIntentProvider>().consume();
    if (shared == null) return;
    _handlingSharedIntent = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _urlController.text = UrlHelper.extractUrls(shared).join('\n');
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      await _onAnalyze();
      _handlingSharedIntent = false;
    });
  }

  void _onClear() {
    _urlController.clear();
    context.read<VideoExtractorProvider>().clear();
  }

  Future<void> _copyDiagnostics(VideoExtractorProvider extractor) async {
    final packageInfo = await PackageInfo.fromPlatform();
    final duration = extractor.lastAnalysisDuration;
    final analyzedAt = extractor.lastAnalyzedAt;
    await Clipboard.setData(
      ClipboardData(
        text: [
          'Code: ${extractor.diagnosticCode}',
          'URL: ${extractor.currentUrl}',
          'Platform: ${UrlHelper.detectPlatform(extractor.currentUrl).name}',
          'Strategies: ${extractor.attemptedStrategies.join(', ')}',
          if (extractor.suppressedError != null)
            'Earlier error: ${extractor.suppressedError}',
          if (duration != null) 'Duration: ${duration.inMilliseconds}ms',
          if (analyzedAt != null)
            'Analyzed at: ${analyzedAt.toIso8601String()}',
          'App: ${packageInfo.version}+${packageInfo.buildNumber}',
        ].join('\n'),
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.diagnosticsCopied)));
  }

  Future<void> _startNewDownload() async {
    _onClear();

    // Wait for the result card to leave the tree before calculating the new
    // scroll extent, then return to the input and open the keyboard.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (_scrollController.hasClients) {
      await _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
    if (mounted) _urlFocusNode.requestFocus();
  }

  Future<void> _onStartDownload([List<VideoQualityOption>? qualities]) async {
    final extractor = context.read<VideoExtractorProvider>();
    final settings = context.read<SettingsProvider>();
    final meta = extractor.metadata;
    final selected = qualities ?? [extractor.selectedQuality].nonNulls.toList();

    if (meta != null && selected.isNotEmpty) {
      final provider = context.read<DownloadProvider>();
      final existing = await provider.findExistingDownloads(
        metadata: meta,
        qualities: selected,
        l10n: context.l10n,
      );
      if (!mounted) return;
      if (existing.isNotEmpty) {
        final confirmed = await DownloadFeedback.confirmDuplicate(
          context,
          existing.length,
        );
        if (!confirmed || !mounted) return;
      }

      // Decided before starting, not from what starting returns: an option
      // joined on the device never enters the URL queue, so its empty result
      // read as "already downloading" on the very tap that started it.
      if (provider.isInProgress(
        metadata: meta,
        qualities: selected,
        l10n: context.l10n,
      )) {
        DownloadFeedback.showAlreadyInProgress(
          context,
          onViewProgress: widget.onNavigateDownloads,
        );
        return;
      }

      await provider.startNewDownloads(
        metadata: meta,
        qualities: selected,
        l10n: context.l10n,
        options: settings.downloadOptions,
        holdForTrim: identical(_trimFor, meta),
      );
      if (!mounted) return;
      // Fetched and joined downloads alike. Empty only when a join is held
      // back for Wi-Fi and has no task yet, so there is nothing to follow and
      // the plain notice, which closes on its own, stands in.
      final tasks = provider.activeTasksFor(
        metadata: meta,
        qualities: selected,
        l10n: context.l10n,
      );
      if (tasks.isEmpty) {
        DownloadFeedback.showBatchStarted(
          context,
          queued: selected.length,
          onViewProgress: widget.onNavigateDownloads,
        );
        return;
      }

      DownloadFeedback.showStarted(
        context,
        provider: provider,
        tasks: tasks,
        title: meta.title,
        onViewProgress: widget.onNavigateDownloads,
      );
    }
  }

  Future<void> _onStartBatchDownload() async {
    final results = context.read<VideoExtractorProvider>().batchResults.where(
      (result) => result.metadata != null && result.selectedQuality != null,
    );
    final downloads = context.read<DownloadProvider>();
    final settings = context.read<SettingsProvider>();
    final l10n = context.l10n;
    var queued = 0;
    for (final result in results) {
      final metadata = result.metadata!;
      final quality = result.selectedQuality!;
      final existing = await downloads.findExistingDownloads(
        metadata: metadata,
        qualities: [quality],
        l10n: l10n,
      );
      if (existing.isNotEmpty) continue;
      // Counted by what was asked for, not by what entered the URL queue,
      // which leaves out a video joined on the device.
      if (downloads.isInProgress(
        metadata: metadata,
        qualities: [quality],
        l10n: l10n,
      )) {
        continue;
      }
      await downloads.startNewDownloads(
        metadata: metadata,
        qualities: [quality],
        l10n: l10n,
        options: settings.downloadOptions,
      );
      queued++;
    }
    if (!mounted) return;
    DownloadFeedback.showBatchStarted(
      context,
      queued: queued,
      onViewProgress: widget.onNavigateDownloads,
    );
  }

  Future<void> _retryBatchResult(String url) async {
    final extractor = context.read<VideoExtractorProvider>();
    await extractor.retryBatchResult(
      url,
      preferredQuality: context.read<SettingsProvider>().preferredQuality,
      l10n: context.l10n,
    );
    if (!mounted) return;
    final result = extractor.batchResults
        .where((entry) => entry.url == url)
        .firstOrNull;
    if (result?.metadata != null) {
      final history = context.read<AnalysisHistoryProvider>();
      await history.add(result!.metadata!);
      await history.removeFailed(url);
    }
  }

  void _onPreviewMedia() {
    final extractor = context.read<VideoExtractorProvider>();
    final meta = extractor.metadata;
    final quality = extractor.selectedQuality;

    if (meta != null && quality != null) {
      if (quality.isImage) {
        // The whole set goes in, so the reader can swipe on from the one they
        // asked for rather than closing and reopening for each photo.
        final images = meta.qualities
            .where((option) => option.isImage)
            .toList();
        unawaited(
          MediaPreviewDialog.show(
            context,
            images,
            initialIndex: images.indexOf(quality),
          ),
        );
        return;
      }
      // What is previewed is not always what is downloaded: a quality joined
      // on the device has nothing to play yet, so the same video is shown at
      // one that does.
      final videos = MediaSelectionHelper.previewPlaylist(meta.qualities);
      final playable = MediaSelectionHelper.previewOptionFor(
        quality,
        meta.qualities,
      );
      unawaited(
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VideoPlayerScreen(
              title: meta.title,
              videoUrl: playable.previewUrl,
              onDownload: _onStartDownload,
              // One entry per video, not per quality: swiping is for moving
              // between videos, and the same clip at 720p and 1080p is one.
              playlist: videos,
              initialIndex: videos.indexWhere(
                (option) =>
                    MediaSelectionHelper.videoKeyOf(option) ==
                    MediaSelectionHelper.videoKeyOf(quality),
              ),
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final extractor = context.watch<VideoExtractorProvider>();
    final sharedText = context.watch<SharedIntentProvider>().pendingText;
    final historyProvider = context.watch<AnalysisHistoryProvider>();
    final history = historyProvider.entries;
    final failedLinks = historyProvider.failedLinks;
    if (sharedText != null) _consumeSharedIntent();

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _startNewDownload,
          child: SingleChildScrollView(
            key: const ValueKey('home-scroll-view'),
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Header & App Branding
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.accent],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.bolt_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Expanded, or the name and tagline take their natural
                    // width and run off the side of a narrow phone. The
                    // tagline is the longer of the two and varies by locale.
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppConstants.appName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary,
                              letterSpacing: -0.5,
                            ),
                          ),
                          Text(
                            context.l10n.appTagline,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // 2. Supported Platforms Pills Bar
                PlatformBadges(
                  onPlatformTap: (platform) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          context.l10n.platformSupported(platform.displayName),
                        ),
                        duration: const Duration(seconds: 2),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),

                // 3. URL Input Card
                UrlInputCard(
                  controller: _urlController,
                  focusNode: _urlFocusNode,
                  isAnalyzing: extractor.isAnalyzing,
                  onAnalyze: _onAnalyze,
                  onClear: _onClear,
                ),
                const SizedBox(height: 20),

                // 4. Extraction Error Message
                if (extractor.errorMessage != null) ...[
                  Semantics(
                    liveRegion: true,
                    container: true,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.error.withAlpha(25),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.error.withAlpha(80),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                color: AppColors.error,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  extractor.errorMessage!,
                                  style: const TextStyle(
                                    color: AppColors.error,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (extractor.diagnosticCode != null) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () =>
                                    unawaited(_copyDiagnostics(extractor)),
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: Text(context.l10n.copyDiagnostics),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // 5. Video Result Card (if metadata extracted)
                if (extractor.metadata != null) ...[
                  VideoResultCard(
                    metadata: extractor.metadata!,
                    selectedQuality: extractor.selectedQuality,
                    onQualitySelected: extractor.selectQuality,
                    onDownload: _onStartDownload,
                    onPreview: _onPreviewMedia,
                    slideshowRenderer: widget.slideshowRenderer,
                    trimBeforeSaving: _videoTrimmer.isSupported
                        ? identical(_trimFor, extractor.metadata)
                        : null,
                    onTrimBeforeSavingChanged: (on) => setState(
                      () => _trimFor = on ? extractor.metadata : null,
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    key: const ValueKey('home-new-download'),
                    onPressed: () => unawaited(_startNewDownload()),
                    icon: const Icon(Icons.add_link_rounded),
                    label: Text(context.l10n.newDownload),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                if (extractor.batchResults.isNotEmpty) ...[
                  BatchResultsCard(
                    results: extractor.batchResults,
                    onRetry: (url) => unawaited(_retryBatchResult(url)),
                    onQueueAll: () => unawaited(_onStartBatchDownload()),
                  ),
                  const SizedBox(height: 20),
                ],

                // Above the guide: these are errands still open.
                if (failedLinks.isNotEmpty) ...[
                  FailedLinksCard(
                    links: failedLinks,
                    onRetry: _retryFailedLink,
                  ),
                  const SizedBox(height: 20),
                ],

                // 6. How-to Guide Cards (Shown when no result)
                if (extractor.metadata == null && !extractor.isAnalyzing) ...[
                  const HowToGuideCard(),
                  const SizedBox(height: 20),
                ],
                if (history.isNotEmpty) ...[
                  RecentLinksCard(
                    entries: history,
                    onReplay: (url) {
                      _urlController.text = url;
                      unawaited(_onAnalyze());
                    },
                  ),
                  const SizedBox(height: 20),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
