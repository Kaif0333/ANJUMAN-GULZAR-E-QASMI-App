/// The ONLY place the app-settings surface touches Firebase (contract §6
/// repository rule). `app_settings_screen.dart` reads the providers at the
/// foot of this file and never imports a Firebase type.
///
/// Authority: `docs/05-SECURITY.md` §5 — the **deployed** `firestore.rules`
/// for `config/app`, `config/donation` and `config/calendar` — cross-read
/// against `docs/04-DATA-MODEL.md` §5, `docs/02-SPECIFICATION.md` §6.10/§6.11
/// (`ADD`, `ADB`) and `docs/14-ADMIN-GUIDE.md` §5.3, §7 and §11.
///
/// Three properties of those rules drive the whole design, and each one has
/// already caused a class of silent `permission-denied` elsewhere in this
/// codebase, so they are stated once rather than rediscovered:
///
///  1. **An unguarded validator makes a key mandatory.** Reading an absent key
///     in a rules expression is an evaluation error that fails the whole
///     condition. `config/app` validates all five of its keys without a
///     `has()` guard, so **every write must carry all five** — which is why
///     [saveApp] always sends the complete document rather than the fields the
///     admin touched. The same is true of `donation.registrationNumber` and
///     `calendar.hijriOffsetDays`.
///  2. **`str(v, n)` requires `size() > 0`.** `minSupportedVersion`,
///     `privacyPolicyUrl`, `deletionUrl`, `upiId` and `payeeName` can never be
///     stored empty — which is exactly the Play/App Store requirement in
///     FR-342, enforced by the rules as well as by the editor.
///  3. **`hasOnly()` is evaluated against the RESULTING document**, so a
///     merge write is judged on the merged result. Every write here therefore
///     uses `SetOptions(merge: true)`: it creates the document when it is
///     absent, and it never destroys a key this editor does not model
///     (`donation.qrRemoteUrl`, `calendar.seasonStart`/`seasonEnd`).
///
/// **No `updatedAt` / `updatedBy` is written.** The `hasOnly()` key sets for
/// all three documents omit them, so writing one is refused outright. The
/// audit trail for `config/**` is server-side (`05 §11`, `config.written`),
/// which is also where the T6 donation-redirect alert lives.
library;

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/env/flavor.dart';
import 'admin_models.dart';
import 'admin_text.dart';
import 'localized_draft.dart';

/// Why a settings document cannot be saved. Each becomes one localised
/// sentence naming the fix, checked before the write so a contract violation
/// never reaches Firestore to come back as a bare `permission-denied` with no
/// field named.
enum ConfigProblem {
  /// FR-272 — English is required in every trilingual field.
  englishMissing,

  /// A locale exceeds the cap the rules enforce.
  tooLong,

  /// FR-342 — neither store link may be empty.
  urlRequired,

  /// FR-342 — and both must be full `https` addresses.
  urlNotHttps,

  /// `04 §5` — semver, compared as a parsed triple.
  versionFormat,

  /// FR-335 — `^[A-Za-z0-9._-]{2,64}@[A-Za-z]{2,32}$`.
  upiIdInvalid,

  /// FR-338 — the legal name funds are received under.
  payeeRequired,

  /// FR-338 — the registration number must appear beside the QR.
  registrationRequired,

  /// Rules: `hijriOffsetDays` is an int in `-2 … +2`.
  offsetOutOfRange,
}

/// The seeds this editor offers when a document has never been written.
///
/// A seed is only ever a *starting value in a text field*: nothing here is
/// written without an admin saving it.
abstract final class ConfigSeeds {
  /// The live Firebase Hosting site. Taken from the build define the app
  /// already uses for the member-facing Settings links, so the record in
  /// Firestore and the links shipped in the build cannot silently disagree.
  /// The literal is the fallback for a build with no define (a desktop host,
  /// or a `flutter test` run) and is the production site from
  /// `config/prod.example.json`.
  static const _fallbackSite = 'https://anjuman-gulzar-e-qasimi.web.app';

