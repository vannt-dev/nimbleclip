// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get appTagline => 'Tải video và âm thanh HD nhanh chóng';

  @override
  String get navHome => 'Trang chủ';

  @override
  String get navDownloads => 'Tải về';

  @override
  String get navSettings => 'Cài đặt';

  @override
  String get clipboardVideoDetected =>
      'Đã phát hiện liên kết video trong clipboard!';

  @override
  String get pasteAndDownload => 'Dán & Tải';

  @override
  String downloadStarted(String title, String quality) {
    return 'Đang tải: $title ($quality)';
  }

  @override
  String get duplicateDownloadTitle => 'Nội dung đã được tải';

  @override
  String duplicateDownloadMessage(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Có $count file đã được tải. Bạn có muốn tải lại không?',
      one: 'File này đã được tải. Bạn có muốn tải lại không?',
    );
    return '$_temp0';
  }

  @override
  String get downloadAgain => 'Tải lại';

  @override
  String get downloadAlreadyInProgress => 'File này đang được tải xuống.';

  @override
  String get viewProgress => 'Xem tiến trình';

  @override
  String platformSupported(String platform) {
    return 'Hỗ trợ tải video chất lượng cao từ $platform!';
  }

  @override
  String get quickGuide => 'Hướng dẫn nhanh';

  @override
  String get guideCopyTitle => 'Sao chép liên kết';

  @override
  String get guideCopyDescription =>
      'Mở YouTube, TikTok, Facebook, Threads hoặc X và chọn Sao chép liên kết.';

  @override
  String get guidePasteTitle => 'Dán liên kết vào NimbleClip';

  @override
  String get guidePasteDescription => 'Nhấn Dán hoặc nhập URL vào ô phía trên.';

  @override
  String get guideDownloadTitle => 'Chọn chất lượng và tải về';

  @override
  String get guideDownloadDescription =>
      'Xem trước rồi tải định dạng video hoặc âm thanh đang có.';

  @override
  String get clipboardPasted => 'Đã dán liên kết từ clipboard!';

  @override
  String get pasteVideoLink => 'Dán liên kết';

  @override
  String get clear => 'Xóa';

  @override
  String get paste => 'Dán';

  @override
  String get analyzeAndDownload => 'Phân tích & Tải';

  @override
  String videoOptions(int count) {
    return 'Video ($count)';
  }

  @override
  String imageOptions(int count) {
    return 'Ảnh ($count)';
  }

  @override
  String imageLabel(int index) {
    return 'Ảnh $index';
  }

  @override
  String videoLabel(int index) {
    return 'Video $index';
  }

  @override
  String audioOptions(int count) {
    return 'Âm thanh ($count)';
  }

  @override
  String get selectDownloadQuality => 'Chọn chất lượng tải về:';

  @override
  String get selectImages => 'Chọn ảnh:';

  @override
  String get selectVideos => 'Chọn video:';

  @override
  String get selectAll => 'Chọn tất cả';

  @override
  String get deselectAll => 'Bỏ chọn tất cả';

  @override
  String downloadSelected(int count) {
    return 'Tải xuống ($count)';
  }

  @override
  String batchDownloadStarted(int count) {
    return 'Đang tải $count file nội dung đã chọn.';
  }

  @override
  String batchResults(int count) {
    return 'Liên kết đã phân tích ($count)';
  }

  @override
  String get convertAudioToMp3 => 'Lưu âm thanh dạng MP3';

  @override
  String get convertAudioToMp3Description =>
      'Âm thanh tải về ở định dạng khác (M4A, WebM) được chuyển sang MP3 ngay trên máy';

  @override
  String get mp3ConversionFailed =>
      'Không chuyển được sang MP3 — giữ nguyên định dạng gốc';

  @override
  String get saveLyrics => 'Lưu lời bài hát';

  @override
  String get saveLyricsDescription =>
      'Lưu tệp lời bài hát .lrc cạnh tệp âm thanh đã tải. Tên bài hát được gửi tới lrclib.net';

  @override
  String get lyricsSaved => 'Đã lưu lời bài hát vào tệp .lrc';

  @override
  String get lyricsSavedPlain =>
      'Đã lưu lời bài hát vào tệp .lrc, không kèm thời gian';

  @override
  String get quickShareDownload => 'Tải nhanh từ menu chia sẻ';

  @override
  String get quickShareDownloadDescription =>
      'Thêm mục Tải nhanh vào menu chia sẻ: liên kết được chia sẻ sẽ tải ngay theo chất lượng ưu tiên mà không cần mở ứng dụng';

  @override
  String quickDownloadStarted(String title) {
    return 'Đang tải $title';
  }

  @override
  String quickDownloadSaved(String title) {
    return 'Đã tải xong $title';
  }

  @override
  String quickDownloadFailed(String title) {
    return 'Tải thất bại: $title';
  }

  @override
  String quickDownloadUnreadable(String reason) {
    return 'Không tải được liên kết này: $reason';
  }

  @override
  String get quickDownloadNoLink =>
      'Nội dung được chia sẻ không có liên kết để tải';

  @override
  String get quickDownloadPlaylist => 'Mở NimbleClip để tải danh sách phát';

  @override
  String quickDownloadAlreadySaved(String title) {
    return 'Đã tải trước đó: $title';
  }

  @override
  String quickDownloadAlreadyRunning(String title) {
    return 'Đang tải rồi: $title';
  }

  @override
  String quickDownloadWaitingForWifi(String title) {
    return '$title sẽ được tải khi có Wi-Fi';
  }

  @override
  String get saveSubtitles => 'Lưu phụ đề';

  @override
  String get saveSubtitlesDescription =>
      'Lưu tệp phụ đề .srt cạnh video đã tải nếu video có phụ đề, ví dụ video YouTube';

  @override
  String get subtitlesSaved => 'Đã lưu phụ đề vào tệp .srt';

  @override
  String get keepAliveTitle => 'NimbleClip đang tải';

  @override
  String get keepAliveText =>
      'Việc tải vẫn được hoàn tất khi ứng dụng chạy nền';

  @override
  String get wifiOnlyDownloads => 'Chỉ tải qua Wi-Fi';

  @override
  String get wifiOnlyDownloadsDescription =>
      'Khi dùng dữ liệu di động, lượt tải sẽ chờ và tự bắt đầu khi có Wi-Fi';

  @override
  String downloadsAwaitingWifi(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lượt tải đang chờ Wi-Fi',
    );
    return '$_temp0';
  }

  @override
  String batchLimitReached(int count) {
    return 'Chỉ $count liên kết đầu tiên được phân tích.';
  }

  @override
  String queueAll(int count) {
    return 'Thêm tất cả vào hàng đợi ($count)';
  }

  @override
  String get recentLinks => 'Liên kết gần đây';

  @override
  String get failedLinks => 'Liên kết bị lỗi';

  @override
  String get removeFailedLink => 'Xóa khỏi danh sách';

  @override
  String get copyDiagnostics => 'Sao chép chẩn đoán';

  @override
  String get diagnosticsCopied => 'Đã sao chép thông tin chẩn đoán';

  @override
  String get preview => 'Xem trước';

  @override
  String get downloadNow => 'Tải về ngay';

  @override
  String get downloadsTitle => 'Quản lý tải về';

  @override
  String get clearFinished => 'Xóa các mục đã xong';

  @override
  String tabAll(int count) {
    return 'Tất cả ($count)';
  }

  @override
  String get tabDownloading => 'Đang tải';

  @override
  String tabDownloaded(int count) {
    return 'Đã tải ($count)';
  }

  @override
  String get confirmDeleteTitle => 'Xóa mục tải về';

  @override
  String confirmDeleteMessage(String title) {
    return 'Bạn có chắc muốn xóa “$title”?';
  }

  @override
  String get cancel => 'Hủy';

  @override
  String get delete => 'Xóa';

  @override
  String get videoDeleted => 'Đã xóa video.';

  @override
  String get clearFinishedTitle => 'Xóa các mục đã xong';

  @override
  String get clearFinishedMessage =>
      'Xóa toàn bộ mục đã tải xong, thất bại và đã hủy khỏi danh sách? File đã tải vẫn được giữ trên thiết bị.';

  @override
  String get noActiveDownloads => 'Không có tiến trình tải nào';

  @override
  String get noActiveDownloadsDescription =>
      'Các nội dung đang tải sẽ xuất hiện tại đây.';

  @override
  String get noCompletedDownloads => 'Chưa có video nào đã tải';

  @override
  String get noCompletedDownloadsDescription =>
      'Dán liên kết để bắt đầu tải về.';

  @override
  String get emptyDownloadList => 'Danh sách tải về đang trống';

  @override
  String get emptyDownloadListDescription => 'Bạn chưa tải video nào.';

  @override
  String get newDownload => 'Tải video mới';

  @override
  String get savedToGallery => 'Đã lưu video vào thư viện!';

  @override
  String get gallerySaveFailed =>
      'Không thể lưu vào thư viện. Vui lòng kiểm tra quyền ứng dụng.';

  @override
  String get savedToMusicLibrary => 'Đã lưu âm thanh vào thư viện Nhạc!';

  @override
  String get musicLibrarySaveFailed =>
      'Không thể lưu vào thư viện Nhạc. Vui lòng kiểm tra quyền ứng dụng.';

  @override
  String get resumeDownload => 'Tiếp tục tải';

  @override
  String get pauseDownload => 'Tạm dừng';

  @override
  String get cancelDownload => 'Hủy tải';

  @override
  String get paused => 'Đã tạm dừng';

  @override
  String get downloadFailed => 'Tải xuống thất bại';

  @override
  String get downloadInterrupted =>
      'Tải bị gián đoạn khi ứng dụng đóng. Hãy thử lại.';

  @override
  String get networkTimeout =>
      'Hết thời gian chờ mạng. Hãy kiểm tra kết nối và thử lại.';

  @override
  String get serverConnectionFailed => 'Không kết nối được tới máy chủ.';

  @override
  String downloadLinkExpired(int code) {
    return 'Liên kết tải đã hết hạn ($code). Hãy phân tích lại video.';
  }

  @override
  String serverError(String code) {
    return 'Máy chủ trả về lỗi $code.';
  }

  @override
  String get unknownNetworkError => 'Lỗi mạng không xác định.';

  @override
  String get invalidDownloadedMedia =>
      'Máy chủ trả về file media không hợp lệ hoặc không được hỗ trợ.';

  @override
  String get retry => 'Thử lại';

  @override
  String get browserDownloadStarted =>
      'Đã chuyển sang trình tải xuống của trình duyệt.';

  @override
  String get view => 'Xem';

  @override
  String get saved => 'Đã lưu';

  @override
  String get saveToGallery => 'Lưu Album';

  @override
  String get saveToMusicLibrary => 'Lưu Nhạc';

  @override
  String get share => 'Chia sẻ';

  @override
  String shareFromNimbleClip(String title) {
    return 'Tải bằng NimbleClip: $title';
  }

  @override
  String get trim => 'Cắt';

  @override
  String get trimBeforeSaving => 'Cắt trước khi lưu';

  @override
  String get trimBeforeSavingDescription =>
      'Tải cả video trước nhưng chưa lưu vào thư viện. Sau đó nhấn Cắt ở mục Tải về và chọn phần muốn lưu.';

  @override
  String get heldForTrimNote =>
      'Chưa lưu vào thư viện. Nhấn Cắt để lưu một phần, hoặc Lưu Album để giữ cả video.';

  @override
  String get trimTitle => 'Cắt video';

  @override
  String get trimStart => 'Bắt đầu';

  @override
  String get trimEnd => 'Kết thúc';

  @override
  String get trimEarlier => 'Sớm hơn một giây';

  @override
  String get trimLater => 'Muộn hơn một giây';

  @override
  String trimLength(String length) {
    return 'Độ dài: $length';
  }

  @override
  String get trimKeyFrameNote =>
      'Hình và tiếng được giữ nguyên, không giảm chất lượng. Điểm bắt đầu có thể lùi về khung hình chính gần nhất, điểm kết thúc có thể muộn hơn tối đa nửa giây.';

  @override
  String trimRealStart(String time) {
    return 'Phần này sẽ bắt đầu từ $time.';
  }

  @override
  String get trimDeleteOriginal => 'Xóa video đầy đủ sau khi cắt';

  @override
  String get trimDeleteOriginalDescription =>
      'Video này chỉ có trong NimbleClip, chưa có trong thư viện.';

  @override
  String get trimOriginalKept => 'Video đầy đủ trong thư viện được giữ nguyên.';

  @override
  String get trimSave => 'Lưu phần này';

  @override
  String get trimming => 'Đang cắt...';

  @override
  String get trimFailed =>
      'Không cắt được video này. Video đầy đủ vẫn nguyên vẹn.';

  @override
  String get trimOutOfSpace =>
      'Không đủ dung lượng trống để lưu phần này. Video đầy đủ vẫn nguyên vẹn.';

  @override
  String get trimUnreadable => 'Không thể cắt video này.';

  @override
  String get trimVideoTooShort => 'Video này quá ngắn để cắt.';

  @override
  String get trimSavedToGallery => 'Đã lưu video đã cắt vào thư viện!';

  @override
  String get trimSavedInApp =>
      'Video đã cắt nằm trong mục Tải về. Nhấn Lưu Album để thêm vào thư viện.';

  @override
  String trimmedRange(String start, String end) {
    return 'Đã cắt: $start - $end';
  }

  @override
  String get openWith => 'Mở bằng';

  @override
  String get localFileMissing =>
      'Không tìm thấy file đã tải. File có thể đã bị xóa.';

  @override
  String get noAppForFile =>
      'Không có ứng dụng nào trên thiết bị có thể mở loại file này.';

  @override
  String get fileOpenFailed => 'Không thể mở file này.';

  @override
  String get fileShareFailed => 'Không thể chia sẻ file này.';

  @override
  String get noVideoSource => 'Không có nguồn video để phát.';

  @override
  String videoPlaybackError(String error) {
    return 'Lỗi phát video: $error';
  }

  @override
  String get downloadThisVideo => 'Tải video này';

  @override
  String get settingsTitle => 'Cài đặt';

  @override
  String get languageSection => 'Ngôn ngữ';

  @override
  String get languageSystem => 'Theo ngôn ngữ thiết bị';

  @override
  String get languageEnglish => 'Tiếng Anh';

  @override
  String get languageVietnamese => 'Tiếng Việt';

  @override
  String get appearanceSection => 'Giao diện';

  @override
  String get themeDark => 'Tối';

  @override
  String get themeLight => 'Sáng';

  @override
  String get themeSystem => 'Theo hệ thống';

  @override
  String get qualitySection => 'Chất lượng video ưu tiên';

  @override
  String get qualityHighestTitle => 'Cao nhất (1080p / 2K / 4K)';

  @override
  String get qualityHighestDescription =>
      'Tự động chọn độ phân giải sắc nét nhất hiện có';

  @override
  String get quality720Title => 'HD (720p)';

  @override
  String get quality720Description => 'Cân bằng giữa chất lượng và dung lượng';

  @override
  String get quality480Title => 'Tiết kiệm dữ liệu (480p SD)';

  @override
  String get quality480Description =>
      'File nhỏ hơn và tải nhanh hơn trên mạng di động';

  @override
  String get quality360Title => 'Tiết kiệm tối đa (360p)';

  @override
  String get quality360Description => 'Chọn file video nhỏ nhất hiện có';

  @override
  String get qualityAudioTitle => 'Chỉ tải âm thanh (MP3/M4A)';

  @override
  String get qualityAudioDescription =>
      'Tự động chọn định dạng âm thanh hiện có';

  @override
  String get downloadStorageSection => 'Tải về & Lưu trữ';

  @override
  String get autoSaveGallery => 'Tự động lưu vào thư viện';

  @override
  String get autoSaveGalleryDescription =>
      'Thêm video và ảnh vào thư viện, âm thanh vào thư viện Nhạc sau khi tải xong';

  @override
  String get removeCacheAfterGallery => 'Xóa bản lưu tạm sau khi lưu';

  @override
  String get removeCacheAfterGalleryDescription =>
      'Tránh tốn dung lượng gấp đôi; bản trong Thư viện vẫn được giữ';

  @override
  String get saveFolder => 'Thư mục lưu';

  @override
  String get saveFolderDefault =>
      'Mặc định: Pictures, Movies và Music/NimbleClip';

  @override
  String saveFolderCustom(String name) {
    return 'Pictures/$name, Movies/$name và Music/$name';
  }

  @override
  String get saveFolderHint => 'Tên thư mục, để trống để dùng mặc định';

  @override
  String get saveFolderNote =>
      'File đã lưu vẫn nằm trong Thư viện và thư viện Nhạc, trong thư mục có tên này. File lưu trước đó giữ nguyên chỗ cũ.';

  @override
  String get saveFolderInvalidCharacters =>
      'Tên thư mục không được chứa /  : * ? \" < > |';

  @override
  String get saveFolderStartsWithDot =>
      'Tên thư mục không được bắt đầu bằng dấu chấm';

  @override
  String saveFolderTooLong(int max) {
    return 'Tối đa $max ký tự';
  }

  @override
  String get saveFolderSave => 'Lưu';

  @override
  String get fileNameTemplate => 'Tên file';

  @override
  String get fileNameTemplateDefault => 'Mặc định: tên trang và một mã ngắn';

  @override
  String fileNameTemplateHint(String example) {
    return 'Ví dụ $example';
  }

  @override
  String fileNameTemplateFields(
    String title,
    String uploader,
    String platform,
    String id,
    String date,
  ) {
    return '$title tiêu đề, $uploader người đăng, $platform trang, $id mã bài, $date ngày tải';
  }

  @override
  String get fileNameTemplatePreview => 'Xem trước';

  @override
  String get fileNameTemplateNote =>
      'Để trống để dùng tên mặc định. Chỉ áp dụng cho lượt tải mới: file đã lưu giữ nguyên tên. Tên đã dùng sẽ được thêm (2), (3)...';

  @override
  String get fileNameTemplateInvalidCharacters =>
      'Tên file không được chứa / \\ : * ? \" < > |';

  @override
  String fileNameTemplateUnknownPlaceholder(String placeholder) {
    return 'Không có trường $placeholder';
  }

  @override
  String get allowExternalServices => 'Cho phép dịch vụ trích xuất bên ngoài';

  @override
  String get allowExternalServicesDescription =>
      'Cần cho TikTok, X và một số bài Facebook hoặc Instagram. URL bài công khai có thể được gửi tới các dịch vụ này.';

  @override
  String get concurrentDownloads => 'Số lượt tải đồng thời';

  @override
  String get concurrentDownloadsDescription =>
      'Tải nhiều có thể nhanh hơn nhưng dùng thêm mạng và pin';

  @override
  String get autoDetectClipboard => 'Tự động nhận diện liên kết clipboard';

  @override
  String get autoDetectClipboardDescription =>
      'Kiểm tra liên kết video khi mở ứng dụng';

  @override
  String get downloadedMediaSize => 'Bản lưu trong NimbleClip';

  @override
  String get localCopiesGalleryNotCounted =>
      'Không tính các file đã lưu vào thư viện';

  @override
  String get clearCacheTitle => 'Xóa các bản lưu trong NimbleClip?';

  @override
  String get clearCacheMessage =>
      'Xóa các file NimbleClip giữ trong thư mục riêng, kể cả âm thanh, và xóa các lượt tải đã xong khỏi danh sách. File đã lưu vào thư viện vẫn được giữ.';

  @override
  String get deleteAll => 'Xóa tất cả';

  @override
  String get cacheCleared =>
      'Đã xóa các bản lưu. File trong thư viện vẫn được giữ.';

  @override
  String get cleanUp => 'Dọn dẹp';

  @override
  String get aboutSection => 'Thông tin ứng dụng';

  @override
  String get version => 'Phiên bản';

  @override
  String get openSourceLicences => 'Giấy phép mã nguồn mở';

  @override
  String get supportedPlatforms => 'Nền tảng hỗ trợ';

  @override
  String get supportedPlatformsDescription =>
      'YouTube, TikTok, Facebook, Instagram, X và liên kết trực tiếp';

  @override
  String get githubSource => 'Mã nguồn GitHub';

  @override
  String get invalidLink =>
      'Hãy nhập một liên kết video http hoặc https hợp lệ.';

  @override
  String get noDownloadStreams =>
      'Không tìm thấy luồng tải nào cho liên kết này.';

  @override
  String get youtubeInvalidId =>
      'Không tìm thấy Video ID YouTube hợp lệ trong liên kết.';

  @override
  String videoAndAudioLabel(String quality) {
    return '$quality (Video + Âm thanh)';
  }

  @override
  String audioM4aLabel(int kbps) {
    return 'Âm thanh M4A ($kbps kbps)';
  }

  @override
  String videoBitrateLabel(String quality, int kbps) {
    return '$quality ($kbps kbps)';
  }

  @override
  String youtubeLoadFailed(String error) {
    return 'Không tải được trang YouTube: $error';
  }

  @override
  String get youtubeNoPlayerData =>
      'YouTube không trả về dữ liệu trình phát. Video có thể ở chế độ riêng tư hoặc bị giới hạn độ tuổi.';

  @override
  String youtubeInvalidData(String error) {
    return 'Dữ liệu YouTube không hợp lệ: $error';
  }

  @override
  String youtubePlaybackRejected(String reason) {
    return 'YouTube từ chối phát video này: $reason';
  }

  @override
  String get youtubeCipherUnsupported =>
      'Video sử dụng luồng có chữ ký bảo vệ mà bản Web không giải mã được. Hãy dùng ứng dụng Android, iOS hoặc Desktop.';

  @override
  String get youtubeNoStreams =>
      'Không tìm thấy luồng tải nào cho video YouTube này.';

  @override
  String get youtubePlaylistUnavailable =>
      'Không tìm thấy video nào trong danh sách phát YouTube này. Danh sách có thể ở chế độ riêng tư, đã bị xoá hoặc đang trống.';

  @override
  String get youtubeTemporarilyUnavailable =>
      'YouTube đang tạm từ chối yêu cầu từ mạng này. Hãy thử lại sau, hoặc đổi giữa Wi-Fi và dữ liệu di động.';

  @override
  String get xInvalidPost =>
      'Không tìm thấy ID bài đăng trong liên kết X / Twitter. Hãy dùng link dạng x.com/<tài khoản>/status/<id>.';

  @override
  String get xNoVideo =>
      'Bài đăng không có video tải được hoặc tài khoản đang được bảo vệ.';

  @override
  String get threadsInvalidPost =>
      'Không nhận diện được link Threads. Hãy dùng link bài đăng dạng threads.com/@<tài khoản>/post/<id>.';

  @override
  String get threadsNoMedia =>
      'Không tìm thấy ảnh hay video trong bài Threads này. Bài có thể chỉ có chữ, ở chế độ riêng tư, hoặc đã bị xoá.';

  @override
  String get soundcloudNotATrack =>
      'Link SoundCloud này không phải một bài nhạc hay một danh sách phát. Hãy mở bài nhạc hoặc danh sách phát rồi sao chép link của nó.';

  @override
  String get soundcloudSetUnavailable =>
      'Không tìm thấy bài nào trong danh sách phát SoundCloud này. Danh sách có thể ở chế độ riêng tư, đã bị xoá hoặc đang trống.';

  @override
  String get soundcloudUnavailable =>
      'SoundCloud không cung cấp bản đầy đủ của bài này. Bài có thể chỉ cho nghe thử nếu không trả phí, hoặc không khả dụng ở nước bạn.';

  @override
  String get pinterestNoMedia =>
      'Không tìm thấy ảnh hay video trong ghim này. Ghim có thể ở chế độ riêng tư hoặc đã bị xoá.';

  @override
  String get flickrInvalidLink =>
      'Không nhận diện được link Flickr. Hãy dùng link của một ảnh, một video hoặc một album.';

  @override
  String get flickrUnavailable =>
      'Flickr không cung cấp ảnh này. Ảnh có thể ở chế độ riêng tư hoặc đã bị xoá.';

  @override
  String get flickrAlbumUnavailable =>
      'Flickr không cung cấp album này. Album có thể ở chế độ riêng tư, đã bị xoá hoặc đang trống.';

  @override
  String get flickrDownloadDisabled =>
      'Chủ ảnh đã tắt tính năng tải xuống cho những ảnh này trên Flickr.';

  @override
  String get originalMp4 => 'MP4 (Chất lượng gốc)';

  @override
  String get animatedGif => 'GIF (ảnh động)';

  @override
  String xPostBy(String handle) {
    return 'Bài đăng của @$handle';
  }

  @override
  String tiktokServiceStatus(int status) {
    return 'Dịch vụ TikTok trả về mã $status. Hãy thử lại sau ít phút.';
  }

  @override
  String tiktokConnectionFailed(String error) {
    return 'Không kết nối được dịch vụ TikTok: $error';
  }

  @override
  String get tiktokInvalidData =>
      'Không đọc được dữ liệu video TikTok. Liên kết có thể đã bị xóa hoặc chuyển sang riêng tư.';

  @override
  String get noWatermark => 'Không logo';

  @override
  String get withWatermark => 'Có logo TikTok';

  @override
  String get originalSound => 'Nhạc gốc';

  @override
  String audioMp3Label(String title) {
    return 'Âm thanh MP3 ($title)';
  }

  @override
  String get tiktokNoStreams =>
      'TikTok không trả về luồng tải nào cho video này.';

  @override
  String get instagramInvalidPost =>
      'Không nhận diện được link Instagram. Hãy dùng link bài đăng, reel, story hoặc highlight.';

  @override
  String get instagramLoginRequired =>
      'Instagram yêu cầu đăng nhập để xem bài đăng này. Chỉ Reels và video công khai mới tải được.';

  @override
  String linkAccessFailed(String error) {
    return 'Không truy cập được liên kết: $error';
  }

  @override
  String get directMediaLink => 'Liên kết media trực tiếp';

  @override
  String get originalAudio => 'Âm thanh (Gốc)';

  @override
  String get originalVideo => 'Video (Gốc)';

  @override
  String get genericNoVideo =>
      'Không tìm thấy video, âm thanh hay ảnh tại liên kết này. Hãy kiểm tra URL hoặc dán liên kết trực tiếp tới file.';

  @override
  String get genericStreamOnly =>
      'Trang này phát video dạng luồng mà ở đây chưa tải về được.';

  @override
  String get streamLive =>
      'Đây là luồng phát trực tiếp. Có thể tải về sau khi buổi phát kết thúc.';

  @override
  String get streamProtected => 'Luồng này được mã hoá nên không tải về được.';

  @override
  String get streamUnreadable =>
      'Đã tải xong luồng, nhưng thiết bị này không ghép được nó thành file video.';

  @override
  String get embeddedVideo => 'Video nhúng (Web)';

  @override
  String get facebookNoVideo =>
      'Không lấy được nội dung từ bài Facebook này. Hãy đảm bảo bài viết ở chế độ công khai; bài riêng tư và nhóm kín cần đăng nhập.';

  @override
  String get facebookAgeRestricted =>
      'Facebook giới hạn bài này cho người trên 18 tuổi và chỉ trả nội dung cho tài khoản đã đăng nhập. Bài vẫn có thể đang công khai mà vẫn bị giữ lại, nên chế độ hiển thị không phải là nguyên nhân.';

  @override
  String get highQuality720 => 'HD 720p (Chất lượng cao)';

  @override
  String get standardQuality480 => 'SD 480p (Tiêu chuẩn)';

  @override
  String get invalidVideoUrl =>
      'Vui lòng nhập URL video hợp lệ sử dụng http hoặc https.';

  @override
  String get unableToAnalyze => 'Không thể phân tích liên kết này.';

  @override
  String slideshowLabel(int count) {
    return 'Video từ ảnh ($count ảnh)';
  }

  @override
  String get externalServicesDisabled =>
      'Dịch vụ trích xuất bên ngoài đang bị tắt trong Cài đặt. Hãy bật để tải bài này.';

  @override
  String get galleryMayBeIncomplete =>
      'Chỉ đọc được ảnh bìa. Bật dịch vụ bên ngoài trong Cài đặt để tìm nốt những ảnh còn lại.';

  @override
  String get galleryCheckUnavailable =>
      'Chỉ đọc được ảnh bìa, và dịch vụ liệt kê các ảnh còn lại không phản hồi. Bài này có thể còn ảnh khác.';

  @override
  String get gallerySomePhotosMissing =>
      'Bài này còn nhiều ảnh hơn số ảnh ở đây. Facebook chỉ hiện những ảnh đầu khi chưa đăng nhập.';

  @override
  String get galleryAlbumPartlyListed =>
      'Album này còn nhiều hơn số ảnh ở đây. Album dài chỉ được liệt kê những ảnh đầu, còn video trong album cần link riêng của nó.';

  @override
  String get copyLink => 'Sao chép liên kết';

  @override
  String get linkCopied => 'Đã sao chép liên kết';

  @override
  String get slideshowMusicUnavailable =>
      'Không thêm được nhạc, nên video từ ảnh này không có tiếng.';

  @override
  String get slideshowRenderFailed =>
      'Không dựng được video từ ảnh trên thiết bị này.';

  @override
  String get slideshowOutOfSpace =>
      'Không đủ dung lượng trống để dựng video từ ảnh này.';

  @override
  String get searchDownloadsHint => 'Tìm theo tiêu đề';

  @override
  String get clearSearch => 'Xóa tìm kiếm';

  @override
  String get filterAllTypes => 'Tất cả';

  @override
  String get filterVideo => 'Video';

  @override
  String get filterAudio => 'Âm thanh';

  @override
  String get filterImages => 'Ảnh';

  @override
  String get noMatchingDownloads => 'Không có mục nào khớp';

  @override
  String get noMatchingDownloadsDescription =>
      'Thử từ khóa khác hoặc loại khác.';

  @override
  String get clearFilters => 'Xóa bộ lọc';

  @override
  String get copyCaption => 'Sao chép chú thích';

  @override
  String get captionCopied => 'Đã sao chép chú thích';

  @override
  String get tagAudioFiles => 'Thêm tên bài, nghệ sĩ và ảnh bìa vào âm thanh';

  @override
  String get tagAudioFilesDescription =>
      'Ghi vào tệp MP3 và M4A đã tải để trình phát nhạc hiển thị';
}
