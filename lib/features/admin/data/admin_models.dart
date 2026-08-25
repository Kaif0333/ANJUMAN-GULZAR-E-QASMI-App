import 'admin_text.dart';
import 'admin_time.dart';
import 'localized_draft.dart';

/// Plain models for the three content editors.
///
/// **No Firebase type appears here** (contract §6): the repository maps
/// snapshots into these and back, so every editor screen is testable without a
/// backend and the rules contract is enforced in exactly one place.
///
/// Every field, every key set and every constraint below is taken from
/// `firestore.rules` — the deployed contract — cross-read against
/// `docs/04-DATA-MODEL.md` §6/§7. Where the two differ, the rules win and the
/// difference is called out in a comment, because a write that disagrees with
/// the rules fails as a bare `permission-denied` with no field named.

/// `events.status` — members read `published` **and** `cancelled`; a
/// cancellation must stay visible (`04 §6`).
enum MajlisStatus {
  draft('draft'),
  published('published'),
  cancelled('cancelled');

  const MajlisStatus(this.key);
  final String key;

  static MajlisStatus fromKey(String? key) {
    for (final s in MajlisStatus.values) {
      if (s.key == key) return s;
    }
    return MajlisStatus.draft;
  }
}

/// `announcements.status` — `archived` hides without deleting (FR-312).
enum AnnouncementStatus {
  draft('draft'),
  published('published'),
  archived('archived');

  const AnnouncementStatus(this.key);
  final String key;

  static AnnouncementStatus fromKey(String? key) {
    for (final s in AnnouncementStatus.values) {
      if (s.key == key) return s;
    }
    return AnnouncementStatus.draft;
  }
}

/// `committee.status` — draft-first (FR-276); a draft entry is invisible to
/// members, which is also how a member is taken off the public roster.
enum CommitteeStatus {
  draft('draft'),
  published('published');

  const CommitteeStatus(this.key);
  final String key;

  static CommitteeStatus fromKey(String? key) =>
      key == 'published' ? CommitteeStatus.published : CommitteeStatus.draft;
}

/// Why a draft cannot be saved. The screen turns each into a localised
/// message; the repository refuses the write if one survives, so a contract
/// violation never reaches Firestore to come back as `permission-denied`.
enum DraftProblem {
  /// FR-272 — saving with `en` empty is blocked outright.
  englishMissing,

  /// A required localised field is empty in every locale.
  allLocalesEmpty,

  /// A locale exceeds the per-locale cap owned by `04 §6/§7`.
  tooLong,

  /// `endAt` must be `> startAt` (rules) …
  endNotAfterStart,

  /// … and the span may not exceed 18 h (`04 §6`).
  spanTooLong,

  /// `hijri.m` 1–12, `hijri.d` 1–30 (rules).
  hijriOutOfRange,

  /// `mapUrl` must parse and be https (FR-300 table).
  mapUrlInvalid,

  /// `phoneE164` / `whatsappE164` must match `^\+[1-9]\d{7,14}$` (rules).
  phoneInvalid,

  /// `priority` is an int 0–2 (rules).
  priorityOutOfRange,
}

/// One majlis, as the editor holds it.
class MajlisDraft {
  MajlisDraft({
    this.id,
    LocalizedDraft? title,
    LocalizedDraft? description,
    LocalizedDraft? speaker,
    LocalizedDraft? venueName,
    DateTime? startWall,
    DateTime? endWall,
    this.hijriYear = 1447,
    this.hijriMonth = 1,
    this.hijriDay = 1,
    LocalizedDraft? hijriLabel,
    this.mapUrl = '',
    this.imageUrl,
    this.status = MajlisStatus.draft,
    this.notifyOnPublish = true,
    this.createdAt,
    this.reminderSentAt,
    this.storedStartInstant,
  }) : title = title ?? LocalizedDraft(),
       description = description ?? LocalizedDraft(),
       speaker = speaker ?? LocalizedDraft(),
       venueName = venueName ?? LocalizedDraft(),
       hijriLabel = hijriLabel ?? LocalizedDraft(),
       startWall = startWall ?? _defaultStart(),
       endWall = endWall ?? _defaultStart().add(const Duration(hours: 2));

