import '../../../core/l10n/app_language.dart';
import '../../admin/data/admin_models.dart';
import '../../admin/data/localized_draft.dart';
import 'youtube_link.dart';

/// Plain models for the Videos list and its editor.
///
/// **No Firebase type appears here** (contract §6) — [VideoRepository] maps
/// snapshots into these and back, so both screens are testable without a
/// backend.
///
/// `LocalizedDraft`, `AdminLocale`, `AdminFailure` and `DraftProblem` are
/// reused from `features/admin/data` rather than re-declared. They are not
/// admin-specific: they are the project's `L10n` map (`04 §2`), its locale
/// keys, and the deployed-rules failure taxonomy. A second copy of the
/// `04 §2` fallback chain is exactly the kind of drift that ends with an Urdu
/// reader seeing an empty title.

/// Where a video lives, and therefore what a video *is* in this app.
///
/// `04 §7.4` puts YouTube content in `gallery_albums/{id}/items/{itemId}` with
/// `type: 'youtube'`, storing the 11-char ID in `url`. There is no `videos`
/// collection and inventing one is forbidden (contract: a field — or a
/// collection — not in `04` does not exist).
///
/// The consequence, and the reason this file talks about albums at all:
/// **`items` carries no `status` of its own**, and the deployed rules
/// (`firestore.rules`, generated from `05 §5`) validate items with
/// `hasOnly(['type','url','thumbUrl','caption','sortOrder'])` — so a
/// per-video publish flag cannot be written. Draft/publish therefore lives on
/// the **parent album**, which is what `gallery_albums.status` already means
/// and what members are already filtered by.
///
/// So the editor gives each video its own single-item album. See
/// [VideoRepository] for the two other consequences (the read fan-out, and
/// what happens to a video an admin filed into a shared photo album).
class CommunityVideo {
  const CommunityVideo({
    required this.albumId,
    required this.itemId,
    required this.videoId,
    required this.title,
    required this.thumbnailUrl,
    required this.sortOrder,
    required this.published,
    required this.albumItemCount,
  });

  /// `gallery_albums/{albumId}` — the publish unit.
  final String albumId;

  /// `gallery_albums/{albumId}/items/{itemId}` — the video itself.
  final String itemId;

  /// The 11-char YouTube ID, exactly as stored in `items.url`.
  final String videoId;

  /// `items.caption` (`04 §7.4`), which is the only title this app has: with
  /// no Data API there is no real YouTube title to read, so a committee
  /// member types it once in three languages (ADR-0013, "Negative" note 3).
  final LocalizedDraft title;

  /// `items.thumbUrl`. Stored rather than derived because ADR-0013 lets an
  /// admin override it with an uploaded still; [YouTubeLink.thumbnailUrl] is
  /// the fallback when the stored value is missing or unusable.
  final String thumbnailUrl;

  final int sortOrder;

  /// The parent album is `published`. Members only ever receive these — the
  /// filter is in the query and enforced by rules, never on the client
  /// (FR-195 states the same rule for announcements).
  final bool published;

  /// How many items the parent album holds. `1` means this video owns its
  /// album and the editor may publish, unpublish and delete it freely.
  /// Anything larger means it was filed into a gallery album alongside other
  /// content, and its visibility belongs to that album — see
  /// [VideoDraft.ownsAlbum].
  final int albumItemCount;

  /// The watch URL handed to `url_launcher` (FR-190).
  String get watchUrl => YouTubeLink.watchUrl(videoId);
}

/// `gallery_albums.status`, as a video is allowed to use it. `04 §7.4` permits
/// `draft|published` and nothing else.
enum VideoStatus {
  draft('draft'),
  published('published');

  const VideoStatus(this.key);

  final String key;

  static VideoStatus fromKey(String? key) =>
      key == 'published' ? VideoStatus.published : VideoStatus.draft;
}

/// One video as the editor holds it.
class VideoDraft {
  VideoDraft({
    this.albumId,
    this.itemId,
    LocalizedDraft? title,
    this.linkInput = '',
    this.sortOrder = 1000,
    this.status = VideoStatus.draft,
    this.albumItemCount = 1,
  }) : title = title ?? LocalizedDraft();