  static String get _site =>
      Env.webBaseUrl.isEmpty ? _fallbackSite : Env.webBaseUrl;

  /// Both pages are live and are the ones the app itself links to
  /// (`lib/features/settings/presentation/settings_screen.dart`) and the ones
  /// the Play listing declares (`docs/11-RELEASE-PLAYBOOK.md` §7).
  static String get privacyPolicyUrl => '$_site/privacy';

  static String get deletionUrl => '$_site/delete-account';

  /// **`0.0.0` blocks nobody**, and that is deliberate. Any other seed would
  /// mean an admin who opens this screen and presses Save has locked members
  /// out of the app without ever intending to (`14 §11` rule 8).
  static const minSupportedVersion = '0.0.0';

  /// The UPI ID and payee that ship inside the signed build today — see the
  /// header comment of `lib/features/donation/presentation/donation_screen.dart`,
  /// where the same value is the constant members actually see, and the
  /// bundled QR encodes it. Seeded here so the committee record starts equal
  /// to what is shipped; the screen says plainly that editing this record does
  /// not change what a member sees until the developer ships a new build.
  static const upiId = '9335152327@ibl';
  static const payeeName = 'Gulzar e Qasimi';

  /// The bundled QR asset, from `pubspec.yaml`. Shown read-only: an admin can
  /// see which QR is shipping, and cannot point the record at a file that is
  /// not in the build.
  static const qrAssetPath = 'assets/images/donation_qr.png';
}

/// `config/app` as the editor holds it (`05 §5`, `04 §5`).
class AppConfigDraft {
  AppConfigDraft({
    LocalizedDraft? aboutUs,
    LocalizedDraft? contact,
    String? privacyPolicyUrl,
    String? deletionUrl,
    String? minSupportedVersion,
    this.exists = false,
  }) : aboutUs = aboutUs ?? LocalizedDraft(),
       contact = contact ?? LocalizedDraft(),
       privacyPolicyUrl = privacyPolicyUrl ?? ConfigSeeds.privacyPolicyUrl,
       deletionUrl = deletionUrl ?? ConfigSeeds.deletionUrl,
       minSupportedVersion =
           minSupportedVersion ?? ConfigSeeds.minSupportedVersion,
       storedMinSupportedVersion =
           minSupportedVersion ?? ConfigSeeds.minSupportedVersion;

  final LocalizedDraft aboutUs;
  final LocalizedDraft contact;

  String privacyPolicyUrl;
  String deletionUrl;
  String minSupportedVersion;

  /// What the document held when it was loaded. FR-340 asks for a typed
  /// confirmation **when this value is being raised**; comparing against the
  /// stored value is how the editor knows the difference between an admin
  /// changing the gate and an admin saving the About text with the gate
  /// untouched.
  final String storedMinSupportedVersion;

  /// False when the document has never been written, so the editor can say
  /// that saving creates it rather than implying it is overwriting something.
  final bool exists;

  bool get versionChanged =>
      AdminText.line(minSupportedVersion) != storedMinSupportedVersion;

  AppConfigDraft copy() => AppConfigDraft(
    aboutUs: aboutUs.copy(),
    contact: contact.copy(),
    privacyPolicyUrl: privacyPolicyUrl,
    deletionUrl: deletionUrl,
    minSupportedVersion: storedMinSupportedVersion,
    exists: exists,
  )..minSupportedVersion = minSupportedVersion;

  Set<ConfigProblem> validate() {
    final problems = <ConfigProblem>{};
    problems.addAll(configTextProblems(aboutUs, 8000));
    problems.addAll(configTextProblems(contact, 2000));
    problems.addAll(configUrlProblems(privacyPolicyUrl));
    problems.addAll(configUrlProblems(deletionUrl));
    if (!_semver.hasMatch(AdminText.line(minSupportedVersion))) {
      problems.add(ConfigProblem.versionFormat);
    }
    return problems;
  }
}