  /// 20:00 on the next venue day — the hour a majlis actually begins, so the
  /// common case is two taps rather than six.
  static DateTime _defaultStart() {
    final tomorrow = AdminTime.toWallClock(
      DateTime.now().toUtc(),
    ).add(const Duration(days: 1));
    return DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 20);
  }

  /// Null until the first save — the Firestore auto-ID.
  final String? id;

  final LocalizedDraft title;
  final LocalizedDraft description;
  final LocalizedDraft speaker;
  final LocalizedDraft venueName;

  /// Venue wall clock, never the device's. See [AdminTime].
  DateTime startWall;
  DateTime endWall;

  int hijriYear;
  int hijriMonth;
  int hijriDay;
  final LocalizedDraft hijriLabel;

  String mapUrl;

  /// `events.imageUrl` — the venue / cover photograph (ADR-0021 D11), a
  /// Storage download URL under `events/{eventId}/`. Null when there is
  /// none. Loaded from the document and updated by the editor the moment an
  /// upload lands, so a later plain save never wipes it.
  String? imageUrl;

  /// A photograph chosen for a majlis that has no document yet, held as the
  /// picker's file path until the first save creates the id the Storage
  /// path needs. Never written to Firestore.
  String? pendingImagePath;

  MajlisStatus status;
  bool notifyOnPublish;

  /// Carried through untouched on edit — `createdAt` is written once and never
  /// modified (FR-275).
  final DateTime? createdAt;

  /// `reminderSentAt` is a **meaningful null** (`04 §6`): the scheduler
  /// queries `isEqualTo: null`, which matches an explicit null and not a
  /// missing field, so the key is always present.
  final DateTime? reminderSentAt;

  /// What `startAt` held when this document was loaded, so a move of more
  /// than [AdminTime.reminderRearmThreshold] can clear the reminder (EC-067).
  final DateTime? storedStartInstant;

  bool get isNew => id == null;

  DateTime get startInstant => AdminTime.toInstant(startWall);
  DateTime get endInstant => AdminTime.toInstant(endWall);
  Duration get span => endInstant.difference(startInstant);

  String get localDayKey => AdminTime.communityDayKey(startWall);
  bool get crossesMidnight => AdminTime.crossesMidnight(startWall, endWall);

  /// True when the start moved far enough to make an already-sent reminder
  /// wrong, so the scheduler must be allowed to send again.
  bool get reminderNeedsRearm {
    final stored = storedStartInstant;
    if (stored == null) return false;
    return startInstant.difference(stored).abs() >
        AdminTime.reminderRearmThreshold;
  }

  Set<DraftProblem> validate() {
    final problems = <DraftProblem>{};
    problems.addAll(_requiredText(title, 120));
    problems.addAll(_requiredText(venueName, 160));
    if (description.longest > 4000) problems.add(DraftProblem.tooLong);
    if (speaker.longest > 120) problems.add(DraftProblem.tooLong);
    if (hijriLabel.longest > 120) problems.add(DraftProblem.tooLong);
    if (!endInstant.isAfter(startInstant)) {
      problems.add(DraftProblem.endNotAfterStart);
    } else if (span > AdminTime.maxSpan) {
      problems.add(DraftProblem.spanTooLong);
    }
    if (hijriMonth < 1 ||
        hijriMonth > 12 ||
        hijriDay < 1 ||
        hijriDay > 30 ||
        hijriYear < 1300 ||
        hijriYear > 1600) {
      problems.add(DraftProblem.hijriOutOfRange);
    }
    if (!_mapUrlOk(mapUrl)) problems.add(DraftProblem.mapUrlInvalid);
    return problems;
  }
}

/// One announcement.
class AnnouncementDraft {
  AnnouncementDraft({
    this.id,
    LocalizedDraft? title,
    LocalizedDraft? body,
    this.priority = 0,
    this.status = AnnouncementStatus.draft,
    this.notifyOnPublish = true,
    this.createdAt,
    this.publishedAt,
  }) : title = title ?? LocalizedDraft(),
       body = body ?? LocalizedDraft();

  final String? id;
  final LocalizedDraft title;
  final LocalizedDraft body;

  /// `0` normal · `1` important · `2` urgent. An **int**, never a string
  /// (`04 §7.3`). Presentation only — it never changes the channel, never
  /// plays a sound, never bypasses a preference (FR-311).
  int priority;
  AnnouncementStatus status;
  bool notifyOnPublish;

  final DateTime? createdAt;
  final DateTime? publishedAt;

  bool get isNew => id == null;

  Set<DraftProblem> validate() {
    final problems = <DraftProblem>{};
    problems.addAll(_requiredText(title, 120));
    problems.addAll(_requiredText(body, 4000));
    if (priority < 0 || priority > 2) {
      problems.add(DraftProblem.priorityOutOfRange);
    }
    return problems;
  }
}

