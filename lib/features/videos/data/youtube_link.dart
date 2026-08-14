/// YouTube link handling — the ONLY place a video ID is parsed or a YouTube
/// URL is built.
///
/// Binding decisions, none of which are re-opened here:
///
///  * **ADR-0018 §3 — `hqdefault.jpg`, and nothing else.** Probed live against
///    three videos: `maxresdefault` and `sddefault` 404 on videos without a
///    custom thumbnail and on older uploads, which would draw broken tiles for
///    exactly the archive material this Anjuman publishes. `hqdefault` exists
///    for every video. It is 480x360 (4:3), so a 16:9 tile must **crop**
///    (`BoxFit.cover`), never letterbox — ADR-0013 "Negative" note 2.
///  * **ADR-0018 §2 — the admin CMS is the content source, not the Data API.**
///    An API key inside an installed APK is extractable by anyone who
///    downloads it, so no key ships and nothing here talks to Google.
///  * **FR-191 — the ID is parsed at WRITE time and stored in `items.url`**
///    (`04 §7.4`: the 11-char video ID, not a watch URL). The reader never
///    parses a URL at render time; it calls [watchUrl] on a stored ID.
library;

/// Parsing and URL construction for `type: 'youtube'` gallery items.
abstract final class YouTubeLink {
  /// A YouTube video ID is exactly 11 characters of URL-safe base64.
  static final RegExp _id = RegExp(r'^[A-Za-z0-9_-]{11}$');

  /// Hosts that carry a video ID. `www.` is stripped before the lookup, so
  /// each entry appears once.
  static const _hosts = <String>{
    'youtube.com',
    'm.youtube.com',
    'music.youtube.com',
    'gaming.youtube.com',
    'youtube-nocookie.com',
    'youtu.be',
  };

  /// Path segments that are followed by the ID: `/shorts/ID`, `/embed/ID`,
  /// `/live/ID`, `/v/ID`, `/video/ID`.
  static const _carriers = <String>{'shorts', 'embed', 'live', 'v', 'video'};

  /// True when [value] is already a bare 11-character video ID.
  static bool isId(String value) => _id.hasMatch(value.trim());

  /// The video ID inside [raw], or null when there is not one.
  ///
  /// Accepts everything a committee member can plausibly paste from a phone:
  /// a bare ID, `youtube.com/watch?v=ID` with any number of extra query
  /// parameters and in any order, `youtu.be/ID?t=90`, `/shorts/ID`,
  /// `/embed/ID`, `/live/ID`, the `music.` and `m.` hosts, the
  /// `youtube-nocookie.com` embed host, and any of those with the scheme
  /// missing because the share sheet dropped it.
  ///
  /// Deliberately strict about two things. A **non-YouTube host returns
  /// null** rather than being scanned for an 11-character run — silently
  /// accepting a Facebook link and storing a nonsense ID would publish a tile
  /// that 404s in front of the whole community. And a **bare token is only
  /// accepted when the input is nothing else** — `watch?v=` is five
  /// characters, but plenty of path segments are eleven.
  static String? idFrom(String raw) {
    final input = raw.trim();
    if (input.isEmpty) return null;
    if (_id.hasMatch(input)) return input;

    // Share sheets and hand-typed entries routinely drop the scheme;
    // `Uri.parse('youtu.be/x')` reads the whole thing as a path, so restore it
    // before parsing rather than after.
    final normalised = input.contains('://') ? input : 'https://$input';
    final uri = Uri.tryParse(normalised);
    if (uri == null) return null;

    var host = uri.host.toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    if (!_hosts.contains(host)) return null;

    // `?v=` wins wherever it appears: /watch, /watch_videos, /live_chat and
    // the attribution links all carry it, and it survives extra parameters
    // such as &list=, &t= and &si=.
    final v = uri.queryParameters['v'];
    if (v != null && _id.hasMatch(v)) return v;

    final segments = uri.pathSegments
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    if (segments.isEmpty) return null;

    // youtu.be puts the ID in the first segment and nothing else.
    if (host == 'youtu.be') {
      return _id.hasMatch(segments.first) ? segments.first : null;
    }

    for (var i = 0; i < segments.length - 1; i++) {
      if (_carriers.contains(segments[i].toLowerCase()) &&
          _id.hasMatch(segments[i + 1])) {
        return segments[i + 1];
      }
    }
    return null;
  }

  /// The canonical watch URL handed to `url_launcher` (FR-190).
  ///
  /// `www.youtube.com/watch?v=` is the form the Android YouTube app claims
  /// with the widest intent filter; when no YouTube app is installed a browser
  /// takes it, which ADR-0013 accepts rather than probing for.
  static String watchUrl(String id) => 'https://www.youtube.com/watch?v=$id';

  /// The 480x360 still. See the library note: `hqdefault` only, forever.
  ///
  /// `i.ytimg.com` is the CDN origin. `img.youtube.com` — the form written
  /// into `04 §7.4` — serves the same bytes through a redirect, so this saves
  /// one hop per tile on a 2G connection and nothing else changes.
  static String thumbnailUrl(String id) =>
      'https://i.ytimg.com/vi/$id/hqdefault.jpg';
}
