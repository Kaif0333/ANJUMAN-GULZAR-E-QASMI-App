import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The auth-state machine's CLIENT mirror — docs/03-ARCHITECTURE.md §5.
///
/// Until the backend lands (Day-3 gate) this is a stub the UI builds against;
/// the backend replaces the provider's source with the real
/// claim-plus-roles-mirror stream WITHOUT touching any consumer: every screen
/// reads the enum, none reads Firebase types (repository rule, contract §6).
enum AppAuthState {
  unauthenticated,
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
}

/// TODO(day-3-backend): replace with the authStateChanges × roles/{uid}
/// mirror stream. The default is the pending tier so the event build
/// demonstrates the real first-day experience.
final authStateProvider = NotifierProvider<AuthStateStub, AppAuthState>(
  AuthStateStub.new,
);

class AuthStateStub extends Notifier<AppAuthState> {
  @override
  AppAuthState build() => AppAuthState.applicationPending;

  /// Test/demo hook; the backend replaces writes entirely.
  void set(AppAuthState value) => state = value;
}