/// One committee entry. **Content, not an account** (FR-330): creating one
/// grants no login and no admin right, and it never appears in the members
/// directory.
class CommitteeDraft {
  CommitteeDraft({
    this.id,
    LocalizedDraft? name,
    LocalizedDraft? designation,
    this.phoneInput = '',
    this.photoUrl = '',
    this.sortOrder = 1000,
    this.status = CommitteeStatus.draft,
  }) : name = name ?? LocalizedDraft(),
       designation = designation ?? LocalizedDraft();

  final String? id;
  final LocalizedDraft name;
  final LocalizedDraft designation;

  /// Exactly what the admin typed. Normalised to E.164 on save (FR-331); the
  /// raw form is never stored for a committee entry — `04 §7.5` defines only
  /// `phoneE164`.
  ///
  /// ONE number per person (ADR-0021 D2). There is no WhatsApp number on a
  /// draft any more; the repository deletes a stored `whatsappE164` on the
  /// next edit.
  String phoneInput;

  /// Rules quirk, deliberately mirrored: `committee` validates
  /// `opt(d().photoUrl, 800)` **without** a `has()` guard, so the key must be
  /// present on every write or the whole condition errors and the write is
  /// refused. An entry with no photograph therefore stores `''`, and the
  /// reader treats empty as absent. See the report note on `04 §7.5`.
  String photoUrl;

  /// ADR-0021 D1: never shown, never typed. A new entry is appended — the
  /// repository assigns `now.millisecondsSinceEpoch` on create — and an edit
  /// keeps the stored value, so the roster order is the order of entry.
  int sortOrder;
  CommitteeStatus status;

  bool get isNew => id == null;

  String? get phoneE164 =>
      phoneInput.trim().isEmpty ? null : AdminText.toE164(phoneInput);

  Set<DraftProblem> validate() {
    final problems = <DraftProblem>{};
    problems.addAll(_requiredText(name, 80));
    problems.addAll(_requiredText(designation, 80));
    if (phoneInput.trim().isNotEmpty && phoneE164 == null) {
      problems.add(DraftProblem.phoneInvalid);
    }
    return problems;
  }
}

/// A list as the editor sees it, including whether Firestore answered from
/// its cache — the offline signal that disables every write control
/// (FR-279 shared state). `connectivity_plus` is approved but not installed,
/// and snapshot metadata is a truer signal anyway: it reports whether *this
/// query* reached the server, not whether a radio is on.
class AdminListState<T> {
  const AdminListState({
    required this.items,
    required this.fromCache,
    required this.hasMore,
  });

  final List<T> items;
  final bool fromCache;
  final bool hasMore;

  bool get isEmpty => items.isEmpty;
}

/// Why a write failed, in terms an admin can act on.
enum AdminFailureKind {
  /// The rules refused it. Almost always: the admin claim was revoked, or the
  /// document shape drifted from the contract.
  permissionDenied,

  /// No connection. Admin writes are never queued optimistically — a queued
  /// approval that silently applies hours later is worse than a blocked
  /// button (FR-279).
  offline,

  /// The draft is invalid. Caught before the write so the failure names a
  /// field instead of arriving as a bare `permission-denied`.
  invalidDraft,

  /// Nobody is signed in, or the session expired mid-edit.
  notSignedIn,

  /// No Firebase app exists at all — an unconfigured host, or an init failure
  /// `bootstrap` swallowed. The editors render their designed unavailable
  /// state rather than throwing on construction: a CMS that cannot reach the
  /// backend must say so, not appear to work.
  backendUnavailable,

  unknown,
}

class AdminFailure implements Exception {
  const AdminFailure(this.kind, {this.code, this.problems = const {}});

  final AdminFailureKind kind;

  /// The provider's own code, shown verbatim beside the message — an admin
  /// reporting `permission-denied` to the developer is worth more than a
  /// tidy sentence (§2.7 error taxonomy).
  final String? code;

  final Set<DraftProblem> problems;

  @override
  String toString() => 'AdminFailure(${kind.name}, $code)';
}

// ── shared validation ──────────────────────────────────────────────────────

/// A required localised field: English is mandatory (FR-272) and no locale may
/// exceed the cap that `04` owns.
Set<DraftProblem> _requiredText(LocalizedDraft draft, int max) {
  final problems = <DraftProblem>{};
  if (draft.isEmpty) {
    problems.add(DraftProblem.allLocalesEmpty);
  } else if (!draft.has(AdminLocale.en)) {
    problems.add(DraftProblem.englishMissing);
  }
  if (draft.longest > max) problems.add(DraftProblem.tooLong);
  return problems;
}

/// `mapUrl` is optional, but when present it must parse and be https — it is
/// handed straight to `url_launcher`.
bool _mapUrlOk(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return true;
  if (trimmed.length > 800) return false;
  final uri = Uri.tryParse(trimmed);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
}