/// `config/donation` as the editor holds it (`05 §5`, `04 §5`, FR-335…FR-338).
class DonationConfigDraft {
  DonationConfigDraft({
    String? upiId,
    String? payeeName,
    String? registrationNumber,
    LocalizedDraft? instructions,
    this.exists = false,
  }) : upiId = upiId ?? ConfigSeeds.upiId,
       payeeName = payeeName ?? ConfigSeeds.payeeName,
       registrationNumber = registrationNumber ?? '',
       instructions = instructions ?? LocalizedDraft();

  String upiId;
  String payeeName;

  /// Never seeded. It is a legal fact about the organisation that this app
  /// does not know, and inventing one would be inventing content.
  String registrationNumber;

  final LocalizedDraft instructions;
  final bool exists;

  /// FR-335 — stored lower-cased with bidi controls stripped.
  String get normalisedUpiId => AdminText.line(upiId).toLowerCase();

  DonationConfigDraft copy() => DonationConfigDraft(
    upiId: upiId,
    payeeName: payeeName,
    registrationNumber: registrationNumber,
    instructions: instructions.copy(),
    exists: exists,
  );

  Set<ConfigProblem> validate() {
    final problems = <ConfigProblem>{};
    if (!_upiId.hasMatch(normalisedUpiId)) {
      problems.add(ConfigProblem.upiIdInvalid);
    }
    final payee = AdminText.line(payeeName);
    if (payee.isEmpty || payee.length > 160) {
      problems.add(ConfigProblem.payeeRequired);
    }
    // FR-338: the store policy that permits a donation QR at all requires the
    // legal entity and its registration to appear beside it.
    final registration = AdminText.line(registrationNumber);
    if (registration.isEmpty || registration.length > 80) {
      problems.add(ConfigProblem.registrationRequired);
    }
    problems.addAll(configTextProblems(instructions, 4000));
    return problems;
  }
}

/// `config/calendar` as the editor holds it. Only `hijriOffsetDays` is
/// modelled: `seasonStart` / `seasonEnd` (FR-343) have no reader in this build
/// and are preserved untouched by the merge write.
class CalendarConfigDraft {
  CalendarConfigDraft({this.hijriOffsetDays = 0, this.exists = false});

  int hijriOffsetDays;
  final bool exists;

  /// The rules clamp this to `-2 … +2`; the editor offers exactly those five
  /// values so an out-of-range one cannot be typed in the first place.
  static const offsets = [-2, -1, 0, 1, 2];

  CalendarConfigDraft copy() =>
      CalendarConfigDraft(hijriOffsetDays: hijriOffsetDays, exists: exists);

  Set<ConfigProblem> validate() => offsets.contains(hijriOffsetDays)
      ? const <ConfigProblem>{}
      : const {ConfigProblem.offsetOutOfRange};
}

/// All three documents, loaded together, plus the one shared fact every write
/// control depends on: whether these reads reached the server (`02 §6.1`).
@immutable
class AdminConfigBundle {
  const AdminConfigBundle({
    required this.app,
    required this.donation,
    required this.calendar,
    required this.fromCache,
  });

  final AppConfigDraft app;
  final DonationConfigDraft donation;
  final CalendarConfigDraft calendar;
  final bool fromCache;
}

class AdminConfigRepository {
  AdminConfigRepository({FirebaseFirestore? db, FirebaseAuth? auth})
    : _db = db ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// A write that has not reached the server by now is reported as not saved.
  /// Firestore's write future does not complete while offline, and an admin
  /// staring at a spinner cannot tell a slow network from a lost edit.
  static const _writeTimeout = Duration(seconds: 20);

  DocumentReference<Map<String, dynamic>> get _app => _db.doc('config/app');
  DocumentReference<Map<String, dynamic>> get _donation =>
      _db.doc('config/donation');
  DocumentReference<Map<String, dynamic>> get _calendar =>
      _db.doc('config/calendar');

  // ── reads ────────────────────────────────────────────────────────────────

