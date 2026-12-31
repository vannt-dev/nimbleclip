# Changelog

All notable changes to NimbleClip are documented in this file. This project
uses [Semantic Versioning](https://semver.org/) and release tags in the form
`vX.Y.Z`.

## [Unreleased]

## [1.23.0] - 2027-01-01

- The app's font comes with the app now. It used to be fetched from Google the
  first time the app ran, so a first start without a connection showed another
  font. Bold text uses the font's own bold letters.

## [1.22.4] - 2026-12-30

- Downloads: the ends of the filter labels (All, Video, Audio, Images) were
  cut on some starts of the app. They show in full now.

## [1.22.3] - 2026-12-30

- Quick download: on Android 14 the message that a video was downloaded went
  missing when the download took only a few seconds. It shows now.
- Deleting a download: the question quotes only the start of a long title. A
  long one filled half of the screen.

## [1.22.2] - 2026-12-29

- Quick download: its messages quote only the start of a long title. On some
  phones a long one covered more than half of the screen.

## [1.22.1] - 2026-12-26

- YouTube: when it refuses the network you are on, the app now says so and
  suggests trying later, or switching between Wi-Fi and mobile data. Before,
  it said that no downloadable stream was found, as if the link were at fault.
- Updated the library that downloads files in the background, which includes
  security fixes.

## [1.22.0] - 2026-12-25

- Trim a video before saving, on Android: switch on **Trim before saving** on
  the result card and the video waits in Downloads instead of going to the
  gallery. Tap **Trim** there, pick the start and the end, and only that part
  is saved. Any finished video that is still in the app can be trimmed the
  same way.
- A trimmed video keeps its quality: the picture and sound are copied, not
  encoded again. Its start may move back to the nearest key frame; the screen
  shows where it will really start. Its end may come up to half a second later
  than picked.
- The part is a download of its own, saved as `Trimmed - ` and the name of the
  video. The whole video is deleted afterwards only when that is ticked and it
  is not in the gallery.

## [1.21.1] - 2026-12-20

- TikTok: large videos download faster, about twice as fast for those of
  10 MB and more.

## [1.21.0] - 2026-12-17

- New setting **File name**: saved files can be named by a template such as
  `{uploader} - {title}`, with a preview as you type. Placeholders are
  `{title}`, `{uploader}`, `{platform}`, `{id}` and `{date}`. Characters a
  file name cannot hold become spaces, long names are shortened, and a name
  already used gets ` (2)`. Left empty, files keep today's names; files saved
  before keep theirs.

## [1.20.0] - 2026-12-07

- Failed links: a link that could not be read, pasted or shared to Quick
  download, is kept on the home screen under **Failed links** with a
  **Retry** button, instead of being lost. Up to 10 are kept; a link leaves
  the list once it is read, or by its remove button.
- Copy caption: a button beside the title on the result card copies the
  post's caption, or its title when it has no caption.
- New setting **Add title, artist and cover to audio** (on by default):
  downloaded MP3 and M4A audio gets the track's title, its uploader as the
  artist and its thumbnail as the cover written into the file, so music
  players show them. Details a file already has are kept. A file that cannot
  be tagged is kept exactly as it was downloaded. Not in the Web build.

## [1.19.3] - 2026-12-06

- Flickr: single photos and videos download again. Since early December
  they failed with "Flickr is unavailable" after a change on Flickr's side;
  albums were not affected.
- iOS: the app can be installed again; its Share Extension was incomplete and
  the system refused the whole app.
- iOS: downloads in the list are found after an update of the app, which may
  move its folder.
- iOS: saving into a **Save folder** album asks for the Photos access an album
  needs. Refused, the file is saved to Photos outside the album.
- iOS: opening the app from the share sheet no longer reports an error for the
  share events only Android sends.

The iOS build was run on a simulator only, not on an iPhone, and no iOS file
is published.

## [1.19.2] - 2026-11-27

- Updated the libraries the app is built with to their latest compatible
  versions, including the video player. No change in behaviour.

## [1.19.1] - 2026-11-27

- With **Remove local copy after saving** on, an HD video joined on the
  device (YouTube 720p and up) no longer keeps a second copy in the app once
  it is in the gallery, as other downloads already did. A video whose
  joining finishes only after the app was closed and opened again still
  keeps its copy; **Clean up** in Settings removes it.
- The notice an HD video's parts leave behind is removed once the app has
  joined them. When the app was not running to do so, it now reads "Parts
  downloaded. Open NimbleClip to finish the video".

## [1.19.0] - 2026-11-27

- New Android setting **Quick download from the share menu** (off by
  default): it adds a **Quick download** entry to the share menu. A link
  shared there downloads at the preferred quality (the highest when the
  setting is Ask) without opening NimbleClip; short messages say when it
  starts, when it is done, or why it could not be downloaded. The download
  shows in Downloads as usual. Playlists still open in the app. Turning the
  setting on asks to show notifications, without which Android hides those
  messages.
- New setting **Save subtitles** (off by default): a downloaded YouTube video
  that has subtitles gets them as an `.srt` file with the same name, beside
  the file in the app and, on Android, beside the video in the gallery.
  Subtitles in the app's language are used when the video has them, written
  ones before automatic ones. A video without subtitles downloads as before.
- Updated the video player library.

## [1.18.0] - 2026-11-25

- New setting **Save lyrics** (off by default): audio downloads get their
  lyrics from [LRCLIB](https://lrclib.net) as an `.lrc` file with the same
  name, beside the file in the app and, on Android, beside the track in the
  Music library. Timed lyrics are used when they exist, plain text otherwise.
  A track without lyrics downloads as before. When the setting is on, the
  title, uploader name and length of each audio download are sent to
  lrclib.net.

## [1.17.3] - 2026-11-20

- Updated the libraries that save to the gallery and show thumbnails. Saving
  works as before; files still carry the date they were saved.

## [1.17.2] - 2026-11-18

- Flickr photo and video links work again. After a change on Flickr's side
  they failed as if Flickr were unavailable, while albums still opened
  ([#112](https://github.com/vannt-dev/nimbleclip/issues/112)).

## [1.17.1] - 2026-11-16

- New setting **Save folder**: saved files can go into a folder of your
  choice, `Pictures/<name>`, `Movies/<name>` and `Music/<name>` on Android
  (an album of that name on iOS), instead of the default places
  ([#103](https://github.com/vannt-dev/nimbleclip/issues/103)). The folder
  stays inside the gallery and the Music library, so other apps still find
  the files.

- Saved videos and pictures now carry the date they were saved. Media
  pickers that sort by the capture date, such as WhatsApp's, listed them under
  1 January 1970, far below the recent items; they now appear at the top
  ([#102](https://github.com/vannt-dev/nimbleclip/issues/102)). Files saved
  before this version keep their old date in those pickers.

- TikTok links work again. The app gave up with "Could not connect to the
  TikTok service: TimeoutException after 0:00:15" while the service was only
  slow to answer, and a video it did find could fail to download with
  "<!DOCTYPE html>". It now waits longer for the answer and downloads the
  video straight from TikTok.

## [1.17.0] - 2026-11-15

- Audio downloads are now saved to the phone's Music library, in
  `Music/NimbleClip`, where music players and the Files app find them. With
  "Automatically save to gallery" on this happens by itself, after the MP3
  conversion when that is on; otherwise an audio download has a Save button,
  as videos and pictures do. "Remove local copy after saving" applies to
  audio too. Before, an audio file stayed inside the app's own folder.

## [1.16.0] - 2026-11-11

- SoundCloud playlists and albums are now supported. A link to one
  (`soundcloud.com/<artist>/sets/…`, or a short link that leads to one) is
  opened as its tracks, the first 20 in the playlist's order, with a notice
  when the playlist holds more. A track link that names the playlist it was
  playing from is still that one track.
- Flickr albums are now supported, from `flickr.com/photos/<user>/albums/…`,
  the older `/sets/…` form and `flic.kr/s/…` short links. An album opens as
  one result with its first 25 photos to choose from, each at its largest
  size, and says so when the album holds more or includes videos. An album
  whose owner turned downloads off is refused, as a single photo is.

## [1.15.5] - 2026-11-10

- Share links copied from the Threads and Instagram apps
  (`threads.com/share/…`, `instagram.com/share/…`) are now recognised. They
  used to be refused as not being a post.
- Short links are followed to the post they lead to. An X short link (`t.co`)
  was refused before.
- More addresses of the same sites are recognised: every country domain of
  Pinterest, SoundCloud's mobile site, player and older short links, and the
  mirror sites people use to share X posts.
- A Facebook post with several photos that offered only its first one, as posts
  on a personal profile did, now offers the photos Facebook shows without a
  login, and says so when the post holds more than those.

## [1.15.4] - 2026-11-01

- Streamed videos, such as those on news and broadcaster sites, are now saved
  with their full sound. Some kept only the first few seconds of it, and many
  were saved with sound that players could not play, so they seemed silent.
- When a stream also offers its sound on its own, that is listed as an audio
  download instead of being picked as the default video, which could not be
  saved.

## [1.15.3] - 2026-11-01

- Settings now says plainly that its storage figure is the copies kept inside
  NimbleClip ("Local copies in NimbleClip"), and that files saved to your
  gallery are not counted. Cleaning up deletes only those copies; files in your
  gallery stay. The figure also updates while the app is open, when you open
  Settings and when a download finishes, instead of only after a restart.

## [1.15.2] - 2026-11-01

- Tapping "Download now" on a video that the app joins or builds on your phone
  (such as a YouTube video in high quality, a streamed video, or a photo
  slideshow) no longer says "This file is already being downloaded" as the
  download starts. The notice now appears only when you tap again while it is
  still downloading.

## [1.15.1] - 2026-11-01

- Updated the libraries the app is built on, including the ones for fonts and
  for opening a downloaded file. Nothing changes in how you use the app.

## [1.15.0] - 2026-10-29

- The Downloads screen can be searched by title and narrowed to videos, audio,
  or images. The search ignores case and accents, so "tieng viet" finds
  "Tiếng Việt".

## [1.14.3] - 2026-10-27

- Videos served as a stream (HLS or DASH) keep downloading when one piece of
  the stream comes in slowly, so a patchy connection finishes sooner.

## [1.14.2] - 2026-10-26

- Videos served as a stream (HLS or DASH) download faster. When the sound is
  a separate stream, it now downloads at the same time as the picture instead
  of after it, and one slow piece of the stream no longer holds up the rest.

## [1.14.1] - 2026-10-20

- SoundCloud tracks download again on Android. SoundCloud stopped offering
  its MP3 files, so every track was reported as unavailable. A track is now
  saved as M4A audio (AAC), or as MP3 when Save audio as MP3 is turned on.

## [1.14.0] - 2026-10-16

- A Threads post or reply that is a GIF can be downloaded, as a video (MP4) and
  as the GIF itself. It used to say the post had no picture or video.

## [1.13.2] - 2026-10-12

- A TikTok photo post saved as a video has its music again, and the post's
  MP3 audio downloads again. Both had stopped receiving the track: the video
  came out silent and the audio did not arrive.

## [1.13.1] - 2026-10-10

- A paused YouTube audio download stays paused when the app is closed and
  opened again, and keeps what had arrived. It used to carry on by itself at
  the next launch. Its card also shows how much is kept, where it read 0 B.
- On Android 7.0, YouTube qualities above 360p are no longer offered. That
  system cannot join their picture and sound, so such a download fetched
  everything and then failed. 360p and audio download as before; Android 7.1
  and later are unchanged.

## [1.13.0] - 2026-10-10

- YouTube audio downloads are much faster: a five-minute song arrives in a
  few seconds where it took two and a half minutes, a four-hour recording in
  under a minute. Pause keeps what has arrived, and a download cut off by the
  app closing is finished the next time it opens. Tried on Android; iOS runs
  the same code and has not been tried on a device.
- Downloads are finished while the app is in the background, on Android.
  The transfers themselves always carried on; what followed them did not
  when Android froze or ended the app: joining the parts of an HD video,
  converting audio to MP3, a stream fetched segment by segment, a slideshow.
  While any download is running NimbleClip now shows a notification
  ("NimbleClip is downloading") and the system leaves it working. The
  notification goes a few seconds after the last
  download ends. Swiping the app away still stops it.
- The repository builds without the private core. `dart run
  tool/use_public_core.dart` puts a public core in its place
  (`lib/services/extractors_public`): one extractor for links to media files
  and for pages with Open Graph metadata, and stand-ins for the rest. Android,
  iOS and Web build from a plain clone that way; the sites NimbleClip knows by
  name still need the full core, which the released builds are made with.
- The platforms are shown by their own marks (YouTube, TikTok, Facebook, X,
  Instagram, Threads, Pinterest, SoundCloud, Flickr) on the home screen, on
  the labels of a result and on the cards of the Downloads screen, where
  stand-in pictures were used before. The marks come from Font Awesome's free
  brand set; its licence is on the Open-source licences page.

## [1.12.0] - 2026-10-10

- YouTube videos longer than about a minute download again above 360p, and
  so does their audio. Such a download had started to stop part-way and end
  in "Download failed".

- Three more sources: **Pinterest** (a pin's video or picture, `pin.it` short
  links included), **SoundCloud** (a track, as the MP3 SoundCloud serves) and
  **Flickr** (a photo at its largest size, or a video's files, `flic.kr` short
  links included). A SoundCloud track that only offers a preview and a Flickr
  photo whose owner turned downloads off are refused with a message that says
  so.
- A **Save audio as MP3** switch in Settings, on Android. With it on, an audio
  download that arrives in another format (YouTube's M4A, for one) is
  converted to MP3 on the device when it finishes: 128, 192 or 256 kbps,
  following the source's own bitrate. The Downloads screen shows the
  conversion as progress and it can be cancelled; if it cannot be done, the
  file is kept as it was fetched and its card says so. Downloads that finish
  while the app is closed are not converted. A converted download is listed
  as MP3 audio. The encoder is LAME 3.100
  (LGPL), built from source into its own library; see
  `android/app/src/main/cpp/README.md`.
- Settings → About has an **Open-source licences** entry. It opens the licence page, which
  lists the packages the app is built from and the licence of LAME, the MP3 encoder (LGPL):
  that text has to travel with the app, not only with its source.
- More of the app now lives in the private core (the submodule under
  `lib/services/extractors`): the HLS and DASH stream code, the Android
  encoders (slideshow, stream join, segment cipher, MP3) and the extractor
  tests with their fixtures. Nothing changes in the app itself.
- A finished download that carries a note, such as a slideshow rendered
  without its music, now shows it on its card.
- The supported platforms on the home screen are shown as a single row of
  icons. A platform's name is still there as its tooltip, for screen readers
  and in the message a tap shows.

## [1.11.0] - 2026-10-07

- Preview plays a YouTube video again. On Android the default quality above
  360p is joined on the device from separate picture and sound streams, which
  left Preview with "No video source is available"; it now plays the same
  video at the quality that comes whole.
- Downloaded files are named after the platform and a short id only
  (`tiktok_a474a6364e1b.mp4`). The author and the start of the caption are no
  longer in the name: a caption in decorated letters made names that were
  long and hard to read.

- A **Download on Wi-Fi only** switch in Settings. While it is on and the
  device is on mobile data or offline, new downloads wait in the queue and
  start by themselves when Wi-Fi or a cable is back; the Downloads screen says
  how many are waiting. On Android and iOS the system also pauses a file
  transfer that is already running and resumes it later. A stream being
  fetched segment by segment (HLS, DASH) or a slideshow being rendered is not
  interrupted once it has started.

- A link to a YouTube playlist (`youtube.com/playlist?list=…`, also from
  YouTube Music) is replaced by its videos, which are analyzed and queued like
  any other batch. Up to 20 are taken, the size of a batch, in the playlist's
  order; a longer playlist says that the rest were left out. A private,
  removed or empty playlist says so. A video link that only carries a
  `list=` parameter is still treated as that one video.

## [1.10.0] - 2026-10-07

- On Android, a video served as a DASH stream can be downloaded: a link to an
  `.mpd` manifest, or a page whose player names one. Each size is offered
  once, its segments and those of the sound are fetched and joined into one
  MP4, and Preview plays the stream. A broadcast still going on, content under
  a key system, and a manifest cut into several periods say what they are.
- An HLS stream encrypted with a key its playlist names (`AES-128`) is now
  decrypted and downloaded like any other. Sample encryption and the key
  systems of a DRM are still refused as protected.
- A stream address found in a page's script keeps the part of its query that
  was written with an escaped ampersand; it was being cut off there, which
  broke signed addresses.
- Scratch files an interrupted download left in the cache - the segments of a
  stream, the images of a slideshow - are cleared the next time the app
  starts, instead of staying until the cache is emptied by hand.

## [1.9.0] - 2026-10-06

- Threads links are supported: a public post's video, pictures, or a carousel
  mixing the two, from `threads.com` and `threads.net`, including the short
  `/t/<code>` form. A text-only, private or deleted post says that it has no
  picture or video.
- Links to other sites find more: `<video>` and `<audio>` elements, JSON-LD
  media (`VideoObject`, `AudioObject`, `ImageObject`), `og:audio`, and every
  `og:image` of a gallery page as its own picture. Several videos on one page
  are offered as separate downloads; the encodings of one `<video>` element
  count as one clip, MP4 preferred.
- On Android, a video served as an HLS stream can be downloaded: a link to an
  `.m3u8` playlist, or a page whose player names one, even in a script. Each
  size the stream comes in is offered once, its segments are fetched and
  joined into one MP4, and Preview plays the stream. A live broadcast and an
  encrypted stream say what they are. Elsewhere, and for DASH, a page that
  only plays a stream now says so instead of "no video was found".
- A Threads post with no media of its own offers that of the post it quotes or
  reposts, and a video carried inline from Instagram.
- A downloaded picture is named after its place in the post ("Image 3") in the
  download list, where it used to read "Instance of 'ImageIndex'". Entries
  already in the list are put right when it is read.
- Saved files carry the author and the start of the title:
  `threads_nasa_LIFTOFF_<id>.mp4` where it was `threads_<id>.mp4`.
- A Facebook story, which Facebook shows only to a logged-in reader, is
  fetched through an external service when Facebook itself shows no video.
  Like the other external services, this follows the setting that allows
  them.
- Instagram reels, stories and highlights work again on networks that cannot
  reach the service they are read through: a second service is asked when
  the first does not answer.
- An Instagram video read through the service is the video, not its
  thumbnail. The thumbnail was being offered as the Reel, which then would
  not play and saved as a picture named `.mp4`.
- A Facebook album is whole again. The service its photos are read through
  moved its address and answered the old one with a redirect, so every album
  had shrunk to its cover photo; the redirect is now followed.
- The home screen shows every supported platform at once instead of a row that
  ran off the edge, and asks for "a link" rather than "a video link".

## [1.8.0] - 2026-09-26

- On Android, a 480p-1080p YouTube download now keeps going after the app is
  closed or Android ends it. Both streams are queued up front as
  system-managed downloads, in parts, several of which run at once. One
  notification counts the parts. Joining the streams still needs the app: if
  the parts finish while it is closed, the video is joined the next time it
  opens.
- When YouTube refuses the page even after the YouTube library's own five
  retries, the app now says YouTube is refusing requests for now and to try
  again in a few minutes. It used to report "no downloadable stream", which
  blamed the video.
- Starting the same merged YouTube download or TikTok slideshow while it is
  still running no longer produces it twice. Downloads fetched from a URL were
  already guarded; options produced on the device were split off before that
  check.
- X, Instagram and Facebook failures now keep every strategy's own cause in
  the copied diagnostics, as YouTube's do since 1.7.0. Offline, each of them
  used to report only that the post had no media.
- The live extractor check now covers a YouTube Short shared with `?si=`.

## [1.7.0] - 2026-09-25

- Added 480p, 720p and 1080p YouTube downloads on Android. YouTube serves
  nothing above 360p with sound; higher qualities are a video-only stream plus
  a separate audio stream. Both are now fetched and joined on the device into
  one MP4 by copying their samples, without re-encoding, so a 1080p clip takes
  seconds to join and the picture is exactly what YouTube sent. H.264 only,
  which is why the ceiling is 1080p: above it YouTube offers only VP9 and AV1.
  Other platforms keep the 360p option and see no higher row.
- Each stream is fetched in parts and written straight to disk: a 3-minute
  1080p video (84 MB) now arrives in under a minute on an emulator.
- A vertical Short labelled 720p is 720x1280. Qualities are compared on the
  short side, as YouTube names them, so a Short is not mistaken for 1280p and
  dropped by the 1080p ceiling.
- A retry of a failed merged download re-reads the video first: the stream
  URLs are signed and expire within hours.
- Fixed YouTube Shorts share links (`/shorts/<id>?si=...`) failing with "no
  streams". The YouTube library's own Shorts pattern requires the ID to end
  the URL, so it rejected every copied share link; the extractor now hands it
  the parsed ID.
- The YouTube audio option now picks the best AAC stream. It used to pick the
  highest bitrate overall, usually Opus in WebM, and saved it under an `.m4a`
  name it is not.
- When a YouTube extraction fails, copied diagnostics now include the native
  client's own error. It used to be discarded in favour of the fallback's
  failure, which is how the Shorts bug above surfaced as "no streams".
- Fixed Facebook albums arriving as their cover photo alone. The gallery
  service moved to its `www` host and answers the bare domain with a `308`
  redirect, which is not followed for a POST, so every gallery lookup failed
  from 2026-09-16.
- Upgraded `cached_network_image` to 4.0.2 and refreshed other dependencies
  within their existing constraints. The iOS build now needs Xcode 26.1.1 or
  later, since `connectivity_plus` (via `background_downloader`) uses iOS 26
  APIs.

## [1.6.0] - 2026-09-03

- Added a slideshow option to TikTok photo posts on Android: the post's images
  and its music are rendered on the device into one 1080x1920 MP4, three
  seconds an image, instead of arriving as a folder of pictures and a separate
  audio file. The option carries no download URL — there is nothing to fetch —
  so it is split off ahead of the download queue and rendered instead, and the
  finished file enters history as a file that already exists.
- The music is transcoded to AAC before a single frame is muxed, because
  `MediaMuxer` refuses both MP3 in an MP4 and any track added after the file
  has been started. A track that will not decode therefore cannot damage the
  picture: the render carries on and produces a silent video with a note on it,
  since a slideshow without music is usable and a failed one is not.
- The option is offered only where it can actually run. The renderer's own
  runtime check is what decides — a Dart conditional import cannot tell Android
  from iOS, since both have `dart.library.io` — so iOS, desktop and Web see no
  slideshow row at all rather than one that fails when tapped.
- A slideshow render now reports its progress and can be cancelled. The encode
  runs outside the download queue, so neither the progress bar nor the Cancel
  button reached it: a render showed nothing for its whole duration and then
  jumped to done, and cancelling appeared to work before the finished encode
  overwrote the row back to completed. The encoder reports once per image and
  checks for a cancellation between images, so a tap stops it within one image
  and leaves no half-written file behind.
- Fixed a slideshow retried after the app restarted being fetched instead of
  re-rendered. The source a render was built from is held in memory while a
  failed task is written to history, so on the next launch Retry fell through
  to the download path with an empty URL. The retry now re-extracts the post to
  recover the source.
- Upgraded `chewie` and `video_player_android` to their latest patch releases.

## [1.5.2] - 2026-09-01

- Added a distinct message for a Facebook post Facebook gates as 18+. Such a
  post can be public and still be withheld from anyone not logged in, so the
  old wording — "make sure it is public" — sent the reader to check the one
  thing that was already fine. The gate is recognised by the route Facebook
  names in the document; the sentence a reader sees is drawn by script and
  never reaches the HTML.
- Fixed every Facebook reel and share link failing outright. Facebook began
  answering 400 to a request that claims a browser User-Agent but omits the
  `Sec-Fetch-*` headers a browser always sends on a top-level navigation, so
  `/reel/<id>/`, `/share/r/<token>/` and `/share/p/<token>/` were refused
  before the redirect to the post could even happen, and every extraction
  strategy came back empty. Page requests now carry those headers; the JSON
  calls to the fallback service and the HEAD probe for a direct media file,
  which are not navigations, do not.
- Fixed, as a side effect of the same change, Instagram's embed-player
  strategy coming back without its `contextJSON` payload. Instagram was
  serving a different, larger page to a request that omitted the navigation
  headers; the payload is there on all three repeats once they are sent.
- Stopped a Facebook share link downloading the page it points at twice.
  Expanding the link already fetched that page in full, and the first
  extraction strategy then asked for the very same URL again — measured at
  roughly 64 KB and 0.8 s of pure duplication per link. The expansion now
  hands the response on, and only when it can stand in for a fresh request:
  a body that is empty, or a response that failed, is still refetched.

## [1.5.1] - 2026-08-30

- Fixed a shared Facebook album link returning only its first photo. Facebook
  serves an anonymous visitor no gallery at all, so the whole set comes from
  the fallback service, and that step was reached only by a post permalink. A
  link copied from the Share action, such as `facebook.com/share/<token>/`,
  never redirects to one, so it was left with the single Open Graph image.
- Fixed the same shortfall on a group post addressed as
  `/groups/<id>/permalink/<id>/`. A group names its posts two ways and only
  the other one was recognised.
- Added a note on a Facebook result when it may be holding fewer photos than
  the post does. One photo used to mean either "this post has one photo" or
  "the service that lists the rest is unavailable", with no way to tell which.
  The note appears only when the shortfall is knowable — external services
  turned off, or a service that did not answer — and says which of the two it
  is. A post that really holds one photo says nothing, and nothing becomes an
  error: whatever was extracted stays downloadable.
- Fixed comment stickers being listed among a Facebook post's photos. A real
  five-photo album came through as seven, the last two being the same sticker
  at two sizes.
- Fixed sharing a link into the app while the downloads tab was open leaving
  the app on that tab. The link was analysed either way, out of sight, so the
  share looked as though it had done nothing.
- Changed the recent links section to stay folded away until it is opened, its
  heading carrying the count. Five entries laid out flat sat between the link
  field and the result. Each entry also gains a copy button, which the section
  previously had no way to do at all.
- Added swiping between a post's photos, and between its videos, in the viewer.
  Reaching the next one meant closing the current one and tapping it; the
  viewer now carries the whole set of that kind, with a position counter.
  Photos stay with photos and videos with videos.

## [1.5.0] - 2026-08-28

- Added support for Instagram story and highlight links, which were previously
  rejected as unrecognised. These are served only through the external
  fallback service: the page Instagram returns for one without a login has no
  media in it, so the feature is unavailable when external services are turned
  off, and says so rather than failing silently.
- Added a video picker. A post carrying several videos previously downloaded
  all of them and listed each as a row of text, with no way to see what they
  were or leave any out. Videos now use the same thumbnail grid as photos,
  with multi-select, select-all, and playback to preview one before choosing.
- Fixed a post holding both photos and video offering no way to pick the
  video. Photos were ranked as though "Original" meant 2160p, so they
  outranked every video and the video tab came up with nothing selected. Worst
  on X, where photos always outranked the real resolutions its videos carry.
- Fixed the download notification growing with the title. A long post name
  wrapped it to four lines and its action to a line of its own, leaving the
  notice standing over the page it was reporting on.
- Fixed the app name and the link-field heading running off the side of a
  narrow screen, which longer Vietnamese wording made more likely.
- Changed the videos of a multi-video post to be numbered. They were all
  labelled "MP4 (Original quality)", which on a highlight meant a column of
  identical rows.
- Changed a text-less X post to be titled with the author's handle alone, such
  as `@example`, instead of the "Post by" wording that preceded it.
- Changed the extractors to describe a download option with a typed descriptor
  instead of building its text, so the layer no longer needs a locale.
  Download history keeps storing the rendered name, so entries written by
  earlier versions read back unchanged.

## [1.4.0] - 2026-08-27

- Fixed a startup failure that replaced the whole app with an error screen
  because the extraction policy, a change notifier, was registered as a plain
  value provider.
- Added a Direct Share target so NimbleClip appears in the top row of the
  Android share sheet instead of only in the full application list.
- Fixed the Android launcher activity declaring an empty task affinity, so
  repeated shares stay in one NimbleClip task and instance.
- Fixed the link field opening the keyboard in its password layout, which
  happened because suggestions were disabled.
- Changed the link field to a single line with one placeholder, so a long link
  scrolls sideways instead of stretching the card downwards.
- Fixed numeric HTML entities such as `&#x2026;` appearing verbatim in
  extracted titles.
- Fixed the download gateway never being released when the download provider is
  disposed, which left the native update stream claimed for the process.
- Added widget coverage for the downloads, settings, image picker, and player
  screens.
- Changed Facebook and Instagram image scanning to run on a background isolate
  for large documents, so decoding and walking a post's inline JSON no longer
  blocks the UI thread during analysis.
- Changed HTML entity decoding to a single pass. It previously copied the whole
  string seven times, which was measurable on the multi-megabyte inline scripts
  the Facebook parser feeds it.
- Changed download receipts to be held in memory instead of being re-read,
  rebuilt and re-encoded from preferences after every completed download.
- Changed download history persistence to hand over already-serialized records,
  removing a full clone of every task on each save.
- Changed analysis history to be rewritten only when it holds legacy entries
  that still need migrating, instead of re-encoding and writing preferences on
  every app start.
- Changed extractor and helper regular expressions to compile once instead of
  on every call; the Instagram carousel loop rebuilt seven of them per slide.
- Changed the active download card to keep its thumbnail and title out of the
  progress rebuild, which ran about ten times a second per transfer.
- Added a decode-width cap to the full-screen image previews and lowered the
  global image cache budget, bounding the memory a large post photo can use.
- Added stable list keys to download entries so inserting a task no longer
  reuses list elements for a different task.
- Fixed the Home image preview not sending the extractor's request headers,
  which broke previews for sources whose CDN requires a Referer.

## [1.3.0] - 2026-08-25

- Added native mobile download recovery after app process termination, with
  Android DownloadWorker and iOS URLSession state restored into app history.
- Added bounded batch analysis (20 links, three concurrent extractors),
  per-link quality selection, retry, cancellation, and richer diagnostics.
- Added compact analysis history migration so expiring signed media URLs are
  not retained in local preferences.
- Hardened the Web YouTube fallback for `signatureCipher` and throttling `n`
  transforms using a restricted parser that never evaluates remote JavaScript.
- Added Android background-worker integration coverage and an iOS CI build that
  verifies the embedded Share Extension and App Group entitlements.
- Added URL autofill hints, live-region accessibility updates, and expanded
  diagnostics with platform, duration, timestamp, and app version details.
- Added pull-to-refresh on Home to clear the previous result, return to the URL
  input, and start another analysis.

## [1.2.0] - 2026-08-24

- Added complete image, video, and mixed-media extraction for public Facebook,
  Instagram, TikTok, X, and compatible Open Graph posts, including full
  Facebook galleries and X photo sets.
- Added batch selection and download controls for multi-image posts while
  keeping one selectable quality per video stream.
- Standardized compact platform-prefixed filenames, including `facebook_<uuid>`,
  `instagram_<uuid>`, `tiktok_<uuid>`, and `x_<uuid>`.
- Improved extractor resilience with retry handling, provider fallbacks, and
  selection of the richest Facebook image result across page strategies.
- Added a privacy control for external extraction services with localized
  disclosure that public post URLs may be sent to those services.
- Added configurable download concurrency from one to five simultaneous
  transfers.
- Added safe post-export cache cleanup on Android. NimbleClip now persists the
  MediaStore URI so Gallery media remains available to open and share after the
  app-local copy is removed.
- Shortened the batch action label to `Download (n)` / `Tải xuống (n)` to avoid
  wrapping on smaller screens.
- Added extractor fixtures, MediaStore URI integration coverage, and opt-in live
  smoke tests for public image and video posts.
- Refactored download coordination into reusable queue, history repository, and
  platform file-action services, with explicit download options shared across
  call sites.
- Refactored Facebook and Instagram extraction into dedicated page parsers and
  injectable fallback clients, and replaced mutable global privacy state with
  an injected application policy.
- Consolidated media format, URL, quality construction, and batch-selection
  logic, and removed duplicate download cards and settings selection tiles.

## [1.1.1] - 2026-08-23

- Hardened native downloads with media signature inspection, real video
  playback validation, extension correction, and clean restart behavior when a
  server mishandles HTTP range requests.
- Switched downloaded files to compact UUID-style names and added persistent
  download receipts so completed local or Gallery copies are detected even
  after visible history is cleared.
- Added confirmation before downloading an existing file again and prevented
  duplicate tasks while the same source option is queued, downloading, or
  paused.
- Fixed long-lived download notifications so they close when every task in the
  batch reaches a terminal state.
- Improved open and share actions with explicit missing-file, unsupported-app,
  and failure feedback; stale local files are now reconciled with history.
- Removed the misleading Gallery action for audio while retaining Gallery
  export for videos and images.
- Added a single Windows verification command covering formatting, analysis,
  Flutter and Node tests, Web release build, emulator setup, fixture lifecycle,
  and Android integration tests.
- Added fixture-server identity checks and Android emulator integration tests
  to continuous integration.

## [1.1.0] - 2026-08-21

- Added public Instagram and TikTok image-post support, including carousel
  previews, select-all controls, and multi-image downloads.
- Added a shared three-transfer download queue, stable retry matching,
  serialized history persistence, and per-task progress updates.
- Improved image selection performance with lazy thumbnail rendering and
  reduced application-wide widget rebuilds during downloads.
- Improved extractor and storage performance with connection reuse,
  extensionless-media header probes, cached SnapInsta tokens, and asynchronous
  filesystem traversal.
- Refreshed launcher icons and splash screens across Android, iOS, Web, macOS,
  and Windows, including Android round and themed icons.
- Hardened the Web proxy with route method allowlists and bounded rate-limit
  state, and expanded regression and security coverage.
- Added reusable PowerShell launch and branding generators plus synchronized
  release and contributor documentation.
- Automated version-bump releases so signed artifacts are published only after
  every CI quality and platform-build gate succeeds.

## [1.0.0] - 2026-08-19

- Introduced public video and audio extraction for supported social platforms.
- Added resumable downloads, local playback, sharing, and gallery export.
- Added English and Vietnamese localization with an in-app language selector.
- Added Android, iOS, desktop, and browser project targets.
