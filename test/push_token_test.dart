import 'dart:io';

import 'package:anjuman_gulzar_e_qasmi/core/notifications/push_intent.dart';
import 'package:anjuman_gulzar_e_qasmi/core/notifications/push_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// The client half of push: the route whitelist and the token document shape.
///
/// A notification payload arrives over the network and is handed to a
/// navigator. That makes it the only attacker-influenced data in the app that
/// can move a member somewhere, so the whitelist is tested the way an
/// authorization boundary is tested — by what it REFUSES.
void main() {
  group('kAppVersion', () {
    test('matches pubspec.yaml', () {
      // `package_info_plus` is approved but not installed (see the constant),
      // so this is what stops the token registry filling with a version string
      // that stopped being true three releases ago. `appVersion` exists to
      // diagnose per-version push failures; a stale one makes it worse than
      // useless, because it points at the wrong build.
      final pubspec = File('pubspec.yaml').readAsLinesSync();
      final line = pubspec.firstWhere(
        (l) => l.startsWith('version:'),
        orElse: () => '',
      );
      final version = line.split(':').last.trim();

      expect(version, isNotEmpty, reason: 'pubspec.yaml has no version: line');
      expect(
        kAppVersion,
        version,
        reason:
            'kAppVersion in lib/core/notifications/push_repository.dart must '
            'be bumped in the same commit as pubspec.yaml.',
      );
    });

    test('fits the 24-character limit firestore.rules imposes', () {
      // `str(d().appVersion, 24)` — a longer string is refused outright and
      // the device silently never registers.
      expect(kAppVersion.length, lessThanOrEqualTo(24));
      expect(kAppVersion, isNotEmpty);
    });
  });

  group('PushRoutes.resolve', () {
    test('resolves a majlis notification to its detail route', () {
      expect(
        PushRoutes.resolve(
          type: 'event',
          refId: 'AbC123',
          route: '/events/AbC123',
        ),
        const PushIntent(
          type: PushType.event,
          route: '/events/AbC123',
          refId: 'AbC123',
        ),
      );
    });

    test('resolves an announcement', () {
      final intent = PushRoutes.resolve(type: 'announcement', refId: 'An1');
      expect(intent?.type, PushType.announcement);
      expect(intent?.route, '/announcements/An1');
    });

    test(
      'sends an application decision to Home, whatever the payload says',
      () {
        // Home is the one screen every tier can reach, and the status card is
        // where a decision is explained. A payload cannot redirect it.
        final intent = PushRoutes.resolve(
          type: 'application',
          refId: 'someUid',
          route: '/admin/roles',
        );
        expect(intent?.route, PushRoutes.home);
      },
    );

    test('refuses an unknown type', () {
      expect(PushRoutes.resolve(type: 'promo', refId: 'x'), isNull);
      expect(PushRoutes.resolve(type: null, refId: 'x'), isNull);
    });

    test('refuses a missing or malformed document id', () {
      expect(PushRoutes.resolve(type: 'event', refId: null), isNull);
      expect(PushRoutes.resolve(type: 'event', refId: ''), isNull);
      expect(PushRoutes.resolve(type: 'event', refId: '../../admin'), isNull);
      expect(PushRoutes.resolve(type: 'event', refId: 'a/b'), isNull);
      expect(PushRoutes.resolve(type: 'event', refId: 'a?b=c'), isNull);
      expect(PushRoutes.resolve(type: 'event', refId: 'x' * 65), isNull);
    });

    test('refuses a route that disagrees with the type and id', () {
      // The route we navigate to is always the one this function BUILDS. A
      // payload whose route field points anywhere else is a payload we do not
      // understand, and the safe response to that is to do nothing.
      expect(
        PushRoutes.resolve(
          type: 'event',
          refId: 'AbC123',
          route: '/events/SomethingElse',
        ),
        isNull,
      );
      expect(
        PushRoutes.resolve(
          type: 'announcement',
          refId: 'An1',
          route: 'https://example.test/phish',
        ),
        isNull,
      );
    });

    test('gates only what ADR-0001 gates', () {
      // Nohas, Gallery and a member own application updates are open to every
      // signed-in tier; majalis and announcements are not.
      expect(PushType.event.isGated, isTrue);
      expect(PushType.announcement.isGated, isTrue);
      expect(PushType.application.isGated, isFalse);
      expect(PushType.system.isGated, isFalse);
    });
  });
}
