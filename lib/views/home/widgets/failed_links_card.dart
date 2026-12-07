import 'dart:async';

import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../../../core/theme/platform_style.dart';
import '../../../core/utils/url_helper.dart';
import '../../../l10n/l10n.dart';
import '../../../models/failed_link.dart';
import '../../../providers/analysis_history_provider.dart';

/// Links that could not be read, kept so they can be tried again later
/// instead of being pasted anew or lost.
///
/// Open rather than folded away like the recent links: each entry is
/// something still to be done.
class FailedLinksCard extends StatelessWidget {
  const FailedLinksCard({
    super.key,
    required this.links,
    required this.onRetry,
  });

  final List<FailedLink> links;
  final void Function(String url) onRetry;

  static const _visibleCount = 5;

  @override
  Widget build(BuildContext context) {
    final visible = links.take(_visibleCount).toList();
    final history = context.read<AnalysisHistoryProvider>();
    return Card(
      key: const ValueKey('failed-links-card'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${context.l10n.failedLinks} (${links.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => unawaited(history.clearFailed()),
                  child: Text(context.l10n.clear),
                ),
              ],
            ),
          ),
          for (final link in visible)
            ListTile(
              leading: PlatformIcon(UrlHelper.detectPlatform(link.url)),
              title: Text(
                link.url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: context.l10n.removeFailedLink,
                    onPressed: () => unawaited(history.removeFailed(link.url)),
                  ),
                  IconButton(
                    icon: const Icon(Icons.replay_rounded),
                    tooltip: context.l10n.retry,
                    onPressed: () => onRetry(link.url),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
