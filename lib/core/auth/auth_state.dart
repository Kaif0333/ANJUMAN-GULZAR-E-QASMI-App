import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../env/flavor.dart';
import '../notifications/push_controller.dart';
import 'auth_repository.dart';

/// The auth-state machine's CLIENT mirror — docs/03-ARCHITECTURE.md §5.
///
/// Every screen reads this enum and none of them import a Firebase type
/// (contract §6), which is what keeps the UI testable and the backend
/// swappable.
enum AppAuthState {
  unauthenticated,

  /// Retained so the enum still covers the state machine in docs/03, but
  /// unreachable since ADR-0020 removed every verification step. Nothing
  /// produces it and no screen routes to it.
  otpPending,

  /// Tier 1 — the state most new members live in: Nohas + Gallery open,
  /// everything else behind the locked-feature sheet.
  applicationPending,
  rejected,

  /// Tier 2 — the full member app.
  approved,

  /// Tier 3 — plus the admin portal.
  admin;

  /// Whether gated (tier-2) destinations are open.
  bool get isApproved => this == approved || this == admin;

  /// Whether the admin portal is open. Presentation only — the real
  /// boundary is the Security Rules and the callables (docs/05 §2 rule 3).
  bool get isAdmin => this == admin;
}

/// What is known about the signed-in member's own `users/{uid}` record.
///
/// Three values rather than a bool, because "we could not ask" is a different
/// answer from "it is not there" and the two must lead to different places.
/// FR-013 / EC-011 send a member back to registration when the record is
/// genuinely ABSENT — their account exists but the committee never received an
/// application, and left alone they wait forever on a decision nobody can
/// make. Doing that because event wifi was down would instead throw a fully
/// enrolled member back at a form they already filled in.
enum MembershipRecord {
  /// Read back from the server, or already in the local cache — either way the
  /// application reached the committee.
  present,

  /// The server answered, and there is no record.
  absent,

  /// Nothing could be established: offline with an empty cache, or the read
  /// was refused. The caller must fall back to something local.
  unknown,
}

/// The Firebase-free view of the current session.
///
/// It exists so the splash gate can ask the three questions it needs — is
/// anyone signed in, did the committee receive their application, and what
/// address should the recovery form open with — without importing a Firebase
/// type (contract §6) and without a widget test needing a Firebase app.
abstract interface class AuthSession {
  /// Synchronous and offline-safe: no token refresh, no network.
  bool get isSignedIn;

  /// The signed-in address, for the FR-013 pre-fill.
  ///
  /// `displayName` is deliberately not offered alongside it: this app never
  /// writes a name onto the Auth account, because the name lives in
  /// `users/{uid}` — which is precisely the document that is missing whenever
  /// the pre-fill is needed. Offering it would always return null.
  String? get signedInEmail;

  /// True only when THIS process created the signed-in account, i.e. the
  /// account half of registration completed a moment ago.
  ///
  /// Emphatically not the same question as [isSignedIn]. A member who is
  /// already signed in and submits a registration that fails is still signed
  /// in, and reading that as "the account was created" writes a durable
  /// recovery flag that bounces them into the registration form on every cold
  /// launch afterwards.
  bool get accountJustCreated;

  /// Whether `users/{uid}` exists — see [MembershipRecord].
  Future<MembershipRecord> membershipRecord();
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final repo = AuthRepository(
    // FR-012 — the FCM token document is deleted while the session is still
    // valid. Injected rather than called by the sign-out screens, because
    // there is more than one way out of the app and only one of them must be
    // able to forget the device.
    onBeforeSignOut: (uid) =>
        ref.read(pushTokenServiceProvider).forgetDevice(uid),
  );
  ref.onDispose(repo.dispose);
  return repo;
});

/// The session seam every non-Firebase caller reads.
///
/// A separate provider rather than a cast at each call site, so a widget test
/// can hand the gate a fake session in one line while production still gets
/// the one real [AuthRepository] — the same instance the auth stream and the
/// registration forms use, which is what makes [AuthSession.accountJustCreated]
/// meaningful across them.
final authSessionProvider = Provider<AuthSession>(
  (ref) => ref.watch(authRepositoryProvider),
);

/// The live auth state, driven by Firebase.
///
/// Falls back to `unauthenticated` — never to a permissive state — when
/// Firebase is absent (an unconfigured desktop platform, or an init failure
/// that `bootstrap` deliberately swallows). Failing closed here matters:
/// the alternative is an app that believes it is approved because the
/// backend is missing.
final authStateProvider = StreamProvider<AppAuthState>((ref) {
  try {
    Firebase.app(); // throws when initializeApp never ran
  } on FirebaseException {
    return Stream.value(AppAuthState.unauthenticated);
  } catch (_) {
    return Stream.value(AppAuthState.unauthenticated);
  }
  return ref.watch(authRepositoryProvider).watch();
});

/// DEV BUILDS ONLY — lets the demo sheet walk the UI through each tier
/// without a backend round trip. It can never affect a prod build: the
/// override is ignored below unless the flavour is dev, and even in dev it
/// changes only what the UI *draws*. Security Rules and the callables read
/// the real token and the real mirror, so nothing here grants any access.
class DevTierOverride extends Notifier<AppAuthState?> {
  @override
  AppAuthState? build() => null;

  void set(AppAuthState? value) => state = value;
}

final devTierOverrideProvider =
    NotifierProvider<DevTierOverride, AppAuthState?>(DevTierOverride.new);

/// The synchronous view every screen already reads. Keeps the shell and the
/// gates on a plain enum rather than an AsyncValue, and holds
/// `unauthenticated` until the first real answer arrives — the closed
/// direction, deliberately.
final authTierProvider = Provider<AppAuthState>((ref) {
  if (Env.flavor == Flavor.dev) {
    final override = ref.watch(devTierOverrideProvider);
    if (override != null) return override;
  }
  return ref.watch(authStateProvider).value ?? AppAuthState.unauthenticated;
});
