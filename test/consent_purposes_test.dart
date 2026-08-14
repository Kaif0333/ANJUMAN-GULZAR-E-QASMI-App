import 'dart:io';

import 'package:anjuman_gulzar_e_qasmi/features/consent/domain/consent_purpose.dart';
import 'package:anjuman_gulzar_e_qasmi/l10n/generated/app_localizations.dart';
import 'package:anjuman_gulzar_e_qasmi/ui/ui.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

/// The consent register is a legal instrument, so the two ways it can quietly
/// stop being one are guarded here rather than discovered in a dispute:
///
///  1. a purpose id the `setConsent` callable does not accept — every write
///     for it fails `invalid-argument / unknown_purpose`, and the member is
///     left believing they decided something;
///  2. a notice hash that covers text the member never saw, or omits text
///     they did — `noticeVersionHash` is worthless the moment
///     `evidenceText` stops being exactly what the card renders.
void main() {
  test('purpose ids match the callable exactly', () {
    final source = File(
      'functions/src/consent.ts',
    ).readAsStringSync().replaceAll(RegExp(r'\s'), '');
    final block = RegExp(r'constPURPOSES=\[(.*?)\]asconst').firstMatch(source);
    expect(block, isNotNull, reason: 'PURPOSES list not found in consent.ts');

    final server = RegExp(
      "'([a-z_]+)'",
    ).allMatches(block!.group(1)!).map((m) => m.group(1)!).toSet();
    final client = ConsentPurpose.values.map((p) => p.id).toSet();

    expect(client, server);
  });

  test('the two blocking purposes are the ones docs/12 §4 names', () {
    final blocking = ConsentPurpose.values
        .where((p) => !p.withdrawable)
        .map((p) => p.id)
        .toSet();
    expect(blocking, {'membership_record', 'age_declaration'});
  });

  testWidgets('the hashed evidence is exactly the text on the card', (
    tester,
  ) async {
    for (final locale in const [
      Locale('en'),
      Locale('ur'),
      Locale.fromSubtags(languageCode: 'ur', scriptCode: 'Latn'),
    ]) {
      final l10n = await AppLocalizations.delegate.load(locale);
      for (final purpose in ConsentPurpose.values) {
        final title = purpose.title(l10n);
        final notice = purpose.notice(l10n);
        expect(title.trim(), isNotEmpty, reason: '$purpose in $locale');
        // The server rejects anything shorter than 8 characters as bad_notice.
        expect(notice.length, greaterThanOrEqualTo(8));
        expect(purpose.evidenceText(l10n), '$title\n$notice');
      }
    }
  });
}
