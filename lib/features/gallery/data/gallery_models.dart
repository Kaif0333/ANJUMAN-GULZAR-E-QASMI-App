import '../../admin/data/localized_draft.dart';

/// Plain models for `gallery_albums/{id}` and `gallery_albums/{id}/items/{id}`.
///
/// **No Firebase type appears here** (contract §6): the repository maps
/// snapshots into these and back, so both the member gallery and the admin
/// editor are testable without a backend and the rules contract is enforced
/// in exactly one place.
///
/// Every field and every cap below is taken from `firestore.rules` — the
/// deployed contract — cross-read against `docs/04-DATA-MODEL.md` §7.4. Where
/// the two differ the rules win, because a write that disagrees with them
/// comes back as a bare `permission-denied` naming no field.
///
/// [LocalizedDraft] is reused from the admin data layer rather than
/// re-declared: it already implements the §2 fallback chains exactly, and a
/// second copy would be the thing that eventually disagrees with what the
/// admin sees while typing.

/// `gallery_albums.status` — the members-side queries constrain on this, and
/// the rules refuse anything outside the pair.
enum GalleryStatus {
  draft('draft'),
  published('published');

  const GalleryStatus(this.key);
  final String key;

  static GalleryStatus fromKey(String? key) =>
      key == 'published' ? GalleryStatus.published : GalleryStatus.draft;
}

/// `items.type`. The editor authors [photo] and [document]; see the note on
/// [GalleryItem] for the other two.
enum GalleryItemKind {
  photo('photo'),
  youtube('youtube'),
  link('link'),

  /// ADR-0021 D4 — a PDF in Storage under the album's path, carrying a
  /// display `name` and no thumbnail. Members open it in the system viewer.
  document('document');

  const GalleryItemKind(this.key);
  final String key;

  static GalleryItemKind? fromKey(String? key) {
    for (final kind in GalleryItemKind.values) {
      if (kind.key == key) return kind;
    }
    return null;
  }
}

/// Why an album draft cannot be saved. Deliberately the same three shapes the
/// other editors use, so the portal speaks with one voice.
enum GalleryProblem {
  /// FR-272 — saving with `en` empty is blocked outright.
  englishMissing,

  /// The title is empty in every locale.
  allLocalesEmpty,

  /// A locale exceeds the 120-character cap `04 §7.4` owns.
  tooLong,
}

/// One album, as both sides hold it.
class GalleryAlbum {
  GalleryAlbum({
    this.id,
    LocalizedDraft? title,
    this.coverUrl = '',
    this.itemCount = 0,
    this.photoCount = 0,
    this.eventId,
    this.status = GalleryStatus.draft,
    this.createdAt,
  }) : title = title ?? LocalizedDraft();

  /// ≤ 120 per locale (`04 §7.4`).
  static const titleMaxChars = 120;

  /// Null until the first save — the Firestore auto-ID.
  final String? id;

  final LocalizedDraft title;

  /// The https download URL of one of this album's own photographs. Empty
  /// rather than null when unset: `opt()` in the rules is guarded by `has()`
  /// here, so the key is genuinely optional and an empty string is written as
  /// a field deletion instead.
  String coverUrl;

  /// Denormalised (`04 §7.4`). Maintained by the editor in the same
  /// `WriteBatch` as the item write — never by a trigger, because two writers
  /// guarantee drift.
  final int itemCount;

  /// Photographs only — `type == 'photo'`, excluding `youtube` and `link`.
  ///
  /// The member Gallery grid cannot read a subcollection, so this is the only
  /// way it can know whether an album holds a photograph. Filtering on
  /// [itemCount] instead drew a Gallery card for every published video (each
  /// gets its own album with `itemCount: 1`) which then opened to "no
  /// photographs yet" — a dead end the access model forbids. Same writer,
  /// same batch as [itemCount].
  final int photoCount;

  /// Optional link to `events/{id}`. Not authored yet; carried through
  /// untouched on edit so a future editor can set it without this file
  /// silently dropping it.
  final String? eventId;

  GalleryStatus status;
  final DateTime? createdAt;

  bool get isNew => id == null;

  /// Items that are not photographs — documents, or a video filed into this
  /// album. The album document carries no per-kind count beyond [photoCount]
  /// (the rules' `hasOnly` fixes its shape), so this is the only number the
  /// member list can show beside the photographs: "2 files".
  int get otherCount => itemCount > photoCount ? itemCount - photoCount : 0;

  /// **FR-180** — an album with no photographs is hidden from members. An
  /// album is created before its items are uploaded, so a freshly published
  /// empty album would otherwise be an empty room with a door.
  ///
  /// Still `photoCount`, not `itemCount`, after ADR-0021 D4: the album
  /// document cannot tell a document from a video link, and a video-only
  /// album (one per published YouTube link) must stay off the Gallery. A
  /// document therefore reaches members inside an album that also holds a
  /// photograph; the editor says so where it matters.
  bool get visibleToMembers =>
      status == GalleryStatus.published && photoCount > 0;

  Set<GalleryProblem> validate() {
    final problems = <GalleryProblem>{};
    if (title.isEmpty) {
      problems.add(GalleryProblem.allLocalesEmpty);
    } else if (!title.has(AdminLocale.en)) {
      problems.add(GalleryProblem.englishMissing);
    }
    if (title.longest > titleMaxChars) problems.add(GalleryProblem.tooLong);
    return problems;
  }
}

/// One item inside an album.
///
/// The editor authors **photographs and documents**. `youtube` and `link`
/// are in the data model because `02 §5.7` reads the same subcollection for
/// the Videos screen, but neither is created here and neither is shown in
/// the member album: an item this app cannot open would be a tile that does
/// nothing, which is the dead end the access model forbids.
class GalleryItem {
  const GalleryItem({
    required this.id,
    required this.kind,
    required this.url,
    required this.thumbUrl,
    required this.caption,
    required this.sortOrder,
    this.name = '',
  });

