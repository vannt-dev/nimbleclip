/// A link that could not be read, kept so it can be tried again later.
///
/// Only the link and when it failed: the reason is shown when it happens, and
/// may well be different on the next try.
class FailedLink {
  const FailedLink({required this.url, required this.failedAt});

  final String url;
  final DateTime failedAt;

  Map<String, dynamic> toJson() => {
    'url': url,
    'failedAt': failedAt.toIso8601String(),
  };

  /// Null for an entry that has no link.
  static FailedLink? fromJson(Map<String, dynamic> json) {
    final url = json['url'];
    if (url is! String || url.isEmpty) return null;
    return FailedLink(
      url: url,
      failedAt:
          DateTime.tryParse(json['failedAt']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}