  /// All three in one round trip. One provider, one loading state, one error
  /// state and one Retry — three independent spinners on a settings hub is
  /// three chances to leave an admin looking at a half-loaded screen.
  Future<AdminConfigBundle> load() async {
    // `Future.wait` on a list, deliberately, and not the record `.wait`: the
    // record form wraps a failure in `ParallelWaitError`, which would bury the
    // typed [AdminFailure] the UI needs to tell "no permission" apart from
    // "no connection". A list rethrows the first real error unchanged.
    final docs = await Future.wait([
      _read(_app),
      _read(_donation),
      _read(_calendar),
    ]);
    final app = docs[0];
    final donation = docs[1];
    final calendar = docs[2];

    return AdminConfigBundle(
      app: AppConfigDraft(
        aboutUs: LocalizedDraft.fromMap(app.data['aboutUs']),
        contact: LocalizedDraft.fromMap(app.data['contact']),
        privacyPolicyUrl: _string(app.data['privacyPolicyUrl']),
        deletionUrl: _string(app.data['deletionUrl']),
        minSupportedVersion: _string(app.data['minSupportedVersion']),
        exists: app.exists,
      ),
      donation: DonationConfigDraft(
        upiId: _string(donation.data['upiId']),
        payeeName: _string(donation.data['payeeName']),
        registrationNumber: _string(donation.data['registrationNumber']) ?? '',
        instructions: LocalizedDraft.fromMap(donation.data['instructions']),
        exists: donation.exists,
      ),
      calendar: CalendarConfigDraft(
        hijriOffsetDays: _int(calendar.data['hijriOffsetDays']) ?? 0,
        exists: calendar.exists,
      ),
      fromCache: app.fromCache || donation.fromCache || calendar.fromCache,
    );
  }

  Future<_RawDoc> _read(DocumentReference<Map<String, dynamic>> ref) async {
    try {
      final snap = await ref.get();
      return _RawDoc(
        data: snap.data() ?? const <String, dynamic>{},
        exists: snap.exists,
        fromCache: snap.metadata.isFromCache,
      );
    } on FirebaseException catch (e) {
      throw AdminFailure(_kindOf(e.code), code: e.code);
    }
  }

  // ── writes ───────────────────────────────────────────────────────────────

  /// `config/app` — always the complete five-key document (see the header,
  /// point 1). `merge: true` so a future key this editor does not model is
  /// never destroyed.
  Future<void> saveApp(AppConfigDraft draft) async {
    _requireUid();
    _requireValid(draft.validate());
    await _write(
      _app.set(<String, Object?>{
        'minSupportedVersion': AdminText.line(draft.minSupportedVersion),
        'aboutUs': draft.aboutUs.toMap(multiline: true),
        'contact': draft.contact.toMap(multiline: true),
        'privacyPolicyUrl': AdminText.line(draft.privacyPolicyUrl),
        'deletionUrl': AdminText.line(draft.deletionUrl),
      }, SetOptions(merge: true)),
    );
  }

  /// `config/donation` — threat T6. The rules validate `registrationNumber`
  /// without a `has()` guard, so the key is mandatory on every write;
  /// `qrRemoteUrl` is not modelled here and the merge leaves it alone.
  Future<void> saveDonation(DonationConfigDraft draft) async {
    _requireUid();
    _requireValid(draft.validate());
    await _write(
      _donation.set(<String, Object?>{
        'qrAssetPath': ConfigSeeds.qrAssetPath,
        'upiId': draft.normalisedUpiId,
        'payeeName': AdminText.line(draft.payeeName),
        'instructions': draft.instructions.toMap(multiline: true),
        'registrationNumber': AdminText.line(draft.registrationNumber),
      }, SetOptions(merge: true)),
    );
  }

  /// `config/calendar` — one integer. The merge preserves `seasonStart` and
  /// `seasonEnd`, which this editor deliberately does not model.
  Future<void> saveCalendar(CalendarConfigDraft draft) async {
    _requireUid();
    _requireValid(draft.validate());
    await _write(
      _calendar.set(<String, Object?>{
        'hijriOffsetDays': draft.hijriOffsetDays,
      }, SetOptions(merge: true)),
    );
  }

  // ── plumbing ─────────────────────────────────────────────────────────────