  /// ≤ 200 per locale (`04 §7.4`).
  static const captionMaxChars = 200;

  /// ≤ 160 — `firestore.rules` `str(d().name, 160)` (ADR-0021 D4).
  static const nameMaxChars = 160;

  /// Step 10 — the spacing [saveOrder] rewrites a dragged album to
  /// (`04 §7.4`). New items no longer use it: ADR-0021 D1 appends them at
  /// the wall-clock millisecond, so a fresh upload always lands last.
  static const sortStep = 10;

  final String id;
  final GalleryItemKind kind;

  /// `photo` → the Storage download URL of the ≤ 1920 px derivative.
  /// `document` → the Storage download URL of the PDF.
  final String url;

  /// Required for `photo` by the rules — the 480 px derivative. The grid
  /// paints this; the viewer paints [url]. Empty for a `document`.
  final String thumbUrl;

  final LocalizedDraft caption;
  final int sortOrder;

  /// Required for `document` by the rules — the display name members see on
  /// the tile. Empty for every other kind.
  final String name;

  bool get isDocument => kind == GalleryItemKind.document;

  GalleryItem copyWith({int? sortOrder, String? name}) => GalleryItem(
    id: id,
    kind: kind,
    url: url,
    thumbUrl: thumbUrl,
    caption: caption,
    sortOrder: sortOrder ?? this.sortOrder,
    name: name ?? this.name,
  );
}

/// How the member Gallery orders "All Albums". The query itself is fixed
/// (`status == published`, newest first — index #17); the sort is applied
/// to the page in hand, so changing it costs no read.
enum GallerySort { newest, oldest, name }

/// A list as a screen sees it, including whether Firestore answered from its
/// cache — the honest offline signal, because it says whether *this query*
/// reached the server rather than whether a radio is on.
class GalleryListState<T> {
  const GalleryListState({
    required this.items,
    required this.fromCache,
    required this.hasMore,
  });

  final List<T> items;
  final bool fromCache;
  final bool hasMore;

  bool get isEmpty => items.isEmpty;
}

/// Where one photograph has got to. **Per file, never per batch** (FR-326):
/// if one of forty fails, the other thirty-nine are already saved and only
/// that one is retried.
enum GalleryUploadPhase {
  /// Queued behind the uploads ahead of it.
  waiting,

  /// Being resized and re-encoded on the device (FR-277).
  preparing,

  /// Bytes in flight to Storage.
  uploading,

  /// Storage object written and the item document committed.
  done,

  /// Stopped. [GalleryUploadTask.error] says why, and the row offers a retry.
  failed,
}

/// Why one photograph or document could not be added.
enum GalleryUploadError {
  /// A photograph still over 2 MB after compression (FR-277) — a scan or a
  /// poster, not a photograph — or a document over the 20 MB Storage cap
  /// (ADR-0021 D4).
  tooLarge,

  /// Nothing in the file the device can decode as an image.
  unreadable,

  /// The rules refused the write, almost always a revoked admin claim.
  refused,

  /// No usable connection.
  offline,

  /// Stopped deliberately, by leaving the screen or tapping cancel.
  cancelled,

  unknown,
}

/// One photograph or document on its way into an album.
///
/// Mutable and identity-stable on [id]: the id is the Firestore document id,
/// minted on the client **before** anything is written, so the Storage object
/// name, the retry and the row that shows progress all refer to the same
/// thing without a round trip.
class GalleryUploadTask {
  GalleryUploadTask({
    required this.id,
    required this.sourcePath,
    required this.label,
    required this.sortOrder,
    this.kind = GalleryItemKind.photo,
  });

  final String id;

  /// [GalleryItemKind.photo] goes through the resize pipeline;
  /// [GalleryItemKind.document] is uploaded as the bytes the admin chose.
  final GalleryItemKind kind;

  /// The picked file on disk. Kept so a failed upload can be retried without
  /// asking the admin to find the photograph again.
  final String sourcePath;

  /// The file name as the picker reported it — shown to the admin so they can
  /// tell which of forty rows failed. It is **never** used as the Storage
  /// object name: `storage.rules` requires `^[A-Za-z0-9._-]{1,128}$` and a
  /// real camera roll is full of spaces, brackets and Urdu.
  final String label;

  final int sortOrder;

  GalleryUploadPhase phase = GalleryUploadPhase.waiting;

  /// 0…1 across prepare + transfer, so the row does not jump backwards when
  /// compression hands over to the network.
  double progress = 0;

  GalleryUploadError? error;

  bool get isFinished =>
      phase == GalleryUploadPhase.done || phase == GalleryUploadPhase.failed;
}

/// Why a gallery write failed, in terms an admin can act on.
enum GalleryFailureKind {
  permissionDenied,
  offline,
  invalidDraft,
  notSignedIn,

  /// No Firebase app at all — an unconfigured host, or an init failure the
  /// bootstrap swallowed. The editor renders its designed unavailable state
  /// rather than appearing to work.
  backendUnavailable,

  /// FR-327 — an album is deleted only once it is empty, so a delete can
  /// never orphan a Storage object.
  albumNotEmpty,

  unknown,
}

class GalleryFailure implements Exception {
  const GalleryFailure(this.kind, {this.code, this.problems = const {}});

  final GalleryFailureKind kind;

  /// The provider's own code, shown verbatim beside the message — an admin
  /// reporting `permission-denied` to the developer is worth more than a tidy
  /// sentence.
  final String? code;

  final Set<GalleryProblem> problems;

  @override
  String toString() => 'GalleryFailure(${kind.name}, $code)';
}
