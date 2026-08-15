import 'package:anjuman_gulzar_e_qasmi/core/auth/auth_repository.dart';
import 'package:anjuman_gulzar_e_qasmi/core/auth/auth_state.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

/// Regression suite for the outage of **2026-08-15**, when the Google Cloud
/// project behind this app was suspended and every Firebase call began
/// answering `permission-denied`.
///
/// What the app did then, and must never do again:
///
///  1. `resolveState` threw, which TERMINATED the `async*` generator in
///     `watch()`. A generator that throws does not skip one emission — it
///     ends the stream for the life of the process.
///  2. Riverpod treated the dead provider as a transient failure and retried
///     it ten times with exponential backoff — 38.2 s — reporting
///     `AsyncLoading` throughout.
///  3. `_ReturningMember` renders its hold screen while that provider loads,
///     so every member got roughly forty seconds of near-black on every
///     launch, which is indistinguishable from a crashed app.
///
/// The Noha library is a bundled JSON asset that needs no backend at all, and
/// ADR-0001 promises it to a member whose application has not even been
/// reviewed. No backend failure may stand in front of it.
void main() {
  late _MockAuth auth;
  late _MockUser user;
  late _MockDb db;

  /// `permission-denied`, deliberately NOT `unavailable`.
  ///
  /// That distinction is the reason this outage bypassed every offline path
  /// the app already had: Firestore's cache serves reads through an
  /// `unavailable`, and refuses to through a permission error.
  FirebaseException denied() => FirebaseException(
    plugin: 'cloud_firestore',
    code: 'permission-denied',
    message: "Consumer 'projects/anjuman-gulzar-e-qasimi' has been suspended",
  );

  setUp(() {
    auth = _MockAuth();
    user = _MockUser();
    db = _MockDb();

    when(() => user.uid).thenReturn('u1');
    when(() => auth.currentUser).thenReturn(user);

    // Every read refused, on every path — a suspended project.
    when(() => db.doc(any())).thenAnswer((_) => _MockDocRef());
  });

  AuthRepository repo() => AuthRepository(auth: auth, db: db);

  group('a backend that refuses everything', () {
    setUp(() {
      // The token refresh fails too: securetoken answers 403 for a suspended
      // project, which is what made this bite roughly an hour in rather than
      // instantly.
      when(() => user.getIdTokenResult()).thenThrow(
        FirebaseAuthException(code: 'internal-error', message: 'suspended'),
      );
    });

    test('resolveState returns a tier instead of throwing', () async {
      await expectLater(repo().resolveState(user), completes);
      expect(await repo().resolveState(user), AppAuthState.applicationPending);
    });

    test('the tier stream keeps emitting rather than dying', () async {
      when(
        () => auth.idTokenChanges(),
      ).thenAnswer((_) => Stream<User?>.value(user));

      final r = repo();
      addTearDown(r.dispose);

      // `first` completes with a VALUE when the generator is healthy and
      // THROWS when it terminated with an error — which is the whole defect.
      await expectLater(r.watch().first, completion(isA<AppAuthState>()));
    });

    test('the tier fails CLOSED, never to approved or admin', () async {
      final state = await repo().resolveState(user);
      expect(state.isApproved, isFalse);
      expect(state.isAdmin, isFalse);
    });
  });

  group('a refused membership probe', () {
    test('is reported as refused, not as "never applied"', () async {
      when(() => user.getIdTokenResult()).thenThrow(denied());

      final record = await repo().membershipRecord();

      expect(
        record,
        MembershipRecord.refused,
        reason:
            'refused is evidence about the BACKEND and none about this '
            'member. Reading it as absent sends an enrolled member back to a '
            'registration form which, during this exact failure, cannot be '
            'submitted either.',
      );
    });
  });

  group('with no Firebase app at all', () {
    // bootstrap swallows a failed `Firebase.initializeApp` by design, so the
    // UI can reach these providers with no Firebase present. Neither may
    // throw: Profile and Settings ask them whether anyone is signed in.
    test('the session seam answers instead of throwing', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final session = container.read(authSessionProvider);

      expect(session.isSignedIn, isFalse);
      expect(session.signedInEmail, isNull);
      expect(session.accountJustCreated, isFalse);
    });

    test('a refused record is never mistaken for an absent one', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final record = await container
          .read(authSessionProvider)
          .membershipRecord();

      expect(record, isNot(MembershipRecord.absent));
    });
  });
}

class _MockAuth extends Mock implements FirebaseAuth {}

// ignore: subtype_of_sealed_class
class _MockUser extends Mock implements User {}

// ignore: subtype_of_sealed_class
class _MockDb extends Mock implements FirebaseFirestore {}

// ignore: subtype_of_sealed_class
/// Refuses every read, both one-shot and streaming.
class _MockDocRef extends Mock
    implements DocumentReference<Map<String, dynamic>> {
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get([GetOptions? options]) {
    throw FirebaseException(
      plugin: 'cloud_firestore',
      code: 'permission-denied',
      message: "Consumer 'projects/anjuman-gulzar-e-qasimi' has been suspended",
    );
  }

  /// The approval heartbeat listens here. A refused LISTEN is what a
  /// suspended project actually delivers, and it must not take the tier
  /// stream down with it.
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => Stream<DocumentSnapshot<Map<String, dynamic>>>.error(
    FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'),
  );
}
