# ADR-0018 — YouTube: in-app playback is possible; background audio is not

- **Status:** Accepted (decision recorded; implementation is Phase 2)
- **Date:** 2026-08-13
- **Context:** the client asked whether their channel's videos can play inside the app
- **Research:** verified against live sources 2026-08-13; package resolution and APK size
  measured against this repo's own toolchain, thumbnail availability probed with live requests

## Context

The Anjuman runs its own YouTube channel. Phase 1 ships a thumbnail grid that hands off to the
YouTube app via `url_launcher` (zero ToS surface, zero cost — ADR text in `02 §5.6`). The client
asked whether a member could instead tap a video and have it play in place.

## Decision

**In-app playback is feasible and permitted.** When it is built:

1. **Player:** `youtube_player_iframe` (6.0.2, published 31 May 2026). It resolves cleanly on
   Flutter 3.44 / Dart 3.12 — verified by running `flutter pub add` against this project — and costs
   **~439 KB** in a release arm64 APK, measured before/after. `youtube_player_flutter` v10 is now a
   Material-controls wrapper over the same package; we take the raw player because its control set
   would need `material.dart` imports that violate the barrel rule.
2. **Content source: the admin CMS, not the Data API.** Admins paste a link. This needs no API key,
   has no quota, survives API changes, and lets the committee order videos by occasion rather than
   by upload date. If automatic channel sync is ever wanted, it runs in a **Cloud Function** —
   `channels.list` + `playlistItems.list`, 2 quota units per sync — so the API key never ships
   inside the APK. A key inside an installed app is extractable by anyone who downloads it.
3. **Thumbnails: `hqdefault.jpg` (480×360).** Probed live against three videos: `maxresdefault`
   and `sddefault` 404 on videos without a custom thumbnail and on older uploads. `hqdefault`,
   `mqdefault` and `default` exist for every video.
4. **Playback is thumbnail-gated** — the WebView is only created on tap. This bounds memory on
   low-end Android and is also the autoplay pattern YouTube's rules require.
5. **`url_launcher` stays** as a visible "Open in YouTube" action.

## The constraints this puts on our design

Embedding makes us an **API Client even with no API key** (ToS §IV definitions), so the Developer
Policies and Required Minimum Functionality bind us:

- **Nothing may be drawn over the player** — no scrim, no vignette, no watermark, no custom
  controls (RMF; Developer Policies §III.I.6). Our chrome frames the player, never covers it.
- **Ads must be allowed to play** (§III.I.5).
- Player viewport **≥ 200×200**, target 16:9 at ≥ 480×270. Tap-to-play thumbnails ≥ 120×70.
- The player must identify us via the `Referer` header, whose domain must be our `applicationId`
  (RMF, API Client Identity). **The package does not do this by default** — `origin` defaults to
  null and the referer falls back to `youtube-nocookie.com`. We must pass `origin` explicitly.
  The package also hardcodes `autoplay: 1`; that must be handled at the call site.

## The consequence the client must hear

**Background and screen-off playback of YouTube content is prohibited** — Developer Policies
§III.I.9 bans playing content "from a background player, meaning a player that is not displayed in
the page, tab, or screen that the user is viewing", and §III.I.7 separately bans isolating the
audio component.

This matters more here than in most apps. Members listen to nohas with the phone in a pocket, or
with the screen off, during majalis season. **Embedding YouTube cannot serve that.** The only
compliant routes are (a) hand off to the YouTube app, where the user's own Premium subscription may
permit it, or (b) host the audio ourselves, which is a different feature with different storage and
bandwidth costs.

Second consequence, smaller but worth stating: **related videos cannot be fully suppressed.** Since
25 Sept 2018 `rel=0` only restricts suggestions to the same channel. `strictRelatedVideos: true` is
the strongest mitigation available, and blocking them outright would violate §III.I.6. If "only our
content, ever" is a hard requirement, YouTube embedding cannot deliver it.

## Alternatives rejected

- **Data API v3 key inside the app** — extractable from the APK. Android application restrictions
  depend on `X-Android-Package`/`X-Android-Cert` headers that Google's own client libraries add;
  we could not verify a plain Dart `http` call sends them, so we do not rely on it.
- **`search.list` for channel listing** — its own quota bucket allows only 100 calls/day, which
  ~100 app launches would exhaust. `playlistItems.list` at 1 unit per 50 videos is the correct call.

## Sources

YouTube [API Services ToS](https://developers.google.com/youtube/terms/api-services-terms-of-service) ·
[Developer Policies](https://developers.google.com/youtube/terms/developer-policies) ·
[Required Minimum Functionality](https://developers.google.com/youtube/terms/required-minimum-functionality) ·
[Data API quota costs](https://developers.google.com/youtube/v3/determine_quota_cost) ·
[revision history](https://developers.google.com/youtube/v3/revision_history) ·
[youtube_player_iframe](https://pub.dev/packages/youtube_player_iframe) ·
[webview_flutter memory leak #96583](https://github.com/flutter/flutter/issues/96583)
