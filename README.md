# NimbleClip

[![CI](https://github.com/vannt-dev/nimbleclip/actions/workflows/ci.yml/badge.svg)](https://github.com/vannt-dev/nimbleclip/actions/workflows/ci.yml)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)](https://flutter.dev/)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart)](https://dart.dev/)
[![Downloads](https://img.shields.io/github/downloads/vannt-dev/nimbleclip/total)](https://github.com/vannt-dev/nimbleclip/releases)
[![Official vannt-dev build](https://vannt-dev.github.io/badges/official.svg)](https://vannt-dev.github.io/official.html)

**Save clips. Keep moments.**

NimbleClip is a Flutter application for discovering and downloading publicly
available video, audio, and image posts from popular social platforms. It provides a
single, polished interface for link detection, quality selection, download
management, local playback, and gallery export.

> NimbleClip is intended for content you own, content in the public domain, or
> content you are authorized to download. You are responsible for complying
> with the source platform's terms and applicable copyright laws.

Official builds are listed at [vannt-dev.github.io/official.html](https://vannt-dev.github.io/official.html);
anything else is not published by vannt-dev.
The APK signing certificate fingerprints are listed there too.

## How it works

NimbleClip reads the links you give it, you pick what to keep, and the downloads run in one queue.

```mermaid
flowchart LR
  subgraph analyze ["Analyze"]
    direction TB
    link["Links to<br/>public posts<br/>YouTube, TikTok,<br/>Instagram, …<br/>pasted or shared,<br/>up to 20 at once"]
    core["Private core<br/>nimbleclip-core"]
    ext["External<br/>extraction services<br/>(can be<br/>turned off)"]
    link --> core
    core <-.->|"some links"| ext
  end
  subgraph download ["Download"]
    direction LR
    queue["Download queue<br/>1 to 5 at a time,<br/>runs in background<br/>on Android, iOS"]
    gallery["Device gallery<br/>videos and images;<br/>Music library<br/>audio, on Android"]
    screen["Downloads screen<br/>play, open, share"]
    queue --> gallery
    queue --> screen
  end
  analyze -->|"video, audio, image<br/>options: you pick<br/>quality or items"| download
```

## Features

- Detects supported links pasted from the clipboard.
- Accepts links shared directly from other apps on Android and iOS, and
  registers an Android Direct Share target so it appears in the top row of the
  share sheet.
- Can download a shared link without opening the app on Android (Settings →
  **Quick download from the share menu**, off by default): it adds a
  **Quick download** entry to the share menu, which downloads the link at the
  preferred quality and reports with short messages while the app the link
  came from stays on screen.
- Analyzes multiple pasted/shared links in one pass, queues their best media
  options together, and keeps the latest 20 analyzed links locally.
- Keeps links that could not be read (pasted, in a batch, or shared to Quick
  download) under **Failed links** on the home screen, up to 10, each with a
  **Retry** and a remove button. A link leaves the list once it is read. A
  download that fails stays in Downloads with its own Retry, as before.
- Limits batch analysis to 20 links with three concurrent extractors, while
  allowing per-link quality selection, retry, and cancellation.
- Expands a YouTube playlist link, or a SoundCloud playlist or album link,
  into its videos or tracks and analyzes them as a batch: the first 20 in the
  playlist's order, with a notice when the playlist holds more.
- Parses large posts on a background isolate, so the interface keeps responding
  while a link whose page embeds megabytes of inline data is analyzed.
- Extracts available video, audio, and image options before downloading.
- Copies a post's caption from the result card (the copy button beside the
  title): the caption, or the title when the post has none. The button is
  hidden when the post has no text.
- Shows carousel thumbnails in a lazy full-screen picker, with preview,
  select-all, and multi-image download for supported Facebook, Instagram,
  Threads, TikTok, and X posts.
- Offers the same picker for a post carrying several videos, so they can be
  told apart by thumbnail, played before choosing, and downloaded together or
  left out individually. The grid builds only the cells on screen, so a story
  highlight holding a hundred clips costs no more to open than one holding
  ten.
- Renders a TikTok photo post into a single MP4 on the device, images in
  order with the post's music, so it can be shared as a video rather than as a
  folder of pictures. Android only for now: the encode runs on the platform's
  own codecs, and the option is hidden everywhere else rather than offered and
  failed.
- Downloads YouTube videos at up to 1080p on Android by fetching the separate
  picture and sound streams and joining them on the device without
  re-encoding. Other platforms offer YouTube's 360p stream, the highest it
  serves with sound.
- Can save audio as MP3 on Android (Settings → **Save audio as MP3**): an
  audio download that arrives as M4A or WebM is converted on the device once
  it is whole, with the bundled LAME encoder, at a bitrate chosen from the
  source's own. If the conversion cannot be done the download is kept in its
  original format. The switch is hidden on platforms without the encoder.
- Trims a video before saving, on Android: with **Trim before saving** on, the
  video is downloaded in full but kept out of the gallery. **Trim** in
  Downloads then opens a start and end picker with a preview, and only the
  part you pick is saved. Finished videos still in the app have the same
  button. Nothing is encoded again, so no quality is lost and it takes
  seconds; in return the start may move back to the nearest key frame, and
  the screen shows where the part will really start. Subtitles are not cut
  along with the video.
- Can save subtitles beside downloaded videos (Settings → **Save subtitles**,
  off by default): when a YouTube video that has subtitles finishes
  downloading, they are written as an `.srt` file with the video file's name,
  in the app's language when the video has it, written subtitles before
  automatic ones. On Android the `.srt` also goes beside the video in the
  gallery, where video players look for it. Best effort: a video without
  subtitles downloads as before. Not in the Web build.
- Can save lyrics beside downloaded audio (Settings → **Save lyrics**, off by
  default): when an audio download finishes, its lyrics are looked up on
  [LRCLIB](https://lrclib.net), a free open lyrics catalogue, and written as
  an `.lrc` file with the audio file's name, timed lines when LRCLIB has them
  and plain text otherwise. On Android the `.lrc` also goes beside the track
  in the Music library, where music players look for it. The lookup is best
  effort: a track without lyrics, or a service that does not answer within a
  few seconds, leaves the download as it was. Turning it on sends the title,
  uploader name and length of each audio download to lrclib.net. Not in the
  Web build.
- Writes the title, artist (the uploader) and cover picture into downloaded
  MP3 and M4A audio (Settings → **Add title, artist and cover to audio**, on
  by default), so music players show them. Details the file already carries
  are kept; only missing ones are added. Best effort: a cover that cannot be
  fetched leaves just the text, and a file that cannot be tagged stays as it
  was downloaded. WebM and other formats are left untagged. Not in the Web
  build.
- Uses one shared download queue with a configurable limit of one to five
  concurrent transfers, so separate batches cannot overload the device or
  network.
- Can hold downloads back until the device is on Wi-Fi or a cable (Settings →
  **Download on Wi-Fi only**): queued downloads wait and start by themselves,
  and on Android and iOS the system pauses and resumes running transfers.
- Prevents the same source option from being queued twice while it is already
  downloading, and asks for confirmation before downloading an existing
  completed file again.
- Tracks progress, transfer speed, and downloaded file size per task without
  rebuilding the entire download list.
- Searches the download list by title and narrows it to videos, audio, or
  images. The search ignores case and accents, so `tieng viet` finds
  "Tiếng Việt", and it applies to every tab of the Downloads screen.
- Runs mobile downloads through Android DownloadWorker and iOS URLSession with
  progress notifications, retry, pause, and resume while the app is in the
  background.
- Recovers queued and running native transfers after the app process is
  terminated, then reconnects them to the in-app download history.
- Refreshes expired media URLs before retrying a failed download.
- Names files after the platform and a short id that keeps them apart
  (`tiktok_a474a6364e1b.mp4`), and validates downloaded media from its actual
  file signature. Native video downloads are also opened by the platform
  player once before they are marked complete, preventing an HTML error page or
  broken video from appearing as a successful download.
- Previews remote media and plays downloaded files inside the app. Previews are
  decoded at the size the screen can show, with headroom for zoom, so a
  full-resolution post photo never has to fit in memory at its native size.
- Saves completed videos and images to the device gallery on Android and iOS.
  On Android, audio goes to the Music library in `Music/NimbleClip`, where
  music players and the Files app find it; on iOS, audio stays in NimbleClip's
  download directory.
- Can put saved files in a folder of your choice (Settings → **Save folder**):
  `Pictures/<name>`, `Movies/<name>` and `Music/<name>` on Android, an album of
  that name on iOS. Left empty, files go to the default places; files saved
  before keep their place.
- Can name saved files by a template of your choice (Settings → **File name**),
  such as `{uploader} - {title}`, with a preview of the result. Placeholders:
  `{title}`, `{uploader}`, `{platform}`, `{id}` (the post's id) and `{date}`
  (the day of the download). Characters a file name cannot hold are turned
  into spaces, long names are shortened, and a name already used gets ` (2)`,
  ` (3)`. Left empty, files keep the default names such as
  `youtube_1a2b3c4d5e6f.mp4`; files saved before keep their names.
- Keeps the Android MediaStore URI after Gallery export so media can still be
  opened or shared when the app-local cache copy is removed. Safe cache cleanup
  after Gallery export is enabled by default and can be changed in Settings.
- Opens or shares downloaded files with other installed applications, reports
  missing handlers and operation failures, and reconciles history when a local
  file has been removed outside the app.
- Persists download history and user preferences locally.
- Stores analysis history without expiring signed media URLs and provides
  copyable extraction diagnostics with timing and app-version context.
- Lets users disable external extraction services. Some TikTok and X downloads,
  plus carousel fallbacks for Facebook and Instagram, require these services
  and may send the public post URL to them. Instagram stories and highlights
  depend on them entirely and are unavailable while they are off, because
  Instagram serves no media for those links without a login.
- Supports light, dark, and system themes.
- Supports English and Vietnamese, with automatic device-locale detection and
  a persisted in-app language preference.
- Includes a browser build backed by a local, SSRF-hardened CORS proxy.

## Supported sources

| Source | Supported content |
| --- | --- |
| YouTube | Public videos and available M4A audio streams; a public playlist link (`/playlist?list=…`) stands for its first 20 videos |
| TikTok | Public videos, slideshows/image posts, including watermark-free variants when exposed by the source, and audio |
| Facebook | Public videos, Watch links, Reels, image posts, carousels, mixed-media posts, and story links (these need external services) |
| X / Twitter | Public posts containing images, videos, or mixed media |
| Instagram | Public image/carousel posts, video posts, Reels, mixed-media posts, and story/highlight links (these need external services) |
| Threads | Public posts containing images, videos, carousels mixing the two, or a GIF (saved as MP4 or GIF) |
| Pinterest | A public pin's video or picture, from `pinterest.com`, its country domains and `pin.it` short links. On Android the video is also offered in the other sizes of its stream |
| SoundCloud | On Android, a public track as M4A audio (AAC), or as MP3 with Save audio as MP3 turned on; a public playlist or album link (`/<artist>/sets/…`) stands for its first 20 tracks. Not tracks that only offer a preview without a subscription |
| Flickr | A public photo at its largest size, or a video's MP4 files, from `flickr.com` and `flic.kr` short links; a public album (`/albums/…`, `/sets/…`, `flic.kr/s/…`) as its first 25 photos, videos in it left out. A photo or album whose owner turned downloads off is refused |
| Other links | A direct link to an image, video, or audio file, and pages that declare their media in a standard way: Open Graph or Twitter card tags, `<video>` / `<audio>` elements, or JSON-LD (`VideoObject`, `AudioObject`, `ImageObject`) |

On Android, a video served as an HLS stream (`.m3u8`) or a DASH stream
(`.mpd`) is fetched segment by segment and joined into one MP4, whether the
link is the playlist or a page that names it. That includes an HLS stream
encrypted with a key its playlist names (`AES-128`). A live broadcast, a
stream under a DRM key system, and a DASH manifest cut into several periods
cannot be downloaded and are reported as such.

"Other links" is not a promise that any page works. Outside Android, a page
that only plays a stream is reported as such,
and a page that builds its player in JavaScript declares nothing to find.

Threads includes a post's media in the page only for search-engine crawlers, so
NimbleClip requests Threads posts with a crawler's user agent. If Threads stops
doing that, Threads links stop working until another route is found.

SoundCloud and Flickr links depend on how those sites build their own pages.
When either site changes them, its links can stop working until the app is
updated.

Extraction depends on public endpoints and page formats controlled by third
parties. A platform change, regional restriction, authentication requirement,
DRM protection, or expired signature may prevent a specific link from working.

## Platform support

The repository contains Flutter targets for Android, iOS, Windows, macOS,
Linux, and Web. Native targets provide the complete download workflow. The Web
target has browser-specific limitations and requires the included Node.js
server for cross-origin requests and downloads.

## Languages

- English (`en`)
- Vietnamese (`vi`)
- System default, with English used for unsupported device locales

Translations are maintained as ARB files in `lib/l10n`. Flutter generates the
typed localization API from these resources during dependency resolution and
builds.

## Getting started

### Prerequisites

- [Flutter](https://docs.flutter.dev/get-started/install) on the stable channel
- A platform toolchain for the target you want to run:
  - Android Studio and an Android SDK for Android
  - Xcode on macOS for iOS and macOS
  - Visual Studio with Desktop development with C++ for Windows
  - Windows Developer Mode enabled when building the Windows target, because
    Flutter plugins require symbolic-link support
  - The Flutter Linux desktop prerequisites for Linux
- Node.js 22 or later when running the Web build or server tests

The exact Dart SDK constraint is defined in `pubspec.yaml`.

### Install

The core of the app (`lib/services/extractors`) is a git submodule of a
private repository: the per-site extractors, the HLS and DASH stream code, the
Android encoders (slideshow, stream join, segment cipher, MP3) and the tests
and fixtures that go with them. The rest of the app is in this repository.

**With read access to `vannt-dev/nimbleclip-core`** the clone brings the core
with it:

```bash
git clone --recurse-submodules https://github.com/vannt-dev/nimbleclip.git
cd nimbleclip
flutter pub get
git config core.hooksPath .githooks
```

**Without it**, the repository still builds, with the public core that is
part of it (`lib/services/extractors_public`):

```bash
git clone https://github.com/vannt-dev/nimbleclip.git
cd nimbleclip
dart run tool/use_public_core.dart
flutter pub get
flutter run                      # or: flutter build apk / ios / web
```

The script copies the public core into the empty `lib/services/extractors`.
Git does not look inside a submodule's folder that was never checked out, so
the copy never shows up as a change; run the script again after a pull to pick
up changes. What such a build does and does not do:

- It reads a link to a media file (video, audio, picture) and a page that names
  its media in Open Graph or Twitter Card metadata, and downloads them with
  everything the app has around a download: the queue, pause and resume,
  history, the gallery.
- It does not read YouTube, TikTok, Facebook, Instagram, X, Threads, Pinterest,
  SoundCloud or Flickr: a link to one of them is answered with "no
  downloadable media". Streams (HLS, DASH), slideshows, joined HD video and
  MP3 conversion are part of the full core too; Save audio as MP3 keeps the
  file as it was fetched.
- Android, iOS and Web build the same way. The tests that belong to it are
  `flutter test test/public_core_test.dart`; the rest of `test/` exercises the
  full core and needs it.

The released APK and Web build are made with the full core.

The repository hooks enforce Conventional Commits, run formatting and static
analysis before commits, and run tests plus a release Web build before pushes.
Run `tool/check.sh all` at any time to execute the platform-independent local
gates. On Windows, the all-in-one command below also manages the emulator,
fixture server, and Android integration suite.

### Verify the project

One command runs formatting, static analysis, Flutter and Node tests, a release
Web build, and the Android integration suite. It reuses or starts the configured
emulator and shuts down the temporary fixture server when finished:

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\check_all.ps1
```

Use `-SkipAndroid` for the faster platform-independent gates, or
`-SkipWebBuild` when a Web bundle is not needed.

Live extractor smoke tests are kept opt-in because public posts can be removed
or made private without notice. The default suite checks known public Facebook,
X, and TikTok image/video posts:

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\check_live_extractors.ps1
```

Pass current public Instagram examples when validating Instagram as well:

```powershell
.\tool\check_live_extractors.ps1 `
  -InstagramImageUrl <public-carousel-url> `
  -InstagramVideoUrl <public-reel-url>
```

The same live suite can be included in the all-in-one workflow with
`-RunLiveExtractors` and the corresponding Instagram URL parameters.

The scheduled `Live extractor health` workflow reports third-party failures in
an `extractor-health` issue while keeping the workflow green when reporting
succeeds. Once a run checks at least one extractor and they all pass, the
workflow comments on and closes the open health issue.

YouTube, TikTok and Pinterest refuse some of these checks from GitHub's network.
A home connection answers for them: this runs the live suite, tries what failed
once more after a pause, and records the day each check last passed in the
repository variable `EXTRACTOR_HOME_CHECK`, which the workflow reads (it needs
`gh`, signed in). A check that fails there, or has not passed there for 30 days,
opens the issue too.

```bash
node tool/check_live_extractors_from_home.js --publish <owner>/<repo>
```

The equivalent individual commands are:

```bash
flutter analyze
flutter test
node --check server.js
node --check tool/summarize_live_extractors.js
node --check tool/check_live_extractors_from_home.js
node --test test/server_test.js test/live_extractor_summary_test.js test/live_extractor_home_test.js
```

### Run the app

List the available targets:

```bash
flutter devices
```

Then launch NimbleClip on a selected target:

```bash
flutter run -d <device-id>
```

Examples:

```bash
flutter run -d windows
flutter run -d chrome
```

On Windows, the repository provides a one-command Android emulator launcher.
It reuses or starts the configured emulator, closes an old NimbleClip instance,
and runs the app without repeating dependency checks:

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\run_android_emulator.ps1
```

AI coding agents should follow the shorter workflow documented in
[`AGENTS.md`](AGENTS.md) instead of probing devices before every launch.

### Regenerate branded app icons

The master artwork lives at `assets/branding/nimbleclip_icon_master.png`.
After replacing it, regenerate the Android, iOS, Web, macOS, Windows, adaptive,
round, themed, and splash assets with:

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\generate_app_icons.ps1
```

## Android integration test

The Android storage test uses a fixture server running on the host machine.
Start it in a separate terminal before running the test on a device or emulator:

```bash
node tool/fixture_server.js
```

```bash
flutter test integration_test/android_storage_test.dart -d <device-id>
```

The fixture exposes `GET /health` on port `8097`. The all-in-one verification
script checks this identity before reusing the port, so an unrelated local
process cannot be mistaken for the test server.

The suite covers scoped storage, file integrity, playable video validation,
cleartext development-host access, clean and resumed downloads, servers that
ignore or change range behavior, Gallery/MediaStore export and URI lookup, and
cache cleanup. The same suite runs on an Android emulator in CI.

## Web build

Browsers block many cross-origin media requests made directly to social
platforms. NimbleClip's Web build therefore uses the local proxy in `server.js`.

```bash
flutter build web --release
node server.js
```

Open `http://127.0.0.1:8080` by default. The server accepts two optional
environment variables:

| Variable | Default | Purpose |
| --- | --- | --- |
| `HOST` | `127.0.0.1` | Address used by the local server |
| `PORT` | `8080` | HTTP port used by the local server |

### Proxy endpoints

| Endpoint | Purpose |
| --- | --- |
| `GET/POST/HEAD /cors-proxy?url=<url>` | Proxies an HTTP request and forwards range headers for media seeking. Add `filename=<name>` to return a download response. |
| `GET /resolve?url=<url>` | Resolves redirects for shortened links such as `t.co`, `fb.watch`, and `vm.tiktok.com`. |
| `POST /youtube-decipher` | Deciphers YouTube `signatureCipher` and throttling parameters for the Web extractor using a restricted transform parser. |

The proxy only accepts HTTP and HTTPS destinations on ports 80 and 443. It
validates every redirect and rejects loopback, private, link-local, and other
non-public destination addresses to reduce SSRF risk. Static files are served
only from `build/web`. Every route also enforces an explicit HTTP method
allowlist; unsupported methods return `405 Method Not Allowed`.

The YouTube Web fallback parses only supported array transform operations and
never evaluates the remote player JavaScript. YouTube can still reject private,
age-restricted, DRM-protected, or region-restricted content.

## Build artifacts

```bash
# Android APK
flutter build apk --release

# Android App Bundle
flutter build appbundle --release

# Web
flutter build web --release

# Windows, macOS, or Linux (run on the matching host OS)
flutter build windows
flutter build macos
flutter build linux
```

Run `flutter clean` first if the Android integration suite ran in the same
checkout. That suite leaves `integration_test` in the generated plugin
registrant, and the release build then fails with `package
dev.flutter.plugins.integration_test does not exist`.

Release builds may require platform-specific signing configuration before they
can be distributed through an app store.

## Project structure

```text
lib/
|-- core/
|   |-- constants/       App-wide values and storage keys
|   |-- theme/           Material themes and colors
|   `-- utils/           URL, HTTP, parsing, quality, image, and file helpers
|-- models/              Video metadata and download task models
|-- providers/           Application state and workflow coordination
|-- services/
|   |-- extractors/      Private core (submodule): extractors, page parsers,
|   |                    fallback clients, registry; `streams/` (HLS, DASH),
|   |                    `android/` (Kotlin encoders), `test/` (its tests)
|   |-- extractors_public/  Public core: what a checkout without the private
|   |                    one is built with (`tool/use_public_core.dart`)
|   |-- async_work_queue.dart
|   |-- background_download_service.dart
|   |-- download_history_repository.dart
|   |-- download_service.dart
|   |-- media_file_actions.dart
|   `-- storage_service.dart
|-- views/               Home, downloads, trim, player, and settings screens
`-- main.dart            Application entry point

integration_test/        Device-level Android storage tests
test/                    Flutter unit, widget, fixture, and Node server tests
tool/                    Quality checks, fixture server, emulator launcher,
                         icon generator, and release/signing helpers
server.js                Web static server, URL resolver, and CORS proxy
```

The extractor registry and external-service privacy policy are injected at the
application boundary, so tests and providers do not depend on mutable global
state. Extractors coordinate platform strategies while dedicated parsers and
fallback clients handle response interpretation and third-party HTTP calls.
Page scans that have to decode and walk a post's inline JSON move to a
background isolate once the document is large enough to be worth the hand-off,
and run inline below that threshold and on the Web, where the browser offers no
second isolate.

The download provider coordinates the workflow but delegates transfer work,
global concurrency, persistent history, and platform file actions to separate
services. Shared media-format, URL, quality, and selection helpers keep image,
video, and audio behavior consistent across platforms and screens.

## Storage and permissions

### Android

- `INTERNET` and `ACCESS_NETWORK_STATE` are required for extraction and
  downloads.
- `WRITE_EXTERNAL_STORAGE` is limited to Android 10 and earlier for legacy
  gallery export support.
- Android 11 and later use scoped storage and MediaStore.
- Active files are stored under the app-specific external directory at
  `Android/data/com.vannt.nimbleclip/files/NimbleClip` before optional gallery
  export.
- Cleartext HTTP is disabled by default and only explicitly allowed for the
  small set of media CDNs declared in the network security configuration.

### iOS

NimbleClip declares photo-library usage descriptions for saving downloaded
media. App Transport Security exceptions are configured for remote media
streams that do not support the default policy.

No iOS file is published, and the iOS build has not been run on an iPhone. The
**iOS trial** workflow, started by hand, runs the app on an iOS simulator
(storage, downloads, Photos, the share address, an update in place) and packs
an unsigned `.ipa` as a workflow artifact. A simulator runs debug builds only,
so that `.ipa` is checked but not run. The share sheet itself is not covered.

## Continuous integration

The GitHub Actions workflow runs on every pull request and every push to
`main`. It validates commit messages and formatting, performs Flutter static
analysis and tests, builds an Android APK and release Web bundle, runs the Node
server checks, builds iOS with the Share Extension and App Group checks, and
executes the Android storage/download integration suite on an API 34 emulator.
Two more jobs build the app the way an outside checkout does, with the public
core and no access to the private one, for Android and for iOS; a pull request
from a fork runs those two, while the jobs that need the private core cannot.
A version-bump commit on `main` automatically starts the signed release
workflow after every CI job succeeds, as documented in
[RELEASING.md](RELEASING.md).

## Contributing

Issues and pull requests are welcome. Before submitting a change, run:

```bash
tool/check.sh all
```

Use a Conventional Commit subject such as `fix(web): reject unsafe redirects`.

Keep extractor changes focused and include a sanitized fixture test whenever a
third-party response format is involved. Never commit authentication tokens,
cookies, private media, or personal account data.

## Disclaimer

NimbleClip is not affiliated with, endorsed by, or sponsored by YouTube,
TikTok, Meta, Instagram, Facebook, X, Threads, Pinterest, SoundCloud, or
Flickr. Product names and trademarks belong to their respective owners.

## License

The app in this repository is distributed under the MIT License. See [LICENSE](LICENSE).
The private core (`lib/services/extractors`) is a separate repository and is not covered by it.