  /// Rebuilds an editable draft from a stored entry. The link field is seeded
  /// with the canonical watch URL rather than the bare ID: an admin opening an
  /// existing entry should see something they recognise and can re-share.
  factory VideoDraft.from(CommunityVideo video) => VideoDraft(
    albumId: video.albumId,
    itemId: video.itemId,
    title: video.title.copy(),
    linkInput: YouTubeLink.watchUrl(video.videoId),
    sortOrder: video.sortOrder,
    status: video.published ? VideoStatus.published : VideoStatus.draft,
    albumItemCount: video.albumItemCount,
  );

  /// Null until the first save.
  final String? albumId;
  final String? itemId;

  /// Written to BOTH `items.caption` (≤ 200) and the parent album's `title`
  /// (≤ 120). The tighter cap is the one the editor enforces.
  final LocalizedDraft title;

  /// Exactly what the admin pasted. Never stored — [videoId] is (FR-191).
  String linkInput;

  int sortOrder;
  VideoStatus status;

  final int albumItemCount;

  bool get isNew => albumId == null || itemId == null;

  /// The parsed ID, or null when the pasted text is not a YouTube link.
  String? get videoId => YouTubeLink.idFrom(linkInput);

  /// The still shown in the editor preview and stored as `items.thumbUrl`.
  String? get thumbnailUrl {
    final id = videoId;
    return id == null ? null : YouTubeLink.thumbnailUrl(id);
  }

  /// True when this video is the only thing in its album, which is how the
  /// editor creates them. When it is false the album holds other gallery
  /// content, so publishing or deleting the album would take that content
  /// with it — the editor refuses both and says why.
  bool get ownsAlbum => isNew || albumItemCount <= 1;

  /// The per-locale cap enforced in the editor, from `04 §7.4`
  /// (`gallery_albums.title` ≤ 120).
  static const titleMaxChars = 120;

  /// Reuses the shared taxonomy so the editor can render the same messages as
  /// the three content editors. A missing or unparseable link is reported
  /// separately by [videoId] — `DraftProblem` belongs to the admin content
  /// model and this feature does not extend it.
  Set<DraftProblem> validate() {
    final problems = <DraftProblem>{};
    if (title.isEmpty) {
      problems.add(DraftProblem.allLocalesEmpty);
    } else if (!title.has(AdminLocale.en)) {
      problems.add(DraftProblem.englishMissing);
    }
    if (title.longest > titleMaxChars) problems.add(DraftProblem.tooLong);
    return problems;
  }
}

/// A list as a screen sees it, including whether Firestore answered from its
/// cache. `isFromCache` is the honest offline signal: it reports whether
/// *this query* reached the server, not whether a radio is on.
class VideoListState {
  const VideoListState({
    required this.videos,
    required this.fromCache,
    required this.moreAlbumsExist,
  });

  static const empty = VideoListState(
    videos: [],
    fromCache: false,
    moreAlbumsExist: false,
  );

  final List<CommunityVideo> videos;
  final bool fromCache;

  /// True when the album scan hit its ceiling, so there may be videos this
  /// list does not show. Surfaced rather than hidden — see [VideoRepository].
  final bool moreAlbumsExist;

  bool get isEmpty => videos.isEmpty;
}

/// The content locale a reader of [language] should be served.
///
/// Mirrors `adminLocaleOf` in the admin editor kit deliberately: that function
/// lives in the admin *presentation* layer, and a member-facing screen must
/// not import the admin portal to render a title. Read from the app's own
/// language setting rather than `Localizations.localeOf`, because Urdu and
/// Roman Urdu share a language code (`16 §E`).
AdminLocale contentLocaleOf(AppLanguage? language) => switch (language) {
  AppLanguage.ur => AdminLocale.ur,
  AppLanguage.urLatn => AdminLocale.urLatn,
  _ => AdminLocale.en,
};
