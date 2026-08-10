# ADR-0013 — YouTube as a thumbnail grid that launches the YouTube app

> Governs how video content appears in the app. No in-app player, no WebView embed, no stream
> extraction. Binds `gallery_albums/{id}/items/{itemId}` where `type == 'youtube'`, the gallery grid,
> `AndroidManifest.xml` `<queries>` and iOS `LSApplicationQueriesSchemes`.

**Status:** Accepted — 2026-08-10
**Deciders:** Lead engineer
**Related:** ADR-0002 (the one permitted WebView is elsewhere), `docs/16-RESEARCH-FINDINGS.md` §H

## Context

The Anjuman publishes recordings of majalis and nohas to YouTube. Three ways to surface them exist,
with very different costs:

- **Extracting stream URLs into `video_player`** gives the nicest in-app experience and **violates
  the YouTube Terms of Service**. Any package that does it is on the forbidden list in
  `docs/15-AI-EXECUTION-CONTRACT.md` §4. Not negotiable.
- **`youtube_player_iframe`** is the compliant embed path (official IFrame API, maintained), but it is
  a WebView with conditions: minimum **200×200 px** player, no autoplay until visible, no overlays
  conflicting with the player's own UI. A WebView costs tens of megabytes of RAM while alive, and the
  gallery is exactly the screen where we cannot afford it — a grid of players is unshippable, and one
  player on a detail route still competes with the 250 MB RSS budget on a device already holding
  decoded gallery bitmaps.
- **Thumbnail plus external launch** costs nothing: `https://img.youtube.com/vi/{id}/hqdefault.jpg`
  needs **no API key**, and `url_launcher` hands off to the installed YouTube app.

## Decision

**A thumbnail grid in-app; tapping opens the video in the YouTube app.**

- `gallery_albums/{id}/items/{itemId}` with `type: 'youtube'` stores the canonical watch `url` and a
  `thumbUrl`. `thumbUrl` defaults to `https://img.youtube.com/vi/{id}/hqdefault.jpg`; an admin may
  override it with an uploaded still.
- Thumbnails load through `cached_network_image` with `memCacheWidth` / `memCacheHeight` set — a
  decoded bitmap budget, not a URL, is what costs memory (research §B).
- Launch uses `url_launcher` with `LaunchMode.externalApplication`. `AndroidManifest.xml` declares the
  required `<queries>` block (sibling of `<application>`, not inside it) for `https`; iOS declares
  `LSApplicationQueriesSchemes`.
- If the YouTube app is not installed the link opens in the browser — acceptable, and no probing is
  needed. (Contrast WhatsApp, where `canLaunchUrl('https://wa.me/…')` is **not** an installed-check
  because a browser always claims `https`; that button probes the `whatsapp://` scheme instead.)
- **No `youtube_player_iframe`, no WebView, no stream extraction, no Data API key** in Phase 1.
- The Data Safety declaration and the DPDP notice both record that opening a video hands the request
  to Google/YouTube, and that thumbnail images are fetched from Google's servers.

## Consequences

**Positive**

- **Zero ToS surface.** We embed nothing and extract nothing; we link, which is what links are for.
- **Zero WebView cost.** No 60–150 MB RAM spike on the gallery, no second rendering engine in the
  process, no WebView-specific crash class on budget Android.
- No API key to store, rotate, or leak, and no quota to exhaust.
- Playback quality, captions, offline downloads and casting are all YouTube's, and all better than
  anything we would build.

**Negative — what this costs**

- **The member leaves the app.** The session ends at the tap. For a community app whose engagement is
  seasonal this is a real loss, and it is the strongest argument for revisiting this ADR in Phase 2
  with a single, tier-gated `youtube_player_iframe` detail route.
- **`hqdefault.jpg` is 480×360 and 4:3.** A 16:9 video's thumbnail arrives letterboxed with black
  bars. The grid must crop (`BoxFit.cover` with a 16:9 aspect box), not letterbox. `maxresdefault.jpg`
  is **not** used — it 404s for a large share of videos, which would produce broken tiles.
- **No title, duration, or view count** without the Data API. Every item's caption is admin-entered
  (`caption{en,ur,urLatn}`), which is more volunteer data entry and can drift from the real title.
- **A deleted or private video is undetectable.** YouTube serves a generic grey still rather than a
  404, so the tile looks fine and the tap fails. Admins must check links; a broken-link report path is
  in `docs/14-ADMIN-GUIDE.md`.
- **Thumbnails disclose the member's IP to Google.** Small, but it is a third-party transfer and must
  appear in the itemised DPDP notice. It also means thumbnails do not load offline unless already in
  the image cache.
- The tap target leaves our accessibility and RTL guarantees at the app boundary; nothing about the
  YouTube app is under our control, including its language.

## Alternatives considered

| Alternative | Rejected because |
|---|---|
| Extract stream URLs into `video_player` | **Violates the YouTube ToS.** Forbidden by the execution contract; would put the store listing at risk. |
| `youtube_player_iframe` inline in the gallery grid | A WebView per tile. Memory and frame budget both blown; unshippable on the target devices. |
| `youtube_player_iframe` on a single detail route | Compliant and technically viable, but it adds the app's second WebView (ADR-0002 already spends the first on the 3D Alam route), plus embed conditions to honour and a new dependency — for a benefit Phase 1 does not require. Documented as the Phase 2 option. |
| Self-hosting video in Cloud Storage | Egress cost on a donation-funded project, no adaptive bitrate, no transcoding pipeline, and the content already lives on YouTube. |
| YouTube Data API for titles and durations | An API key to manage, a quota to exhaust, and a network dependency on a screen that must degrade gracefully offline — to replace text an admin can type once. |
