import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../env/flavor.dart';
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

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final repo = AuthRepository();
  ref.onDispose(repo.dispose);
  return repo;
});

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
