import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/platform_file.dart';
import '../../l10n/l10n.dart';
import '../../models/download_task.dart';
import '../../providers/download_provider.dart';
import '../../providers/settings_provider.dart';
import '../player/video_player_screen.dart';
import '../trim/trim_screen.dart';
import 'download_filter.dart';
import 'widgets/active_download_card.dart';
import 'widgets/completed_download_card.dart';

class DownloadsScreen extends StatefulWidget {
  final VoidCallback onNavigateHome;

  const DownloadsScreen({super.key, required this.onNavigateHome});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen>
    with SingleTickerProviderStateMixin {
  /// How long typing has to pause before the list is filtered again.
  static const _searchDebounce = Duration(milliseconds: 250);

  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchTimer;
  DownloadFilter _filter = const DownloadFilter();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    _searchTimer?.cancel();
    _searchTimer = Timer(_searchDebounce, () {
      if (!mounted) return;
      setState(() => _filter = _filter.copyWith(query: text));
    });
  }

  void _clearSearch() {
    _searchTimer?.cancel();
    _searchController.clear();
    setState(() => _filter = _filter.copyWith(query: ''));
  }

  void _clearFilters() {
    _searchTimer?.cancel();
    _searchController.clear();
    setState(() => _filter = const DownloadFilter());
  }

