import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_test/flutter_test.dart';

/// ARB key parity.
///
/// Why this test is a build gate rather than a lint:
///
/// `flutter gen-l10n` generates script variants as a SUBCLASS of the base
/// language — `AppLocalizationsUrLatn extends AppLocalizationsUr`. So a key that
/// is missing from `app_ur_Latn.arb` does not fail the build and does not fall
/// back to English; it silently renders the **Urdu Arabic-script** string to a
/// Roman-Urdu reader, who may not read that script at all.
///
/// Verified against Flutter 3.44.9 — see docs/16-RESEARCH-FINDINGS.md §E.
/// The only reliable defence is to require exact key parity across all ARBs.
void main() {
  const arbDir = 'lib/l10n';
  const template = 'app_en.arb';
  const translations = ['app_ur.arb', 'app_ur_Latn.arb'];

  Map<String, dynamic> readArb(String fileName) {
    final file = File('$arbDir/$fileName');
    expect(file.existsSync(), isTrue, reason: '$fileName is missing');
    return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  }

  /// Message keys only — drops `@@locale` and the `@key` metadata entries.
  Set<String> messageKeys(Map<String, dynamic> arb) =>
      arb.keys.where((k) => !k.startsWith('@')).toSet();

  /// Placeholders such as {count} or {name}, which must match exactly or the
  /// generated method signatures diverge between locales.
  Set<String> placeholders(String value) =>
      RegExp(r'\{(\w+)').allMatches(value).map((m) => m.group(1)!).toSet();

  late final Map<String, dynamic> templateArb;
  late final Set<String> templateKeys;

  setUpAll(() {
    templateArb = readArb(template);
    templateKeys = messageKeys(templateArb);
  });

  test('template declares at least one message', () {
    expect(templateKeys, isNotEmpty);
  });

  test('every message in the template has an @description', () {
    final undocumented =
        templateKeys.where((k) => !templateArb.containsKey('@$k')).toList()
          ..sort();
    expect(
      undocumented,
      isEmpty,
      reason:
          'l10n.yaml sets required-resource-attributes: true. Add an "@$undocumented" '
          'entry describing where each string appears — translators need the context.',
    );
  });

  for (final fileName in translations) {
    group(fileName, () {
      test('declares @@locale', () {
        expect(readArb(fileName)['@@locale'], isNotNull);
      });

      test('has no missing keys', () {
        final missing =
            templateKeys.difference(messageKeys(readArb(fileName))).toList()
              ..sort();
        expect(
          missing,
          isEmpty,
          reason: fileName == 'app_ur_Latn.arb'
              ? 'MISSING ROMAN URDU STRINGS. These would silently render in the '
                    'Urdu Arabic script to a reader who may not read it. '
                    'See docs/16-RESEARCH-FINDINGS.md §E.'
              : 'Missing Urdu translations for: ',
        );
      });

      test('has no extra keys', () {
        final extra = messageKeys(
          readArb(fileName),
        ).difference(templateKeys).toList()..sort();
        expect(
          extra,
          isEmpty,
          reason:
              'Keys not present in $template — remove them or add them to '
              'the template first.',
        );
      });

      test('placeholders match the template exactly', () {
        final arb = readArb(fileName);
        final mismatches = <String>[];
        for (final key in templateKeys) {
          final source = templateArb[key];
          final target = arb[key];
          if (source is! String || target is! String) continue;
          final want = placeholders(source);
          final got = placeholders(target);
          if (!setEquals(want, got)) {
            mismatches.add('$key: expected $want, found $got');
          }
        }
        expect(mismatches, isEmpty);
      });

      test('no value is left empty', () {
        final arb = readArb(fileName);
        final blank =
            templateKeys
                .where(
                  (k) => arb[k] is String && (arb[k] as String).trim().isEmpty,
                )
                .toList()
              ..sort();
        expect(blank, isEmpty, reason: 'Untranslated placeholders left blank.');
      });
    });
  }
}