  String _requireUid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const AdminFailure(AdminFailureKind.notSignedIn);
    return uid;
  }

  void _requireValid(Set<ConfigProblem> problems) {
    if (problems.isNotEmpty) {
      throw const AdminFailure(AdminFailureKind.invalidDraft);
    }
  }

  Future<void> _write(Future<void> write) async {
    try {
      await write.timeout(_writeTimeout);
    } on TimeoutException {
      // The write is still queued locally and reaches the server when the
      // connection returns; the copy shown to the admin says exactly that
      // rather than claiming the change was lost.
      throw const AdminFailure(AdminFailureKind.offline);
    } on FirebaseException catch (e) {
      throw AdminFailure(_kindOf(e.code), code: e.code);
    }
  }

  static AdminFailureKind _kindOf(String code) => switch (code) {
    'permission-denied' => AdminFailureKind.permissionDenied,
    'unavailable' || 'deadline-exceeded' => AdminFailureKind.offline,
    'unauthenticated' => AdminFailureKind.notSignedIn,
    _ => AdminFailureKind.unknown,
  };

  static String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _int(Object? value) => switch (value) {
    final int v => v,
    final num v => v.toInt(),
    _ => null,
  };
}

@immutable
class _RawDoc {
  const _RawDoc({
    required this.data,
    required this.exists,
    required this.fromCache,
  });

  final Map<String, dynamic> data;
  final bool exists;
  final bool fromCache;
}

// ── shared validation ──────────────────────────────────────────────────────

/// `04 §5` — semver, compared as a parsed triple by the force-update gate.
final _semver = RegExp(r'^\d{1,4}\.\d{1,4}\.\d{1,4}$');

/// FR-335, verbatim.
final _upiId = RegExp(r'^[A-Za-z0-9._-]{2,64}@[A-Za-z]{2,32}$');

/// A required trilingual field: English is mandatory (FR-272) and no locale
/// may exceed the cap the deployed rules enforce.
///
/// Public because the editor renders the same two problems as inline field
/// errors: one rule, checked in one place, shown twice.
Set<ConfigProblem> configTextProblems(LocalizedDraft draft, int max) {
  final problems = <ConfigProblem>{};
  if (!draft.has(AdminLocale.en)) problems.add(ConfigProblem.englishMissing);
  if (draft.longest > max) problems.add(ConfigProblem.tooLong);
  return problems;
}

/// FR-342 — both store links must be present and must be full `https`
/// addresses. `str(v, 500)` in the rules refuses an empty one as well, so this
/// is the same rule stated where the admin can act on it.
Set<ConfigProblem> configUrlProblems(String value) {
  final trimmed = AdminText.line(value);
  if (trimmed.isEmpty) return {ConfigProblem.urlRequired};
  if (trimmed.length > 500) return {ConfigProblem.urlNotHttps};
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    return {ConfigProblem.urlNotHttps};
  }
  return const {};
}

// ── providers ──────────────────────────────────────────────────────────────

/// Null when no Firebase app exists, so the settings hub renders its designed
/// unavailable state instead of throwing while it is being constructed.
final adminConfigRepositoryProvider = Provider<AdminConfigRepository?>((ref) {
  try {
    Firebase.app();
  } catch (_) {
    return null;
  }
  return AdminConfigRepository();
});

/// Riverpod 3 retries a failing provider ten times with backoff and reports
/// `AsyncLoading` throughout, which would hide the designed error state behind
/// half a minute of skeletons. The failure is surfaced at once instead, with
/// an explicit Retry the committee chooses to press.
Duration? _noAutoRetry(int retryCount, Object error) => null;

/// The three settings documents. Auto-disposed; invalidated after every save
/// so the hub summary and the editors cannot drift from what was stored.
final adminConfigProvider = FutureProvider.autoDispose<AdminConfigBundle>((
  ref,
) {
  final repo = ref.watch(adminConfigRepositoryProvider);
  if (repo == null) {
    throw const AdminFailure(AdminFailureKind.backendUnavailable);
  }
  return repo.load();
}, retry: _noAutoRetry);