  Future<void> _openMedia(BuildContext context, DownloadTask task) async {
    final provider = context.read<DownloadProvider>();
    if (task.galleryUri != null &&
        (task.filePath == null ||
            !PlatformFileHelper.fileExists(task.filePath!))) {
      final result = await provider.openFile(task);
      if (context.mounted) _showFileActionResult(context, result);
      return;
    }
    if (!await provider.ensureLocalFileAvailable(task)) {
      if (context.mounted) {
        _showFileActionResult(context, FileActionResult.fileMissing);
      }
      return;
    }
    if (!context.mounted) return;
    if (task.isImage) {
      final result = await provider.openFile(task);
      if (context.mounted) _showFileActionResult(context, result);
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            VideoPlayerScreen(title: task.title, localFilePath: task.filePath),
      ),
    );
  }

  void _showFileActionResult(
    BuildContext context,
    FileActionResult result, {
    bool sharing = false,
  }) {
    if (result == FileActionResult.success) return;
    final message = switch (result) {
      FileActionResult.fileMissing => context.l10n.localFileMissing,
      FileActionResult.unsupported => context.l10n.noAppForFile,
      FileActionResult.failed =>
        sharing ? context.l10n.fileShareFailed : context.l10n.fileOpenFailed,
      FileActionResult.success => '',
    };
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _openExternal(BuildContext context, DownloadTask task) async {
    final result = await context.read<DownloadProvider>().openFile(task);
    if (context.mounted) _showFileActionResult(context, result);
  }

  Future<void> _shareMedia(BuildContext context, DownloadTask task) async {
    final result = await context.read<DownloadProvider>().shareFile(
      task,
      context.l10n.shareFromNimbleClip(task.title),
    );
    if (context.mounted) {
      _showFileActionResult(context, result, sharing: true);
    }
  }

  /// Runs on the screen's own context, not on the card's: the card is gone
  /// when the whole video was deleted along the way.
  Future<void> _openTrim(DownloadTask task) async {
    final path = task.filePath;
    if (path == null || !PlatformFileHelper.fileExists(path)) {
      _showFileActionResult(context, FileActionResult.fileMissing);
      return;
    }
    final part = await Navigator.push<DownloadTask>(
      context,
      MaterialPageRoute(builder: (_) => TrimScreen(task: task)),
    );
    if (part == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            part.isSavedToGallery
                ? context.l10n.trimSavedToGallery
                : context.l10n.trimSavedInApp,
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _confirmDelete(BuildContext context, DownloadTask task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.confirmDeleteTitle),
        content: Text(
          context.l10n.confirmDeleteMessage(
            Formatters.quotedTitle(task.title, longest: 80),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<DownloadProvider>().deleteTask(task.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.videoDeleted),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// Card used for anything still in flight, including paused tasks — they are
  /// not finished, so they belong with the running downloads rather than in the
  /// completed list.
  Widget _activeCard(BuildContext context, DownloadTask task) {
    final provider = context.read<DownloadProvider>();
    final settings = context.read<SettingsProvider>();
    return ActiveDownloadCard(
      // Tasks are inserted at the top of the list, so without a stable identity
      // Flutter reuses each element for a different task on every insert.
      key: ValueKey('download-${task.id}'),
      task: task,
      onCancel: () => provider.cancelTask(task.id),
      onPause: kIsWeb ? null : () => provider.pauseTask(task.id),
      onResume: kIsWeb
          ? null
          : () => provider.resumeTask(
              task,
              l10n: context.l10n,
              options: settings.downloadOptions,
            ),
    );
  }

  Future<void> _confirmClearFinished(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.l10n.clearFinishedTitle),
        content: Text(context.l10n.clearFinishedMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.l10n.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<DownloadProvider>().clearFinished();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final downloadProv = context.watch<DownloadProvider>();

    final allUnfiltered = downloadProv.allTasks;
    final activeUnfiltered = [
      ...downloadProv.activeTasks,
      ...downloadProv.pausedTasks,
    ];
    final completedUnfiltered = downloadProv.completedTasks;
    final all = _filter.apply(allUnfiltered);
    final active = _filter.apply(activeUnfiltered);
    final completed = _filter.apply(completedUnfiltered);
    final hasFinished = downloadProv.hasFinishedTasks;
    // A filter left on after the list was cleared still shows, so it can be
    // switched off again.
    final showSearch = allUnfiltered.isNotEmpty || _filter.isActive;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.downloadsTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.playlist_remove_rounded),
            tooltip: context.l10n.clearFinished,
            onPressed: hasFinished
                ? () => _confirmClearFinished(context)
                : null,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          labelColor: isDark ? Colors.white : AppColors.primary,
          unselectedLabelColor: isDark
              ? AppColors.darkTextSecondary
              : AppColors.lightTextSecondary,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
          tabs: [
            Tab(text: context.l10n.tabAll(all.length)),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Flexible: with the count beside it the label is a fraction
                  // of a pixel wider than a third of a narrow screen.
                  Flexible(
                    child: Text(
                      context.l10n.tabDownloading,
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                    ),
                  ),
                  if (active.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${active.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(text: context.l10n.tabDownloaded(completed.length)),
          ],
        ),
      ),
      body: Column(
        children: [
          if (showSearch) _buildSearchBar(context),
          if (downloadProv.downloadsAwaitingWifi > 0)
            Container(
              key: const Key('awaiting_wifi_banner'),
              width: double.infinity,
              color: AppColors.primary.withValues(alpha: 0.12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.wifi_off_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      context.l10n.downloadsAwaitingWifi(
                        downloadProv.downloadsAwaitingWifi,
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTaskList(
                  context,
                  all,
                  filteredOut: all.isEmpty && allUnfiltered.isNotEmpty,
                ),
                _buildActiveList(
                  context,
                  active,
                  filteredOut: active.isEmpty && activeUnfiltered.isNotEmpty,
                ),
                _buildCompletedList(
                  context,
                  completed,
                  filteredOut:
                      completed.isEmpty && completedUnfiltered.isNotEmpty,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context) {
    final l10n = context.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final types = <(DownloadTypeFilter, String, IconData?)>[
      (DownloadTypeFilter.all, l10n.filterAllTypes, null),
      (DownloadTypeFilter.video, l10n.filterVideo, Icons.movie_outlined),
      (DownloadTypeFilter.audio, l10n.filterAudio, Icons.music_note_outlined),
      (DownloadTypeFilter.image, l10n.filterImages, Icons.image_outlined),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            key: const Key('downloads_search_field'),
            controller: _searchController,
            onChanged: _onSearchChanged,
            textInputAction: TextInputAction.search,
            maxLines: 1,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText: l10n.searchDownloadsHint,
              hintStyle: TextStyle(
                color: isDark
                    ? AppColors.darkTextSecondary.withAlpha(160)
                    : AppColors.lightTextSecondary.withAlpha(160),
                fontSize: 13,
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _searchController,
                builder: (context, value, _) => value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        tooltip: l10n.clearSearch,
                        onPressed: _clearSearch,
                      ),
              ),
            ),
          ),
        ),
        // Edge to edge, so chips that do not fit a narrow screen scroll in
        // from the side instead of being cut at the margin.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final (type, label, icon) in types)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('downloads_type_${type.name}'),
                    label: _ChipLabel(label),
                    avatar: icon == null ? null : Icon(icon, size: 16),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    selected: _filter.type == type,
                    onSelected: (_) =>
                        setState(() => _filter = _filter.copyWith(type: type)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNoMatches(BuildContext context) {
    return _buildEmptyState(
      icon: Icons.search_off_rounded,
      title: context.l10n.noMatchingDownloads,
      subtitle: context.l10n.noMatchingDownloadsDescription,
      actionIcon: Icons.filter_alt_off_rounded,
      actionLabel: context.l10n.clearFilters,
      onAction: _clearFilters,
    );
  }

  Widget _buildActiveList(
    BuildContext context,
    List<DownloadTask> tasks, {
    required bool filteredOut,
  }) {
    if (filteredOut) return _buildNoMatches(context);
    if (tasks.isEmpty) {
      return _buildEmptyState(
        icon: Icons.cloud_download_outlined,
        title: context.l10n.noActiveDownloads,
        subtitle: context.l10n.noActiveDownloadsDescription,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tasks.length,
      itemBuilder: (context, index) => _activeCard(context, tasks[index]),
    );
  }

  Widget _buildCompletedList(
    BuildContext context,
    List<DownloadTask> tasks, {
    required bool filteredOut,
  }) {
    if (filteredOut) return _buildNoMatches(context);
    if (tasks.isEmpty) {
      return _buildEmptyState(
        icon: Icons.check_circle_outline_rounded,
        title: context.l10n.noCompletedDownloads,
        subtitle: context.l10n.noCompletedDownloadsDescription,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        return _completedCard(context, tasks[index]);
      },
    );
  }

  Widget _buildTaskList(
    BuildContext context,
    List<DownloadTask> tasks, {
    required bool filteredOut,
  }) {
    if (filteredOut) return _buildNoMatches(context);
    if (tasks.isEmpty) {
      return _buildEmptyState(
        icon: Icons.video_library_outlined,
        title: context.l10n.emptyDownloadList,
        subtitle: context.l10n.emptyDownloadListDescription,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: tasks.length,
      itemBuilder: (context, index) {
        final task = tasks[index];
        if (task.isActive || task.status == DownloadStatus.paused) {
          return _activeCard(context, task);
        } else {
          return _completedCard(context, task);
        }
      },
    );
  }

  Widget _completedCard(BuildContext context, DownloadTask task) {
    return CompletedDownloadCard(
      key: ValueKey('download-${task.id}'),
      task: task,
      canSaveAudioToLibrary: PlatformFileHelper.canSaveAudioToLibrary,
      onPlay: () => unawaited(_openMedia(context, task)),
      onSaveGallery: () async {
        final saved = await context
            .read<DownloadProvider>()
            .saveToGalleryManually(task);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(switch ((saved, task.isAudioOnly)) {
              (true, false) => context.l10n.savedToGallery,
              (false, false) => context.l10n.gallerySaveFailed,
              (true, true) => context.l10n.savedToMusicLibrary,
              (false, true) => context.l10n.musicLibrarySaveFailed,
            }),
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
      onShare: () => unawaited(_shareMedia(context, task)),
      onOpenExternal: () => unawaited(_openExternal(context, task)),
      onDelete: () => _confirmDelete(context, task),
      // A part was cut here; there is nothing to fetch again.
      onRetry: task.isTrimmed
          ? null
          : () => context.read<DownloadProvider>().retryTask(
              task,
              l10n: context.l10n,
              options: context.read<SettingsProvider>().downloadOptions,
            ),
      onTrim: context.read<DownloadProvider>().canTrim(task)
          ? () => unawaited(_openTrim(task))
          : null,
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    IconData actionIcon = Icons.add_rounded,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkCardElevated
                    : AppColors.lightCardElevated,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 48,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onAction ?? widget.onNavigateHome,
              icon: Icon(actionIcon, size: 18),
              label: Text(actionLabel ?? context.l10n.newDownload),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The text of a chip, made anew when a font arrives.
///
/// The app's font loads after the first frame, and this screen is laid out in
/// that frame, behind the home screen. A chip in a row that scrolls is as wide
/// as its label measured without laying it out, and Flutter keeps that measure
/// when the fonts change (seen in 3.47): the ends of the labels were cut.
class _ChipLabel extends StatefulWidget {
  const _ChipLabel(this.text);

  final String text;

  @override
  State<_ChipLabel> createState() => _ChipLabelState();
}

class _ChipLabelState extends State<_ChipLabel> {
  Key _measured = UniqueKey();

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_measureAgain);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_measureAgain);
    super.dispose();
  }

  void _measureAgain() => setState(() => _measured = UniqueKey());

  @override
  Widget build(BuildContext context) => Text(widget.text, key: _measured);
}
